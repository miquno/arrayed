import Foundation
import Network
import Security
import os

@testable import UnraidAPI

/// A self-signed certificate made only for these tests. Its private key is public and protects nothing.
struct TestCertificate: Sendable {
    /// As printed by `openssl x509 -fingerprint -sha256`.
    let fingerprint: String
    fileprivate let pkcs12: String

    static let first = TestCertificate(
        fingerprint:
            "1B:00:3B:BB:7F:55:AB:A0:43:14:DD:6E:DD:9B:C7:26:D0:09:4C:86:05:07:AA:7B:0A:DD:9B:21:B3:FE:C1:5E",
        pkcs12: """
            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
            waQECIJIIL9DhrDiAgIIAA==
            """
    )

    static let second = TestCertificate(
        fingerprint:
            "B3:6E:77:89:9D:19:9A:2A:2B:9A:5B:7D:CE:45:9C:2B:D0:C3:05:6E:3F:51:C0:5E:7F:C6:AD:BC:7C:04:D9:40",
        pkcs12: """
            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
            kRYECOtGxjhH5tZNAgIIAA==
            """
    )

    fileprivate func identity() throws -> sec_identity_t {
        guard let data = Data(base64Encoded: pkcs12, options: .ignoreUnknownCharacters) else {
            throw LoopbackError.badIdentity
        }
        var options: [String: Any] = [kSecImportExportPassphrase as String: "test-only"]
        #if os(macOS)
            // Never touch the keychain of the person running the tests.
            options[kSecImportToMemoryOnly as String] = true
        #endif
        var items: CFArray?
        guard SecPKCS12Import(data as CFData, options as CFDictionary, &items) == errSecSuccess,
            let first = (items as? [[String: Any]])?.first,
            let identity = first[kSecImportItemIdentity as String]
        else {
            throw LoopbackError.badIdentity
        }
        guard let result = sec_identity_create(identity as! SecIdentity) else { throw LoopbackError.badIdentity }
        return result
    }
}

enum LoopbackError: Error { case badIdentity, didNotStart }

/// An HTTPS server on the loopback interface that answers every request with a versions response.
///
/// Certificate checks happen in the TLS stack, below `URLProtocol`, so they need a real handshake.
final class LoopbackTLSServer: Sendable {
    private let listener: NWListener
    private let received = OSAllocatedUnfairLock(initialState: Data())
    let port: UInt16

    /// Everything clients sent after a completed handshake.
    var receivedText: String { String(decoding: received.withLock { $0 }, as: UTF8.self) }

    init(certificate: TestCertificate) async throws {
        let tls = NWProtocolTLS.Options()
        sec_protocol_options_set_local_identity(tls.securityProtocolOptions, try certificate.identity())
        let parameters = NWParameters(tls: tls)
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        let listener = try NWListener(using: parameters)
        self.listener = listener

        let received = received
        listener.newConnectionHandler = { connection in
            connection.start(queue: .global())
            Self.receive(on: connection, into: received)
        }
        let states = AsyncStream<NWListener.State> { continuation in
            listener.stateUpdateHandler = { continuation.yield($0) }
        }
        listener.start(queue: .global())
        for await state in states {
            if case .ready = state { break }
            if case .failed = state { throw LoopbackError.didNotStart }
        }
        guard let port = listener.port?.rawValue else { throw LoopbackError.didNotStart }
        self.port = port
    }

    deinit { listener.cancel() }

    private static func receive(on connection: NWConnection, into received: OSAllocatedUnfairLock<Data>) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { data, _, isComplete, error in
            if let data {
                received.withLock { $0.append(data) }
                // The body ends the request; its last field is the empty variables object.
                if String(decoding: data, as: UTF8.self).hasSuffix("}") {
                    let body = Fixture.versionsResponse
                    let head = "HTTP/1.1 200 OK\r\nContent-Length: \(body.count)\r\nConnection: close\r\n\r\n"
                    connection.send(
                        content: Data(head.utf8) + body,
                        completion: .contentProcessed { _ in connection.cancel() }
                    )
                    return
                }
            }
            if isComplete || error != nil {
                connection.cancel()
            } else {
                receive(on: connection, into: received)
            }
        }
    }
}
