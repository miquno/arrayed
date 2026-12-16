import Foundation
import Testing

@testable import UnraidAPI

@Suite("Mutations need confirmation")
struct MutationConfirmationTests {
    @Test("Preparing a mutation sends nothing")
    func prepareSendsNothing() {
        let transport = StubTransport(body: Fixture.json(#"{"data":{}}"#))
        let pending = UnraidClient(transport: transport).prepare(RestartTestContainer())
        #expect(pending.summary.impact == .disruptive)
        #expect(transport.requests.isEmpty)
    }

    @Test("A confirmed mutation is sent exactly once, marked as a mutation")
    func confirmedMutationSendsOnce() async throws {
        let transport = StubTransport(body: Fixture.json(#"{"data":{}}"#))
        let client = UnraidClient(transport: transport)
        let confirmed = client.prepare(RestartTestContainer()).confirm()
        _ = try await client.perform(confirmed)
        // `confirmed` is consumed; using it again does not compile.
        #expect(transport.requests.count == 1)
        #expect(transport.requests.first?.kind == .mutation)
        #expect(transport.requests.first?.operationName == "ArrayedTestRestart")
    }

    @Test("A failed mutation is not retried")
    func failedMutationNotRetried() async {
        let transport = StubTransport(statusCode: 503, body: Data())
        let client = UnraidClient(transport: transport)
        await #expect(throws: UnraidAPIError.httpStatus(503)) {
            try await client.perform(client.prepare(RestartTestContainer()).confirm())
        }
        #expect(transport.requests.count == 1)
    }

    @Test("Queries are always sent as queries")
    func queriesAreQueries() async throws {
        let transport = StubTransport(body: Fixture.versionsResponse)
        _ = try await UnraidClient(transport: transport).send(ServerVersionsQuery())
        #expect(transport.requests.map(\.kind) == [.query])
    }

    @Test("A query type whose document is a mutation is refused before sending")
    func disguisedMutationRefused() async {
        let transport = StubTransport(body: Fixture.json(#"{"data":{}}"#))
        let client = UnraidClient(transport: transport)
        await #expect(throws: UnraidAPIError.operationKindMismatch) { try await client.send(DisguisedMutation()) }
        await #expect(throws: UnraidAPIError.operationKindMismatch) { try await client.send(SmuggledMutation()) }
        #expect(transport.requests.isEmpty)
    }

    @Test("Document classification")
    func documentKinds() {
        #expect(OperationDocument.kind(of: "query A { a }") == .query)
        #expect(OperationDocument.kind(of: "# comment\n{ a }") == .query)
        #expect(OperationDocument.kind(of: "mutation B { b }") == .mutation)
        #expect(OperationDocument.kind(of: "subscription C { c }") == nil)
        #expect(OperationDocument.kind(of: "query A { a } mutation B { b }") == nil)
    }
}
