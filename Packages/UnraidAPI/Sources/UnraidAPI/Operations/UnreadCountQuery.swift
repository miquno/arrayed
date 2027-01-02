/// Reads only how many notifications are unread. Much cheaper for the server than ``NotificationsQuery``, which makes
/// it read a file for each notification.
///
/// Needs `NOTIFICATIONS:READ_ANY`.
public struct UnreadCountQuery: QueryOperation {
    public static let operationName = "ArrayedUnreadCount"
    public static let document = "query ArrayedUnreadCount { notifications { overview { unread { total } } } }"

    public var variables: NoVariables { NoVariables() }

    public init() {}

    public struct Response: Decodable, Sendable, Equatable, RedactedModel {
        public let total: Int

        private enum Keys: String, CodingKey {
            case notifications, overview, unread, total
        }

        public init(from decoder: any Decoder) throws {
            let root = try decoder.container(keyedBy: Keys.self)
            let content = try root.nestedContainer(keyedBy: Keys.self, forKey: .notifications)
            let overview = try content.nestedContainer(keyedBy: Keys.self, forKey: .overview)
            total = try overview.nestedContainer(keyedBy: Keys.self, forKey: .unread).decode(Int.self, forKey: .total)
        }
    }
}
