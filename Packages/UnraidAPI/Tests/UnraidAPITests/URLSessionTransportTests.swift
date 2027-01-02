import Foundation
import Testing

@testable import UnraidAPI

@Suite("URLSessionTransport", .serialized)
struct URLSessionTransportTests {
    private func makeClient(limits: ResponseLimits = .standard) -> UnraidClient {
        let transport = URLSessionTransport(endpoint: Fixture.endpoint, configuration: MockURLProtocol.configuration())
        return UnraidClient(transport: transport, limits: limits)
    }

    @Test("A query is sent as a POST with the key header and decoded")
    func successfulQuery() async throws {
        MockURLProtocol.reset { _ in .init(body: Fixture.versionsResponse) }
        let versions = try await makeClient().send(ServerVersionsQuery())
        #expect(versions.unraid?.value == "7.2.0")
        #expect(versions.api?.value == "4.37.14")

        let request = try #require(MockURLProtocol.recordedRequests.first)
        #expect(request.httpMethod == "POST")
        #expect(request.url?.absoluteString == "https://tower.example/graphql")
        #expect(request.value(forHTTPHeaderField: "x-api-key") == Fixture.apiKey)
        #expect(request.value(forHTTPHeaderField: "Content-Type") == "application/json")
        #expect(request.value(forHTTPHeaderField: "Cookie") == nil)
        let body = try #require(request.httpBody)
        let json = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        #expect(json["operationName"] as? String == "ArrayedServerVersions")
        #expect(MockURLProtocol.unexpectedRequests == 0)
    }

    @Test("Actions may take longer than queries")
    func timeouts() async throws {
        MockURLProtocol.reset { _ in .init(body: Fixture.json(#"{"data":{}}"#)) }
        let client = makeClient()
        _ = try? await client.send(ServerVersionsQuery())
        _ = try await client.perform(client.prepare(RestartTestContainer()).confirm())
        let requests = MockURLProtocol.recordedRequests
        #expect(requests.count == 2)
        #expect(requests.last?.timeoutInterval == 60)
        #expect(URLSessionTransport.makeConfiguration().timeoutIntervalForRequest == 20)
    }

    @Test(
        "HTTP errors map to data-free cases",
        arguments: [
            (401, UnraidAPIError.unauthenticated),
            (403, .permissionDenied),
            (429, .rateLimited),
            (500, .httpStatus(500)),
            (502, .httpStatus(502)),
        ]
    )
    func httpErrors(status: Int, expected: UnraidAPIError) async {
        MockURLProtocol.reset { _ in .init(statusCode: status, body: Fixture.json("<html>tower.example</html>")) }
        await #expect(throws: expected) { try await makeClient().send(ServerVersionsQuery()) }
    }

    @Test("A redirect response is rejected and never followed")
    func redirectRejected() async {
        MockURLProtocol.reset { _ in
            .init(statusCode: 302, headers: ["Location": "https://elsewhere.example/graphql"])
        }
        await #expect(throws: UnraidAPIError.redirectRejected) { try await makeClient().send(ServerVersionsQuery()) }
        #expect(MockURLProtocol.recordedRequests.count == 1)
    }

    @Test("The session delegate refuses every redirect, including to another origin")
    func delegateRefusesRedirects() async throws {
        let delegate = ServerSessionDelegate(pin: nil)
        let session = URLSession(configuration: MockURLProtocol.configuration())
        let origin = try #require(URL(string: "https://tower.example/graphql"))
        let elsewhere = try #require(URL(string: "https://elsewhere.example/graphql"))
        let task = session.dataTask(with: URLRequest(url: origin))
        let response = try #require(HTTPURLResponse(url: origin, statusCode: 307, httpVersion: nil, headerFields: nil))
        let newRequest = URLRequest(url: elsewhere)
        let result = await delegate.urlSession(
            session,
            task: task,
            willPerformHTTPRedirection: response,
            newRequest: newRequest
        )
        #expect(result == nil)
        session.invalidateAndCancel()
    }

    @Test("A response larger than the limit is rejected while streaming")
    func oversizedStreamedResponse() async {
        let limits = ResponseLimits(maxResponseBytes: 1024, maxStringLength: 64, maxListCount: 10)
        MockURLProtocol.reset { _ in .init(body: Data(repeating: 0x20, count: 4096)) }
        await #expect(throws: UnraidAPIError.responseTooLarge) {
            try await makeClient(limits: limits).send(ServerVersionsQuery())
        }
    }

    @Test("A declared Content-Length above the limit is rejected")
    func oversizedDeclaredResponse() async {
        let limits = ResponseLimits(maxResponseBytes: 1024, maxStringLength: 64, maxListCount: 10)
        MockURLProtocol.reset { _ in
            .init(headers: ["Content-Type": "application/json", "Content-Length": "999999"], body: Data(count: 2048))
        }
        await #expect(throws: UnraidAPIError.responseTooLarge) {
            try await makeClient(limits: limits).send(ServerVersionsQuery())
        }
    }

    @Test("The connection test reports a rejected key after a single request")
    func connectionTestWithRejectedKey() async {
        MockURLProtocol.reset { _ in .init(statusCode: 401) }
        let result = await ConnectionTest(client: makeClient()).run()
        #expect(result == .failed(.unauthenticated))
        #expect(MockURLProtocol.recordedRequests.count == 1)
    }

    @Test("Without a stub, the mock refuses the request instead of reaching the network")
    func noNetworkWithoutStub() async {
        MockURLProtocol.reset(handler: nil)
        await #expect(throws: UnraidAPIError.network(.notConnectedToInternet)) {
            try await makeClient().send(ServerVersionsQuery())
        }
        #expect(MockURLProtocol.unexpectedRequests == 1)
    }
}
