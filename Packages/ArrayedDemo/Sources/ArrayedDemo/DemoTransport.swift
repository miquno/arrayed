import Foundation
import UnraidAPI

/// What the demo server pretends to be.
public enum DemoScenario: String, Sendable, CaseIterable {
    /// A healthy home server with one warning and a running parity check. Used by demo mode.
    case standard
    /// A new server: stopped array, no containers, virtual machines, or notifications.
    case empty
    /// Problems and odd data: failed disks, very long names, markup in names, and values Arrayed does not know.
    case unusual
}

/// The offline demo server.
///
/// Answers queries from synthetic fixtures bundled with the app, through the same ``UnraidTransport``
/// protocol as a real server, so the whole app runs in demo mode without a network. It never opens a
/// connection and refuses every mutation.
public struct DemoTransport: UnraidTransport {
    private let scenario: DemoScenario

    public init(scenario: DemoScenario = .standard) {
        self.scenario = scenario
    }

    public func send(_ request: GraphQLRequest) async throws(UnraidAPIError) -> TransportResponse {
        guard request.kind == .query else {
            throw .unsupportedOperation
        }
        guard let body = DemoFixtures.response(for: DemoFixtures.name(for: request), in: scenario) else {
            throw .unsupportedOperation
        }
        return TransportResponse(statusCode: 200, body: body)
    }
}

/// Synthetic responses: one JSON file per operation name in `Fixtures/`, with variants in a folder per scenario.
enum DemoFixtures {
    private struct Body: Decodable {
        struct Variables: Decodable {
            let type: String?
        }

        let variables: Variables
    }

    /// The operation name, followed by the `type` variable for queries that have one (`ArrayedNotificationsUNREAD`).
    static func name(for request: GraphQLRequest) -> String {
        let type = try? JSONDecoder().decode(Body.self, from: request.body).variables.type
        return request.operationName + (type ?? "")
    }

    /// Scenarios without their own file for an operation share the standard one.
    static func response(for name: String, in scenario: DemoScenario = .standard) -> Data? {
        guard name.allSatisfy({ $0.isLetter || $0.isNumber }) else { return nil }
        let folders = scenario == .standard ? ["Fixtures"] : ["Fixtures/\(scenario.rawValue)", "Fixtures"]
        for folder in folders {
            if let url = Bundle.module.url(forResource: name, withExtension: "json", subdirectory: folder) {
                return try? Data(contentsOf: url)
            }
        }
        return nil
    }
}
