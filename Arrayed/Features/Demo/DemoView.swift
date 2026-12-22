import SwiftUI
import UnraidAPI

/// Shows one synthetic value from the offline demo server, proving the wiring end to end.
struct DemoView: View {
    @State private var model: DemoModel

    init(model: DemoModel = DemoModel()) {
        _model = State(initialValue: model)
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
                    .accessibilityIdentifier("demo.unraidVersion")
                    LabeledContent("API Version") {
                        ServerTextLabel(versions.api)
                    }
                    .accessibilityIdentifier("demo.apiVersion")
                case .failed:
                    Text("The demo data could not be loaded.")
                }
            } header: {
                Text("Demo Server")
            } footer: {
                Text("Synthetic data. Not a real server.")
            }
        }
        .navigationTitle("Demo")
        .task {
            if model.state == .idle {
                await model.load()
            }
        }
    }
}

#Preview {
    NavigationStack {
        DemoView()
    }
}
