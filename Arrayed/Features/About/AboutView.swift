import SwiftUI

/// The version of the app, its privacy policy, and where it comes from.
struct AboutView: View {
    private enum Page {
        static let repository = "https://github.com/miquno/arrayed"
        static let privacyPolicy = repository + "/blob/main/docs/privacy-policy.md"
        static let germanPrivacyPolicy = repository + "/blob/main/docs/privacy-policy.de.md"
        static let issues = repository + "/issues"
    }

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "–"
    }

    private var isGerman: Bool { Bundle.main.preferredLocalizations.first == "de" }

    var body: some View {
        List {
            Section {
                VStack(spacing: 4) {
                    Text("Arrayed")
                        .font(.title2.bold())
                    Text("Version \(version)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
                .accessibilityElement(children: .combine)
            }
            Section {
                link("Privacy Policy", to: isGerman ? Page.germanPrivacyPolicy : Page.privacyPolicy)
                link("Source Code", to: Page.repository)
                link("Report a Problem", to: Page.issues)
            } footer: {
                Text("These pages open in your browser. Arrayed itself connects only to your servers.")
            }
            Section {
                Text("Arrayed is open source under the Mozilla Public License 2.0.")
                Text("Unraid® is a trademark of Lime Technology, Inc. Not affiliated.")
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
        .readableFormWidth()
        .navigationTitle("About Arrayed")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder private func link(_ title: LocalizedStringKey, to address: String) -> some View {
        if let url = URL(string: address) {
            Link(destination: url) {
                HStack {
                    Text(title)
                        .foregroundStyle(Color.primary)
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.secondary)
                        .accessibilityHidden(true)
                }
            }
        }
    }
}
