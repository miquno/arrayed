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
/// connection. Actions change only what this demo server answers from then on.
public struct DemoTransport: UnraidTransport {
    private let scenario: DemoScenario
    private let changes = DemoChanges()

    public init(scenario: DemoScenario = .standard) {
        self.scenario = scenario
    }

    public func send(_ request: GraphQLRequest) async throws(UnraidAPIError) -> TransportResponse {
        switch request.kind {
        case .query:
            if let folder = DemoFixtures.folder(of: request),
                let body = await changes.notifications(in: folder, of: scenario)
            {
                return TransportResponse(statusCode: 200, body: body)
            }
            guard let fixture = DemoFixtures.response(for: DemoFixtures.name(for: request), in: scenario) else {
                throw .unsupportedOperation
            }
            return TransportResponse(statusCode: 200, body: await changes.applied(to: fixture))
        case .mutation:
            guard await changes.record(request, in: scenario) else { throw .unsupportedOperation }
            return TransportResponse(statusCode: 200, body: Data(#"{"data":{}}"#.utf8))
        }
    }
}

/// Synthetic responses: one JSON file per operation name in `Fixtures/`, with variants in a folder per scenario.
enum DemoFixtures {
    /// The variables that the demo server looks at.
    struct Variables: Decodable {
        let id: String?
        let type: String?
    }

    private struct Body: Decodable {
        let variables: Variables
    }

    /// The folder whose notifications, or whose count, the query asks for.
    static func folder(of request: GraphQLRequest) -> DemoFolder? {
        if request.operationName == UnreadCountQuery.operationName { return .unread }
        return variables(of: request)?.type.flatMap(DemoFolder.init)
    }

    static func variables(of request: GraphQLRequest) -> Variables? {
        try? JSONDecoder().decode(Body.self, from: request.body).variables
    }

    /// The operation name, followed by the `type` variable for queries that have one (`ArrayedNotificationsUNREAD`).
    static func name(for request: GraphQLRequest) -> String {
        request.operationName + (variables(of: request)?.type ?? "")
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
