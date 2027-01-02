import ArrayedDemo
import Testing
import UnraidAPI

@testable import Arrayed

@Suite("State of containers")
struct RunStateTests {
    private func containers(_ scenario: DemoScenario) async throws -> [String: ContainersQuery.Container] {
        let client = UnraidClient(transport: DemoTransport(scenario: scenario))
        let list = try await client.send(ContainersQuery()).containers.map { ($0.id.value, $0) }
        return Dictionary(list) { first, _ in first }
    }

    @Test("Containers show their state and main port")
    func containers() async throws {
        let containers = try await containers(.standard)
        #expect(containers["demo:container-0001"]?.runState == .started)
        #expect(containers["demo:container-0001"]?.mainPort == 8096, "not the lower UDP port")
        #expect(containers["demo:container-0003"]?.mainPort == nil, "the port is not published")
        #expect(containers["demo:container-0006"]?.runState == .paused)
        #expect(containers["demo:container-0007"]?.runState == .stopped)
    }

    @Test("Problems and unknown states are never shown as started")
    func unusualContainers() async throws {
        let containers = try await containers(.unusual)
        #expect(containers["demo:container-0001"]?.runState == .unhealthy)
        #expect(containers["demo:container-0007"]?.runState == .unknown)
    }
}
