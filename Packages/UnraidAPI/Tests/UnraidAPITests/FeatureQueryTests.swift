import Foundation
import Testing

@testable import UnraidAPI

@Suite("Feature queries")
struct FeatureQueryTests {
    private func send<Query: QueryOperation>(_ query: Query, answer: String) async throws -> Query.Response {
        try await UnraidClient(transport: StubTransport(body: Fixture.json(answer))).send(query)
    }

    private func arrayAnswer(disk: String) -> String {
        """
        {"data":{"array":{"state":"STARTED","capacity":{"kilobytes":{"used":"500","total":"1000"}},
        "parityCheckStatus":{"status":"COMPLETED","speed":"0","progress":0},"boot":null,"parities":[],
        "disks":[\(disk)],"caches":[]}}}
        """
    }

    @Test("Every document is accepted as a query")
    func documents() {
        let documents = [
            SystemQuery.document, SystemLoadQuery.document, ArrayStatusQuery.document, ContainersQuery.document,
            VirtualMachinesQuery.document, NotificationsQuery.document,
            KeyRightsQuery.document, UnreadCountQuery.document,
            ParityHistoryQuery.document, ContainerWebInterfaceQuery.document,
        ]
        for document in documents {
            #expect(OperationDocument.kind(of: document) == .query)
        }
    }

    @Test("Actions are mutations that name their object, and the object stays out of descriptions")
    func actions() async throws {
        let transport = StubTransport(body: Fixture.json(#"{"data":{"docker":{"start":{"id":"c1"}}}}"#))
        let client = UnraidClient(transport: transport)
        let id = ServerText(sanitizing: "server:container-1")
        _ = try await client.perform(client.prepare(StartContainerMutation(id: id)).confirm())
        _ = try await client.perform(client.prepare(StopContainerMutation(id: id)).confirm())
        _ = try await client.perform(client.prepare(RestartContainerMutation(id: id)).confirm())
        #expect(transport.requests.map(\.kind) == [.mutation, .mutation, .mutation])
        for request in transport.requests {
            let body = try #require(try JSONSerialization.jsonObject(with: request.body) as? [String: Any])
            #expect((body["variables"] as? [String: String]) == ["id": "server:container-1"])
        }
        #expect(!String(reflecting: StopContainerMutation(id: id)).contains("container-1"))
    }

    @Test("Containers offer only the actions that the server accepts in their state")
    func containerActions() async throws {
        let containers = ["RUNNING", "PAUSED", "EXITED", "REMOVING"].map {
            #"{"id":"\#($0)","names":[],"image":"","state":"\#($0)","status":"","created":0,"autoStart":false,"ports":[]}"#
        }
        let body = Fixture.json(#"{"data":{"docker":{"containers":["# + containers.joined(separator: ",") + "]}}}")
        let answer = try await UnraidClient(transport: StubTransport(body: body)).send(ContainersQuery())
        func actions(_ state: String, supportsRestart: Bool = true) -> [ContainersQuery.Container.Action]? {
            answer.containers.first { $0.id.value == state }?.availableActions(supportsRestart: supportsRestart)
        }
        #expect(actions("RUNNING") == [.restart, .stop])
        #expect(actions("RUNNING", supportsRestart: false) == [.stop])
        #expect(actions("PAUSED") == [.stop])
        #expect(actions("EXITED") == [.start])
        #expect(actions("REMOVING") == [])
        let running = try #require(answer.containers.first { $0.state == .running })
        #expect(running.mutation(for: .start) is StartContainerMutation)
        #expect(running.mutation(for: .restart) is RestartContainerMutation)
        #expect(running.mutation(for: .stop) is StopContainerMutation)
    }

    @Test(
        "The history reads both notations of the speed and ignores the rest",
        arguments: [
            ("174863388", 174_863_388), ("183.5 MB/s", 183_500_000), ("1.5 GB/s", 1_500_000_000), ("0", nil),
            ("-5", nil), ("nan", nil), ("inf MB/s", nil), ("1e300", nil), ("Unavailable", nil), ("", nil),
        ] as [(String, Int64?)]
    )
    func historySpeed(text: String, expected: Int64?) async throws {
        let check =
            #"{"status":"COMPLETED","speed":"\#(text)","date":"2026-11-25T03:25:00.000Z","duration":60,"errors":0}"#
        let body = Fixture.json(#"{"data":{"parityHistory":["# + check + "]}}")
        let answer = try await UnraidClient(transport: StubTransport(body: body)).send(ParityHistoryQuery())
        #expect(answer.checks.count == 1)
        #expect(answer.checks.first?.bytesPerSecond == expected)
    }

    @Test("An empty history file does not show up as a failed check")
    func emptyHistory() async throws {
        let check = #"{"status":"FAILED","speed":"Unavailable","date":null,"duration":0,"errors":0}"#
        let body = Fixture.json(#"{"data":{"parityHistory":["# + check + "]}}")
        let answer = try await UnraidClient(transport: StubTransport(body: body)).send(ParityHistoryQuery())
        #expect(answer.checks.isEmpty)
    }

    @Test("One notification moves without a dialog, all of them only with one")
    func notificationActions() {
        let id = ServerText(sanitizing: "server:notification-1")
        #expect(OperationDocument.kind(of: ArchiveNotificationMutation.document) == .mutation)
        #expect(OperationDocument.kind(of: UnarchiveNotificationMutation.document) == .mutation)
        #expect(OperationDocument.kind(of: ArchiveAllNotificationsMutation.document) == .mutation)
        #expect(ArchiveNotificationMutation(id: id).confirmation.impact == .reversible)
        #expect(UnarchiveNotificationMutation(id: id).confirmation.impact == .reversible)
        #expect(ArchiveAllNotificationsMutation().confirmation.impact == .disruptive)
    }

    @Test(
        "VMs offer only the actions that have an effect in their state",
        arguments: [
            ("RUNNING", [.restart, .pause, .shutDown, .forceStop]), ("IDLE", [.restart, .forceStop]),
            ("PAUSED", [.resume, .forceStop]), ("SHUTOFF", [.start]), ("SHUTDOWN", [.forceStop]),
            ("CRASHED", [.forceStop]), ("PMSUSPENDED", [.forceStop]), ("NOSTATE", []), ("SOMETHING", []),
        ] as [(String, [VirtualMachinesQuery.Machine.Action])]
    )
    func machineActions(state: String, expected: [VirtualMachinesQuery.Machine.Action]) async throws {
        let body = #"{"data":{"vms":{"domains":[{"id":"vm-1","name":null,"state":"\#(state)"}]}}}"#
        let answer = try await UnraidClient(transport: StubTransport(body: Fixture.json(body))).send(
            VirtualMachinesQuery())
        let machine = try #require(answer.machines.first)
        #expect(machine.availableActions == expected)
        for action in VirtualMachinesQuery.Machine.Action.allCases {
            let mutation = machine.mutation(for: action)
            #expect(OperationDocument.kind(of: type(of: mutation).document) == .mutation)
            let isHarmless = [.start, .resume, .pause].contains(action)
            #expect(mutation.confirmation.impact == (isHarmless ? .disruptive : .destructive))
        }
    }

    @Test(
        "What a key may change follows from its roles and permissions",
        arguments: [
            (#""roles":["ADMIN"],"permissions":null"#, true),
            (#""roles":["VIEWER"],"permissions":[]"#, false),
            (#""roles":["VIEWER"],"permissions":[{"resource":"DOCKER","actions":["READ_ANY","UPDATE_ANY"]}]"#, true),
            (#""roles":[],"permissions":[{"resource":"DOCKER","actions":["READ_ANY"]}]"#, false),
            (#""roles":[],"permissions":[{"resource":"VMS","actions":["UPDATE_ANY"]}]"#, false),
            (#""roles":["OPERATOR"],"permissions":[{"resource":"SOMETHING","actions":["FLY"]}]"#, nil),
        ]
    )
    func keyRights(key: String, mayChangeDocker: Bool?) async throws {
        let transport = StubTransport(body: Fixture.json(#"{"data":{"me":{"# + key + "}}}"))
        let rights = try await UnraidClient(transport: transport).send(KeyRightsQuery())
        #expect(rights.allowsChanges(to: .docker) == mayChangeDocker)
    }

    @Test(
        "Containers have a web address since API 4.29 and can be restarted since API 4.36",
        arguments: [
            ("4.28.9", false, false), ("4.29.0", true, false), ("4.35.1", true, false), ("4.36.0", true, true),
            ("4.37.14+build", true, true), ("dev", false, false),
        ]
    )
    func containerFeatures(api: String, hasWebInterface: Bool, canRestart: Bool) async throws {
        let body = #"{"data":{"info":{"versions":{"core":{"unraid":"7.2.0","api":"\#(api)"}}}}}"#
        let versions = try await UnraidClient(transport: StubTransport(body: Fixture.json(body))).send(
            ServerVersionsQuery())
        #expect(versions.supportsContainerRestart == canRestart)
        #expect(versions.supportsContainerWebInterface == hasWebInterface)
    }

    @Test(
        "Only plain web addresses of containers can be opened",
        arguments: [
            (#""http://192.0.2.10:8096/web""#, "http://192.0.2.10:8096/web"),
            (#""HTTPS://tower.example""#, "HTTPS://tower.example"),
            (#""javascript:alert(1)""#, nil), (#""file:///etc/passwd""#, nil), (#""shortcuts://run""#, nil),
            (#""https://tower.example@elsewhere.example""#, nil), (#""http://user:pass@192.0.2.10""#, nil),
            (#""http://""#, nil), (#""http://[IP]:[PORT:80]""#, nil), (#""""#, nil), ("null", nil),
        ]
    )
    func webInterface(value: String, expected: String?) async throws {
        let body = #"{"data":{"docker":{"container":{"webUiUrl":"# + value + "}}}}"
        let client = UnraidClient(transport: StubTransport(body: Fixture.json(body)))
        let answer = try await client.send(ContainerWebInterfaceQuery(id: ServerText(sanitizing: "c1")))
        #expect(answer.address?.absoluteString == expected)
    }

    @Test("A container that is gone has no web address")
    func webInterfaceOfMissingContainer() async throws {
        let transport = StubTransport(body: Fixture.json(#"{"data":{"docker":{"container":null}}}"#))
        let query = ContainerWebInterfaceQuery(id: ServerText(sanitizing: "c1"))
        #expect(try await UnraidClient(transport: transport).send(query).address == nil)
    }

    @Test("Sizes become bytes, whichever unit and JSON type the API uses")
    func sizes() async throws {
        let answer = arrayAnswer(disk: #"{"id":"d1","size":2,"fsSize":"3","fsUsed":1,"temp":null}"#)
        let array = try await send(ArrayStatusQuery(), answer: answer)
        #expect(array.usedBytes == 500_000)
        #expect(array.totalBytes == 1_000_000)
        let disk = try #require(array.disks.first)
        #expect(disk.sizeBytes == 2048)
        #expect(disk.fileSystemSizeBytes == 3000)
        #expect(disk.fileSystemUsedBytes == 1000)
        #expect(disk.temperatureCelsius == nil)
    }

    @Test("Sizes that are negative or too large count as absent instead of crashing")
    func impossibleSizes() async throws {
        let answer = arrayAnswer(disk: #"{"id":"d1","size":"9223372036854775807","fsSize":-1}"#)
        let disk = try #require(try await send(ArrayStatusQuery(), answer: answer).disks.first)
        #expect(disk.sizeBytes == nil)
        #expect(disk.fileSystemSizeBytes == nil)
    }

    @Test("Percentages stay between 0 and 100, and missing metrics are absent")
    func loadLimits() async throws {
        let answer = """
            {"data":{"metrics":{"cpu":{"percentTotal":250.5,"cpus":[{"percentTotal":-3}]},"memory":null}}}
            """
        let load = try await send(SystemLoadQuery(), answer: answer)
        #expect(load.processor?.percent == 100)
        #expect(load.processor?.threadPercents == [0])
        #expect(load.memory == nil)
    }

    @Test("The uptime of the API is the time the server started")
    func bootDate() async throws {
        let answer = #"{"data":{"info":{"os":{"uptime":"2026-01-02T03:04:05Z"},"cpu":{}}}}"#
        let system = try await send(SystemQuery(), answer: answer)
        #expect(system.bootDate == Date(timeIntervalSince1970: 1_767_323_045))
        #expect(system.serverName == nil)
    }

    @Test("A server without virtual machines may answer null")
    func noVirtualMachines() async throws {
        let response = try await send(VirtualMachinesQuery(), answer: #"{"data":{"vms":{"domains":null}}}"#)
        #expect(response.machines.isEmpty)
    }

    private func container(_ name: String?, status: String = "Up 2 hours", state: String = "RUNNING") -> String {
        let names = name.map { #""/\#($0)""# } ?? ""
        return """
            {"id":"c-\(name ?? "none")","names":[\(names)],"image":"i","state":"\(state)","status":"\(status)",
            "created":0,"autoStart":true,"ports":[]}
            """
    }

    @Test("Containers are sorted by name, whatever order Docker uses")
    func containerOrder() async throws {
        let list = [nil, "media10", "Backup", "media2"].map { container($0) }.joined(separator: ",")
        let answer = #"{"data":{"docker":{"containers":[\#(list)]}}}"#
        let containers = try await send(ContainersQuery(), answer: answer).containers
        #expect(containers.map(\.name?.value) == ["Backup", "media2", "media10", nil])
    }

    @Test("Only a running container can be unhealthy")
    func containerHealth() async throws {
        let list = [
            container("a", status: "Up 2 hours (healthy)"),
            container("b", status: "Up 2 hours (unhealthy)"),
            container("c", status: "Exited (1) 2 hours ago (unhealthy)", state: "EXITED"),
        ]
        let answer = #"{"data":{"docker":{"containers":[\#(list.joined(separator: ","))]}}}"#
        let containers = try await send(ContainersQuery(), answer: answer).containers
        #expect(containers.map(\.isUnhealthy) == [false, true, false])
    }

    @Test("The notifications query sends the requested folder")
    func notificationVariables() async throws {
        let counts = #"{"info":0,"warning":0,"alert":0,"total":0}"#
        let transport = StubTransport(
            body: Fixture.json(
                #"{"data":{"notifications":{"overview":{"unread":\#(counts),"archive":\#(counts)},"list":[]}}}"#
            )
        )
        _ = try await UnraidClient(transport: transport).send(NotificationsQuery(folder: .archive))
        let body = try #require(transport.requests.first?.body)
        let json = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        #expect(json["variables"] as? [String: String] == ["type": "ARCHIVE"])
    }

    @Test("Models reveal no values in descriptions or reflection")
    func redaction() async throws {
        let answer = arrayAnswer(disk: #"{"id":"SERIAL-0001","name":"disk1","temp":37}"#)
        let array = try await send(ArrayStatusQuery(), answer: answer)
        for value in [array, array.disks, array.parityCheck] as [Any] {
            var dumped = ""
            dump(value, to: &dumped)
            for rendering in [String(describing: value), String(reflecting: value), dumped] {
                #expect(!rendering.contains("SERIAL") && !rendering.contains("37") && !rendering.contains("completed"))
            }
        }
    }
}
