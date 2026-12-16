import SwiftUI
import UnraidAPI

/// Displays text that came from a server.
///
/// Server text is untrusted: it is always shown verbatim, never interpreted as Markdown or links.
/// A missing value shows a neutral placeholder.
struct ServerTextLabel: View {
    private let text: ServerText?

    init(_ text: ServerText?) {
        self.text = text
    }

    var body: some View {
        if let text {
            Text(verbatim: text.value)
        } else {
            Text("Unknown")
                .foregroundStyle(.secondary)
        }
    }
}
