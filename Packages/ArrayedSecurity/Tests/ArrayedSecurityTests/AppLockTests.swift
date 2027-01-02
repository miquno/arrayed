import Foundation
import LocalAuthentication
import Testing
import UnraidAPI

@testable import ArrayedSecurity

@Suite("App lock")
struct AppLockTests {
    private static let secretsService = "test.server-secrets"
    private static let lockService = "test.app-lock"

    private let storage = MemoryStorage()
    private let deviceOwner = TestDeviceOwner()
    private let marker = InstallationMarker(
        url: .temporaryDirectory.appending(path: "ArrayedSecurityTests/\(UUID().uuidString)/installed")
    )

    /// A new store, as after an app launch.
    private func launch() -> ServerProfileStore {
        ServerProfileStore(storage: storage, marker: marker, deviceOwner: deviceOwner, namespace: "test")
    }

    private func profile(_ name: String) throws -> ServerProfile {
        try ServerProfile(
            id: UUID(), name: name, address: #require(URL(string: "https://tower.example")), security: .https)
    }

    private func secrets() throws -> ServerSecrets {
        try ServerSecrets(apiKey: "test-key-0000-not-real", headers: [])
    }

    private func addServers() async throws -> [ServerProfile] {
        let servers = try [profile("Attic"), profile("Tower")]
        for server in servers { try await launch().save(server, secrets: secrets()) }
        try await launch().setLastOpened(servers[0].id)
        return servers
    }

    private func guardedItems(_ servers: [ServerProfile]) -> Set<String> {
        Set(servers.map { "\(Self.secretsService)/\($0.id.uuidString)" })
    }

    private func expectNothing(from store: ServerProfileStore, about server: ServerProfile) async throws {
        let secrets = try secrets()
        #expect(try await store.isLocked())
        await #expect(throws: ServerStoreError.locked) { try await store.contents() }
        await #expect(throws: ServerStoreError.locked) { try await store.secrets(for: server.id) }
        await #expect(throws: ServerStoreError.locked) { try await store.endpoint(for: server.id) }
        await #expect(throws: ServerStoreError.locked) { try await store.lastOpened() }
        await #expect(throws: ServerStoreError.locked) { try await store.setLastOpened(server.id) }
        await #expect(throws: ServerStoreError.locked) { try await store.save(server, secrets: secrets) }
        await #expect(throws: ServerStoreError.locked) { try await store.remove(server.id) }
    }

    @Test("The lock is off at first, and nobody is asked")
    func offAtFirst() async throws {
        let servers = try await addServers()
        let store = launch()
        #expect(try await !store.isLockEnabled())
        #expect(try await !store.isLocked())
        try await store.unlock(reason: "Test")
        #expect(try await store.contents().profiles == servers)
        #expect(storage.guarded.isEmpty)
        #expect(deviceOwner.checks == 0)
    }

    @Test("With the lock on, nothing is handed out or changed before it was opened")
    func locked() async throws {
        let servers = try await addServers()
        try await launch().setLockEnabled(true, reason: "Test")
        #expect(storage.guarded == guardedItems(servers))

        let store = launch()
        let before = storage.items
        try await expectNothing(from: store, about: servers[0])
        #expect(storage.items == before)

        try await store.unlock(reason: "Test")
        #expect(try await store.contents().profiles == servers)
        #expect(try await store.secrets(for: servers[0].id) == secrets())
        #expect(try await store.lastOpened() == servers[0].id)

        await store.lock()
        try await expectNothing(from: store, about: servers[0])
    }

    @Test(
        "A check that fails or is cancelled opens nothing and changes nothing",
        arguments: [AppLockError.cancelled, .failed, .noPasscode]
    )
    func failedCheck(failure: AppLockError) async throws {
        let servers = try await addServers()
        deviceOwner.fail(failure)
        await #expect(throws: failure) { try await launch().setLockEnabled(true, reason: "Test") }
        #expect(try await !launch().isLockEnabled())
        #expect(storage.guarded.isEmpty)

        deviceOwner.fail(nil)
        try await launch().setLockEnabled(true, reason: "Test")
        deviceOwner.fail(failure)
        let store = launch()
        await #expect(throws: failure) { try await store.unlock(reason: "Test") }
        await #expect(throws: failure) { try await store.setLockEnabled(false, reason: "Test") }
        try await expectNothing(from: store, about: servers[0])
        #expect(storage.guarded == guardedItems(servers))
    }

    @Test("If the app is locked during the check, a success comes too late")
    func lockedDuringCheck() async throws {
        let servers = try await addServers()
        try await launch().setLockEnabled(true, reason: "Test")
        let store = launch()
        deviceOwner.duringCheck { await store.lock() }
        await #expect(throws: AppLockError.cancelled) { try await store.unlock(reason: "Test") }
        try await expectNothing(from: store, about: servers[0])
    }

    @Test("Servers added while the lock is on are protected, and turning it off releases all of them")
    func addedLater() async throws {
        var servers = try await addServers()
        let store = launch()
        try await store.setLockEnabled(true, reason: "Test")
        try servers.append(profile("Workshop"))
        try await store.save(servers[2], secrets: secrets())
        #expect(storage.guarded == guardedItems(servers))

        try await store.setLockEnabled(false, reason: "Test")
        #expect(storage.guarded.isEmpty)
        let next = launch()
        #expect(try await !next.isLockEnabled())
        for server in servers { #expect(try await next.secrets(for: server.id) == secrets()) }
    }

    @Test("An interrupted change leaves the lock on, and the next unlock completes it", arguments: [true, false])
    func interrupted(turningOn: Bool) async throws {
        let servers = try await addServers()
        if !turningOn { try await launch().setLockEnabled(true, reason: "Test") }
        storage.fail(.set, service: Self.secretsService)
        await #expect(throws: AppLockError.store(.deviceLocked)) {
            try await launch().setLockEnabled(turningOn, reason: "Test")
        }
        storage.recover()

        let store = launch()
        try await expectNothing(from: store, about: servers[0])
        try await store.unlock(reason: "Test")
        #expect(storage.guarded == guardedItems(servers))
        #expect(try await store.secrets(for: servers[1].id) == secrets())
    }

    @Test("Damaged data does not turn the lock off")
    func damaged() async throws {
        let servers = try await addServers()
        try await launch().setLockEnabled(true, reason: "Test")
        storage.overwrite(Data("{}".utf8), service: Self.lockService, account: "lock")
        try await expectNothing(from: launch(), about: servers[0])
    }

    @Test("If the Keychain no longer accepts the check, the app is locked again")
    func expired() async throws {
        let servers = try await addServers()
        let store = launch()
        try await store.setLockEnabled(true, reason: "Test")
        storage.fail(.read, service: Self.secretsService)
        await #expect(throws: ServerStoreError.locked) { try await store.secrets(for: servers[0].id) }
        storage.recover()
        try await expectNothing(from: store, about: servers[0])
    }

    @Test("A new installation starts without the lock of an earlier one")
    func newInstallation() async throws {
        _ = try await addServers()
        try await launch().setLockEnabled(true, reason: "Test")
        try FileManager.default.removeItem(at: marker.url)
        let store = launch()
        #expect(try await !store.isLockEnabled())
        #expect(try await store.contents().profiles.isEmpty)
        #expect(storage.items[Self.lockService, default: [:]].isEmpty)
    }

    @Test("Every end of the system's check other than a success has a reason")
    func systemErrors() {
        func reason(_ code: LAError.Code) -> AppLockError { LocalDeviceOwner.reason(for: LAError(code)) }
        #expect(reason(.userCancel) == .cancelled)
        #expect(reason(.systemCancel) == .cancelled)
        #expect(reason(.appCancel) == .cancelled)
        #expect(reason(.passcodeNotSet) == .noPasscode)
        #expect(reason(.authenticationFailed) == .failed)
        #expect(reason(.biometryLockout) == .failed)
        #expect(LocalDeviceOwner.reason(for: CancellationError()) == .failed)
    }
}
