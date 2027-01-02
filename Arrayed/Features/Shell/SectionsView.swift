import SwiftUI
import UnraidAPI

/// The main areas of a server.
enum AppSection: Hashable {
    case dashboard
    case array
    case docker
    case virtualMachines
}

/// The sections of the open server: tabs on iPhone, a tab bar that turns into a sidebar on iPad.
struct SectionsView: View {
    private enum Sheet: Identifiable {
        case servers
        case notifications

        var id: Self { self }
    }

    let model: AppModel
    let session: AppModel.Session
    @Binding var section: AppSection
    @State private var sheet: Sheet?

    var body: some View {
        TabView(selection: $section) {
            Tab("Dashboard", systemImage: "gauge.with.dots.needle.50percent", value: AppSection.dashboard) {
                page { DashboardView(session: session, section: $section) }
            }
            Tab("Array", systemImage: "internaldrive", value: AppSection.array) {
                page { ArrayView(model: session.data.array) }
            }
            Tab("Docker", systemImage: "shippingbox", value: AppSection.docker) {
                page { ContainersView(data: session.data) }
                    .confirmsActions(session.data.containerActions, permission: ContainerView.permission)
            }
            Tab("VMs", systemImage: "desktopcomputer", value: AppSection.virtualMachines) {
                page { MachinesView(data: session.data) }
                    .confirmsActions(session.data.machineActions, permission: MachineView.permission)
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        .keepsUpdated(session.data.unreadCount, every: .seconds(60))
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .servers:
                ServersView(model: model)
            case .notifications:
                NotificationsView(data: session.data)
            }
        }
    }

    private func page(@ViewBuilder _ content: () -> some View) -> some View {
        NavigationStack {
            content()
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            sheet = .servers
                        } label: {
                            if session.isDemo {
                                Text("Demo").fontWeight(.semibold)
                            } else {
                                Image(systemName: "server.rack")
                            }
                        }
                        .accessibilityLabel(session.isDemo ? Text("Demo server, switch server") : Text("Switch server"))
                        .accessibilityIdentifier("shell.servers")
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        NotificationsButton(model: session.data.unreadCount) { sheet = .notifications }
                    }
                }
        }
    }
}

/// The bell, with a dot while something is unread. A view of its own, so that a new count does not redraw the sections.
private struct NotificationsButton: View {
    let model: QueryModel<UnreadCountQuery>
    let open: () -> Void

    var body: some View {
        let count = model.value?.total ?? 0
        Button("Notifications", systemImage: count > 0 ? "bell.badge" : "bell", action: open)
            .accessibilityValue(count > 0 ? Text("\(count) unread") : Text(verbatim: ""))
            .accessibilityIdentifier("shell.notifications")
    }
}
