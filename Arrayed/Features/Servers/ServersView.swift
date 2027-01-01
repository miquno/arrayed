import ArrayedSecurity
import SwiftUI

/// Lists the stored servers and the demo server, and opens the one the user picks.
struct ServersView: View {
    let model: AppModel
    @State private var isAddingServer = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(model.profiles) { profile in
                        row(isOpen: model.session?.id == .server(profile.id)) {
                            await model.open(profile)
                        } label: {
                            Text(verbatim: profile.name)
                            Text(verbatim: profile.address.host() ?? "")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    row(isOpen: model.session?.isDemo == true) {
                        model.openDemo()
                    } label: {
                        Text("Demo Server")
                        Text("Synthetic data. Not a real server.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                Section {
                    Button("Add Server", systemImage: "plus") { isAddingServer = true }
                    if model.session?.isDemo == true {
                        Button("Leave Demo", systemImage: "rectangle.portrait.and.arrow.right") {
                            dismiss()
                            Task { await model.load() }
                        }
                        .accessibilityIdentifier("servers.leaveDemo")
                    }
                }
            }
            .navigationTitle("Servers")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .sheet(isPresented: $isAddingServer) {
                UnfinishedSheet(title: "Add Server", icon: "server.rack")
            }
        }
    }

    private func row(
        isOpen: Bool,
        open: @escaping () async -> Void,
        @ViewBuilder label: () -> some View
    ) -> some View {
        Button {
            dismiss()
            if !isOpen {
                Task { await open() }
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "server.rack")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2, content: label)
                Spacer()
                if isOpen {
                    Image(systemName: "checkmark")
                        .fontWeight(.semibold)
                        .foregroundStyle(.tint)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOpen ? .isSelected : [])
    }
}
