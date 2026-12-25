import Foundation

/// An API key for one server.
///
/// The value never appears in `description`, `debugDescription`, or reflection, so it cannot reach
/// logs or reports by accident. Only the transport reads it.
public struct APICredential: Sendable, Equatable {
    package let value: String

    /// Creates a credential, or returns `nil` if the value is empty, too long, or contains characters
    /// that cannot appear in an HTTP header.
    public init?(_ value: String) {
        guard !value.isEmpty, value.utf8.count <= 512,
            value.unicodeScalars.allSatisfy({ $0.value >= 0x21 && $0.value <= 0x7E })
        else {
            return nil
        }
        self.value = value
    }
}

extension APICredential: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    public var description: String { "APICredential(redacted)" }
    public var debugDescription: String { description }
    public var customMirror: Mirror { Mirror(self, children: [:]) }
}

/// The address of one server's GraphQL endpoint and the credential to use with it.
public struct ServerEndpoint: Sendable, Equatable {
    /// How the connection is protected.
    public enum TransportSecurity: Sendable, Equatable {
        /// HTTPS with a certificate the system trusts. The default.
        case https
        /// HTTPS with exactly this certificate, after the user confirmed its fingerprint for this server.
        case pinnedCertificate(CertificateFingerprint)
        /// Plain HTTP, allowed only after the user explicitly acknowledged the warning for this server.
        case plainHTTPAcknowledged
    }

    package let graphQLURL: URL
    package let credential: APICredential
    package let customHeaders: [CustomHeader]
    let pin: CertificateFingerprint?

    /// The most custom headers one server can have.
    public static let maxCustomHeaders = 20

    /// Creates an endpoint from the server's base address.
    ///
    /// - Parameters:
    ///   - baseURL: The server's address, such as `https://tower.example`. A path prefix is kept for
    ///     servers behind a reverse proxy. User info, queries, and fragments are rejected.
    ///   - credential: The API key.
    ///   - security: `.https` unless the user pinned a certificate or opted in to plain HTTP for this server.
    ///   - customHeaders: Headers for a reverse proxy in front of the server. Names must be unique.
    public init(
        baseURL: URL,
        credential: APICredential,
        security: TransportSecurity = .https,
        customHeaders: [CustomHeader] = []
    ) throws(UnraidAPIError) {
        graphQLURL = try Self.graphQLURL(baseURL: baseURL, security: security)
        guard customHeaders.count <= Self.maxCustomHeaders,
            Set(customHeaders.map { $0.name.lowercased() }).count == customHeaders.count
        else {
            throw .invalidEndpoint(.invalidCustomHeaders)
        }
        self.credential = credential
        self.customHeaders = customHeaders
        if case .pinnedCertificate(let fingerprint) = security {
            pin = fingerprint
        } else {
            pin = nil
        }
    }

    /// Checks a server address without a credential, with the same rules as the initializer.
    public static func validate(baseURL: URL, security: TransportSecurity) throws(UnraidAPIError) {
        _ = try graphQLURL(baseURL: baseURL, security: security)
    }

    private static func graphQLURL(baseURL: URL, security: TransportSecurity) throws(UnraidAPIError) -> URL {
        guard var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false) else {
            throw .invalidEndpoint(.missingHost)
        }
        switch components.scheme?.lowercased() {
        case "https":
            break
        case "http":
            guard security == .plainHTTPAcknowledged else {
                throw .invalidEndpoint(.plainHTTPNotAcknowledged)
            }
        default:
            throw .invalidEndpoint(.unsupportedScheme)
        }
        guard let host = components.host, !host.isEmpty else {
            throw .invalidEndpoint(.missingHost)
        }
        guard components.user == nil, components.password == nil else {
            throw .invalidEndpoint(.containsCredentials)
        }
        guard components.query == nil, components.fragment == nil else {
            throw .invalidEndpoint(.containsQueryOrFragment)
        }
        var path = components.path
        while path.hasSuffix("/") {
            path.removeLast()
        }
        components.path = path + "/graphql"
        guard let url = components.url else {
            throw .invalidEndpoint(.missingHost)
        }
        return url
    }
}

extension ServerEndpoint: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    public var description: String { "ServerEndpoint(redacted)" }
    public var debugDescription: String { description }
    public var customMirror: Mirror { Mirror(self, children: [:]) }
}
