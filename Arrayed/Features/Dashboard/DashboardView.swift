import SwiftUI
import UnraidAPI

/// The overview of the open server. It shows only the versions so far.
struct DashboardView: View {
    private let session: AppModel.Session
    @State private var model: DashboardModel

    init(session: AppModel.Session) {
        self.session = session
        _model = State(initialValue: DashboardModel(client: session.client))
    }

    var body: some View {
        List {
            Section {
                switch model.state {
                case .idle, .loading:
                    HStack {
                        Text("Loading…")
                        Spacer()
                        ProgressView()
                    }
                case .loaded(let versions):
                    LabeledContent("Unraid Version") {
                        ServerTextLabel(versions.unraid)
                    }
                    .accessibilityIdentifier("dashboard.unraidVersion")
                    LabeledContent("API Version") {
                        ServerTextLabel(versions.api)
                    }
                case .failed:
                    Text("The server could not be read.")
                    Button("Try Again") {
                        Task { await model.load() }
                    }
                }
            } footer: {
                if session.isDemo {
                    Text("Synthetic data. Not a real server.")
                }
            }
        }
        .navigationTitle(session.name.map { Text(verbatim: $0) } ?? Text("Demo Server"))
        .task {
            if model.state == .idle {
                await model.load()
            }
        }
    }
}
