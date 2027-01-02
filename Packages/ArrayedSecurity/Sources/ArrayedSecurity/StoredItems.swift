import Foundation
import UnraidAPI

/// The stored form of a ``ServerProfile``.
struct StoredProfile: Codable {
    enum Security: String, Codable {
        case https
        case pinnedCertificate
        case plainHTTP
    }

    static let currentVersion = 1

    let version: Int
    let name: String
    let address: String
    let security: Security
    let fingerprint: String?

    init(_ profile: ServerProfile) {
        version = Self.currentVersion
        name = profile.name
        address = profile.address.absoluteString
        switch profile.security {
        case .https: (security, fingerprint) = (.https, nil)
        case .pinnedCertificate(let pin): (security, fingerprint) = (.pinnedCertificate, pin.text)
        case .plainHTTPAcknowledged: (security, fingerprint) = (.plainHTTP, nil)
        }
    }

    /// Returns `nil` instead of a weaker profile if anything about the stored one is unclear.
    func profile(id: UUID) -> ServerProfile? {
        guard version == Self.currentVersion, let url = URL(string: address) else { return nil }
        let transportSecurity: ServerEndpoint.TransportSecurity
        switch security {
        case .https:
            transportSecurity = .https
        case .plainHTTP:
            transportSecurity = .plainHTTPAcknowledged
        case .pinnedCertificate:
            guard let pin = fingerprint.flatMap(CertificateFingerprint.init) else { return nil }
            transportSecurity = .pinnedCertificate(pin)
        }
        return try? ServerProfile(id: id, name: name, address: url, security: transportSecurity)
    }
}

/// Exists while the app lock is on.
struct StoredLock: Codable {
    static let currentVersion = 1

    let version: Int
    /// `false` while the protection of the credentials is being changed. If that was interrupted, it is repeated at
    /// the next unlock.
    let isComplete: Bool

    init(isComplete: Bool) {
        version = Self.currentVersion
        self.isComplete = isComplete
    }
}

/// The stored form of ``ServerSecrets``.
struct StoredSecrets: Codable {
    static let currentVersion = 1

    let version: Int
    /// The address the credentials were saved for. They are never used with another one.
    let address: String
    let apiKey: String
    let headers: [ServerSecrets.Header]

    init(_ secrets: ServerSecrets, for profile: ServerProfile) {
        version = Self.currentVersion
        address = profile.address.absoluteString
        apiKey = secrets.apiKey
        headers = secrets.headers
    }

    func secrets(for profile: ServerProfile) -> ServerSecrets? {
        guard version == Self.currentVersion, address == profile.address.absoluteString else { return nil }
        return try? ServerSecrets(apiKey: apiKey, headers: headers.map { ($0.name, $0.value) })
    }
}
