import Foundation

/// The transport for real servers.
///
/// - Uses an ephemeral session: no cookies, no URL cache, no credential storage.
/// - Sends the API key only to the configured endpoint, in the `x-api-key` header.
/// - Rejects every redirect, so the key can never be carried to another origin.
/// - Stops reading as soon as the response grows beyond the request's size limit.
/// - Never retries.
public final class URLSessionTransport: UnraidTransport {
    private let endpoint: ServerEndpoint
    private let session: URLSession

    public convenience init(endpoint: ServerEndpoint) {
        self.init(endpoint: endpoint, configuration: Self.makeConfiguration())
    }

    package init(endpoint: ServerEndpoint, configuration: URLSessionConfiguration) {
        self.endpoint = endpoint
        self.session = URLSession(
            configuration: configuration,
            delegate: RedirectRejectingDelegate(),
            delegateQueue: nil
        )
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
            return TransportResponse(statusCode: http.statusCode, body: body)
        } catch {
            throw UnraidAPIError.from(error)
        }
    }
}

/// Refuses every HTTP redirect. A GraphQL POST has no reason to be redirected, and following one could
/// carry the API key to a different origin.
package final class RedirectRejectingDelegate: NSObject, URLSessionTaskDelegate, Sendable {
    package func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest
    ) async -> URLRequest? {
        nil
    }
}
