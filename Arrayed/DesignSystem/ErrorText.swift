import SwiftUI
import UnraidAPI

extension UnraidAPIError {
    /// Whether asking again cannot help until the user changes something in the app or on the server.
    var needsUserAction: Bool {
        switch self {
        case .unauthenticated, .permissionDenied, .invalidEndpoint, .redirectRejected, .operationKindMismatch,
            .unsupportedOperation:
            true
        case .network(let failure):
            switch failure {
            case .secureConnectionFailed, .serverCertificateUntrusted, .serverCertificateChanged, .plainHTTPBlocked:
                true
            case .timedOut, .cannotConnect, .notConnectedToInternet, .other:
                false
            }
        case .cancelled, .responseTooLarge, .httpStatus, .rateLimited, .graphQL, .missingData, .decoding,
            .limitExceeded:
            false
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .network(let failure):
            switch failure {
            case .notConnectedToInternet: "No Network Connection"
            case .secureConnectionFailed: "Secure Connection Failed"
            case .serverCertificateUntrusted: "Certificate Not Trusted"
            case .serverCertificateChanged: "Certificate Has Changed"
            case .plainHTTPBlocked: "Unencrypted HTTP Blocked"
            case .timedOut, .cannotConnect, .other: "Server Not Reachable"
            }
        case .unauthenticated: "API Key Not Accepted"
        case .permissionDenied: "No Permission"
        case .redirectRejected: "Server Redirects Elsewhere"
        case .rateLimited: "Too Many Requests"
        case .unsupportedOperation: "Not Available"
        case .invalidEndpoint: "Address Not Valid"
        case .graphQL: "Server Error"
        case .cancelled, .responseTooLarge, .httpStatus, .missingData, .decoding, .limitExceeded,
            .operationKindMismatch:
            "Unexpected Answer"
        }
    }

    var advice: LocalizedStringKey {
        switch self {
        case .network(let failure):
            switch failure {
            case .notConnectedToInternet: "Check the network connection of your device."
            case .secureConnectionFailed: "The encrypted connection could not be set up."
            case .serverCertificateUntrusted:
                "Your device does not trust the certificate of this server. Edit the server to check it."
            case .serverCertificateChanged:
                "This is not the certificate you trusted. Someone may be intercepting the connection. Edit the server to check the new one."
            case .plainHTTPBlocked: "iOS allows unencrypted HTTP only on the local network."
            case .timedOut, .cannotConnect, .other:
                "Check that the server is turned on and that you are on your home network or connected to your VPN."
            }
        case .unauthenticated: "The key may have been revoked. Edit the server to enter a new one."
        case .permissionDenied: "The API key does not allow this."
        case .redirectRejected: "Arrayed does not follow redirects, so your key stays with your server."
        case .rateLimited: "The server asked Arrayed to slow down. Wait a moment."
        case .unsupportedOperation: "This server does not support it."
        case .invalidEndpoint: "Edit the server to correct its address."
        case .graphQL: "The server reported an error."
        case .cancelled, .responseTooLarge, .httpStatus, .missingData, .decoding, .limitExceeded,
            .operationKindMismatch:
            "Arrayed could not read the answer of the server."
        }
    }
}
