import Foundation
import UnraidAPI

/// One server the user added: everything except its credentials.
///
/// It identifies the user's server, so descriptions are redacted. The certificate pin is part of ``security``.
public struct ServerProfile: Sendable, Equatable, Identifiable {
    public static let maxNameLength = 100
    static let maxAddressLength = 2048

    public let id: UUID
    public let name: String
    public let address: URL
    public let security: ServerEndpoint.TransportSecurity

    /// Creates a profile. Pass the `id` of an existing one to change it.
    public init(
        id: UUID = UUID(),
        name: String,
        address: URL,
        security: ServerEndpoint.TransportSecurity = .https
    ) throws(ServerStoreError) {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, name.count <= Self.maxNameLength else { throw .invalidName }
        guard address.absoluteString.utf8.count <= Self.maxAddressLength else {
            throw .invalidAddress(.limitExceeded)
        }
        do {
            try ServerEndpoint.validate(baseURL: address, security: security)
        } catch {
            throw .invalidAddress(error)
        }
        self.id = id
        self.name = name
        self.address = address.absoluteURL
        self.security = security
    }
}

extension ServerProfile: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    public var description: String { "ServerProfile(redacted)" }
    public var debugDescription: String { description }
    public var customMirror: Mirror { Mirror(self, children: [:]) }
}

/// The credentials of one server: its API key and the headers for a reverse proxy in front of it.
public struct ServerSecrets: Sendable, Equatable {
    struct Header: Sendable, Equatable, Codable {
        let name: String
        let value: String
    }

    let apiKey: String
    let headers: [Header]
    let credential: APICredential
    let customHeaders: [CustomHeader]

    /// Creates credentials from what the user entered.
    public init(apiKey: String, headers: [(name: String, value: String)] = []) throws(ServerStoreError) {
        guard let credential = APICredential(apiKey) else { throw .invalidAPIKey }
        let customHeaders = headers.compactMap { CustomHeader(name: $0.name, value: $0.value) }
        guard customHeaders.count == headers.count, headers.count <= ServerEndpoint.maxCustomHeaders,
            Set(headers.map { $0.name.lowercased() }).count == headers.count
        else {
            throw .invalidHeaders
        }
        self.apiKey = apiKey
        self.headers = headers.map { Header(name: $0.name, value: $0.value) }
        self.credential = credential
        self.customHeaders = customHeaders
    }
}

extension ServerSecrets: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    public var description: String { "ServerSecrets(redacted)" }
    public var debugDescription: String { description }
    public var customMirror: Mirror { Mirror(self, children: [:]) }
}
