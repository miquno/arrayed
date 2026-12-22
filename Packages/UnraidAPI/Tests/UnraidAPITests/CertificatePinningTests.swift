import Foundation
import Testing

@testable import UnraidAPI

@Suite("Certificate pinning")
struct CertificatePinningTests {
    private func transport(
        to server: LoopbackTLSServer,
        security: ServerEndpoint.TransportSecurity
    ) throws -> URLSessionTransport {
        let url = try #require(URL(string: "https://127.0.0.1:\(server.port)"))
        return URLSessionTransport(
            endpoint: try ServerEndpoint(baseURL: url, credential: Fixture.credential, security: security)
        )
    }

    private func pin(_ certificate: TestCertificate) throws -> ServerEndpoint.TransportSecurity {
        .pinnedCertificate(try #require(CertificateFingerprint(certificate.fingerprint)))
    }

    @Test("A self-signed certificate is refused by default and offered for confirmation; the key is not sent")
    func untrustedByDefault() async throws {
        let server = try await LoopbackTLSServer(certificate: .first)
        let transport = try transport(to: server, security: .https)
        await #expect(throws: UnraidAPIError.network(.serverCertificateUntrusted)) {
            try await UnraidClient(transport: transport).send(ServerVersionsQuery())
        }
        #expect(transport.rejectedCertificate?.text == TestCertificate.first.fingerprint)
        #expect(server.receivedText.isEmpty)
    }

    @Test("The pinned certificate is accepted")
    func pinnedCertificate() async throws {
        let server = try await LoopbackTLSServer(certificate: .first)
        let transport = try transport(to: server, security: pin(.first))
        let versions = try await UnraidClient(transport: transport).send(ServerVersionsQuery())
        #expect(versions.unraid?.value == "7.2.0")
        #expect(transport.rejectedCertificate == nil)
        #expect(server.receivedText.contains(Fixture.apiKey))
    }

    @Test("A changed certificate blocks the connection before the key is sent")
    func changedCertificate() async throws {
        let server = try await LoopbackTLSServer(certificate: .second)
        let transport = try transport(to: server, security: pin(.first))
        let result = await ConnectionTest(client: UnraidClient(transport: transport)).run()
        #expect(result == .failed(.tlsProblem(.serverCertificateChanged)))
        #expect(transport.rejectedCertificate?.text == TestCertificate.second.fingerprint)
        #expect(server.receivedText.isEmpty)
    }

    @Test("A pin for one server does not affect another transport")
    func pinIsPerServer() async throws {
        let server = try await LoopbackTLSServer(certificate: .first)
        _ = try await UnraidClient(transport: transport(to: server, security: pin(.first))).send(ServerVersionsQuery())
        await #expect(throws: UnraidAPIError.network(.serverCertificateUntrusted)) {
            try await UnraidClient(transport: transport(to: server, security: .https)).send(ServerVersionsQuery())
        }
    }

    @Test("Fingerprints parse with and without colons, and reject anything else")
    func fingerprintParsing() throws {
        let text = TestCertificate.first.fingerprint
        let fingerprint = try #require(CertificateFingerprint(text))
        #expect(fingerprint.text == text)
        #expect(CertificateFingerprint(text.replacing(":", with: "").lowercased()) == fingerprint)
        #expect(CertificateFingerprint("") == nil)
        #expect(CertificateFingerprint(String(text.dropLast())) == nil)
        #expect(CertificateFingerprint(String(repeating: "g", count: 64)) == nil)
        #expect(!String(reflecting: fingerprint).contains(text.prefix(5)))
    }

    @Test("A pin does not allow plain HTTP, and blocked plain HTTP has its own error")
    func plainHTTP() throws {
        let url = try #require(URL(string: "http://192.0.2.10"))
        #expect(throws: UnraidAPIError.invalidEndpoint(.plainHTTPNotAcknowledged)) {
            try ServerEndpoint(baseURL: url, credential: Fixture.credential, security: pin(.first))
        }
        let blocked = URLError(.appTransportSecurityRequiresSecureConnection)
        #expect(UnraidAPIError.from(blocked) == .network(.plainHTTPBlocked))
    }
}
