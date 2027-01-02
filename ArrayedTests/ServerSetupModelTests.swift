import ArrayedSecurity
import Foundation
import Testing

@testable import Arrayed
@testable import UnraidAPI

@MainActor
@Suite("Server setup")
struct ServerSetupModelTests {
    private static let apiKey = "test-key-0000-not-real"
    private static let hex = String(repeating: "AB", count: 32)
    private let keychain = TestStore()

    /// Answers like a server that works, without a network.
    private func connected() async throws -> ConnectionReport {
        let demo = AppModel(store: keychain.store)
        demo.openDemo()
        return ConnectionReport(result: await ConnectionTest(client: try #require(demo.session).client).run())
    }

    private func setup(
        _ app: AppModel,
        original: ServerProfile? = nil,
        report: ConnectionReport,
        address: String = "tower.local"
    ) -> ServerSetupModel {
        let model = ServerSetupModel(app: app, original: original) { _ in report }
        if original == nil {
            model.name = "Tower"
            model.address = address
            model.apiKey = Self.apiKey
        }
        return model
    }

    /// Stores a server with one custom header.
    private func storedServer(_ app: AppModel, security: ServerEndpoint.TransportSecurity = .https) async throws
        -> ServerProfile
    {
        let profile = try ServerProfile(
            name: "Tower",
            address: #require(URL(string: "https://tower.local")),
            security: security
        )
        try await app.save(profile, secrets: ServerSecrets(apiKey: Self.apiKey, headers: [("X-Token", "not-real")]))
        return profile
    }

    @Test(
        "An address can be typed without a scheme or copied from the web interface",
        arguments: [
            ("tower.local", "https://tower.local"),
            (" HTTP://Tower.local:8080/Dashboard ", "http://tower.local:8080"),
            ("192.168.1.20", "https://192.168.1.20"),
            ("https://[fd12::1]:3443/", "https://[fd12::1]:3443"),
            ("https://tower.example/unraid/graphql?a=b#c", "https://tower.example/unraid"),
            ("https://user:password@tower.example", nil),
            ("ftp://tower.example", nil),
            ("tower local", nil),
            ("https://", nil),
            ("", nil),
        ]
    )
    func address(text: String, expected: String?) {
        #expect(ServerAddress.parse(text)?.absoluteString == expected)
    }

    @Test("A server is saved and opened after its connection test")
    func addServer() async throws {
        let app = AppModel(store: keychain.store)
        await app.load()
        let model = setup(app, report: try await connected())
        #expect(await !model.save(), "an untested server was saved")
        model.startTest()
        #expect(model.path == [.test])
        #expect(model.outcome == .testing)
        await model.runTest()
        guard case .connected = model.outcome else {
            Issue.record("expected a connected server")
            return
        }
        #expect(await model.save())
        #expect(app.session?.name == "Tower")
        #expect(app.profiles.map(\.address.absoluteString) == ["https://tower.local"])
    }

    @Test("Unusable input is reported and nothing is tested")
    func problems() async throws {
        let app = AppModel(store: keychain.store)
        let model = setup(app, report: try await connected())
        model.address = "not an address"
        model.startTest()
        #expect(model.problem == .address)
        model.address = "http://tower.local"
        model.startTest()
        #expect(model.problem == .plainHTTPNotAllowed)
        model.allowsPlainHTTP = true
        model.address = "http://tower.example"
        model.startTest()
        #expect(model.problem == .plainHTTPNotLocal)
        model.address = "http://tower.local"
        model.apiKey = ""
        model.startTest()
        #expect(model.problem == .apiKey)
        model.apiKey = Self.apiKey
        model.name = String(repeating: "n", count: ServerProfile.maxNameLength + 1)
        model.startTest()
        #expect(model.problem == .name)
        #expect(model.testNumber == 0)
        #expect(model.path.isEmpty)
    }

    @Test("A self-signed certificate is pinned only after the user confirmed it")
    func selfSigned() async throws {
        let fingerprint = try #require(CertificateFingerprint(Self.hex))
        let app = AppModel(store: keychain.store)
        let working = try await connected()
        // Like a real server: refused until exactly this certificate is pinned.
        let model = ServerSetupModel(app: app) { endpoint in
            guard endpoint.pin != fingerprint else { return working }
            return ConnectionReport(
                result: .failed(.tlsProblem(.serverCertificateUntrusted)),
                rejectedCertificate: fingerprint
            )
        }
        model.address = "tower.local"
        model.apiKey = Self.apiKey
        model.startTest()
        await model.runTest()
        #expect(model.outcome == .failed(.certificateNotTrusted))

        model.allowsSelfSigned = true
        model.startTest()
        await model.runTest()
        #expect(model.outcome == .certificate(fingerprint))
        #expect(await !model.save())

        model.trustCertificate()
        await model.runTest()
        #expect(await model.save())
        #expect(app.profiles.map(\.security) == [.pinnedCertificate(fingerprint)])
        #expect(app.profiles.map(\.name) == ["tower.local"], "a missing name falls back to the host")
    }

    @Test("Self-signed certificates are not offered outside the local network")
    func selfSignedElsewhere() async throws {
        let fingerprint = try #require(CertificateFingerprint(Self.hex))
        let report = ConnectionReport(
            result: .failed(.tlsProblem(.serverCertificateUntrusted)),
            rejectedCertificate: fingerprint
        )
        let model = setup(AppModel(store: keychain.store), report: report, address: "tower.example")
        model.allowsSelfSigned = true
        model.startTest()
        await model.runTest()
        #expect(model.outcome == .failed(.certificateNotTrusted))
    }

    @Test("A changed certificate is reported and never adopted without a confirmation")
    func changedCertificate() async throws {
        let old = try #require(CertificateFingerprint(Self.hex))
        let new = try #require(CertificateFingerprint(String(repeating: "CD", count: 32)))
        let app = AppModel(store: keychain.store)
        let profile = try await storedServer(app, security: .pinnedCertificate(old))
        let report = ConnectionReport(
            result: .failed(.tlsProblem(.serverCertificateChanged)),
            rejectedCertificate: new
        )
        let model = setup(app, original: profile, report: report)
        await model.loadStoredCredentials()
        model.startTest()
        await model.runTest()
        #expect(model.outcome == .failed(.certificateChanged(new)))
        #expect(app.profiles.map(\.security) == [.pinnedCertificate(old)])
    }

    @Test("A new name is saved without a test and keeps the credentials")
    func rename() async throws {
        let app = AppModel(store: keychain.store)
        let profile = try await storedServer(app)
        let otherWindow = AppModel(store: keychain.store)
        await otherWindow.load()
        let (session, before) = (app.session?.id, try await app.secrets(for: profile.id))
        let model = setup(
            app,
            original: profile,
            report: ConnectionReport(result: .failed(.unreachable(.cannotConnect)))
        )
        await model.loadStoredCredentials()
        #expect(model.headers.map(\.name) == ["X-Token"])
        #expect(model.hasOnlyNewName)
        model.name = "Basement"
        #expect(await model.save())
        #expect(app.profiles.map(\.name) == ["Basement"])
        #expect(try await app.secrets(for: profile.id) == before)
        #expect(app.session?.name == "Basement")
        #expect(app.session?.id == session, "the open server was opened again")
        await otherWindow.refreshServers()
        #expect(otherWindow.session?.name == "Basement")
    }

    @Test("Stored credentials are never sent to another address")
    func changedAddress() async throws {
        let app = AppModel(store: keychain.store)
        let profile = try await storedServer(app)
        let model = setup(app, original: profile, report: try await connected())
        await model.loadStoredCredentials()
        model.address = "https://other.local"
        #expect(!model.hasOnlyNewName)
        model.startTest()
        #expect(model.problem == .credentialsNeeded)
        model.apiKey = "another-key-not-real"
        model.startTest()
        #expect(model.problem == .credentialsNeeded, "the value of the stored header is missing")
        model.removeHeaders(at: [0])
        model.startTest()
        #expect(model.problem == nil)
        await model.runTest()
        #expect(await model.save())
        #expect(app.profiles.map(\.address.absoluteString) == ["https://other.local"])
        #expect(try await app.secrets(for: profile.id) == ServerSecrets(apiKey: "another-key-not-real"))
    }

    @Test("Headers that cannot be sent or already exist are refused")
    func headers() async throws {
        let model = setup(AppModel(store: keychain.store), report: try await connected())
        #expect(model.addHeader(name: "X-Token", value: "not-real"))
        #expect(!model.addHeader(name: "x-token", value: "other"))
        #expect(!model.addHeader(name: "Host", value: "other.example"))
        #expect(!model.addHeader(name: "X Token", value: "other"))
        #expect(!model.addHeader(name: "X-Other", value: ""))
        #expect(model.headers.map(\.name) == ["X-Token"])
    }

    @Test("Every failure explains itself and offers two ways on")
    func failures() throws {
        let fingerprint = try #require(CertificateFingerprint(Self.hex))
        #expect(SetupFailure(.unreachable(.timedOut)) == .unreachable)
        #expect(SetupFailure(.unreachable(.notConnectedToInternet)) == .noConnection)
        #expect(SetupFailure(.tlsProblem(.plainHTTPBlocked)) == .plainHTTPBlocked)
        #expect(SetupFailure(.tlsProblem(.secureConnectionFailed)) == .secureConnectionFailed)
        #expect(SetupFailure(.unauthenticated) == .keyNotAccepted)
        #expect(SetupFailure(.infoPermissionMissing) == .permissionMissing)
        #expect(SetupFailure(.unexpectedResponse(.redirectRejected)) == .redirected)
        #expect(SetupFailure(.unexpectedResponse(.decoding)) == .unexpectedAnswer)
        #expect(!SetupFailure.certificateChanged(fingerprint).checks.isEmpty)
    }
}
