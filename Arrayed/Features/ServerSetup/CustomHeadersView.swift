import SwiftUI
import UnraidAPI

/// Lists the headers for a reverse proxy in front of the server, and adds new ones.
struct CustomHeadersView: View {
    let model: ServerSetupModel
    @State private var name = ""
    @State private var value = ""
    @State private var isRefused = false

    var body: some View {
        Form {
            if !model.headers.isEmpty {
                Section {
                    ForEach(model.headers) { header in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: header.name)
                            Text(verbatim: "••••••••••••")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .accessibilityLabel("Hidden value")
                        }
                        .accessibilityElement(children: .combine)
                    }
                    .onDelete(perform: model.removeHeaders)
                }
            }
            Section {
                LabeledContent("Name") {
                    TextField("Name", text: $name, prompt: Text(verbatim: "CF-Access-Client-Id"))
                        .keyboardType(.asciiCapable)
                }
                LabeledContent("Value") {
                    SecretField("Value", text: $value, prompt: Text("Required"))
                }
                if let warning {
                    WarningLabel(warning)
                }
                Button("Add Header", systemImage: "plus") {
                    isRefused = !add()
                }
            } header: {
                Text("New Header")
            } footer: {
                Text(
                    "Only needed if a reverse proxy such as Cloudflare Access, Authelia, or Authentik protects your server."
                )
            }
            .textFieldStyle(TrailingFieldStyle())
            Section {
                Label("Values are stored in the Keychain and sent only to this server.", systemImage: "lock")
            }
        }
        .scrollingClosesKeyboard()
        .readableFormWidth()
        .navigationTitle("Custom Headers")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if !model.headers.isEmpty {
                EditButton()
            }
        }
        .onChange(of: name + value) { isRefused = false }
        // A header that was typed but not added yet would otherwise get lost without a word.
        .onDisappear { _ = add() }
    }

    private var warning: LocalizedStringKey? {
        if CustomHeader.isReserved(name) { return "Arrayed sets this header itself. Choose another name." }
        if model.hasHeader(name) { return "There is already a header with this name." }
        return isRefused ? "This header cannot be sent. Check the name and the value." : nil
    }

    private func add() -> Bool {
        guard model.addHeader(name: name, value: value) else { return false }
        name = ""
        value = ""
        return true
    }
}
