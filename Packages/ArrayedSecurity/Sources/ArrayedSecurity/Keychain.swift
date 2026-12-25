import Foundation
import Security

/// Stores small items by service and account. Tests replace the Keychain with memory.
protocol SecureStorage: Sendable {
    func data(service: String, account: String) throws(ServerStoreError) -> Data?
    func all(service: String) throws(ServerStoreError) -> [String: Data]
    func set(_ data: Data, service: String, account: String) throws(ServerStoreError)
    /// Succeeds if the item does not exist.
    func remove(service: String, account: String) throws(ServerStoreError)
    func removeAll(service: String) throws(ServerStoreError)
}

/// The only code in Arrayed that reads or writes the Keychain.
///
/// Items are readable only while the device is unlocked, never leave this device, and are never synced.
struct Keychain: SecureStorage {
    func data(service: String, account: String) throws(ServerStoreError) -> Data? {
        var query = Self.query(service: service, account: account)
        query[kSecReturnData] = true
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

    func set(_ data: Data, service: String, account: String) throws(ServerStoreError) {
        let query = Self.query(service: service, account: account)
        let values: [CFString: Any] = [
            kSecValueData: data,
            kSecAttrAccessible: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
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
        default: throw .keychain(status)
        }
    }
}
