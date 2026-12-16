import Foundation
import os

@testable import UnraidAPI

/// Intercepts every request of a session configured with ``MockURLProtocol/configuration()``.
///
/// Requests are answered only by the registered handler. Without one, the request fails and is
/// recorded, so a test can never reach a real network.
final class MockURLProtocol: URLProtocol {
    struct Stub: Sendable {
        var statusCode: Int = 200
        var headers: [String: String] = ["Content-Type": "application/json"]
        var body: Data = Data()
    }

    private struct State {
        var handler: (@Sendable (URLRequest) -> Stub)?
        var requests: [URLRequest] = []
        var unexpectedRequests = 0
    }

    private static let state = OSAllocatedUnfairLock(initialState: State())

    static func configuration() -> URLSessionConfiguration {
        let configuration = URLSessionTransport.makeConfiguration()
        configuration.protocolClasses = [MockURLProtocol.self]
        return configuration
    }

    static func reset(handler: (@Sendable (URLRequest) -> Stub)?) {
        state.withLock { $0 = State(handler: handler) }
    }

    static var recordedRequests: [URLRequest] { state.withLock { $0.requests } }
    static var unexpectedRequests: Int { state.withLock { $0.unexpectedRequests } }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        var mutableRequest = request
        if mutableRequest.httpBody == nil, let stream = mutableRequest.httpBodyStream {
            mutableRequest.httpBody = Self.readAll(stream)
        }
        let captured = mutableRequest
        let handler = Self.state.withLock { state -> (@Sendable (URLRequest) -> Stub)? in
            state.requests.append(captured)
            if state.handler == nil { state.unexpectedRequests += 1 }
            return state.handler
        }
        guard let handler, let url = request.url else {
            client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
            return
        }
        let stub = handler(captured)
        let response = HTTPURLResponse(
            url: url,
            statusCode: stub.statusCode,
            httpVersion: "HTTP/1.1",
            headerFields: stub.headers
        )
        if let response {
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        }
        client?.urlProtocol(self, didLoad: stub.body)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}

    private static func readAll(_ stream: InputStream) -> Data {
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while stream.hasBytesAvailable {
            let read = stream.read(&buffer, maxLength: buffer.count)
            if read <= 0 { break }
            data.append(buffer, count: read)
        }
        return data
    }
}
