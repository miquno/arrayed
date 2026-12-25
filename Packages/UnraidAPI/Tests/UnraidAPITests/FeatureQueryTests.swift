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
            DashboardQuery.document, ArrayStatusQuery.document, ContainersQuery.document,
            VirtualMachinesQuery.document, NotificationsQuery.document,
        ]
        for document in documents {
            #expect(OperationDocument.kind(of: document) == .query)
        }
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
    func dashboardLimits() async throws {
        let answer = """
            {"data":{"info":{"os":{"uptime":"2026-01-02T03:04:05Z"},"cpu":{}},
            "metrics":{"cpu":{"percentTotal":250.5,"cpus":[{"percentTotal":-3}]},"memory":null}}}
            """
        let dashboard = try await send(DashboardQuery(), answer: answer)
        #expect(dashboard.processorLoad?.percent == 100)
        #expect(dashboard.processorLoad?.threadPercents == [0])
        #expect(dashboard.memory == nil)
        #expect(dashboard.bootDate == Date(timeIntervalSince1970: 1_767_323_045))
    }

    @Test("A server without virtual machines may answer null")
    func noVirtualMachines() async throws {
        let response = try await send(VirtualMachinesQuery(), answer: #"{"data":{"vms":{"domains":null}}}"#)
        #expect(response.machines.isEmpty)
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
