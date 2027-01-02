import Foundation
import LocalAuthentication
import Security

/// What the device asks for before it hands out an item.
enum ItemProtection: Sendable, Equatable {
    /// The device is unlocked.
    case unlockedDevice
    /// The device is unlocked, and its owner has just been checked with Face ID, Touch ID, or the passcode.
    case deviceOwner
}

/// Stores small items by service and account. Tests replace the Keychain with memory.
protocol SecureStorage: Sendable {
    /// - Parameter owner: The check that opens an item with the protection ``ItemProtection/deviceOwner``.
    func data(service: String, account: String, owner: LAContext?) throws(ServerStoreError) -> Data?
    func all(service: String) throws(ServerStoreError) -> [String: Data]
    /// Adds or replaces an item, in one step.
    func set(
        _ data: Data, service: String, account: String, protection: ItemProtection, owner: LAContext?
    ) throws(ServerStoreError)
    /// Succeeds if the item does not exist.
    func remove(service: String, account: String) throws(ServerStoreError)
    func removeAll(service: String) throws(ServerStoreError)
}

extension SecureStorage {
    func data(service: String, account: String) throws(ServerStoreError) -> Data? {
        try data(service: service, account: account, owner: nil)
    }

    func set(_ data: Data, service: String, account: String) throws(ServerStoreError) {
        try set(data, service: service, account: account, protection: .unlockedDevice, owner: nil)
    }
}

/// The only code in Arrayed that reads or writes the Keychain.
///
/// Items are readable only while the device is unlocked, never leave this device, and are never synced.
struct Keychain: SecureStorage {
    func data(service: String, account: String, owner: LAContext?) throws(ServerStoreError) -> Data? {
        var query = Self.query(service: service, account: account)
        query[kSecReturnData] = true
        query[kSecUseAuthenticationContext] = owner
        guard let result = try Self.copy(query) else { return nil }
        guard let data = result as? Data else { throw .unreadable }
        return data
    }

    func all(service: String) throws(ServerStoreError) -> [String: Data] {
        var query = Self.query(service: service)
        query[kSecMatchLimit] = kSecMatchLimitAll
        query[kSecReturnAttributes] = true
        query[kSecReturnData] = true
        guard let result = try Self.copy(query) else { return [:] }
        guard let items = result as? [[CFString: Any]] else { throw .unreadable }
        var found: [String: Data] = [:]
        for item in items {
            guard let account = item[kSecAttrAccount] as? String else { throw .unreadable }
            found[account] = item[kSecValueData] as? Data ?? Data()
        }
        return found
    }

    func set(
        _ data: Data, service: String, account: String, protection: ItemProtection, owner: LAContext?
    ) throws(ServerStoreError) {
        var query = Self.query(service: service, account: account)
        query[kSecUseAuthenticationContext] = owner
        let values: [CFString: Any] = [
            kSecValueData: data,
            kSecAttrAccessControl: try Self.accessControl(for: protection),
        ]
        let status = SecItemUpdate(query as CFDictionary, values as CFDictionary)
        guard status == errSecItemNotFound else { return try Self.check(status) }
        try Self.check(SecItemAdd(query.merging(values) { $1 } as CFDictionary, nil))
    }

    func remove(service: String, account: String) throws(ServerStoreError) {
        try Self.delete(Self.query(service: service, account: account))
    }

    func removeAll(service: String) throws(ServerStoreError) {
        try Self.delete(Self.query(service: service))
    }

    private static func accessControl(for protection: ItemProtection) throws(ServerStoreError) -> SecAccessControl {
        let flags: SecAccessControlCreateFlags =
            switch protection {
            // Names the absence of further conditions, so that an update also removes an earlier one.
            case .unlockedDevice: []
            case .deviceOwner: .userPresence
            }
        let access = SecAccessControlCreateWithFlags(nil, kSecAttrAccessibleWhenUnlockedThisDeviceOnly, flags, nil)
        guard let access else { throw .keychain(errSecParam) }
        return access
    }

    private static func query(service: String, account: String? = nil) -> [CFString: Any] {
        var query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrSynchronizable: false,
            kSecUseDataProtectionKeychain: true,
        ]
        query[kSecAttrAccount] = account
        return query
    }

    private static func copy(_ query: [CFString: Any]) throws(ServerStoreError) -> CFTypeRef? {
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        try check(status)
        return result
    }

    private static func delete(_ query: [CFString: Any]) throws(ServerStoreError) {
        let status = SecItemDelete(query as CFDictionary)
        if status != errSecItemNotFound { try check(status) }
    }

    private static func check(_ status: OSStatus) throws(ServerStoreError) {
        switch status {
        case errSecSuccess: return
        case errSecInteractionNotAllowed: throw .deviceLocked
        case errSecAuthFailed, errSecUserCanceled: throw .locked
        default: throw .keychain(status)
        }
    }
}
