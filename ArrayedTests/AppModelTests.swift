import ArrayedDemo
import ArrayedSecurity
import Foundation
import Testing
import UnraidAPI

@testable import Arrayed

@MainActor
@Suite("App model")
struct AppModelTests {
    private let keychain = TestStore()

    @Test("Without stored servers the start screen appears, and leaving the demo returns to it")
    func noServers() async {
        let model = AppModel(store: keychain.store)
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
        let store = keychain.store
        let secrets = try ServerSecrets(apiKey: "test-key-0000-not-real")
        let backup = try ServerProfile(name: "Backup", address: #require(URL(string: "https://backup.example")))
        let tower = try ServerProfile(name: "Tower", address: #require(URL(string: "https://tower.example")))
        try await store.save(tower, secrets: secrets)
        try await store.save(backup, secrets: secrets)

        let model = AppModel(store: store)
        await model.load()
        #expect(model.profiles == [backup, tower])
        #expect(model.session?.server == .server(backup.id))
        await model.open(tower)
        #expect(model.session?.server == .server(tower.id))
        #expect(model.session?.isDemo == false)
    }

    @Test("The server that was open last opens again, whatever was shown in between")
    func lastServer() async throws {
        let secrets = try ServerSecrets(apiKey: "test-key-0000-not-real")
        let backup = try ServerProfile(name: "Backup", address: #require(URL(string: "https://backup.example")))
        let tower = try ServerProfile(name: "Tower", address: #require(URL(string: "https://tower.example")))
        let model = AppModel(store: keychain.store)
        try await model.save(tower, secrets: secrets)
        try await model.save(backup, secrets: secrets)
        await model.open(tower)
        model.openDemo()

        let next = AppModel(store: keychain.store)
        await next.load()
        #expect(next.session?.server == .server(tower.id))
        try await next.remove(tower.id)
        #expect(next.session?.server == .server(backup.id))
    }

    @Test("The server chosen for the start opens at every launch, whatever was open last")
    func startServer() async throws {
        let secrets = try ServerSecrets(apiKey: "test-key-0000-not-real")
        let backup = try ServerProfile(name: "Backup", address: #require(URL(string: "https://backup.example")))
        let tower = try ServerProfile(name: "Tower", address: #require(URL(string: "https://tower.example")))
        let model = AppModel(store: keychain.store)
        try await model.save(backup, secrets: secrets)
        try await model.save(tower, secrets: secrets)
        await model.setStartServer(tower.id)
        await model.open(backup)
        #expect(model.session?.server == .server(backup.id))

        for _ in 0..<2 {
            let next = AppModel(store: keychain.store)
            await next.load()
            #expect(next.startServer == tower.id)
            #expect(next.session?.server == .server(tower.id))
            await next.open(backup)
        }
        try await model.remove(tower.id)
        #expect(model.startServer == nil)
    }

    @Test("Each server is asked with its own address and key, and its data goes away with it")
    func separateServers() async throws {
        let (backupSecrets, towerSecrets) = try (
            ServerSecrets(apiKey: "test-key-0001-not-real"), ServerSecrets(apiKey: "test-key-0002-not-real")
        )
        let backup = try ServerProfile(name: "Backup", address: #require(URL(string: "https://backup.example")))
        let tower = try ServerProfile(name: "Tower", address: #require(URL(string: "https://tower.example")))
        var endpoints: [ServerEndpoint] = []
        let model = AppModel(store: keychain.store) { endpoint in
            endpoints.append(endpoint)
            return DemoTransport()
        }
        try await model.save(backup, secrets: backupSecrets)
        let data = try #require(model.session).data
        await data.loadOverview()
        #expect(data.system.value != nil && data.load.value != nil)

        try await model.save(tower, secrets: towerSecrets)
        #expect(model.session?.data.system.value == nil)
        model.openDemo()
        #expect(model.session?.data.system.value == nil)
        let expected = try [backupSecrets.endpoint(for: backup), towerSecrets.endpoint(for: tower)]
        #expect(endpoints == expected)
    }

    @Test("The list tells which servers answer, and sends no API key over plain HTTP for that")
    func serverStatus() async throws {
        let secrets = try ServerSecrets(apiKey: "test-key-0000-not-real")
        let backup = try ServerProfile(name: "Backup", address: #require(URL(string: "https://backup.example")))
        let tower = try ServerProfile(name: "Tower", address: #require(URL(string: "https://tower.example")))
        let attic = try ServerProfile(
            name: "Attic",
            address: #require(URL(string: "http://192.0.2.10")),
            security: .plainHTTPAcknowledged
        )
        for profile in [backup, tower, attic] { try await keychain.store.save(profile, secrets: secrets) }
        let unreachable = try secrets.endpoint(for: backup)
        let model = AppModel(store: keychain.store) { endpoint in
            if endpoint == unreachable { return ScriptedTransport(.failure(.network(.timedOut))) }
            return DemoTransport()
        }
        #expect(await model.status(of: tower) == .connected)
        #expect(await model.status(of: backup) == .failed(.network(.timedOut)))
        #expect(await model.status(of: attic) == .notConnected)
        await model.open(attic)
        #expect(await model.status(of: attic) == .connected)
        #expect(ServerStatus(.permissionDenied) == .connected)
        #expect(ServerStatus(.unauthenticated) == .failed(.unauthenticated))
    }

    @Test("A server that cannot be opened is reported and never replaced by the demo")
    func missingServer() async throws {
        let model = AppModel(store: keychain.store)
        try await model.open(ServerProfile(name: "Tower", address: #require(URL(string: "https://tower.example"))))
        guard case .failed = model.state else {
            Issue.record("expected failure")
            return
        }
    }

    @Test("Removing the open server closes it and opens another one, or shows the start screen")
    func removal() async throws {
        let secrets = try ServerSecrets(apiKey: "test-key-0000-not-real")
        let backup = try ServerProfile(name: "Backup", address: #require(URL(string: "https://backup.example")))
        let tower = try ServerProfile(name: "Tower", address: #require(URL(string: "https://tower.example")))
        let model = AppModel(store: keychain.store)
        try await model.save(backup, secrets: secrets)
        try await model.save(tower, secrets: secrets)
        #expect(model.session?.server == .server(tower.id))

        try await model.remove(tower.id)
        #expect(model.profiles == [backup])
        #expect(model.session?.server == .server(backup.id))
        await #expect(throws: ServerStoreError.self) { try await model.secrets(for: tower.id) }

        try await model.remove(backup.id)
        guard case .noServers = model.state else {
            Issue.record("expected no servers")
            return
        }
    }

    @Test("A server that another window removed is closed")
    func removedElsewhere() async throws {
        let secrets = try ServerSecrets(apiKey: "test-key-0000-not-real")
        let tower = try ServerProfile(name: "Tower", address: #require(URL(string: "https://tower.example")))
        let model = AppModel(store: keychain.store)
        try await model.save(tower, secrets: secrets)
        try await keychain.store.remove(tower.id)
        await model.refreshServers()
        #expect(model.profiles.isEmpty)
        #expect(model.session == nil)
    }

    @Test("The dashboard's data comes from the open server")
    func overview() async throws {
        let model = AppModel(store: keychain.store)
        model.openDemo()
        let data = try #require(model.session).data
        await data.loadOverview()
        #expect(data.system.value?.serverName?.value == "demo-tower")
        #expect(data.load.value?.memory != nil)
        #expect(data.array.value?.state == .started)
        #expect(data.containers.value?.containers.isEmpty == false)
        #expect(data.machines.value?.machines.isEmpty == false)
    }
}
