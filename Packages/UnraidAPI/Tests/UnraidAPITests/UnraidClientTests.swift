import Foundation
import Testing

@testable import UnraidAPI

@Suite("UnraidClient")
struct UnraidClientTests {
    @Test("Malformed JSON fails with a decoding error that echoes nothing")
    func malformedJSON() async {
        let client = UnraidClient(transport: StubTransport(body: Fixture.json(#"{"data": {"info": tower.example"#)))
        await #expect(throws: UnraidAPIError.decoding) { try await client.send(ServerVersionsQuery()) }
    }

    @Test("Missing fields fail cleanly instead of crashing")
    func missingFields() async {
        let client = UnraidClient(transport: StubTransport(body: Fixture.json(#"{"data":{"info":{}}}"#)))
        await #expect(throws: UnraidAPIError.decoding) { try await client.send(ServerVersionsQuery()) }
    }

    @Test("Optional fields may be absent")
    func absentOptionalFields() async throws {
        let body = Fixture.json(#"{"data":{"info":{"versions":{"core":{}}}}}"#)
        let versions = try await UnraidClient(transport: StubTransport(body: body)).send(ServerVersionsQuery())
        #expect(versions.unraid == nil)
        #expect(versions.api == nil)
    }

    @Test("Unknown enum values decode to the unknown case")
    func unknownEnumValue() async throws {
        let body = Fixture.json(
            #"{"data":{"docker":{"containers":[{"names":["media-server"],"state":"RUNNING"},{"names":["notes"],"state":"HIBERNATING"}]}}}"#
        )
        let response = try await UnraidClient(transport: StubTransport(body: body)).send(ContainerListQuery())
        #expect(response.docker.containers.map(\.state) == [.running, .unknown])
    }

    @Test("Lists above the limit are rejected")
    func listLimit() async {
        let names = (0..<11).map { "\"c\($0)\"" }.joined(separator: ",")
        let body = Fixture.json(#"{"data":{"docker":{"containers":[{"names":[\#(names)],"state":"RUNNING"}]}}}"#)
        let limits = ResponseLimits(maxResponseBytes: 4096, maxStringLength: 64, maxListCount: 10)
        let client = UnraidClient(transport: StubTransport(body: body), limits: limits)
        await #expect(throws: UnraidAPIError.limitExceeded) { try await client.send(ContainerListQuery()) }
    }

    @Test("Server text is truncated and stripped of control and bidirectional characters")
    func serverTextSanitizing() async throws {
        let long = String(repeating: "a", count: 100)
        let body = Fixture.json(
            #"{"data":{"docker":{"containers":[{"names":["\#(long)","evil‮txt.exe","bell\u0007"],"state":"EXITED"}]}}}"#
        )
        let limits = ResponseLimits(maxResponseBytes: 4096, maxStringLength: 16, maxListCount: 10)
        let client = UnraidClient(transport: StubTransport(body: body), limits: limits)
        let names = try await client.send(ContainerListQuery()).docker.containers[0].names.map(\.value)
        #expect(names == [String(repeating: "a", count: 16), "eviltxt.exe", "bell"])
    }

    @Test("A response body above the limit is rejected before decoding")
    func oversizedBody() async {
        let limits = ResponseLimits(maxResponseBytes: 16, maxStringLength: 16, maxListCount: 10)
        let client = UnraidClient(transport: StubTransport(body: Fixture.versionsResponse), limits: limits)
        await #expect(throws: UnraidAPIError.responseTooLarge) { try await client.send(ServerVersionsQuery()) }
    }

    @Test("GraphQL error codes map to permission and authentication errors; messages are dropped")
    func graphQLErrors() async {
        let forbidden = Fixture.json(
            #"{"errors":[{"message":"no access to tower.example","extensions":{"code":"FORBIDDEN"}}],"data":null}"#
        )
        await #expect(throws: UnraidAPIError.permissionDenied) {
            try await UnraidClient(transport: StubTransport(body: forbidden)).send(ServerVersionsQuery())
        }
        let unauthenticated = Fixture.json(
            #"{"errors":[{"message":"bad key","extensions":{"code":"UNAUTHENTICATED"}}]}"#
        )
        await #expect(throws: UnraidAPIError.unauthenticated) {
            try await UnraidClient(transport: StubTransport(body: unauthenticated)).send(ServerVersionsQuery())
        }
        let other = Fixture.json(#"{"errors":[{"message":"boom"}]}"#)
        await #expect(throws: UnraidAPIError.graphQL) {
            try await UnraidClient(transport: StubTransport(body: other)).send(ServerVersionsQuery())
        }
    }

    @Test("A response without data or errors fails")
    func missingData() async {
        let client = UnraidClient(transport: StubTransport(body: Fixture.json(#"{"data":null}"#)))
        await #expect(throws: UnraidAPIError.missingData) { try await client.send(ServerVersionsQuery()) }
    }
}
