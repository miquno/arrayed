import Foundation

/// Reads the notification counts and the latest 100 unread or archived notifications.
///
/// Needs `NOTIFICATIONS:READ_ANY`.
public struct NotificationsQuery: QueryOperation {
    public static let operationName = "ArrayedNotifications"
    public static let document = """
        query ArrayedNotifications($type: NotificationType!) {
          notifications {
            overview {
              unread { info warning alert total }
              archive { info warning alert total }
            }
            list(filter: { type: $type, offset: 0, limit: 100 }) {
              id title subject description importance timestamp
            }
          }
        }
        """

    public enum Folder: String, Encodable, Sendable, CaseIterable {
        case unread = "UNREAD"
        case archive = "ARCHIVE"
    }

    public struct Variables: Encodable, Sendable, Equatable {
        public let type: Folder
    }

    public let variables: Variables

    public init(folder: Folder) {
        variables = Variables(type: folder)
    }

    public struct Response: Decodable, Sendable, Equatable, RedactedModel {
        public let unread: Counts
        public let archive: Counts
        /// The latest notifications of the requested folder.
        public let notifications: [Notification]

        private enum Keys: String, CodingKey {
            case notifications, overview, unread, archive, list
        }

        public init(from decoder: any Decoder) throws {
            let root = try decoder.container(keyedBy: Keys.self)
            let content = try root.nestedContainer(keyedBy: Keys.self, forKey: .notifications)
            let overview = try content.nestedContainer(keyedBy: Keys.self, forKey: .overview)
            unread = try overview.decode(Counts.self, forKey: .unread)
            archive = try overview.decode(Counts.self, forKey: .archive)
            notifications = try content.decodeList(of: Notification.self, forKey: .list)
        }
    }

    public struct Counts: Decodable, Sendable, Equatable, RedactedModel {
        public let info: Int
        public let warning: Int
        public let alert: Int
        public let total: Int
    }

    public struct Notification: Decodable, Sendable, Equatable, Identifiable, RedactedModel {
        public enum Importance: String, UnknownCaseDecodable {
            case info = "INFO"
            case warning = "WARNING"
            case alert = "ALERT"
            case unknown
        }

        public let id: ServerText
        public let title: ServerText
        public let subject: ServerText
        public let text: ServerText
        public let importance: Importance
        public let date: Date?

        private enum Keys: String, CodingKey {
            case id, title, subject, description, importance, timestamp
        }

        public init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: Keys.self)
            id = try container.decode(ServerText.self, forKey: .id)
            title = try container.decode(ServerText.self, forKey: .title)
            subject = try container.decode(ServerText.self, forKey: .subject)
            text = try container.decode(ServerText.self, forKey: .description)
            importance = try container.decode(Importance.self, forKey: .importance)
            date = try container.decodeDate(forKey: .timestamp)
        }
    }
}
