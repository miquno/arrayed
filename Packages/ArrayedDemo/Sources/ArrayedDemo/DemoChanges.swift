import Foundation
import UnraidAPI

/// The folders of the notifications, in the words of the API.
enum DemoFolder: String, CaseIterable {
    case unread = "UNREAD"
    case archive = "ARCHIVE"
}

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
    /// The notifications that the user moved, by identifier.
    private var folders: [String: DemoFolder] = [:]

    /// Returns `false` for actions that the demo server does not know.
    func record(_ request: GraphQLRequest, in scenario: DemoScenario) -> Bool {
        let id = DemoFixtures.variables(of: request)?.id
        switch (request.operationName, id) {
        case ("ArrayedArchiveNotification", let id?): folders[id] = .archive
        case ("ArrayedUnarchiveNotification", let id?): folders[id] = .unread
        case ("ArrayedArchiveAllNotifications", _):
            for notification in allNotifications(of: scenario) {
                if let id = notification["id"] as? String { folders[id] = .archive }
            }
        default: return recordState(request)
        }
        return true
    }

    private func recordState(_ request: GraphQLRequest) -> Bool {
        guard let result = Self.results[request.operationName], let id = DemoFixtures.variables(of: request)?.id else {
            return false
        }
        fields[id] = result
        return true
    }

    /// The answer after notifications were moved. `nil` while none was.
    func notifications(in folder: DemoFolder, of scenario: DemoScenario) -> Data? {
        guard !folders.isEmpty else { return nil }
        var lists: [DemoFolder: [[String: Any]]] = [:]
        for original in DemoFolder.allCases {
            for notification in Self.notifications(in: original, of: scenario) {
                let id = notification["id"] as? String
                lists[id.flatMap { folders[$0] } ?? original, default: []].append(notification)
            }
        }
        func timestamp(_ notification: [String: Any]) -> String { notification["timestamp"] as? String ?? "" }
        func counts(_ folder: DemoFolder) -> [String: Int] {
            let list = lists[folder] ?? []
            func count(_ importance: String) -> Int { list.count { $0["importance"] as? String == importance } }
            return ["info": count("INFO"), "warning": count("WARNING"), "alert": count("ALERT"), "total": list.count]
        }
        let content: [String: Any] = [
            "overview": ["unread": counts(.unread), "archive": counts(.archive)],
            "list": (lists[folder] ?? []).sorted { timestamp($0) > timestamp($1) },
        ]
        return try? JSONSerialization.data(withJSONObject: ["data": ["notifications": content]])
    }

    private func allNotifications(of scenario: DemoScenario) -> [[String: Any]] {
        DemoFolder.allCases.flatMap { Self.notifications(in: $0, of: scenario) }
    }

    private static func notifications(in folder: DemoFolder, of scenario: DemoScenario) -> [[String: Any]] {
        let fixture = DemoFixtures.response(for: "ArrayedNotifications" + folder.rawValue, in: scenario)
        let root = fixture.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any]
        let content = (root?["data"] as? [String: Any])?["notifications"] as? [String: Any]
        return content?["list"] as? [[String: Any]] ?? []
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
