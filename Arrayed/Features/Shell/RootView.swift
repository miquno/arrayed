import SwiftUI

/// Shows the start screen until a server is open, then the sections of that server.
struct RootView: View {
    @State private var model: AppModel
    @State private var section: AppSection
    @State private var isManagingServers = false

    init(model: AppModel, section: AppSection = .dashboard) {
        _model = State(initialValue: model)
        _section = State(initialValue: section)
    }

    var body: some View {
        content
            .task {
                if case .loading = model.state {
                    await model.load()
                }
            }
    }

    @ViewBuilder private var content: some View {
        switch model.state {
        case .loading:
            ProgressView("Loading…")
        case .noServers:
            WelcomeView(model: model)
        case .failed:
            ContentUnavailableView {
                Label("Servers Not Available", systemImage: "exclamationmark.triangle")
            } description: {
                Text("Your saved servers could not be opened.")
            } actions: {
                Button("Try Again") {
                    Task { await model.load() }
                }
                Button("Manage Servers") { isManagingServers = true }
            }
            .sheet(isPresented: $isManagingServers) { ServersView(model: model) }
        case .open(let session):
            SectionsView(model: model, session: session, section: $section)
                .id(session.id)
        }
    }
}

#Preview {
    RootView(model: AppModel())
}
