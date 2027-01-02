import ArrayedSecurity
import SwiftUI
import UnraidAPI

/// Adds a server or changes a stored one.
struct ServerSetupView: View {
    private enum Field {
        case name
        case address
        case apiKey
    }

    @State private var model: ServerSetupModel
    @State private var isAskingToRemove = false
    @State private var isSaving = false
    @FocusState private var field: Field?
    @Environment(\.dismiss) private var dismiss

    init(model: ServerSetupModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        NavigationStack(path: $model.path) {
            form
                .scrollingClosesKeyboard()
                .readableFormWidth()
                .navigationTitle(model.original == nil ? "Add Server" : "Edit Server")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { toolbar }
                .navigationDestination(for: ServerSetupModel.Route.self) { route in
                    switch route {
                    case .keyGuide: KeyGuideView()
                    case .headers: CustomHeadersView(model: model)
                    case .test: ConnectionTestView(model: model) { dismiss() }
                    }
                }
        }
        .interactiveDismissDisabled(model.hasInput)
        .task { await model.loadStoredCredentials() }
        .onChange(of: model.problem) { focusProblem() }
    }

    private var form: some View {
        Form {
            serverSection
            keySection
            localNetworkSection
            Section {
                NavigationLink(value: ServerSetupModel.Route.headers) {
                    if model.headers.isEmpty {
                        Text("Custom Headers")
                    } else {
                        LabeledContent("Custom Headers", value: model.headers.count, format: .number)
                    }
                }
                if model.problem == .headers {
                    WarningLabel("One of the custom headers cannot be used.")
                }
            }
            Section {
                Button("Test Connection", action: model.startTest)
                    .buttonStyle(MainButtonStyle())
                    .accessibilityIdentifier("setup.test")
            }
            .plainFormRow()
            if model.original != nil {
                removeSection
            }
        }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Cancel") { dismiss() }
        }
        if let original = model.original {
            ToolbarItem(placement: .confirmationAction) {
                // Only a new name can be saved from here. Everything else is saved after the connection test.
                Button("Save") { save() }
                    .disabled(!model.hasOnlyNewName || model.name == original.name || isSaving)
            }
        }
    }

    private var serverSection: some View {
        Section("Server") {
            LabeledContent("Name") {
                TextField("Name", text: $model.name, prompt: Text(verbatim: "Tower"))
                    .focused($field, equals: .name)
                    .submitLabel(.next)
                    .onSubmit { field = .address }
            }
            LabeledContent("Address") {
                TextField("Address", text: $model.address, prompt: Text(verbatim: "tower.local"))
                    .focused($field, equals: .address)
                    .keyboardType(.URL)
                    .textContentType(.URL)
                    .submitLabel(.next)
                    .onSubmit { field = .apiKey }
                    .accessibilityIdentifier("setup.address")
            }
            switch model.problem {
            case .name:
                WarningLabel("This name is too long.")
            case .address:
                WarningLabel("Enter the address of your server, for example tower.local or 192.168.1.20.")
            case .plainHTTPNotAllowed:
                WarningLabel("This address is not encrypted. Use https, or allow unencrypted HTTP below.")
            case .plainHTTPNotLocal:
                WarningLabel(
                    "Unencrypted HTTP works only with an IP address of your own network or a name ending in .local."
                )
            case .apiKey, .credentialsNeeded, .headers, .notSaved, nil:
                EmptyView()
            }
        }
        .textFieldStyle(TrailingFieldStyle())
    }

    private var keySection: some View {
        Section {
            LabeledContent("API Key") {
                SecretField(
                    "API Key",
                    text: $model.apiKey,
                    prompt: model.keepsStoredKey ? Text("Unchanged") : Text("Required")
                )
                .focused($field, equals: .apiKey)
                .submitLabel(.done)
                .accessibilityIdentifier("setup.apiKey")
            }
            if model.problem == .apiKey {
                WarningLabel("Enter the API key exactly as your server shows it.")
            } else if model.problem == .credentialsNeeded {
                WarningLabel(
                    "Enter the API key and the custom headers again. The stored ones belong to another address.")
            }
            NavigationLink("How to Create a Key", value: ServerSetupModel.Route.keyGuide)
                .accessibilityIdentifier("setup.keyGuide")
        } footer: {
            Text("The role VIEWER is enough. Arrayed never asks for your root password.")
        }
        .textFieldStyle(TrailingFieldStyle())
    }

    private var localNetworkSection: some View {
        Section {
            Toggle("Self-Signed Certificate", isOn: $model.allowsSelfSigned)
            if model.allowsSelfSigned {
                WarningLabel(
                    "Arrayed cannot verify who is answering. You confirm the fingerprint of the certificate before connecting."
                )
            }
            Toggle("Unencrypted HTTP", isOn: $model.allowsPlainHTTP)
            if model.allowsPlainHTTP {
                WarningLabel("Anyone on your network can read your API key and all data.")
            }
        } header: {
            Text("Allow on Local Network")
        } footer: {
            Text("Usually not needed. Other networks always need a trusted certificate.")
        }
        .tint(.controlOrange)
    }

    private var removeSection: some View {
        Section {
            Button("Remove Server", role: .destructive) { isAskingToRemove = true }
                .frame(maxWidth: .infinity)
                .confirmationDialog(
                    "Remove this server?",
                    isPresented: $isAskingToRemove,
                    titleVisibility: .visible
                ) {
                    Button("Remove Server", role: .destructive) {
                        Task {
                            if await model.remove() { dismiss() }
                        }
                    }
                } message: {
                    Text("Its address and API key are deleted from this device. Nothing changes on the server.")
                }
            if model.problem == .notSaved {
                WarningLabel("The change could not be saved on this device. Try again.")
            }
        }
    }

    private func save() {
        isSaving = true
        Task {
            if await model.save() { dismiss() }
            isSaving = false
        }
    }

    private func focusProblem() {
        switch model.problem {
        case .name: field = .name
        case .address, .plainHTTPNotAllowed, .plainHTTPNotLocal: field = .address
        case .apiKey, .credentialsNeeded: field = .apiKey
        case .headers, .notSaved, nil: break
        }
    }
}

/// An input at the end of a form row, without corrections that would change an address or a key.
struct TrailingFieldStyle: TextFieldStyle {
    // The name is a requirement of the protocol.
    // swift-format-ignore: NoLeadingUnderscores
    func _body(configuration: TextField<_Label>) -> some View {
        configuration
            .labelsHidden()
            .multilineTextAlignment(.trailing)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
    }
}
