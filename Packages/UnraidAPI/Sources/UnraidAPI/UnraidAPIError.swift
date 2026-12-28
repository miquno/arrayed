import Foundation

/// Every failure the client reports.
///
/// Cases carry no URLs, host names, credentials, server text, or response bodies, so an error can be
/// shown, logged, or attached to a report without leaking details about the user's server.
public enum UnraidAPIError: Error, Sendable, Equatable {
    /// The configured server address is not acceptable (see ``EndpointProblem``).
    case invalidEndpoint(EndpointProblem)
    /// The request did not reach the server or no complete response arrived.
    case network(NetworkFailure)
    /// The request was cancelled.
    case cancelled
    /// The server answered with a redirect. Redirects are never followed.
    case redirectRejected
    /// The response exceeded ``ResponseLimits/maxResponseBytes``.
    case responseTooLarge
    /// The server answered with an unexpected HTTP status code.
    case httpStatus(Int)
    /// The API key was missing, wrong, or revoked.
    case unauthenticated
    /// The API key lacks the permission this operation needs.
    case permissionDenied
    /// The server asked the client to slow down.
    case rateLimited
    /// The server reported GraphQL errors that have no more specific case.
    case graphQL
    /// The response had neither data nor errors.
    case missingData
    /// The response did not match the expected shape.
    case decoding
    /// A list in the response exceeded ``ResponseLimits/maxListCount``.
    case limitExceeded
    /// An operation's document does not match its declared kind (query or mutation).
    case operationKindMismatch
    /// The transport does not support this operation (for example, mutations in demo mode).
    case unsupportedOperation

    /// Problems with a configured server address.
    public enum EndpointProblem: Sendable, Equatable {
        case missingHost
        case unsupportedScheme
        case plainHTTPNotAcknowledged
        case containsCredentials
        case containsQueryOrFragment
        /// Too many custom headers, or two with the same name.
        case invalidCustomHeaders
    }

    /// Network failures, reduced to what the user can act on.
    public enum NetworkFailure: Sendable, Equatable {
        case timedOut
        case cannotConnect
        case notConnectedToInternet
        case secureConnectionFailed
        /// The system does not trust the certificate, and none is pinned.
        case serverCertificateUntrusted
        /// The certificate is not the one the user pinned.
        case serverCertificateChanged
        /// The system blocked plain HTTP, which works only on the local network.
        case plainHTTPBlocked
        case other
    }

    /// A stable, data-free identifier for logs.
    public var logCode: String {
        switch self {
        case .invalidEndpoint: "invalid_endpoint"
        case .network(let failure): "network_\(failure)"
        case .cancelled: "cancelled"
        case .redirectRejected: "redirect_rejected"
        case .responseTooLarge: "response_too_large"
        case .httpStatus(let code): "http_status_\(code)"
        case .unauthenticated: "unauthenticated"
        case .permissionDenied: "permission_denied"
        case .rateLimited: "rate_limited"
        case .graphQL: "graphql_error"
        case .missingData: "missing_data"
        case .decoding: "decoding"
        case .limitExceeded: "limit_exceeded"
        case .operationKindMismatch: "operation_kind_mismatch"
        case .unsupportedOperation: "unsupported_operation"
        }
    }
}

extension UnraidAPIError: CustomStringConvertible, CustomDebugStringConvertible {
    public var description: String { "UnraidAPIError.\(logCode)" }
    public var debugDescription: String { description }
}

extension UnraidAPIError {
    /// Maps any error from the URL loading system to a data-free case.
    ///
    /// `URLError` values carry the failing URL in their user info; this mapping drops it.
    static func from(_ error: any Error) -> UnraidAPIError {
        if let apiError = error as? UnraidAPIError {
            return apiError
        }
        if error is CancellationError {
            return .cancelled
        }
        guard let urlError = error as? URLError else {
            return .network(.other)
        }
        switch urlError.code {
        case .cancelled:
            return .cancelled
        case .timedOut:
            return .network(.timedOut)
        case .cannotConnectToHost, .cannotFindHost, .dnsLookupFailed, .networkConnectionLost:
            return .network(.cannotConnect)
        case .notConnectedToInternet, .internationalRoamingOff, .dataNotAllowed:
            return .network(.notConnectedToInternet)
        case .secureConnectionFailed, .clientCertificateRejected, .clientCertificateRequired:
            return .network(.secureConnectionFailed)
        case .serverCertificateUntrusted, .serverCertificateHasBadDate, .serverCertificateHasUnknownRoot,
            .serverCertificateNotYetValid:
            return .network(.serverCertificateUntrusted)
        case .appTransportSecurityRequiresSecureConnection:
            return .network(.plainHTTPBlocked)
        case .httpTooManyRedirects, .redirectToNonExistentLocation:
            return .redirectRejected
        case .dataLengthExceedsMaximum:
            return .responseTooLarge
        default:
            return .network(.other)
        }
    }
}
