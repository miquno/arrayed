import SwiftUI
import UnraidAPI

/// The notifications of the open server, unread or archived.
struct NotificationsView: View {
    static let permission = "NOTIFICATIONS:UPDATE_ANY"

    let data: ServerData
    @State private var folder = NotificationsQuery.Folder.unread
    @Environment(\.dismiss) private var dismiss

    private var unreadCount: Int { data.unreadCount.value?.total ?? 0 }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Folder", selection: $folder) {
                    Text(unreadCount > 0 ? "Unread (\(unreadCount))" : "Unread").tag(NotificationsQuery.Folder.unread)
                    Text("Archive").tag(NotificationsQuery.Folder.archive)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                NotificationList(data: data, folder: folder)
                    .id(folder)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Notifications")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if folder == .unread, unreadCount > 0, !data.isReadOnly(for: .notifications) {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Archive All", systemImage: "archivebox") {
                            data.notificationActions.ask(for: ArchiveAllNotificationsMutation(), target: nil) {
                                await data.loadNotifications()
                            }
                        }
                        .disabled(data.notificationActions.isRunning)
                        .accessibilityIdentifier("notifications.archiveAll")
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .keepsUpdated(data.keyRights, every: .seconds(3600))
        .confirmsActions(data.notificationActions, permission: Self.permission)
    }
}

private struct NotificationList: View {
    let data: ServerData
    let folder: NotificationsQuery.Folder

    private var model: QueryModel<NotificationsQuery> {
        folder == .unread ? data.unreadNotifications : data.archivedNotifications
    }

    var body: some View {
        QueryContent(model, permission: "NOTIFICATIONS:READ_ANY") { answer in
            if answer.notifications.isEmpty {
                EmptySectionView(
                    title: folder == .unread ? "No Unread Notifications" : "No Archived Notifications",
                    icon: "bell"
                )
            } else {
                list(answer)
            }
        }
        .keepsUpdated(model, every: .seconds(30))
    }

    private func list(_ answer: NotificationsQuery.Response) -> some View {
        let isReadOnly = data.isReadOnly(for: .notifications)
        let total = (folder == .unread ? answer.unread : answer.archive).total
        return List {
            if isReadOnly {
                ReadOnlyNotice(permission: NotificationsView.permission)
            }
            Section {
                ForEach(answer.notifications) { notification in
                    NotificationRow(notification: notification)
                        .swipeActions(edge: .trailing) {
                            if !isReadOnly { moveButton(for: notification) }
                        }
                }
            } footer: {
                if total > answer.notifications.count {
                    Text("Only the latest \(answer.notifications.count) are shown.")
                }
            }
        }
        .contentMargins(.top, 8, for: .scrollContent)
    }

    private func moveButton(for notification: NotificationsQuery.Notification) -> some View {
        Button {
            Task {
                switch folder {
                case .unread: await move(with: ArchiveNotificationMutation(id: notification.id))
                case .archive: await move(with: UnarchiveNotificationMutation(id: notification.id))
                }
            }
        } label: {
            switch folder {
            case .unread: Label("Move to Archive", systemImage: "archivebox")
            case .archive: Label("Mark as Unread", systemImage: "envelope.badge")
            }
        }
        .tint(.accentColor)
        .accessibilityIdentifier("notification.move")
        .disabled(data.notificationActions.isRunning)
    }

    private func move(with mutation: some MutationOperation) async {
        await data.notificationActions.performReversible(mutation) { await data.loadNotifications() }
    }
}

private struct NotificationRow: View {
    let notification: NotificationsQuery.Notification

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: notification.importance.icon)
                .foregroundStyle(notification.importance.color)
                .accessibilityLabel(notification.importance.label)
            VStack(alignment: .leading, spacing: 3) {
                // Some notifications have no subject.
                let heading = notification.subject.value.isEmpty ? notification.title : notification.subject
                (heading.value.isEmpty ? Text("No Text") : Text(verbatim: heading.value))
                    .fontWeight(.semibold)
                    .lineLimit(4)
                if !notification.text.value.isEmpty {
                    Text(verbatim: notification.text.value)
                        .font(.subheadline)
                        .lineLimit(12)
                }
                if let date = notification.date {
                    Text(date, format: .dateTime.day().month().hour().minute())
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

extension NotificationsQuery.Notification.Importance {
    fileprivate var icon: String {
        switch self {
        case .info, .unknown: "info.circle.fill"
        case .warning: "exclamationmark.triangle.fill"
        case .alert: "xmark.octagon.fill"
        }
    }

    fileprivate var color: Color {
        switch self {
        case .info: .blue
        case .warning: .orange
        case .alert: .red
        case .unknown: .gray
        }
    }

    fileprivate var label: LocalizedStringKey {
        switch self {
        case .info, .unknown: "Information"
        case .warning: "Warning"
        case .alert: "Alert"
        }
    }
}
