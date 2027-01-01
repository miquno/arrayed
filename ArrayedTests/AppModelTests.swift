import Foundation
import Testing
import UnraidAPI

@testable import Arrayed
@testable import ArrayedSecurity

/// Uses the real Keychain with its own service names, like ``KeychainTests``.
@MainActor
@Suite("App model")
struct AppModelTests {
    private let service = "com.miquno.arrayed.tests.\(UUID().uuidString)"
    private let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)

    private func makeStore() -> ServerProfileStore {
        let marker = InstallationMarker(url: folder.appending(path: "installed"))
        return ServerProfileStore(storage: Keychain(), marker: marker, namespace: service)
    }

    private func cleanUp() {
        try? Keychain().removeAll(service: service + ".server-profile")
        try? Keychain().removeAll(service: service + ".server-secrets")
        try? FileManager.default.removeItem(at: folder)
    }

    @Test("Without stored servers the start screen appears, and leaving the demo returns to it")
    func noServers() async {
        defer { cleanUp() }
        let model = AppModel(store: makeStore())
        await model.load()
        guard case .noServers = model.state else {
            Issue.record("expected no servers")
            return
        }
        model.openDemo()
        #expect(model.session?.isDemo == true)
        await model.load()
        #expect(model.session == nil)
    }

    @Test("The first stored server opens, and another one can be picked")
    func storedServers() async throws {
        defer { cleanUp() }
        let store = makeStore()
        let secrets = try ServerSecrets(apiKey: "test-key-0000-not-real")
        let backup = try ServerProfile(name: "Backup", address: #require(URL(string: "https://backup.example")))
        let tower = try ServerProfile(name: "Tower", address: #require(URL(string: "https://tower.example")))
        try await store.save(tower, secrets: secrets)
        try await store.save(backup, secrets: secrets)

        let model = AppModel(store: store)
        await model.load()
        #expect(model.profiles == [backup, tower])
        #expect(model.session?.id == .server(backup.id))
        await model.open(tower)
        #expect(model.session?.id == .server(tower.id))
        #expect(model.session?.isDemo == false)
    }

    @Test("A server that cannot be opened is reported and never replaced by the demo")
    func missingServer() async throws {
        defer { cleanUp() }
        let model = AppModel(store: makeStore())
        try await model.open(ServerProfile(name: "Tower", address: #require(URL(string: "https://tower.example"))))
        guard case .failed = model.state else {
            Issue.record("expected failure")
            return
        }
    }

    @Test("The dashboard reads the demo server's versions")
    func dashboardVersions() async throws {
        defer { cleanUp() }
        let app = AppModel(store: makeStore())
        app.openDemo()
        let model = DashboardModel(client: try #require(app.session).client)
        #expect(model.state == .idle)
        await model.load()
        guard case .loaded(let versions) = model.state else {
            Issue.record("expected loaded state")
            return
        }
        #expect(versions.unraid?.value == "7.2.0")
    }
}
