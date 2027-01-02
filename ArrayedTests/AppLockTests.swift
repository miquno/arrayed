import ArrayedDemo
import Foundation
import LocalAuthentication
import Testing
import UnraidAPI
import os

@testable import Arrayed
@testable import ArrayedSecurity

@Suite("App lock in the app")
@MainActor
struct AppLockTests {
    /// Answers as the test says, and can wait with the answer.
    private actor Owner: DeviceOwner {
        private var failure: AppLockError?
        private var duringCheck: (@Sendable () async -> Void)?

        func fail(_ failure: AppLockError?) { self.failure = failure }
        func duringCheck(_ action: (@Sendable () async -> Void)?) { duringCheck = action }

        nonisolated func check(reason: String) async throws(AppLockError) -> sending LAContext {
            await duringCheck?()
            if let failure = await failure { throw failure }
            return LAContext()
        }
    }

    private let owner = Owner()
    private let test: TestStore
    private let lock: AppLock
    private let model: AppModel

    init() async throws {
        test = TestStore(deviceOwner: owner)
        let secrets = try ServerSecrets(apiKey: "test-key-0000-not-real", headers: [])
        for name in ["Attic", "Tower"] {
            let address = try #require(URL(string: "https://\(name.lowercased()).example"))
            try await test.store.save(ServerProfile(name: name, address: address), secrets: secrets)
        }
        lock = AppLock(store: test.store)
        model = AppModel(store: test.store, lock: lock, connect: { _ in DemoTransport() })
        lock.add(model)
    }

    /// The model of a new app launch.
    private func relaunch() async -> (AppLock, AppModel) {
        await test.store.lock()
        let lock = AppLock(store: test.store)
        let model = AppModel(store: test.store, lock: lock, connect: { _ in DemoTransport() })
        lock.add(model)
        await lock.start()
        return (lock, model)
    }

    private func expectNothing(in model: AppModel) {
        #expect(model.session == nil)
        #expect(model.profiles.isEmpty)
        #expect(model.unreadable.isEmpty)
    }

    @Test("Without the lock, the app opens, and leaving it changes nothing")
    func off() async {
        #expect(lock.state == .unknown)
        await lock.start()
        #expect(lock.state == .open)
        await model.load()
        await lock.lock()
        #expect(lock.state == .open)
        #expect(model.session?.name == "Attic")
    }

    @Test("Leaving the app drops the client and the data of every window, and unlocking brings them back")
    func lockAndUnlock() async throws {
        await lock.start()
        await model.load()
        let second = AppModel(store: test.store, lock: lock, connect: { _ in DemoTransport() })
        lock.add(second)
        await second.load()
        await lock.setEnabled(true, reason: "Test")
        #expect(lock.isEnabled)
        #expect(lock.state == .open)
        #expect(model.session != nil, "turning it on interrupts nothing")

        weak let data = try #require(model.session).data
        await lock.lock()
        #expect(lock.state == .locked)
        expectNothing(in: model)
        expectNothing(in: second)
        #expect(data == nil, "nothing else holds the server's data")
        await model.load()
        expectNothing(in: model)

        await lock.unlock(reason: "Test")
        #expect(lock.state == .open)
        await model.load()
        #expect(model.session?.name == "Attic")
    }

    @Test("After a launch the app is locked, and a failed check opens nothing")
    func launch() async {
        await lock.start()
        await lock.setEnabled(true, reason: "Test")
        let (lock, model) = await relaunch()
        #expect(lock.state == .locked)
        #expect(lock.isEnabled)

        await owner.fail(.failed)
        await lock.unlock(reason: "Test")
        #expect(lock.state == .locked)
        #expect(lock.failure == .failed)
        await model.load()
        expectNothing(in: model)

        await owner.fail(.cancelled)
        await lock.unlock(reason: "Test")
        #expect(lock.state == .locked)
        #expect(lock.failure == nil, "the user knows that they cancelled")
        #expect(!lock.isChecking)
    }

    @Test("The app asks by itself once after each time it was locked")
    func askingOnce() async {
        await lock.start()
        await lock.setEnabled(true, reason: "Test")
        await lock.lock()
        await owner.fail(.cancelled)
        await lock.unlockOnce(reason: "Test")
        #expect(lock.state == .locked)
        await owner.fail(nil)
        await lock.unlockOnce(reason: "Test")
        #expect(lock.state == .locked, "after cancelling, only the button asks again")
        await lock.lock()
        await lock.unlockOnce(reason: "Test")
        #expect(lock.state == .open)
    }

    @Test("If the Keychain no longer accepts the check, the app locks instead of failing")
    func outdatedCheck() async {
        await lock.start()
        await lock.setEnabled(true, reason: "Test")
        await test.store.lock()
        await model.load()
        #expect(lock.state == .locked)
        guard case .loading = model.state else {
            Issue.record("The app shows an error instead of the lock")
            return
        }
    }

    /// Does not answer until it is repaired, like the Keychain while the device is locked. Has no items.
    private final class UnavailableStorage: SecureStorage {
        private let isUnavailable = OSAllocatedUnfairLock(initialState: true)

        func repair() { isUnavailable.withLock { $0 = false } }

        private func check() throws(ServerStoreError) {
            if isUnavailable.withLock({ $0 }) { throw .deviceLocked }
        }

        func data(service: String, account: String, owner: LAContext?) throws(ServerStoreError) -> Data? {
            try check()
            return nil
        }

        func all(service: String) throws(ServerStoreError) -> [String: Data] {
            try check()
            return [:]
        }

        func set(
            _ data: Data, service: String, account: String, protection: ItemProtection, owner: LAContext?
        ) throws(ServerStoreError) { try check() }

        func remove(service: String, account: String) throws(ServerStoreError) { try check() }
        func removeAll(service: String) throws(ServerStoreError) { try check() }
    }

    @Test("If the Keychain does not answer at launch, the app stays locked until it does, and only until then")
    func unavailableStore() async {
        let storage = UnavailableStorage()
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = ServerProfileStore(
            storage: storage,
            marker: InstallationMarker(url: folder.appending(path: "installed")),
            deviceOwner: NoDeviceOwner(),
            namespace: "test"
        )
        let lock = AppLock(store: store)
        await lock.start()
        #expect(lock.state == .locked)
        await lock.unlock(reason: "Test")
        #expect(lock.state == .locked)
        #expect(lock.failure == .store(.deviceLocked))

        storage.repair()
        await lock.unlock(reason: "Test")
        #expect(lock.state == .open)
        #expect(!lock.isEnabled, "the user never turned the lock on")
        await lock.lock()
        #expect(lock.state == .open)
    }

    @Test("If the user leaves the app during the check, it stays locked")
    func leavingDuringCheck() async {
        await lock.start()
        await lock.setEnabled(true, reason: "Test")
        let (lock, model) = await relaunch()
        await owner.duringCheck { await lock.lock() }
        await lock.unlock(reason: "Test")
        #expect(lock.state == .locked)
        await model.load()
        expectNothing(in: model)
    }

    @Test("A cancelled change leaves the switch as it was", arguments: [true, false])
    func cancelledChange(isOn: Bool) async {
        await lock.start()
        if isOn { await lock.setEnabled(true, reason: "Test") }
        await owner.fail(.cancelled)
        await lock.setEnabled(!isOn, reason: "Test")
        #expect(lock.isEnabled == isOn)
        #expect(lock.state == .open)
        #expect(lock.failure == nil)
    }

    @Test("Locking while servers are being read brings nothing back afterwards")
    func lockWhileLoading() async {
        await lock.start()
        await lock.setEnabled(true, reason: "Test")
        for _ in 0..<20 {
            async let loading: Void = model.load()
            await Task.yield()
            await lock.lock()
            await loading
            expectNothing(in: model)
            await lock.unlock(reason: "Test")
        }
    }
}
