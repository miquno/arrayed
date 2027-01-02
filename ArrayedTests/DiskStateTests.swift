import ArrayedDemo
import Foundation
import SwiftUI
import Testing
import UnraidAPI

@testable import Arrayed

@MainActor
@Suite("Disk state")
struct DiskStateTests {
    private func disks(_ scenario: DemoScenario) async throws -> [String: ArrayStatusQuery.Disk] {
        let client = UnraidClient(transport: DemoTransport(scenario: scenario))
        let array = try await client.send(ArrayStatusQuery())
        let disks = (array.parities + array.disks + array.caches).map { ($0.name?.value ?? "", $0) }
        return Dictionary(disks) { first, _ in first }
    }

    @Test("Temperature, usage, and sleep are judged like Unraid does")
    func healthyServer() async throws {
        let disks = try await disks(.standard)
        #expect(disks.values.allSatisfy { $0.problem == nil })
        #expect(disks["disk1"]?.temperatureLevel == .normal)
        #expect(disks["disk1"]?.usageColor == .orange)
        #expect(disks["disk2"]?.temperatureLevel == .warm)
        #expect(disks["disk2"]?.usageColor == .red)
        #expect(disks["disk3"]?.usageColor == .green)
        #expect(disks["disk4"]?.statusColor == .gray, "a sleeping disk is not a problem")
        #expect(disks["cache2"]?.temperatureLevel == .normal, "flash memory may be warmer")
        #expect(disks["parity"]?.usedShare == nil)
        #expect(disks.filter(\.value.needsAttention).map(\.key) == ["disk2"])
        #expect(disks["disk2"]?.isInTrouble == false, "a warm disk is only a warning")
    }

    @Test("The app never claims that a parity check found no errors unless the server says so")
    func parityResult() throws {
        let expected: [(json: String, result: LocalizedStringKey, hasProblem: Bool)] = [
            (#"{"status":"COMPLETED","errors":null}"#, "Completed", false),
            (#"{"status":"COMPLETED","errors":0}"#, "No Errors", false),
            (#"{"status":"FAILED","errors":null}"#, "Failed", true),
            (#"{"status":"CANCELLED","errors":null}"#, "Canceled", false),
            (#"{"status":"NEVER_RUN","errors":null}"#, "Never", false),
            (#"{"status":"SOMETHING_NEW","errors":null}"#, "Unknown", false),
        ]
        for (json, result, hasProblem) in expected {
            let check = try JSONDecoder().decode(ArrayStatusQuery.ParityCheck.self, from: Data(json.utf8))
            #expect(check.result == result)
            #expect(check.hasProblem == hasProblem)
        }
        // A text with a number in it cannot be compared.
        let json = Data(#"{"status":"COMPLETED","errors":3}"#.utf8)
        let check = try JSONDecoder().decode(ArrayStatusQuery.ParityCheck.self, from: json)
        #expect(check.result != "No Errors" && check.result != "Completed")
        #expect(check.hasProblem)
    }

    @Test("Problems and unknown states are never shown as healthy")
    func unusualServer() async throws {
        let disks = try await disks(.unusual)
        #expect(disks["disk1"]?.temperatureLevel == .hot)
        for name in ["parity", "parity2", "disk2", "disk3"] {
            let disk = try #require(disks[name])
            #expect(disk.problem != nil)
            #expect(disk.statusColor != .green)
            #expect(disk.needsAttention && disk.isInTrouble)
        }
    }
}
