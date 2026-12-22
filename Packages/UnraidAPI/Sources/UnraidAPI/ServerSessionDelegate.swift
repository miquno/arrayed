import Foundation
import os

/// Decides which certificates and redirects a session accepts.
///
/// - Every HTTP redirect is refused. A GraphQL POST has no reason to be redirected, and following one could
///   carry the API key to a different origin.
/// - Without a pin, the system decides, including certificates the user trusts in the device settings.
/// - With a pin, exactly the pinned certificate is accepted, and nothing else, even if the system trusts it.
///
/// The decision is made during the TLS handshake, before the request and its API key are sent.
package final class ServerSessionDelegate: NSObject, URLSessionTaskDelegate, Sendable {
    private struct State {
        var presented: CertificateFingerprint?
        var pinMismatch = false
    }

    private let pin: CertificateFingerprint?
    private let state = OSAllocatedUnfairLock(initialState: State())

    package init(pin: CertificateFingerprint?) {
        self.pin = pin
    }

    /// The certificate from the most recent handshake.
    var presentedCertificate: CertificateFingerprint? { state.withLock { $0.presented } }
    /// Whether the most recent handshake was refused because of the pin.
    var hasPinMismatch: Bool { state.withLock { $0.pinMismatch } }

    package func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didReceive challenge: URLAuthenticationChallenge
    ) async -> (URLSession.AuthChallengeDisposition, URLCredential?) {
        guard challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust else {
            return (.performDefaultHandling, nil)
        }
        let trust = challenge.protectionSpace.serverTrust
        let presented = trust.flatMap(CertificateFingerprint.init(leafOf:))
        let isMismatch = pin != nil && presented != pin
        state.withLock { $0 = State(presented: presented, pinMismatch: isMismatch) }

        guard pin != nil else { return (.performDefaultHandling, nil) }
        guard !isMismatch, let trust else { return (.cancelAuthenticationChallenge, nil) }
        return (.useCredential, URLCredential(trust: trust))
    }

    package func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest
    ) async -> URLRequest? {
        nil
    }
}
