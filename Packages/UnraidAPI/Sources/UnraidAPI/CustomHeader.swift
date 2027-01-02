import Foundation

/// A header that a reverse proxy in front of the server expects, such as an access token.
///
/// The value is a credential: it is redacted like ``APICredential``, and only the transport reads it.
public struct CustomHeader: Sendable, Equatable {
    public let name: String
    package let value: String

    /// Creates a header, or returns `nil` if the name or value cannot be sent, or if Arrayed or the system
    /// sets this header itself.
    public init?(name: String, value: String) {
        guard Self.isValidName(name), Self.isValidValue(value) else { return nil }
        self.name = name
        self.value = value
    }

    /// Whether Arrayed or the system sets this header itself, so it cannot be a custom one.
    public static func isReserved(_ name: String) -> Bool {
        reservedNames.contains(name.lowercased())
    }

    /// Headers that identify the request, carry the API key, or control the connection.
    private static let reservedNames: Set<String> = [
        "accept", "accept-encoding", "connection", "content-encoding", "content-length", "content-type", "cookie",
        "expect", "host", "keep-alive", "proxy-connection", "te", "trailer", "transfer-encoding", "upgrade",
        "x-api-key",
    ]

    private static func isValidName(_ name: String) -> Bool {
        let symbols = "!#$%&'*+-.^_`|~".unicodeScalars
        return !name.isEmpty && name.utf8.count <= 128
            && name.unicodeScalars.allSatisfy { scalar in
                switch scalar {
                case "a"..."z", "A"..."Z", "0"..."9": true
                default: symbols.contains(scalar)
                }
            }
            && !isReserved(name)
    }

    private static func isValidValue(_ value: String) -> Bool {
        !value.isEmpty && value.utf8.count <= 4096 && value.first != " " && value.last != " "
            && value.unicodeScalars.allSatisfy { $0.value >= 0x20 && $0.value <= 0x7E }
    }
}

extension CustomHeader: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    public var description: String { "CustomHeader(redacted)" }
    public var debugDescription: String { description }
    public var customMirror: Mirror { Mirror(self, children: [:]) }
}
