import SwiftUI
import UnraidAPI

/// Why a connection test failed, in terms the user can act on.
enum SetupFailure: Equatable {
    /// What the user can do next.
    enum Action {
        case tryAgain
        case edit
        case keyGuide
        case headers
        case checkCertificate(CertificateFingerprint)
        case close
    }

    case unreachable
    case noConnection
    case certificateNotTrusted
    case certificateChanged(CertificateFingerprint)
    case secureConnectionFailed
    case plainHTTPBlocked
    case keyNotAccepted
    case permissionMissing
    case redirected
    case versionTooOld
    case tooManyRequests
    case unexpectedAnswer

    init(_ failure: ConnectionFailure) {
        switch failure {
        case .unreachable(.notConnectedToInternet): self = .noConnection
        case .unreachable, .cancelled: self = .unreachable
        case .tlsProblem(.serverCertificateUntrusted), .tlsProblem(.serverCertificateChanged):
            self = .certificateNotTrusted
        case .tlsProblem(.plainHTTPBlocked): self = .plainHTTPBlocked
        case .tlsProblem: self = .secureConnectionFailed
        case .unauthenticated: self = .keyNotAccepted
        case .infoPermissionMissing: self = .permissionMissing
        case .rateLimited: self = .tooManyRequests
        case .unexpectedResponse(.redirectRejected): self = .redirected
        case .unexpectedResponse: self = .unexpectedAnswer
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .unreachable: "Server Not Reachable"
        case .noConnection: "No Network Connection"
        case .certificateNotTrusted: "Certificate Not Trusted"
        case .certificateChanged: "Certificate Has Changed"
        case .secureConnectionFailed: "Secure Connection Failed"
        case .plainHTTPBlocked: "Unencrypted HTTP Blocked"
        case .keyNotAccepted: "API Key Not Accepted"
        case .permissionMissing: "Permission Missing"
        case .redirected: "Server Redirects Elsewhere"
        case .versionTooOld: "Unraid Version Too Old"
        case .tooManyRequests: "Too Many Requests"
        case .unexpectedAnswer: "Unexpected Answer"
        }
    }

    var text: LocalizedStringKey {
        switch self {
        case .unreachable: "No answer from this address."
        case .noConnection: "Your device is not connected to a network."
        case .certificateNotTrusted:
            "Your device does not trust the certificate of this server. Arrayed has sent nothing."
        case .certificateChanged:
            "This is not the certificate you trusted. Someone may be intercepting the connection. Arrayed has sent nothing."
        case .secureConnectionFailed: "The encrypted connection could not be set up. Arrayed has sent nothing."
        case .plainHTTPBlocked: "iOS allows unencrypted HTTP only on the local network. Arrayed has sent nothing."
        case .keyNotAccepted: "The server answered but rejected the key."
        case .permissionMissing: "The key is valid but may not read basic information about the server."
        case .redirected: "Arrayed does not follow redirects, so your key stays with your server."
        case .versionTooOld: "Arrayed needs Unraid 7.2 or later with API 4.25.3 or later."
        case .tooManyRequests: "The server asked Arrayed to slow down."
        case .unexpectedAnswer: "Something answered, but not like the Unraid API."
        }
    }

    var checks: [LocalizedStringKey] {
        switch self {
        case .unreachable:
            [
                "Is the server turned on?",
                "Are the address and port correct?",
                "Are you on your home network or connected to your VPN?",
                "Is Arrayed allowed to use the local network in iOS Settings?",
            ]
        case .noConnection: ["Is Wi-Fi or mobile data turned on?"]
        case .certificateNotTrusted:
            [
                "Is the certificate self-signed? On the local network you can allow that and check its fingerprint.",
                "Does the address match the name in the certificate?",
                "Has the certificate expired?",
            ]
        case .certificateChanged:
            [
                "Did you renew the certificate or reinstall the server?",
                "Does the new fingerprint match the one on your server?",
                "Does the server have a trusted certificate now? Then turn off Self-Signed Certificate.",
            ]
        case .secureConnectionFailed:
            ["Does the server use HTTPS on this port?", "Does the server support TLS 1.2 or later?"]
        case .plainHTTPBlocked: ["Use the IP address of your server, a name ending in .local, or HTTPS."]
        case .keyNotAccepted: ["Did you copy the whole key?", "Was the key revoked on the server?"]
        case .permissionMissing: ["Give the key the role VIEWER or the permission INFO:READ_ANY."]
        case .redirected:
            [
                "Does a reverse proxy show a sign-in page? Then add its headers.",
                "Does the server redirect HTTP to HTTPS? Then use the https address.",
            ]
        case .versionTooOld: ["Update Unraid in the web interface, then test again."]
        case .tooManyRequests: ["Wait a minute, then test again."]
        case .unexpectedAnswer:
            [
                "Is this the address of your Unraid server?",
                "Does a reverse proxy show a sign-in page? Then add its headers.",
            ]
        }
    }

    var mainAction: (title: LocalizedStringKey, action: Action) {
        switch self {
        case .unreachable, .noConnection, .secureConnectionFailed, .versionTooOld, .tooManyRequests,
            .permissionMissing:
            ("Try Again", .tryAgain)
        case .certificateChanged: ("Stay Disconnected", .close)
        case .certificateNotTrusted: ("Edit Server", .edit)
        case .keyNotAccepted: ("Edit API Key", .edit)
        case .plainHTTPBlocked, .redirected, .unexpectedAnswer: ("Edit Address", .edit)
        }
    }

    var secondAction: (title: LocalizedStringKey, action: Action) {
        switch self {
        case .unreachable, .noConnection, .secureConnectionFailed: ("Edit Address", .edit)
        case .certificateChanged(let fingerprint): ("Check New Certificate", .checkCertificate(fingerprint))
        case .keyNotAccepted, .permissionMissing: ("How to Create a Key", .keyGuide)
        case .redirected, .unexpectedAnswer: ("Custom Headers", .headers)
        case .certificateNotTrusted, .plainHTTPBlocked, .versionTooOld, .tooManyRequests: ("Cancel", .close)
        }
    }
}
