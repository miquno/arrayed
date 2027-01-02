import ArrayedSecurity
import SwiftUI
import UnraidAPI

/// Runs the connection test and shows its outcome: a certificate to compare, the result, or why it failed.
struct ConnectionTestView: View {
    let model: ServerSetupModel
    let close: () -> Void

    var body: some View {
        content
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .task(id: model.testNumber) {
                if model.outcome == .testing {
                    await model.runTest()
                }
            }
            .onChange(of: model.outcome) {
                AccessibilityNotification.ScreenChanged().post()
            }
    }

    private var title: LocalizedStringKey {
        if case .certificate = model.outcome { "Check Certificate" } else { "Connection Test" }
    }

    @ViewBuilder private var content: some View {
        switch model.outcome {
        case .testing:
            ProgressView("Testing Connection…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(.systemGroupedBackground))
        case .certificate(let fingerprint):
            CertificateCheck(fingerprint: fingerprint, trust: model.trustCertificate, refuse: close)
        case .connected(let capabilities):
            ConnectionResult(model: model, capabilities: capabilities, close: close)
        case .failed(let failure):
            ConnectionFailureView(failure: failure, perform: perform)
        }
    }

    private func perform(_ action: SetupFailure.Action) {
        switch action {
        case .tryAgain: model.startTest()
        case .edit: model.path = []
        case .keyGuide: model.path = [.keyGuide]
        case .headers: model.path = [.headers]
        case .checkCertificate(let fingerprint): model.check(fingerprint)
        case .close: close()
        }
    }
}

/// Asks the user to compare the fingerprint of a self-signed certificate. Nothing was sent to the server yet.
private struct CertificateCheck: View {
    let fingerprint: CertificateFingerprint
    let trust: () -> Void
    let refuse: () -> Void

    var body: some View {
        Form {
            Section {
                WarningLabel(
                    "This certificate is self-signed. Trust it only if the fingerprint matches the one on your server."
                )
            }
            Section("SHA-256 Fingerprint") {
                FingerprintText(fingerprint)
            }
            Section {
                Button("Fingerprint Matches, Trust", action: trust)
                    .buttonStyle(MainButtonStyle())
            }
            .plainFormRow()
            Section {
                Button("Do Not Connect", action: refuse)
                    .buttonStyle(SecondButtonStyle())
            } footer: {
                Text(
                    "Applies only to this server. If the certificate changes later, Arrayed stops connecting and warns you."
                )
            }
            .plainFormRow()
        }
        .readableFormWidth()
    }
}

/// Shows what the server runs and what the API key may read.
private struct ConnectionResult: View {
    let model: ServerSetupModel
    let capabilities: ServerCapabilities
    let close: () -> Void
    @State private var isSaving = false

    private static let features: [(feature: ServerFeature, title: LocalizedStringKey)] = [
        (.dashboard, "Dashboard"), (.array, "Array"), (.docker, "Docker"), (.virtualMachines, "VMs"),
        (.notifications, "Notifications"),
    ]

    var body: some View {
        Form {
            Section {
                LabeledContent("Status") {
                    HStack(spacing: 6) {
                        StatusDot(color: .green)
                        Text("Connected")
                    }
                }
                LabeledContent("Unraid") { ServerTextLabel(capabilities.versions.unraid) }
                LabeledContent("API") { ServerTextLabel(capabilities.versions.api) }
            }
            Section {
                ForEach(Self.features, id: \.feature) { entry in
                    LabeledContent(entry.title) { access(to: entry.feature) }
                }
            } header: {
                Text("API Key Permissions")
            } footer: {
                if Self.features.contains(where: { capabilities.access(to: $0.feature) == .permissionDenied }) {
                    Text("You can use the server without these areas and change the key later.")
                }
            }
            Section {
                Button(model.original == nil ? "Add Server" : "Save Changes", action: save)
                    .buttonStyle(MainButtonStyle())
                    .disabled(isSaving)
                    .accessibilityIdentifier("setup.save")
                if model.problem != nil {
                    WarningLabel("The server could not be saved on this device. Try again.")
                        .padding(.top, 12)
                }
            }
            .plainFormRow()
        }
        .readableFormWidth()
    }

    private func access(to feature: ServerFeature) -> some View {
        HStack(spacing: 6) {
            switch capabilities.access(to: feature) {
            case .allowed:
                Image(systemName: "checkmark").foregroundStyle(.green)
                Text("Can Read")
            case .permissionDenied:
                Image(systemName: "minus").foregroundStyle(.secondary)
                Text("No Permission")
            case .undetermined:
                Image(systemName: "questionmark").foregroundStyle(.secondary)
                Text("Not Checked")
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func save() {
        isSaving = true
        Task {
            if await model.save() { close() }
            isSaving = false
        }
    }
}

/// One layout for every failed test: what happened, what to check, and what to do.
private struct ConnectionFailureView: View {
    let failure: SetupFailure
    let perform: (SetupFailure.Action) -> Void

    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Image(systemName: "xmark.octagon.fill")
                            .foregroundStyle(.red)
                            .accessibilityHidden(true)
                        Text(failure.title).font(.headline)
                    }
                    Text(failure.text).foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
                .accessibilityElement(children: .combine)
            }
            if case .certificateChanged(let fingerprint) = failure {
                Section("New SHA-256 Fingerprint") {
                    FingerprintText(fingerprint)
                }
            }
            Section("What You Can Check") {
                ForEach(Array(failure.checks.enumerated()), id: \.offset) { check in
                    Text(check.element)
                }
            }
            Section {
                Button(failure.mainAction.title) { perform(failure.mainAction.action) }
                    .buttonStyle(MainButtonStyle())
            }
            .plainFormRow()
            Section {
                Button(failure.secondAction.title) { perform(failure.secondAction.action) }
                    .buttonStyle(SecondButtonStyle())
            }
            .plainFormRow()
        }
        .readableFormWidth()
    }
}
