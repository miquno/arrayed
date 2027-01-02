import ArrayedSecurity
import SwiftUI

/// Lists the stored servers and the demo server, and opens, adds, changes, or removes them.
struct ServersView: View {
    private enum Editor: Identifiable {
        case add
        case change(ServerProfile)

        var id: ServerProfile.ID? {
            if case .change(let profile) = self { profile.id } else { nil }
        }

        var original: ServerProfile? {
            if case .change(let profile) = self { profile } else { nil }
        }
    }

    let model: AppModel
    @State private var isEditing = false
    @State private var editor: Editor?
    @State private var hasRemovalFailed = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(model.profiles) { profile in
                        row(isOpen: model.session?.server == .server(profile.id), isEditing: isEditing) {
                            if isEditing {
                                editor = .change(profile)
                            } else {
                                open(profile)
                            }
                        } label: {
                            Text(verbatim: profile.name)
                                .fontWeight(.medium)
                            Text(verbatim: profile.address.host(percentEncoded: false) ?? "")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            ServerStatusLabel(model: model, profile: profile)
                        }
                        .swipeActions {
                            Button("Edit", systemImage: "pencil") { editor = .change(profile) }
                        }
                    }
                    row(isOpen: model.session?.isDemo == true, isEditing: false) {
                        dismiss()
                        if model.session?.isDemo != true { model.openDemo() }
                    } label: {
                        Text("Demo Server")
                            .fontWeight(.medium)
                        Text("Synthetic data. Not a real server.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .disabled(isEditing)
                }
                if !model.unreadable.isEmpty {
                    damagedServers
                }
                Section {
                    Button("Add Server", systemImage: "plus") { editor = .add }
                        .accessibilityIdentifier("servers.add")
                    if model.session?.isDemo == true {
                        Button("Leave Demo", systemImage: "rectangle.portrait.and.arrow.right") {
                            dismiss()
                            Task { await model.load() }
                        }
                        .accessibilityIdentifier("servers.leaveDemo")
                    }
                }
                // With a single server there is nothing to choose.
                if model.profiles.count > 1 {
                    Section {
                        Picker("Open at Launch", selection: startServer) {
                            Text("Last Opened").tag(ServerProfile.ID?.none)
                            ForEach(model.profiles) { profile in
                                Text(verbatim: profile.name).tag(ServerProfile.ID?.some(profile.id))
                            }
                        }
                        .accessibilityIdentifier("servers.start")
                    }
                }
                AppLockSection(lock: model.lock)
                Section {
                    NavigationLink {
                        AboutView()
                    } label: {
                        Text("About Arrayed")
                    }
                    .accessibilityIdentifier("servers.about")
                }
            }
            .readableFormWidth()
            .navigationTitle("Servers")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if !model.profiles.isEmpty {
                        Button(isEditing ? "Cancel" : "Edit") {
                            withAnimation { isEditing.toggle() }
                        }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .task { await model.refreshServers() }
            .sheet(item: $editor, onDismiss: { isEditing = false }) { editor in
                ServerSetupView(model: ServerSetupModel(app: model, original: editor.original))
            }
            .alert("The server could not be removed. Try again.", isPresented: $hasRemovalFailed) {
                Button("OK", role: .cancel) {}
            }
        }
    }

    private var startServer: Binding<ServerProfile.ID?> {
        Binding {
            model.startServer
        } set: { id in
            Task { await model.setStartServer(id) }
        }
    }

    private var damagedServers: some View {
        Section {
            ForEach(model.unreadable, id: \.self) { id in
                LabeledContent {
                    Button("Remove", role: .destructive) { remove(id) }
                        .buttonStyle(.borderless)
                } label: {
                    Label("Damaged Server", systemImage: "exclamationmark.triangle")
                }
            }
        } footer: {
            Text("The stored data of this server cannot be read. Remove it and add the server again.")
        }
    }

    private func open(_ profile: ServerProfile) {
        dismiss()
        if model.session?.server != .server(profile.id) {
            Task { await model.open(profile) }
        }
    }

    private func remove(_ id: ServerProfile.ID) {
        Task {
            do {
                try await model.remove(id)
            } catch {
                hasRemovalFailed = true
            }
        }
    }

    private func row(
        isOpen: Bool,
        isEditing: Bool,
        select: @escaping () -> Void,
        @ViewBuilder label: () -> some View
    ) -> some View {
        Button(action: select) {
            HStack(spacing: 12) {
                // The text needs the space more when it is large.
                if !dynamicTypeSize.isAccessibilitySize {
                    Image(systemName: "server.rack")
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 2, content: label)
                Spacer()
                if isEditing {
                    Image(systemName: "pencil")
                        .foregroundStyle(.tint)
                        .accessibilityHidden(true)
                } else if isOpen {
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
        .accessibilityHint(isEditing ? Text("Edits this server.") : Text(verbatim: ""))
    }
}

/// Whether a server answers. It is asked when it appears in the list, and again after it was changed.
private struct ServerStatusLabel: View {
    let model: AppModel
    let profile: ServerProfile
    @State private var status = ServerStatus.checking

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            StatusDot(color: status.color)
            Text(status.title)
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
        .task(id: profile) {
            status = await model.status(of: profile)
        }
    }
}
