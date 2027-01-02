import Foundation
import Security
import Testing

@testable import ArrayedSecurity

/// The real Keychain needs an app, so these tests run here and not in the package. They use their own service names.
@Suite("Keychain")
struct KeychainTests {
    private let service = "com.miquno.arrayed.tests.\(UUID().uuidString)"
    private let keychain = Keychain()

    @Test("Items can be added, replaced, listed, and removed")
    func roundTrip() throws {
        defer { try? keychain.removeAll(service: service) }
        #expect(try keychain.data(service: service, account: "a") == nil)
        #expect(try keychain.all(service: service).isEmpty)
        try keychain.set(Data("one".utf8), service: service, account: "a")
        try keychain.set(Data("two".utf8), service: service, account: "a")
        try keychain.set(Data("three".utf8), service: service, account: "b")
        #expect(try keychain.data(service: service, account: "a") == Data("two".utf8))
        #expect(try keychain.all(service: service) == ["a": Data("two".utf8), "b": Data("three".utf8)])
        try keychain.remove(service: service, account: "a")
        try keychain.remove(service: service, account: "a")
        #expect(try keychain.all(service: service).keys.sorted() == ["b"])
        try keychain.removeAll(service: service)
        #expect(try keychain.all(service: service).isEmpty)
    }

    private func attributes() throws -> [CFString: Any] {
        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrSynchronizable: kSecAttrSynchronizableAny,
            kSecReturnAttributes: true,
        ]
        var result: CFTypeRef?
        #expect(SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess)
        return try #require(result as? [CFString: Any])
    }

    @Test(
        "Items are readable only while unlocked, only on this device, and are not synced",
        arguments: [ItemProtection.unlockedDevice, .deviceOwner]
    )
    func protection(_ protection: ItemProtection) throws {
        defer { try? keychain.removeAll(service: service) }
        try keychain.set(Data("one".utf8), service: service, account: "a", protection: protection, owner: nil)
        try keychain.set(Data("two".utf8), service: service, account: "a", protection: protection, owner: nil)
        let attributes = try attributes()
        let accessible = attributes[kSecAttrAccessible] as? String
        #expect(accessible == kSecAttrAccessibleWhenUnlockedThisDeviceOnly as String)
        #expect(attributes[kSecAttrSynchronizable] as? Bool != true)
    }

    /// The simulator stores the condition but does not enforce it. Only a device asks for its owner.
    @Test("The app lock adds the device owner as a condition, and turning it off removes the condition")
    func deviceOwner() throws {
        defer { try? keychain.removeAll(service: service) }
        func hasCondition() throws -> Bool {
            let flags: SecAccessControlCreateFlags = .userPresence
            let expected = try #require(
                SecAccessControlCreateWithFlags(nil, kSecAttrAccessibleWhenUnlockedThisDeviceOnly, flags, nil)
            )
            let stored = try #require(try attributes()[kSecAttrAccessControl]) as CFTypeRef
            return CFEqual(stored, expected)
        }
        try keychain.set(Data("one".utf8), service: service, account: "a")
        #expect(try !hasCondition())
        try keychain.set(Data("one".utf8), service: service, account: "a", protection: .deviceOwner, owner: nil)
        #expect(try hasCondition())
        try keychain.set(Data("one".utf8), service: service, account: "a", protection: .unlockedDevice, owner: nil)
        #expect(try !hasCondition())
    }

    @Test("Leftovers of an earlier installation are deleted from the Keychain")
    func reinstallation() async throws {
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer {
            try? keychain.removeAll(service: service + ".server-profile")
            try? keychain.removeAll(service: service + ".server-secrets")
            try? FileManager.default.removeItem(at: folder)
        }
        let marker = InstallationMarker(url: folder.appending(path: "installed"))
        let profile = try ServerProfile(name: "Tower", address: #require(URL(string: "https://tower.example")))
        let secrets = try ServerSecrets(apiKey: "test-key-0000-not-real", headers: [("X-Token", "not-real")])

        let store = ServerProfileStore(storage: keychain, marker: marker, namespace: service)
        try await store.save(profile, secrets: secrets)
        #expect(try await store.contents().profiles == [profile])
        #expect(try await store.secrets(for: profile.id) == secrets)

        try FileManager.default.removeItem(at: folder)
        let reinstalled = ServerProfileStore(storage: keychain, marker: marker, namespace: service)
        #expect(try await reinstalled.contents().profiles.isEmpty)
        #expect(try keychain.all(service: service + ".server-secrets").isEmpty)
    }
}
