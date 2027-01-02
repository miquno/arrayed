import SwiftUI

/// Explains how to create an API key that can only read.
struct KeyGuideView: View {
    private static let steps: [LocalizedStringKey] = [
        "Open your server's web interface in a browser.",
        "Go to **Settings → Management Access → API Keys**.",
        "Create a key, for example with the name **Arrayed**.",
        "Choose the role **VIEWER**.",
        "Copy the key and paste it into Arrayed.",
    ]

    var body: some View {
        Form {
            Section {
                ForEach(Array(Self.steps.enumerated()), id: \.offset) { step in
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text(step.offset + 1, format: .number)
                            .font(.headline.monospacedDigit())
                            .foregroundStyle(.tint)
                            .frame(minWidth: 18)
                        Text(step.element)
                    }
                    .accessibilityElement(children: .combine)
                }
            } footer: {
                Text("Requires Unraid 7.2 or later.")
            }
            Section {
                LabeledContent {
                    Text("Reads everything, changes nothing")
                } label: {
                    Text(verbatim: "VIEWER")
                }
                LabeledContent {
                    Text("Full access, not needed")
                } label: {
                    Text(verbatim: "ADMIN")
                }
            } header: {
                Text("Roles")
            } footer: {
                Text("You can allow single areas instead of a role. Arrayed then shows only these.")
            }
            Section {
                permission(ContainerView.permission, for: "Containers")
                permission(MachineView.permission, for: "VMs")
                permission(NotificationsView.permission, for: "Notifications")
            } header: {
                Text("For Actions")
            } footer: {
                Text("Add a permission only if you want to use these actions in Arrayed.")
            }
            Section {
                Label("Your key stays in the Keychain on this device.", systemImage: "lock")
                Label("You can revoke the key on your server at any time.", systemImage: "arrow.uturn.backward")
            }
        }
        .readableFormWidth()
        .navigationTitle("Create an API Key")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func permission(_ permission: String, for area: LocalizedStringKey) -> some View {
        LabeledContent(area) {
            Text(verbatim: permission).font(.subheadline.monospaced())
        }
    }
}
