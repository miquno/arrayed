import CryptoKit
import Foundation
import Security

/// The SHA-256 fingerprint of a server's TLS certificate.
///
/// It identifies a server, so `description` is redacted. Show ``text`` only where the user compares it.
public struct CertificateFingerprint: Sendable, Hashable {
    private let bytes: [UInt8]

    /// Parses 64 hexadecimal digits, with or without colons between the bytes.
    public init?(_ text: String) {
        let digits = text.filter { $0 != ":" }
        guard digits.utf8.count == 64 else { return nil }
        var bytes: [UInt8] = []
        var rest = digits[...]
        while !rest.isEmpty {
            let pair = rest.prefix(2)
            guard pair.allSatisfy(\.isHexDigit), let byte = UInt8(pair, radix: 16) else { return nil }
            bytes.append(byte)
            rest = rest.dropFirst(2)
        }
        guard bytes.count == SHA256.byteCount else { return nil }
        self.bytes = bytes
    }

    /// The fingerprint of the certificate the server itself presented, not of its issuers.
    init?(leafOf trust: SecTrust) {
        guard let chain = SecTrustCopyCertificateChain(trust) as? [SecCertificate], let leaf = chain.first else {
            return nil
        }
        bytes = Array(SHA256.hash(data: SecCertificateCopyData(leaf) as Data))
    }

    /// Uppercase hexadecimal bytes separated by colons, as certificate tools show them.
    public var text: String {
        bytes.map { byte in
            let hex = String(byte, radix: 16, uppercase: true)
            return hex.count == 1 ? "0" + hex : hex
        }
        .joined(separator: ":")
    }
}

extension CertificateFingerprint: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    public var description: String { "CertificateFingerprint(redacted)" }
    public var debugDescription: String { description }
    public var customMirror: Mirror { Mirror(self, children: [:]) }
}
