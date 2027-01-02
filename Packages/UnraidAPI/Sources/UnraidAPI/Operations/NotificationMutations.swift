import Foundation

/// Moves one unread notification to the archive.
///
/// Needs `NOTIFICATIONS:UPDATE_ANY`.
public struct ArchiveNotificationMutation: MutationOperation {
    public typealias Response = ActionResponse

    public static let operationName = "ArrayedArchiveNotification"
    public static let document =
        "mutation ArrayedArchiveNotification($id: PrefixedID!) { archiveNotification(id: $id) { id } }"

    public let variables: IdentifierVariables

    public init(id: ServerText) {
        variables = IdentifierVariables(id)
    }

    public var confirmation: ConfirmationSummary {
        ConfirmationSummary(
            title: "Archive Notification?",
            message: "You can move it back from the archive.",
            confirmButton: "Archive",
            impact: .reversible
        )
    }
}

/// Moves one archived notification back to the unread ones.
///
/// Needs `NOTIFICATIONS:UPDATE_ANY`.
public struct UnarchiveNotificationMutation: MutationOperation {
    public typealias Response = ActionResponse

    public static let operationName = "ArrayedUnarchiveNotification"
    public static let document =
        "mutation ArrayedUnarchiveNotification($id: PrefixedID!) { unreadNotification(id: $id) { id } }"

    public let variables: IdentifierVariables

    public init(id: ServerText) {
        variables = IdentifierVariables(id)
    }

    public var confirmation: ConfirmationSummary {
        ConfirmationSummary(
            title: "Mark as Unread?",
            message: "The notification moves back to the unread ones.",
            confirmButton: "Mark as Unread",
            impact: .reversible
        )
    }
}

/// Moves all unread notifications to the archive.
///
/// Needs `NOTIFICATIONS:UPDATE_ANY`.
public struct ArchiveAllNotificationsMutation: MutationOperation {
    public typealias Response = ActionResponse

    public static let operationName = "ArrayedArchiveAllNotifications"
    public static let document = "mutation ArrayedArchiveAllNotifications { archiveAll { unread { total } } }"

    public var variables: NoVariables { NoVariables() }

    public init() {}

    public var confirmation: ConfirmationSummary {
        ConfirmationSummary(
            title: "Archive All Notifications?",
            message: "All unread notifications move to the archive, including ones that are not shown here.",
            confirmButton: "Archive All",
            impact: .disruptive
        )
    }
}
