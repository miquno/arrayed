import Foundation
import Testing
import UnraidAPI

@testable import ArrayedDemo

@Suite("Demo scenarios")
struct DemoScenarioTests {
    private func client(_ scenario: DemoScenario) -> UnraidClient {
        UnraidClient(transport: DemoTransport(scenario: scenario))
    }

    @Test("Every scenario answers every query", arguments: DemoScenario.allCases)
    func everyQuery(scenario: DemoScenario) async throws {
        let client = client(scenario)
        _ = try await client.send(ServerVersionsQuery())
        _ = try await client.send(SystemQuery())
        _ = try await client.send(SystemLoadQuery())
        _ = try await client.send(KeyRightsQuery())
        let unread = try await client.send(NotificationsQuery(folder: .unread)).unread.total
        #expect(try await client.send(UnreadCountQuery()).total == unread)
        _ = try await client.send(ArrayStatusQuery())
        _ = try await client.send(ParityHistoryQuery())
        for container in try await client.send(ContainersQuery()).containers {
            let address = try await client.send(ContainerWebInterfaceQuery(id: container.id)).address
            // A link out of the demo would lead nowhere.
            if scenario == .standard { #expect(address == nil) }
        }
        _ = try await client.send(VirtualMachinesQuery())
        for folder in NotificationsQuery.Folder.allCases {
            _ = try await client.send(NotificationsQuery(folder: folder))
        }
    }

    @Test("The standard server is healthy, with a parity check, a warm disk, and a sleeping disk")
    func standard() async throws {
        let client = client(.standard)
        let system = try await client.send(SystemQuery())
        let load = try await client.send(SystemLoadQuery())
        #expect(system.serverName?.value == "demo-tower")
        #expect(system.bootDate != nil)
        #expect(load.processor?.threadPercents.count == system.processor.threads)

        let array = try await client.send(ArrayStatusQuery())
        #expect(array.state == .started)
        #expect(array.parityCheck.status == .running)
        #expect((array.parities + array.disks + array.caches).allSatisfy { $0.status == .healthy })
        #expect(array.totalBytes == array.disks.compactMap(\.fileSystemSizeBytes).reduce(0, +))
        #expect(array.disks.contains { ($0.temperatureCelsius ?? 0) >= 45 })
        #expect(array.disks.contains { $0.isSpinning == false && $0.temperatureCelsius == nil })

        let checks = try await client.send(ParityHistoryQuery()).checks
        #expect(checks.map(\.status) == [.completed, .cancelled, .completed])
        #expect(checks.compactMap(\.endDate) == checks.compactMap(\.endDate).sorted(by: >), "the latest comes first")

        let containers = try await client.send(ContainersQuery()).containers
        #expect(Set(containers.map(\.state)) == [.running, .paused, .exited])
        #expect(containers.first?.name?.value == "backup", "sorted by name")
        #expect(try await !client.send(VirtualMachinesQuery()).machines.isEmpty)
    }

    @Test("Unread and archived notifications differ and match their counts")
    func notificationFolders() async throws {
        let client = client(.standard)
        let unread = try await client.send(NotificationsQuery(folder: .unread))
        let archive = try await client.send(NotificationsQuery(folder: .archive))
        #expect(unread.notifications.count == unread.unread.total)
        #expect(archive.notifications.count == archive.archive.total)
        #expect(Set(unread.notifications.map(\.id)).isDisjoint(with: archive.notifications.map(\.id)))
        #expect(unread.unread == archive.unread)
    }

    @Test("The empty server has no content")
    func empty() async throws {
        let client = client(.empty)
        let array = try await client.send(ArrayStatusQuery())
        #expect(array.state == .stopped)
        #expect(array.disks.isEmpty && array.parities.isEmpty && array.caches.isEmpty)
        #expect(try await client.send(ParityHistoryQuery()).checks.isEmpty)
        #expect(try await client.send(ContainersQuery()).containers.isEmpty)
        #expect(try await client.send(VirtualMachinesQuery()).machines.isEmpty)
        #expect(try await client.send(NotificationsQuery(folder: .unread)).notifications.isEmpty)
    }

    @Test("The unusual server covers unknown values, missing data, and hostile names")
    func unusual() async throws {
        let client = client(.unusual)
        #expect(try await client.send(SystemQuery()).bootDate == nil)
        #expect(try await client.send(SystemLoadQuery()).memory == nil)

        let array = try await client.send(ArrayStatusQuery())
        #expect(array.state == .unknown)
        #expect(array.disks.contains { $0.status == .unknown })
        #expect(array.disks.first?.errorCount == .max)
        let checks = try await client.send(ParityHistoryQuery()).checks
        #expect(checks.map(\.status) == [.failed, .unknown])

        let containers = try await client.send(ContainersQuery()).containers
        #expect(containers.contains { $0.state == .unknown })
        #expect(containers.contains { $0.name == nil })
        #expect(containers.contains { $0.name?.value == "eviltxt.exe" })
        #expect(try await client.send(VirtualMachinesQuery()).machines.contains { $0.state == .unknown })
        let notifications = try await client.send(NotificationsQuery(folder: .unread)).notifications
        #expect(notifications.contains { $0.importance == .unknown })
    }

    @Test("Fixtures name no hosts outside the reserved example domain")
    func syntheticHosts() throws {
        let folder = try #require(Bundle.module.url(forResource: "Fixtures", withExtension: nil))
        let files = try #require(FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil))
        var count = 0
        for case let file as URL in files where file.pathExtension == "json" {
            count += 1
            let text = try String(contentsOf: file, encoding: .utf8)
            for match in text.matches(of: /https?:\/\/([^\/"\)\s]+)/) {
                #expect(match.1.hasSuffix(".example"))
            }
        }
        #expect(count > DemoScenario.allCases.count)
    }
}
