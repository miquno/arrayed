import Foundation
import UnraidAPI

/// What the user changed on one demo server. It lives only in memory and goes away with the demo server.
actor DemoChanges {
    /// What an action changes in the object it names, in the words of the API.
    private static let results = [
        "ArrayedStartContainer": ["state": "RUNNING", "status": "Up 1 second"],
        "ArrayedStopContainer": ["state": "EXITED", "status": "Exited (0) 1 second ago"],
        "ArrayedRestartContainer": ["state": "RUNNING", "status": "Up 1 second"],
        "ArrayedStartMachine": ["state": "RUNNING"],
        "ArrayedShutDownMachine": ["state": "SHUTOFF"],
        "ArrayedRestartMachine": ["state": "RUNNING"],
        "ArrayedPauseMachine": ["state": "PAUSED"],
        "ArrayedResumeMachine": ["state": "RUNNING"],
        "ArrayedForceStopMachine": ["state": "SHUTOFF"],
    ]

    /// The changed fields by the identifier of their object.
    private var fields: [String: [String: String]] = [:]

    /// Returns `false` for actions that the demo server does not know.
    func record(_ request: GraphQLRequest) -> Bool {
        guard let result = Self.results[request.operationName], let id = DemoFixtures.variables(of: request)?.id else {
            return false
        }
        fields[id] = result
        return true
    }

    func applied(to fixture: Data) -> Data {
        guard !fields.isEmpty, let json = try? JSONSerialization.jsonObject(with: fixture) else { return fixture }
        return (try? JSONSerialization.data(withJSONObject: applied(to: json))) ?? fixture
    }

    private func applied(to json: Any) -> Any {
        if let list = json as? [Any] { return list.map { applied(to: $0) } }
        guard let object = json as? [String: Any] else { return json }
        let changed = (object["id"] as? String).flatMap { fields[$0] } ?? [:]
        return object.mapValues { applied(to: $0) }.merging(changed) { $1 }
    }
}
