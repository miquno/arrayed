import Foundation
import Testing

@testable import UnraidAPI

@Suite("Custom headers")
struct CustomHeaderTests {
    @Test("Headers with characters that cannot be sent are rejected")
    func validation() {
        #expect(CustomHeader(name: "CF-Access-Client-Id", value: "id with spaces") != nil)
        for name in ["", "X Token", "X:Token", "X-Tökén", "X\r\nHost", String(repeating: "n", count: 129)] {
            #expect(CustomHeader(name: name, value: "value") == nil)
        }
        for value in ["", " a", "a ", "a\r\nHost: b", "a\u{7F}", "ä", String(repeating: "v", count: 4097)] {
            #expect(CustomHeader(name: "X-Token", value: value) == nil)
        }
    }

    @Test("Reserved headers are rejected", arguments: ["Host", "x-api-key", "X-API-KEY", "Cookie", "Content-Length"])
    func reserved(name: String) {
        #expect(CustomHeader(name: name, value: "value") == nil)
        #expect(CustomHeader.isReserved(name))
    }

    @Test("Duplicates and too many headers are rejected")
    func listLimits() throws {
        let url = try #require(URL(string: "https://tower.example"))
        let duplicates = ["X-Token", "x-token"].compactMap { CustomHeader(name: $0, value: "v") }
        let many = (0...ServerEndpoint.maxCustomHeaders).compactMap { CustomHeader(name: "X-\($0)", value: "v") }
        for headers in [duplicates, many] {
            #expect(throws: UnraidAPIError.invalidEndpoint(.invalidCustomHeaders)) {
                try ServerEndpoint(baseURL: url, credential: Fixture.credential, customHeaders: headers)
            }
        }
    }

    @Test("Headers for common reverse proxies reach the configured server")
    func sent() async throws {
        let server = try await LoopbackTLSServer(certificate: .first)
        let pin = try #require(CertificateFingerprint(TestCertificate.first.fingerprint))
        let headers = [
            "CF-Access-Client-Id": "id-not-real", "CF-Access-Client-Secret": "secret-not-real",
            "Authorization": "Basic bm90OnJlYWw=", "Proxy-Authorization": "Basic cHJveHk6bm90",
        ]
        let endpoint = try ServerEndpoint(
            baseURL: #require(URL(string: "https://127.0.0.1:\(server.port)")),
            credential: Fixture.credential,
            security: .pinnedCertificate(pin),
            customHeaders: headers.compactMap { CustomHeader(name: $0.key, value: $0.value) }
        )
        _ = try await UnraidClient(transport: URLSessionTransport(endpoint: endpoint)).send(ServerVersionsQuery())
        let received = server.receivedText.lowercased()
        #expect(received.contains("x-api-key: \(Fixture.apiKey)"))
        for (name, value) in headers {
            #expect(received.contains("\(name): \(value)".lowercased()), "\(name) was not sent")
        }
    }

    @Test("Nothing is sent to a server with an unknown certificate")
    func notSentBeforeTrust() async throws {
        let server = try await LoopbackTLSServer(certificate: .first)
        let endpoint = try ServerEndpoint(
            baseURL: #require(URL(string: "https://127.0.0.1:\(server.port)")),
            credential: Fixture.credential,
            customHeaders: [#require(CustomHeader(name: "X-Token", value: "secret-not-real"))]
        )
        await #expect(throws: UnraidAPIError.network(.serverCertificateUntrusted)) {
            try await UnraidClient(transport: URLSessionTransport(endpoint: endpoint)).send(ServerVersionsQuery())
        }
        #expect(server.receivedText.isEmpty)
    }

    @Test("Descriptions do not reveal the header")
    func redaction() throws {
        let header = try #require(CustomHeader(name: "X-Token", value: "secret-not-real"))
        var dumped = ""
        dump(header, to: &dumped)
        for text in [String(describing: header), String(reflecting: header), dumped] {
            #expect(!text.contains("X-Token"))
            #expect(!text.contains("secret-not-real"))
        }
    }
}
