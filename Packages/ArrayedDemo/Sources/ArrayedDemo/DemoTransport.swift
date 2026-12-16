import Foundation
import UnraidAPI

/// The offline demo server.
///
/// Answers queries from synthetic fixtures bundled with the app, through the same ``UnraidTransport``
/// protocol as a real server, so the whole app runs in demo mode without a network. It never opens a
/// connection and refuses every mutation.
public struct DemoTransport: UnraidTransport {
    public init() {}

    public func send(_ request: GraphQLRequest) async throws(UnraidAPIError) -> TransportResponse {
        guard request.kind == .query else {
            throw .unsupportedOperation
        }
        guard let body = DemoFixtures.response(for: request.operationName) else {
            throw .unsupportedOperation
        }
        return TransportResponse(statusCode: 200, body: body)
    }
}

/// Synthetic responses, one JSON file per operation name in `Fixtures/`.
enum DemoFixtures {
    static func response(for operationName: String) -> Data? {
        guard operationName.allSatisfy({ $0.isLetter || $0.isNumber }),
            let url = Bundle.module.url(forResource: operationName, withExtension: "json", subdirectory: "Fixtures")
        else {
            return nil
        }
        return try? Data(contentsOf: url)
    }
}
