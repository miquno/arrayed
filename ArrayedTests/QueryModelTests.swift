import Foundation
import Testing
import UnraidAPI

@testable import Arrayed

@MainActor
@Suite("Query model")
struct QueryModelTests {
    private func versions(_ unraid: String) -> Result<String, UnraidAPIError> {
        .success(#"{"data":{"info":{"versions":{"core":{"unraid":"\#(unraid)","api":"4.25.3"}}}}}"#)
    }

    private func model(_ transport: ScriptedTransport) -> QueryModel<ServerVersionsQuery> {
        QueryModel(client: UnraidClient(transport: transport), query: ServerVersionsQuery())
    }

    @Test("The last answer stays when a later request fails, until the server answers again")
    func outdated() async {
        let model = model(
            ScriptedTransport(versions("7.2.0"), .failure(.network(.timedOut)), versions("7.2.1"))
        )
        await model.load()
        #expect(model.value?.unraid?.value == "7.2.0")
        await model.load()
        #expect(model.value?.unraid?.value == "7.2.0")
        #expect(model.error == .network(.timedOut))
        #expect(model.blockingError == nil)
        await model.load()
        #expect(model.value?.unraid?.value == "7.2.1")
        #expect(model.error == nil)
    }

    @Test("An error that only the user can solve hides old data and stops the updates until they try again")
    func blocked() async {
        let transport = ScriptedTransport(versions("7.2.0"), .failure(.unauthenticated), versions("7.2.0"))
        let model = model(transport)
        await model.load()
        await model.load()
        #expect(model.blockingError == .unauthenticated)
        await model.keepUpdated(every: .zero)
        #expect(transport.requestCount == 2)
        model.retry()
        #expect(model.attempt == 1)
        #expect(model.blockingError == nil)
    }

    @Test("A recent answer is not loaded again")
    func recent() async throws {
        let transport = ScriptedTransport(versions("7.2.0"))
        let model = model(transport)
        await model.load()
        let updates = Task { await model.keepUpdated(every: .seconds(60)) }
        try await Task.sleep(for: .milliseconds(50))
        updates.cancel()
        await updates.value
        #expect(transport.requestCount == 1)
    }

    @Test("A cancelled request changes nothing")
    func cancelled() async {
        let model = model(ScriptedTransport(.failure(.cancelled)))
        await model.load()
        #expect(model.value == nil)
        #expect(model.error == nil)
    }
}
