import SwiftUI

/// A row that opens a page in the browser.
struct ExternalLink: View {
    private let title: LocalizedStringKey
    private let destination: URL
    private let showsAddress: Bool

    /// - Parameter showsAddress: For addresses from a server, so that the user sees where the link leads.
    init(_ title: LocalizedStringKey, destination: URL, showsAddress: Bool = false) {
        self.title = title
        self.destination = destination
        self.showsAddress = showsAddress
    }

    var body: some View {
        Link(destination: destination) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .foregroundStyle(Color.primary)
                    if showsAddress {
                        Text(verbatim: destination.absoluteString)
                            .font(.subheadline)
                            .foregroundStyle(Color.secondary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }
                }
                Spacer()
                Image(systemName: "arrow.up.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.secondary)
                    .accessibilityHidden(true)
            }
        }
    }
}
