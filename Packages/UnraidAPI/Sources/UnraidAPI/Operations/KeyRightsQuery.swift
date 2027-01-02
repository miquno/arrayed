/// Reads what the API key may change, so that the app can explain a missing permission before the user tries.
///
/// Needs `ME:READ_ANY`, which every role includes. Without it the rights stay unknown, and the server decides.
public struct KeyRightsQuery: QueryOperation {
    public static let operationName = "ArrayedKeyRights"
    public static let document = "query ArrayedKeyRights { me { roles permissions { resource actions } } }"

    public var variables: NoVariables { NoVariables() }

    public init() {}

    /// What the actions of the app change.
    public enum Resource: String, UnknownCaseDecodable {
        case docker = "DOCKER"
        case virtualMachines = "VMS"
        case notifications = "NOTIFICATIONS"
        case unknown
    }

    private enum Role: String, UnknownCaseDecodable {
        case admin = "ADMIN"
        case connect = "CONNECT"
        case viewer = "VIEWER"
        case guest = "GUEST"
        case unknown
    }

    private enum Action: String, UnknownCaseDecodable {
        case updateAny = "UPDATE_ANY"
        case unknown
    }

    private struct Permission: Decodable, Sendable {
        let resource: Resource
        let actions: BoundedList<Action>
    }

    public struct Response: Decodable, Sendable, Equatable, RedactedModel {
        private let isAdmin: Bool
        private let hasUnknownRole: Bool
        private let changeable: Set<Resource>

        private enum Keys: String, CodingKey {
            case me, roles, permissions
        }

        public init(from decoder: any Decoder) throws {
            let root = try decoder.container(keyedBy: Keys.self)
            let key = try root.nestedContainer(keyedBy: Keys.self, forKey: .me)
            let roles = try key.decodeList(of: Role.self, forKey: .roles)
            let permissions =
                try key.decodeIfPresent(BoundedList<Permission>.self, forKey: .permissions)?.elements ?? []
            isAdmin = roles.contains(.admin)
            hasUnknownRole = roles.contains(.unknown)
            changeable = Set(permissions.filter { $0.actions.contains(.updateAny) }.map(\.resource))
        }

        /// Whether the key may change `resource`. `nil` if the key has a role that Arrayed does not know.
        public func allowsChanges(to resource: Resource) -> Bool? {
            if isAdmin || changeable.contains(resource) { return true }
            return hasUnknownRole ? nil : false
        }
    }
}
