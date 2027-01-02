import Foundation
import Testing
import UnraidAPI

@testable import ArrayedSecurity

@Suite("Server profile store")
struct ServerProfileStoreTests {
    private static let profileService = "test.server-profile"
    private static let secretsService = "test.server-secrets"
    private static let apiKey = "test-key-0000-not-real"
    private static let fingerprint = Array(repeating: "AB", count: 32).joined(separator: ":")

    private let storage = MemoryStorage()
    private let marker = InstallationMarker(
        url: .temporaryDirectory.appending(path: "ArrayedSecurityTests/\(UUID().uuidString)/installed")
    )

    /// A new store, as after an app launch.
    private func launch() -> ServerProfileStore {
        ServerProfileStore(storage: storage, marker: marker, deviceOwner: NoDeviceOwner(), namespace: "test")
    }

    private func profile(
        id: UUID = UUID(),
        name: String = "Tower",
        address: String = "https://tower.example",
        security: ServerEndpoint.TransportSecurity = .https
    ) throws -> ServerProfile {
        try ServerProfile(id: id, name: name, address: #require(URL(string: address)), security: security)
    }

    private func secrets(_ key: String = apiKey) throws -> ServerSecrets {
        try ServerSecrets(apiKey: key, headers: [("X-Proxy-Token", "proxy-token-not-real")])
    }

    @Test("Servers survive a relaunch with their address, security, and credentials")
    func roundTrip() async throws {
        let pin = try #require(CertificateFingerprint(Self.fingerprint))
        let saved = try [
            profile(name: "Tower 10"),
            profile(name: "Tower 2", address: "https://192.0.2.10:8443/unraid", security: .pinnedCertificate(pin)),
            profile(name: "Attic", address: "http://192.0.2.11", security: .plainHTTPAcknowledged),
        ]
        for profile in saved { try await launch().save(profile, secrets: secrets()) }

        let store = launch()
        let contents = try await store.contents()
        #expect(contents.profiles == [saved[2], saved[1], saved[0]])
        #expect(contents.unreadable.isEmpty)
        #expect(try await store.secrets(for: saved[0].id) == secrets())
        let endpoint = try await store.endpoint(for: saved[1].id)
        #expect(
            try endpoint
                == ServerEndpoint(
                    baseURL: saved[1].address,
                    credential: #require(APICredential(Self.apiKey)),
                    security: .pinnedCertificate(pin),
                    customHeaders: [#require(CustomHeader(name: "X-Proxy-Token", value: "proxy-token-not-real"))]
                )
        )
    }

    @Test("Listing servers does not load credentials, and profiles do not contain them")
    func credentialsOnlyWhenNeeded() async throws {
        let store = launch()
        let profile = try profile()
        try await store.save(profile, secrets: secrets())
        _ = try await store.contents()
        #expect(!storage.reads.contains(Self.secretsService))
        let stored = try #require(storage.items[Self.profileService]?[profile.id.uuidString])
        let text = String(decoding: stored, as: UTF8.self)
        #expect(!text.contains(Self.apiKey))
        #expect(!text.contains("proxy-token-not-real"))
    }

    @Test("Removing a server removes all of its items and no others")
    func remove() async throws {
        let store = launch()
        let (first, second) = try (profile(name: "First"), profile(name: "Second"))
        try await store.save(first, secrets: secrets())
        try await store.save(second, secrets: secrets())
        try await store.remove(first.id)
        #expect(try await store.contents().profiles == [second])
        #expect(storage.items[Self.secretsService]?.keys.sorted() == [second.id.uuidString])
        await #expect(throws: ServerStoreError.notFound) { try await store.endpoint(for: first.id) }
    }

    @Test("The server to start with stays set, whatever is opened, until it is changed or removed")
    func startServer() async throws {
        let store = launch()
        let (first, second) = try (profile(name: "First"), profile(name: "Second"))
        try await store.save(first, secrets: secrets())
        try await store.save(second, secrets: secrets())
        #expect(try await store.startServer() == nil)
        try await store.setStartServer(first.id)
        try await store.setLastOpened(second.id)
        #expect(try await launch().startServer() == first.id)
        #expect(try await store.lastOpened() == second.id)
        try await store.setStartServer(nil)
        #expect(try await store.startServer() == nil)
        try await store.setStartServer(first.id)
        try await store.remove(first.id)
        #expect(try await store.startServer() == nil)
        #expect(try await store.lastOpened() == second.id)
        await #expect(throws: ServerStoreError.notFound) { try await store.setStartServer(first.id) }
        try await store.remove(second.id)
        #expect(storage.items.allSatisfy { $0.value.isEmpty })
    }

    @Test("The server that was opened last is remembered until it is removed")
    func lastOpened() async throws {
        let store = launch()
        let (first, second) = try (profile(name: "First"), profile(name: "Second"))
        try await store.save(first, secrets: secrets())
        try await store.save(second, secrets: secrets())
        #expect(try await store.lastOpened() == nil)
        try await store.setLastOpened(second.id)
        #expect(try await launch().lastOpened() == second.id)
        try await store.remove(first.id)
        #expect(try await store.lastOpened() == second.id)
        try await store.remove(second.id)
        await #expect(throws: ServerStoreError.notFound) { try await store.setLastOpened(second.id) }
        #expect(storage.items.allSatisfy { $0.value.isEmpty })
    }

    @Test("A failed removal is reported and leaves a server that can be removed again")
    func failedRemoval() async throws {
        let store = launch()
        let profile = try profile()
        try await store.save(profile, secrets: secrets())
        for service in [Self.secretsService, Self.profileService] {
            storage.fail(.remove, service: service)
            await #expect(throws: ServerStoreError.deviceLocked) { try await store.remove(profile.id) }
            storage.recover()
            #expect(try await store.contents().profiles == [profile])
        }
        #expect(storage.items[Self.secretsService]?.isEmpty == true)
        try await store.remove(profile.id)
        #expect(try await store.contents().profiles.isEmpty)
    }

    @Test("A failed save leaves no new server and does not change an existing one")
    func failedSave() async throws {
        let store = launch()
        storage.fail(.set, service: Self.secretsService)
        let new = try profile()
        await #expect(throws: ServerStoreError.deviceLocked) { try await store.save(new, secrets: secrets()) }
        #expect(try await store.contents().profiles.isEmpty)

        storage.recover()
        try await store.save(new, secrets: secrets())
        storage.fail(.set, service: Self.secretsService)
        let moved = try profile(id: new.id, address: "https://elsewhere.example")
        await #expect(throws: ServerStoreError.deviceLocked) { try await store.save(moved, secrets: secrets("other")) }
        storage.recover()
        #expect(try await store.contents().profiles == [new])
        #expect(try await store.secrets(for: new.id) == secrets())
    }

    @Test("Credentials are never used with an address they were not saved for")
    func credentialsBelongToAddress() async throws {
        let store = launch()
        let profile = try profile()
        try await store.save(profile, secrets: secrets())
        let moved = try self.profile(id: profile.id, address: "https://elsewhere.example")
        let data = try JSONEncoder().encode(StoredProfile(moved))
        storage.overwrite(data, service: Self.profileService, account: profile.id.uuidString)
        await #expect(throws: ServerStoreError.unreadable) { try await store.endpoint(for: profile.id) }
        await #expect(throws: ServerStoreError.unreadable) { try await store.secrets(for: profile.id) }
    }

    @Test(
        "A damaged server is listed as unreadable, never with weaker security, and can be removed",
        arguments: [
            "not json",
            #"{"version":1,"name":"Tower","address":"https://tower.example","security":"pinnedCertificate"}"#,
            #"{"version":1,"name":"Tower","address":"https://tower.example","security":"future"}"#,
            #"{"version":1,"name":"Tower","address":"http://192.0.2.10","security":"https"}"#,
            #"{"version":2,"name":"Tower","address":"https://tower.example","security":"https"}"#,
        ]
    )
    func damagedProfile(json: String) async throws {
        let store = launch()
        let (healthy, damaged) = try (profile(name: "Healthy"), profile())
        try await store.save(healthy, secrets: secrets())
        try await store.save(damaged, secrets: secrets())
        storage.overwrite(Data(json.utf8), service: Self.profileService, account: damaged.id.uuidString)
        let contents = try await store.contents()
        #expect(contents.profiles == [healthy])
        #expect(contents.unreadable == [damaged.id])
        await #expect(throws: ServerStoreError.unreadable) { try await store.endpoint(for: damaged.id) }
        try await store.remove(damaged.id)
        #expect(try await store.contents().unreadable.isEmpty)
    }

    @Test("Servers left over from an earlier installation are deleted, and later ones are kept")
    func reinstallation() async throws {
        let old = try profile()
        try await launch().save(old, secrets: secrets())
        try await launch().setLastOpened(old.id)
        // Deleting the app removes its folder but not its Keychain items.
        try FileManager.default.removeItem(at: marker.url)
        try await launch().prepare()
        #expect(storage.items.isEmpty)

        let new = try profile(name: "New")
        try await launch().save(new, secrets: secrets())
        #expect(try await launch().contents().profiles == [new])
    }

    @Test("Leftovers are never used, and nothing is saved, until they could be deleted")
    func failedCleanup() async throws {
        let old = try profile()
        try await launch().save(old, secrets: secrets())
        try FileManager.default.removeItem(at: marker.url)
        storage.fail(.remove, service: Self.profileService)
        let store = launch()
        await #expect(throws: ServerStoreError.deviceLocked) { try await store.contents() }
        await #expect(throws: ServerStoreError.deviceLocked) { try await store.endpoint(for: old.id) }
        await #expect(throws: ServerStoreError.deviceLocked) { try await store.save(profile(), secrets: secrets()) }
        #expect(!FileManager.default.fileExists(atPath: marker.url.path))
        storage.recover()
        #expect(try await store.contents().profiles.isEmpty)
    }

    @Test("Without a marker nothing is saved, because the next launch would delete it")
    func markerCannotBeCreated() async throws {
        let file = marker.url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data().write(to: file)
        await #expect(throws: ServerStoreError.storageUnavailable) {
            try await launch().save(profile(), secrets: secrets())
        }
        #expect(storage.items.allSatisfy { $0.value.isEmpty })
    }

    @Test("Profiles and credentials are checked before they are stored")
    func validation() throws {
        #expect(throws: ServerStoreError.invalidName) { try profile(name: "  ") }
        #expect(throws: ServerStoreError.invalidName) { try profile(name: String(repeating: "n", count: 101)) }
        #expect(throws: ServerStoreError.invalidAddress(.invalidEndpoint(.plainHTTPNotAcknowledged))) {
            try profile(address: "http://192.0.2.10")
        }
        #expect(throws: ServerStoreError.invalidAddress(.invalidEndpoint(.containsCredentials))) {
            try profile(address: "https://root:secret@tower.example")
        }
        #expect(throws: ServerStoreError.invalidAPIKey) { try ServerSecrets(apiKey: "line\nbreak") }
        #expect(throws: ServerStoreError.invalidHeaders) {
            try ServerSecrets(apiKey: Self.apiKey, headers: [("x-api-key", "other")])
        }
        #expect(throws: ServerStoreError.invalidHeaders) {
            try ServerSecrets(apiKey: Self.apiKey, headers: [("X-Token", "a"), ("x-token", "b")])
        }
    }

    @Test("Changed credentials keep what the user did not enter again")
    func updatedCredentials() throws {
        let current = try secrets()
        #expect(current.headerNames == ["X-Proxy-Token"])
        #expect(try current.updated(apiKey: nil, headers: [("X-Proxy-Token", nil)]) == current)
        #expect(
            try current.updated(apiKey: "other-key", headers: [("X-Proxy-Token", nil), ("X-New", "new")])
                == ServerSecrets(
                    apiKey: "other-key",
                    headers: [("X-Proxy-Token", "proxy-token-not-real"), ("X-New", "new")]
                )
        )
        #expect(try current.updated(apiKey: nil, headers: []) == ServerSecrets(apiKey: Self.apiKey))
        #expect(throws: ServerStoreError.invalidHeaders) {
            try current.updated(apiKey: nil, headers: [("X-Unknown", nil)])
        }
    }

    @Test("Descriptions reveal nothing about a server")
    func redaction() async throws {
        let store = launch()
        try await store.save(profile(), secrets: secrets())
        let contents = try await store.contents()
        for value: Any in try [profile(), secrets(), contents] {
            var dumped = ""
            dump(value, to: &dumped)
            for text in [String(describing: value), String(reflecting: value), dumped] {
                for secret in ["Tower", "tower.example", Self.apiKey, "X-Proxy-Token", "proxy-token-not-real"] {
                    #expect(!text.contains(secret))
                }
            }
        }
    }
}
