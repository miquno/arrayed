import Foundation
import LocalAuthentication
import UnraidAPI

/// The servers the user added and their credentials, stored only in the Keychain.
///
/// Each server has two items, so the list of servers can be shown without loading any credentials.
///
/// With the app lock on, the store hands out nothing until ``unlock(reason:)`` succeeded. The Keychain then also asks
/// for the device owner before it opens the credentials, so the lock does not depend on what is on screen.
public actor ServerProfileStore {
    /// The stored servers, sorted by name.
    public struct Contents: Sendable, Equatable {
        public let profiles: [ServerProfile]
        /// Servers whose stored data is damaged. They can only be removed.
        public let unreadable: [ServerProfile.ID]
    }

    private let storage: any SecureStorage
    private let marker: InstallationMarker
    private let profileService: String
    private let secretsService: String
    private let lastOpenedService: String
    private let lockService: String
    private let deviceOwner: any DeviceOwner
    private static let lastOpenedAccount = "id"
    private static let startServerAccount = "start"
    private static let lockAccount = "lock"
    private var isPrepared = false
    /// The last successful check of the device owner. `nil` while the app is locked.
    private var owner: LAContext?
    /// Changes whenever the app is locked, so that a check that ends later opens nothing.
    private var lockCount = 0

    public init() {
        self.init(storage: Keychain(), marker: .standard, namespace: "com.miquno.arrayed")
    }

    init(
        storage: any SecureStorage,
        marker: InstallationMarker,
        deviceOwner: any DeviceOwner = LocalDeviceOwner(),
        namespace: String
    ) {
        self.storage = storage
        self.marker = marker
        self.deviceOwner = deviceOwner
        profileService = namespace + ".server-profile"
        secretsService = namespace + ".server-secrets"
        lastOpenedService = namespace + ".last-server"
        lockService = namespace + ".app-lock"
    }

    /// Deletes servers and credentials left over from an earlier installation of the app.
    ///
    /// The app calls this at launch. Every other method does the same first, so nothing left over is ever used,
    /// and nothing is saved that the next launch would take for a leftover.
    public func prepare() throws(ServerStoreError) {
        guard !isPrepared else { return }
        if try !marker.exists() {
            try storage.removeAll(service: secretsService)
            try storage.removeAll(service: profileService)
            try storage.removeAll(service: lastOpenedService)
            try storage.removeAll(service: lockService)
            try marker.create()
        }
        isPrepared = true
    }

    // MARK: - App lock

    /// Whether the app lock is on, opened or not.
    public func isLockEnabled() throws(ServerStoreError) -> Bool {
        try storedLock() != nil
    }

    /// Turns the app lock on or off. Both ask for the device owner first.
    ///
    /// If this fails after the check, the app lock stays on, and the next unlock completes the protection.
    public func setLockEnabled(_ isEnabled: Bool, reason: String) async throws(AppLockError) {
        let owner = try await checkOwner(reason: reason)
        do throws(ServerStoreError) {
            guard try isLockEnabled() != isEnabled else { return }
            self.owner = owner
            try writeLock(StoredLock(isComplete: false))
            try protectSecrets(isEnabled ? .deviceOwner : .unlockedDevice, owner: owner)
            if isEnabled {
                try writeLock(StoredLock(isComplete: true))
            } else {
                try storage.remove(service: lockService, account: Self.lockAccount)
                self.owner = nil
            }
        } catch {
            throw .store(error)
        }
    }

    /// Asks for the device owner and opens the store. Does nothing if the app lock is off or open.
    public func unlock(reason: String) async throws(AppLockError) {
        do throws(ServerStoreError) {
            guard try isLocked() else { return }
        } catch {
            throw .store(error)
        }
        let owner = try await checkOwner(reason: reason)
        do throws(ServerStoreError) {
            if let lock = try storedLock(), !lock.isComplete {
                try protectSecrets(.deviceOwner, owner: owner)
                try writeLock(StoredLock(isComplete: true))
            }
        } catch {
            throw .store(error)
        }
        self.owner = owner
    }

    /// Closes the store again. Credentials that were handed out before have to be dropped by the caller.
    public func lock() {
        lockCount += 1
        owner?.invalidate()
        owner = nil
    }

    /// Whether the app lock is on and was not opened.
    public func isLocked() throws(ServerStoreError) -> Bool {
        try isLockEnabled() && owner == nil
    }

    private func checkOwner(reason: String) async throws(AppLockError) -> LAContext {
        let count = lockCount
        let owner = try await deviceOwner.check(reason: reason)
        guard count == lockCount else {
            owner.invalidate()
            throw .cancelled
        }
        return owner
    }

    private func storedLock() throws(ServerStoreError) -> StoredLock? {
        try prepare()
        guard let data = try storage.data(service: lockService, account: Self.lockAccount) else { return nil }
        // Damaged data must not turn the lock off.
        return (try? JSONDecoder().decode(StoredLock.self, from: data)) ?? StoredLock(isComplete: false)
    }

    private func writeLock(_ lock: StoredLock) throws(ServerStoreError) {
        try storage.set(try Self.encode(lock), service: lockService, account: Self.lockAccount)
    }

    private func protectSecrets(_ protection: ItemProtection, owner: LAContext) throws(ServerStoreError) {
        for account in try storage.all(service: profileService).keys {
            guard let data = try storage.data(service: secretsService, account: account, owner: owner) else { continue }
            try storage.set(data, service: secretsService, account: account, protection: protection, owner: owner)
        }
    }

    /// Every method that reads or changes servers calls this first.
    private func requireOpen() throws(ServerStoreError) {
        guard try !isLocked() else { throw .locked }
    }

    // MARK: - Servers

    /// All servers, without their credentials.
    public func contents() throws(ServerStoreError) -> Contents {
        try requireOpen()
        var profiles: [ServerProfile] = []
        var unreadable: [ServerProfile.ID] = []
        for (account, data) in try storage.all(service: profileService) {
            guard let id = UUID(uuidString: account) else { continue }
            if let profile = Self.decodeProfile(data, id: id) {
                profiles.append(profile)
            } else {
                unreadable.append(id)
            }
        }
        profiles.sort {
            let order = $0.name.localizedStandardCompare($1.name)
            return order == .orderedSame ? $0.id.uuidString < $1.id.uuidString : order == .orderedAscending
        }
        unreadable.sort { $0.uuidString < $1.uuidString }
        return Contents(profiles: profiles, unreadable: unreadable)
    }

    /// Adds a server, or replaces the one with the same identifier.
    ///
    /// If this fails, the previous state is restored as far as the Keychain allows. Should that fail as well,
    /// the address stored with the credentials keeps them from being sent to the new address.
    public func save(_ profile: ServerProfile, secrets: ServerSecrets) throws(ServerStoreError) {
        try requireOpen()
        let protection: ItemProtection = try isLockEnabled() ? .deviceOwner : .unlockedDevice
        let account = profile.id.uuidString
        let newProfile = try Self.encode(StoredProfile(profile))
        let newSecrets = try Self.encode(StoredSecrets(secrets, for: profile))
        let previous = try storage.data(service: profileService, account: account)
        // The profile comes first: credentials without a profile could not be seen or removed.
        try storage.set(newProfile, service: profileService, account: account)
        do {
            try storage.set(
                newSecrets, service: secretsService, account: account, protection: protection, owner: owner
            )
        } catch {
            if let previous {
                try? storage.set(previous, service: profileService, account: account)
            } else {
                try? storage.remove(service: profileService, account: account)
            }
            throw error
        }
    }

    /// Loads a server's credentials, for example to change its name without entering them again.
    public func secrets(for id: ServerProfile.ID) throws(ServerStoreError) -> ServerSecrets {
        try secrets(for: profile(id))
    }

    /// Everything needed to connect to a server. Create it only when a connection is about to be made.
    public func endpoint(for id: ServerProfile.ID) throws(ServerStoreError) -> ServerEndpoint {
        let profile = try profile(id)
        let secrets = try secrets(for: profile)
        do {
            return try secrets.endpoint(for: profile)
        } catch {
            throw .unreadable
        }
    }

    /// The server that was opened last, unless it was removed.
    public func lastOpened() throws(ServerStoreError) -> ServerProfile.ID? {
        try remembered(Self.lastOpenedAccount)
    }

    /// Remembers which server to open at the next launch.
    public func setLastOpened(_ id: ServerProfile.ID) throws(ServerStoreError) {
        try remember(id, as: Self.lastOpenedAccount)
    }

    /// The server the user chose to open at every launch. `nil` opens the last one.
    public func startServer() throws(ServerStoreError) -> ServerProfile.ID? {
        try remembered(Self.startServerAccount)
    }

    /// Chooses the server to open at every launch, or `nil` for the last one.
    public func setStartServer(_ id: ServerProfile.ID?) throws(ServerStoreError) {
        if let id {
            try remember(id, as: Self.startServerAccount)
        } else {
            try requireOpen()
            try storage.remove(service: lastOpenedService, account: Self.startServerAccount)
        }
    }

    private func remembered(_ account: String) throws(ServerStoreError) -> ServerProfile.ID? {
        try requireOpen()
        let data = try storage.data(service: lastOpenedService, account: account)
        return data.flatMap { UUID(uuidString: String(decoding: $0, as: UTF8.self)) }
    }

    private func remember(_ id: ServerProfile.ID, as account: String) throws(ServerStoreError) {
        guard try remembered(account) != id else { return }
        // Another window may just have removed the server, and nothing about it should stay behind.
        guard try storage.data(service: profileService, account: id.uuidString) != nil else { throw .notFound }
        try storage.set(Data(id.uuidString.utf8), service: lastOpenedService, account: account)
    }

    /// Removes a server with its credentials and its certificate pin.
    ///
    /// The credentials go first. If something fails, the server stays in the list and can be removed again.
    public func remove(_ id: ServerProfile.ID) throws(ServerStoreError) {
        try requireOpen()
        try storage.remove(service: secretsService, account: id.uuidString)
        for account in [Self.lastOpenedAccount, Self.startServerAccount] where try remembered(account) == id {
            try storage.remove(service: lastOpenedService, account: account)
        }
        try storage.remove(service: profileService, account: id.uuidString)
    }

    private func profile(_ id: ServerProfile.ID) throws(ServerStoreError) -> ServerProfile {
        try requireOpen()
        guard let data = try storage.data(service: profileService, account: id.uuidString) else { throw .notFound }
        guard let profile = Self.decodeProfile(data, id: id) else { throw .unreadable }
        return profile
    }

    private func secrets(for profile: ServerProfile) throws(ServerStoreError) -> ServerSecrets {
        let data: Data?
        do throws(ServerStoreError) {
            data = try storage.data(service: secretsService, account: profile.id.uuidString, owner: owner)
        } catch {
            // The Keychain no longer accepts the check, so the app has to ask again.
            guard owner != nil, [.deviceLocked, .locked].contains(error) else { throw error }
            lock()
            throw .locked
        }
        guard let data,
            let stored = try? JSONDecoder().decode(StoredSecrets.self, from: data),
            let secrets = stored.secrets(for: profile)
        else {
            throw .unreadable
        }
        return secrets
    }

    private static func decodeProfile(_ data: Data, id: UUID) -> ServerProfile? {
        (try? JSONDecoder().decode(StoredProfile.self, from: data))?.profile(id: id)
    }

    private static func encode(_ value: some Encodable) throws(ServerStoreError) -> Data {
        do {
            return try JSONEncoder().encode(value)
        } catch {
            throw .unreadable
        }
    }
}
