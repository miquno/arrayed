import SwiftUI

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
                page { DashboardView(session: session) }
            }
            Tab("Array", systemImage: "internaldrive", value: AppSection.array) {
                page { UnfinishedView(icon: "internaldrive").navigationTitle("Array") }
            }
            Tab("Docker", systemImage: "shippingbox", value: AppSection.docker) {
                page { UnfinishedView(icon: "shippingbox").navigationTitle("Docker") }
            }
            Tab("VMs", systemImage: "desktopcomputer", value: AppSection.virtualMachines) {
                page { UnfinishedView(icon: "desktopcomputer").navigationTitle("VMs") }
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .servers:
                ServersView(model: model)
            case .notifications:
                UnfinishedSheet(title: "Notifications", icon: "bell")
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
                        Button("Notifications", systemImage: "bell") {
                            sheet = .notifications
                        }
                    }
                }
        }
    }
}
