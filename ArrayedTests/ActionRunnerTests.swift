import ArrayedDemo
import Foundation
import Testing
import UnraidAPI

@testable import Arrayed

@Suite("Actions")
@MainActor
struct ActionRunnerTests {
    private final class Counter {
        var refreshes = 0
    }

    private func container() async throws -> ContainersQuery.Container {
        try #require(try await UnraidClient(transport: DemoTransport()).send(ContainersQuery()).containers.first)
    }

    @Test("Nothing is sent before the user confirms, and nothing after the user cancels")
    func confirmation() async throws {
        let transport = ScriptedTransport(.success(#"{"data":{}}"#))
        let runner = ActionRunner(client: UnraidClient(transport: transport))
        let container = try await container()
        runner.ask(for: StopContainerMutation(id: container.id), target: container.name) {}
        #expect(runner.request?.summary.impact == .destructive)
        #expect(runner.request?.target == container.name)
        #expect(transport.requestCount == 0)

        runner.userDidCancel()
        await runner.userDidConfirm()
        #expect(transport.requestCount == 0)
    }

    @Test("One confirmation sends one request, then the state is read once")
    func oneRequest() async throws {
        let transport = ScriptedTransport(.success(#"{"data":{}}"#))
        let runner = ActionRunner(client: UnraidClient(transport: transport))
        let counter = Counter()
        runner.ask(for: StartContainerMutation(id: try await container().id), target: nil) { counter.refreshes += 1 }
        await runner.userDidConfirm()
        await runner.userDidConfirm()
        #expect(transport.requestCount == 1)
        #expect(counter.refreshes == 1)
        #expect(runner.failure == nil)
        #expect(!runner.isRunning)
    }

    @Test("A failure is shown, not repeated, and the state is read anyway")
    func failure() async throws {
        let transport = ScriptedTransport(.failure(.network(.timedOut)))
        let runner = ActionRunner(client: UnraidClient(transport: transport))
        let counter = Counter()
        runner.ask(for: RestartContainerMutation(id: try await container().id), target: nil) { counter.refreshes += 1 }
        await runner.userDidConfirm()
        #expect(transport.requestCount == 1)
        #expect(runner.failure == .network(.timedOut))
        #expect(counter.refreshes == 1)
    }

    @Test("Only a mutation that can be undone in the app is sent without the dialog")
    func reversible() async throws {
        let transport = ScriptedTransport(.success(#"{"data":{}}"#))
        let runner = ActionRunner(client: UnraidClient(transport: transport))
        let counter = Counter()
        let id = try await container().id
        await runner.performReversible(ArchiveNotificationMutation(id: id)) { counter.refreshes += 1 }
        #expect(transport.requestCount == 1)
        #expect(counter.refreshes == 1)
        #expect(runner.request == nil)

        await runner.performReversible(StopContainerMutation(id: id)) { counter.refreshes += 1 }
        #expect(transport.requestCount == 1)
        #expect(counter.refreshes == 1)
        #expect(runner.request != nil)
    }

    @Test("While an action runs, no other can start")
    func oneAtATime() async throws {
        let runner = ActionRunner(client: UnraidClient(transport: DemoTransport()))
        let id = try await container().id
        runner.ask(for: StartContainerMutation(id: id), target: nil) {
            #expect(runner.isRunning)
            runner.ask(for: StopContainerMutation(id: id), target: nil) {}
            #expect(runner.request == nil)
        }
        await runner.userDidConfirm()
        #expect(!runner.isRunning)
    }
}
