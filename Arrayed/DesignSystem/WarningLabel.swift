import SwiftUI

extension Color {
    /// Red for text. The red of symbols and bars is too light to read in small text.
    static let warningText = Color(.warningText)
}

/// A red warning for choices that weaken security and for input that cannot be used.
struct WarningLabel: View {
    private let text: LocalizedStringKey

    init(_ text: LocalizedStringKey) {
        self.text = text
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .accessibilityHidden(true)
            Text(text)
        }
        .font(.footnote)
        .foregroundStyle(Color.warningText)
        .accessibilityElement(children: .combine)
    }
}
