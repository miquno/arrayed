import Foundation
import UnraidAPI

/// The servers the user added and their credentials, stored only in the Keychain.
///
/// Each server has two items, so the list of servers can be shown without loading any credentials.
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
    private static let lastOpenedAccount = "id"
    private var isPrepared = false

    public init() {
        self.init(storage: Keychain(), marker: .standard, namespace: "com.miquno.arrayed")
    }

    init(storage: any SecureStorage, marker: InstallationMarker, namespace: String) {
        self.storage = storage
        self.marker = marker
        profileService = namespace + ".server-profile"
        secretsService = namespace + ".server-secrets"
        lastOpenedService = namespace + ".last-server"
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
            try marker.create()
        }
        isPrepared = true
    }

    /// All servers, without their credentials.
    public func contents() throws(ServerStoreError) -> Contents {
        try prepare()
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
        try prepare()
        let account = profile.id.uuidString
        let newProfile = try Self.encode(StoredProfile(profile))
        let newSecrets = try Self.encode(StoredSecrets(secrets, for: profile))
        let previous = try storage.data(service: profileService, account: account)
        // The profile comes first: credentials without a profile could not be seen or removed.
        try storage.set(newProfile, service: profileService, account: account)
        do {
            try storage.set(newSecrets, service: secretsService, account: account)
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
        try prepare()
        let data = try storage.data(service: lastOpenedService, account: Self.lastOpenedAccount)
        return data.flatMap { UUID(uuidString: String(decoding: $0, as: UTF8.self)) }
    }

    /// Remembers which server to open at the next launch.
    public func setLastOpened(_ id: ServerProfile.ID) throws(ServerStoreError) {
        guard try lastOpened() != id else { return }
        // Another window may just have removed the server, and nothing about it should stay behind.
        guard try storage.data(service: profileService, account: id.uuidString) != nil else { throw .notFound }
        try storage.set(Data(id.uuidString.utf8), service: lastOpenedService, account: Self.lastOpenedAccount)
    }

    /// Removes a server with its credentials and its certificate pin.
    ///
    /// The credentials go first. If something fails, the server stays in the list and can be removed again.
    public func remove(_ id: ServerProfile.ID) throws(ServerStoreError) {
        try prepare()
        try storage.remove(service: secretsService, account: id.uuidString)
        if try lastOpened() == id {
            try storage.remove(service: lastOpenedService, account: Self.lastOpenedAccount)
        }
        try storage.remove(service: profileService, account: id.uuidString)
    }

    private func profile(_ id: ServerProfile.ID) throws(ServerStoreError) -> ServerProfile {
        try prepare()
        guard let data = try storage.data(service: profileService, account: id.uuidString) else { throw .notFound }
        guard let profile = Self.decodeProfile(data, id: id) else { throw .unreadable }
        return profile
    }

    private func secrets(for profile: ServerProfile) throws(ServerStoreError) -> ServerSecrets {
        guard let data = try storage.data(service: secretsService, account: profile.id.uuidString),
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
