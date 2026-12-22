import Foundation

/// Whether an operation reads or changes server state.
public enum OperationKind: Sendable, Equatable {
    case query
    case mutation
}

/// One GraphQL request, ready to send.
///
/// Only ``UnraidClient`` creates requests, so a transport never sends a mutation that did not pass
/// through the confirmation flow.
public struct GraphQLRequest: Sendable {
    /// The operation name, used by the demo transport to pick a fixture.
    public let operationName: String
    /// Whether the request reads or changes server state.
    public let kind: OperationKind
    /// The encoded JSON body.
    public let body: Data
    /// The largest response body the transport may accept.
    public let maxResponseBytes: Int

    package init(operationName: String, kind: OperationKind, body: Data, maxResponseBytes: Int) {
        self.operationName = operationName
        self.kind = kind
        self.body = body
        self.maxResponseBytes = maxResponseBytes
    }
}

/// The raw answer to a ``GraphQLRequest``.
public struct TransportResponse: Sendable {
    public let statusCode: Int
    public let body: Data

    public init(statusCode: Int, body: Data) {
        self.statusCode = statusCode
        self.body = body
    }
}

extension TransportResponse: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    public var description: String { "TransportResponse(status: \(statusCode), bytes: \(body.count))" }
    public var debugDescription: String { description }
    public var customMirror: Mirror { Mirror(self, children: [:]) }
}

/// The single way Arrayed talks to a server.
///
/// ``URLSessionTransport`` talks to a real server; the demo server implements the same protocol
/// offline. Transports must never retry a request on their own.
public protocol UnraidTransport: Sendable {
    func send(_ request: GraphQLRequest) async throws(UnraidAPIError) -> TransportResponse
}
