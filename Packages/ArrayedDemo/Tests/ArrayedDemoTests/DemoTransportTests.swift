import Foundation
import Testing
import UnraidAPI

@testable import ArrayedDemo

@Suite("Demo server")
struct DemoTransportTests {
    @Test("The demo server answers the versions query through the real client")
    func versions() async throws {
        let versions = try await UnraidClient(transport: DemoTransport()).send(ServerVersionsQuery())
        #expect(versions.unraid?.value == "7.2.0")
        #expect(versions.api?.value == "4.37.14")
    }

    @Test("The demo server passes the connection test with every feature readable")
    func connectionTest() async {
        let result = await ConnectionTest(client: UnraidClient(transport: DemoTransport())).run()
        guard case .connected(let capabilities) = result else {
            Issue.record("the demo server did not pass the connection test")
            return
        }
        for feature in ServerFeature.allCases {
            #expect(capabilities.access(to: feature) == .allowed)
        }
    }

    @Test("An action changes what this demo server answers, and only this one")
    func actions() async throws {
        let client = UnraidClient(transport: DemoTransport())
        func state(_ name: String, on client: UnraidClient) async throws -> ContainersQuery.Container.State? {
            try await client.send(ContainersQuery()).containers.first { $0.name?.value == name }?.state
        }
        let before = try await client.send(ContainersQuery()).containers
        let notes = try #require(before.first { $0.name?.value == "notes" })
        #expect(notes.state == .running)

        _ = try await client.perform(client.prepare(StopContainerMutation(id: notes.id)).confirm())
        #expect(try await state("notes", on: client) == .exited)
        let after = try await client.send(ContainersQuery()).containers
        #expect(after.filter { $0.id != notes.id } == before.filter { $0.id != notes.id })

        _ = try await client.perform(client.prepare(StartContainerMutation(id: notes.id)).confirm())
        #expect(try await state("notes", on: client) == .running)
        _ = try await client.perform(client.prepare(StopContainerMutation(id: notes.id)).confirm())
        #expect(try await state("notes", on: UnraidClient(transport: DemoTransport())) == .running)
    }

    @Test("The demo server knows every action that the app offers, and each one changes the state")
    func machineActions() async throws {
        let client = UnraidClient(transport: DemoTransport())
        for machine in try await client.send(VirtualMachinesQuery()).machines {
            for action in machine.availableActions {
                let client = UnraidClient(transport: DemoTransport())
                func perform(_ mutation: some MutationOperation) async throws {
                    _ = try await client.perform(client.prepare(mutation).confirm())
                }
                try await perform(machine.mutation(for: action))
                let after = try await client.send(VirtualMachinesQuery()).machines.first { $0.id == machine.id }
                if action == .restart {
                    #expect(after?.state == .running)
                } else {
                    #expect(after?.state != machine.state)
                }
            }
        }
    }

    @Test("Notifications move to the archive and back, and the counts follow")
    func notificationActions() async throws {
        let client = UnraidClient(transport: DemoTransport())
        let before = try await client.send(NotificationsQuery(folder: .unread))
        let first = try #require(before.notifications.first)

        _ = try await client.perform(client.prepare(ArchiveNotificationMutation(id: first.id)).confirm())
        let unread = try await client.send(NotificationsQuery(folder: .unread))
        let archive = try await client.send(NotificationsQuery(folder: .archive))
        #expect(unread.notifications == Array(before.notifications.dropFirst()))
        #expect(unread.unread.total == before.unread.total - 1)
        #expect(archive.notifications.first == first, "the latest comes first")
        #expect(archive.archive.total == before.archive.total + 1)
        #expect(archive.archive.warning == before.archive.warning + 1)

        _ = try await client.perform(client.prepare(UnarchiveNotificationMutation(id: first.id)).confirm())
        #expect(try await client.send(NotificationsQuery(folder: .unread)) == before)

        _ = try await client.perform(client.prepare(ArchiveAllNotificationsMutation()).confirm())
        let empty = try await client.send(NotificationsQuery(folder: .unread))
        #expect(empty.notifications.isEmpty)
        #expect(empty.unread.total == 0)
        #expect(empty.archive.total == before.unread.total + before.archive.total)
    }

    @Test("The demo server refuses actions it does not know")
    func refusesUnknownMutations() async {
        let client = UnraidClient(transport: DemoTransport())
        await #expect(throws: UnraidAPIError.unsupportedOperation) {
            try await client.perform(client.prepare(DemoTestMutation()).confirm())
        }
    }

    @Test("Unknown operations and path-like names have no fixture")
    func unknownOperations() {
        #expect(DemoFixtures.response(for: "ArrayedServerVersions") != nil)
        #expect(DemoFixtures.response(for: "DoesNotExist") == nil)
        #expect(DemoFixtures.response(for: "../Fixtures/ArrayedServerVersions") == nil)
    }
}

private struct DemoTestMutation: MutationOperation {
    static let operationName = "ArrayedDemoTestMutation"
    static let document = "mutation ArrayedDemoTestMutation { notifications { archiveAll { total } } }"
    struct Response: Decodable, Sendable {}
    var variables: NoVariables { NoVariables() }
    var confirmation: ConfirmationSummary {
        ConfirmationSummary(title: "Archive", message: "Archive all?", confirmButton: "Archive", impact: .disruptive)
    }
}
