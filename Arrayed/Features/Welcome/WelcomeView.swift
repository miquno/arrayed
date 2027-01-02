import SwiftUI

/// The start screen while no server is stored.
struct WelcomeView: View {
    let model: AppModel
    @State private var isAddingServer = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Image(systemName: "server.rack")
                        .font(.system(size: 44))
                        .foregroundStyle(.tint)
                        .accessibilityHidden(true)
                    Text("Arrayed")
                        .font(.largeTitle.bold())
                        .accessibilityAddTraits(.isHeader)
                    Text("Client for Unraid®")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 32)

                Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 12, verticalSpacing: 16) {
                    point("gauge.with.dots.needle.50percent", "See your array, Docker containers, and VMs")
                    point("lock", "Connects only to the servers you add")
                    point("hand.raised", "Changes nothing without your confirmation")
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 10))

                VStack(spacing: 14) {
                    Button("Add Server") { isAddingServer = true }
                        .buttonStyle(MainButtonStyle())
                        .accessibilityIdentifier("welcome.addServer")
                    Button {
                        model.openDemo()
                    } label: {
                        Text("Try the Demo")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                    }
                    .accessibilityHint("Shows synthetic data and never connects to a network.")
                    .accessibilityIdentifier("welcome.demo")
                }

                Text("Unraid® is a trademark of Lime Technology, Inc. Not affiliated.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: 480)
            .padding(20)
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground))
        .sheet(isPresented: $isAddingServer) {
            ServerSetupView(model: ServerSetupModel(app: model))
        }
    }

    private func point(_ icon: String, _ text: LocalizedStringKey) -> some View {
        GridRow {
            Image(systemName: icon)
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
                .gridColumnAlignment(.center)
            Text(text)
        }
    }
}

#Preview {
    WelcomeView(model: AppModel())
}
