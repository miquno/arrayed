import Foundation
import os

/// The transport for real servers.
///
/// - Uses an ephemeral session: no cookies, no URL cache, no credential storage.
/// - Sends the API key, in the `x-api-key` header, and the custom headers only to the configured endpoint.
/// - Accepts only certificates the system trusts, or exactly the pinned one (see ``ServerSessionDelegate``).
/// - Rejects every redirect, so the key can never be carried to another origin.
/// - Stops reading as soon as the response grows beyond the request's size limit.
/// - Never retries.
public final class URLSessionTransport: UnraidTransport {
    private let endpoint: ServerEndpoint
    private let session: URLSession
    private let delegate: ServerSessionDelegate

    /// The certificate the server presented when the last connection was refused because of it.
    ///
    /// Shown to the user, who decides whether to pin it. `nil` if the certificate was not the problem.
    public var rejectedCertificate: CertificateFingerprint? { rejected.withLock { $0 } }
    private let rejected = OSAllocatedUnfairLock<CertificateFingerprint?>(initialState: nil)

    public convenience init(endpoint: ServerEndpoint) {
        self.init(endpoint: endpoint, configuration: Self.makeConfiguration())
    }

    package init(endpoint: ServerEndpoint, configuration: URLSessionConfiguration) {
        self.endpoint = endpoint
        delegate = ServerSessionDelegate(pin: endpoint.pin)
        session = URLSession(configuration: configuration, delegate: delegate, delegateQueue: nil)
    }

    deinit {
        session.invalidateAndCancel()
    }

    /// The session configuration for API traffic.
    package static func makeConfiguration() -> URLSessionConfiguration {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.httpCookieAcceptPolicy = .never
        configuration.httpShouldSetCookies = false
        configuration.urlCache = nil
        configuration.urlCredentialStorage = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        configuration.timeoutIntervalForRequest = 20
        configuration.timeoutIntervalForResource = 60
        configuration.waitsForConnectivity = false
        configuration.tlsMinimumSupportedProtocolVersion = .TLSv12
        return configuration
    }

    public func send(_ request: GraphQLRequest) async throws(UnraidAPIError) -> TransportResponse {
        var urlRequest = URLRequest(url: endpoint.graphQLURL)
        urlRequest.httpMethod = "POST"
        urlRequest.httpBody = request.body
        urlRequest.httpShouldHandleCookies = false
        urlRequest.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        if request.kind == .mutation {
            // The server answers when the action is done. Restarting a container can take more than 20 seconds.
            urlRequest.timeoutInterval = 60
        }
        for header in endpoint.customHeaders {
            urlRequest.setValue(header.value, forHTTPHeaderField: header.name)
        }
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue("application/graphql-response+json, application/json", forHTTPHeaderField: "Accept")
        urlRequest.setValue(endpoint.credential.value, forHTTPHeaderField: "x-api-key")

        do {
            let (bytes, response) = try await session.bytes(for: urlRequest)
            guard let http = response as? HTTPURLResponse else {
                bytes.task.cancel()
                throw UnraidAPIError.network(.other)
            }
            if (300..<400).contains(http.statusCode) {
                bytes.task.cancel()
                throw UnraidAPIError.redirectRejected
            }
            let limit = request.maxResponseBytes
            if http.expectedContentLength > Int64(limit) {
                bytes.task.cancel()
                throw UnraidAPIError.responseTooLarge
            }
            var body = Data()
            body.reserveCapacity(min(limit, max(Int(http.expectedContentLength), 16 * 1024)))
            for try await byte in bytes {
                guard body.count < limit else {
                    bytes.task.cancel()
                    throw UnraidAPIError.responseTooLarge
                }
                body.append(byte)
            }
            rejected.withLock { $0 = nil }
            return TransportResponse(statusCode: http.statusCode, body: body)
        } catch {
            throw resolve(error)
        }
    }

    /// Records a refused certificate and tells a refused pin apart from a cancelled request.
    private func resolve(_ error: any Error) -> UnraidAPIError {
        var apiError = UnraidAPIError.from(error)
        if apiError == .cancelled, delegate.hasPinMismatch, !Task.isCancelled {
            apiError = .network(.serverCertificateChanged)
        }
        let isRefused =
            apiError == .network(.serverCertificateChanged) || apiError == .network(.serverCertificateUntrusted)
        let certificate = isRefused ? delegate.presentedCertificate : nil
        rejected.withLock { $0 = certificate }
        return apiError
    }
}
