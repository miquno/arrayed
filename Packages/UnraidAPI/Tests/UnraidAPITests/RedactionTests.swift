import Foundation
import Testing

@testable import UnraidAPI

@Suite("No leaks in descriptions")
struct RedactionTests {
    private static let secrets = [Fixture.host, Fixture.apiKey, "7.2.0", "media-server"]

    private func assertClean(_ text: String, sourceLocation: SourceLocation = #_sourceLocation) {
        for secret in Self.secrets {
            #expect(!text.contains(secret), "leaked a sensitive value", sourceLocation: sourceLocation)
        }
    }

    private func renderings(of value: Any) -> [String] {
        var dumped = ""
        dump(value, to: &dumped)
        return [String(describing: value), String(reflecting: value), dumped, "\(value)"]
    }

    @Test("Credentials, endpoints, and server text are redacted")
    func redactedValues() {
        let text = ServerText(sanitizing: "media-server")
        for rendering in renderings(of: Fixture.credential) + renderings(of: Fixture.endpoint) + renderings(of: text) {
            assertClean(rendering)
        }
    }

    @Test("Decoded responses do not reveal server data")
    func redactedResponse() async throws {
        let versions = try await UnraidClient(transport: StubTransport(body: Fixture.versionsResponse))
            .send(ServerVersionsQuery())
        for rendering in renderings(of: versions) {
            assertClean(rendering)
        }
    }

    @Test("Errors carry no hosts, keys, or response bodies")
    func cleanErrors() async {
        let all: [UnraidAPIError] = [
            .invalidEndpoint(.missingHost), .network(.timedOut), .cancelled, .redirectRejected, .responseTooLarge,
            .httpStatus(500), .unauthenticated, .permissionDenied, .rateLimited, .graphQL, .missingData, .decoding,
            .limitExceeded, .operationKindMismatch, .unsupportedOperation,
        ]
        for error in all {
            for rendering in renderings(of: error) {
                assertClean(rendering)
            }
            assertClean(error.localizedDescription)
        }
        let urlError = URLError(
            .cannotConnectToHost,
            userInfo: [NSURLErrorFailingURLStringErrorKey: "https://tower.example/graphql"]
        )
        let mapped = UnraidAPIError.from(urlError)
        #expect(mapped == .network(.cannotConnect))
        for rendering in renderings(of: mapped) {
            assertClean(rendering)
        }
    }

    @Test("Endpoints accept HTTPS, require an explicit opt-in for HTTP, and reject embedded secrets")
    func endpointValidation() throws {
        let key = Fixture.credential
        let base = try #require(URL(string: "https://tower.example/unraid/"))
        let https = try ServerEndpoint(baseURL: base, credential: key)
        #expect(https.graphQLURL.absoluteString == "https://tower.example/unraid/graphql")

        #expect(throws: UnraidAPIError.invalidEndpoint(.plainHTTPNotAcknowledged)) {
            try ServerEndpoint(baseURL: #require(URL(string: "http://192.0.2.10")), credential: key)
        }
        let http = try ServerEndpoint(
            baseURL: #require(URL(string: "http://192.0.2.10:8080")),
            credential: key,
            security: .plainHTTPAcknowledged
        )
        #expect(http.graphQLURL.absoluteString == "http://192.0.2.10:8080/graphql")

        #expect(throws: UnraidAPIError.invalidEndpoint(.containsCredentials)) {
            try ServerEndpoint(baseURL: #require(URL(string: "https://root:secret@tower.example")), credential: key)
        }
        #expect(throws: UnraidAPIError.invalidEndpoint(.containsQueryOrFragment)) {
            try ServerEndpoint(baseURL: #require(URL(string: "https://tower.example/?key=abc")), credential: key)
        }
        #expect(throws: UnraidAPIError.invalidEndpoint(.unsupportedScheme)) {
            try ServerEndpoint(baseURL: #require(URL(string: "ftp://tower.example")), credential: key)
        }
    }

    @Test("Credentials reject values that cannot be a header")
    func credentialValidation() {
        #expect(APICredential("") == nil)
        #expect(APICredential("line\nbreak") == nil)
        #expect(APICredential(String(repeating: "k", count: 513)) == nil)
        #expect(APICredential("abc-123") != nil)
    }
}
