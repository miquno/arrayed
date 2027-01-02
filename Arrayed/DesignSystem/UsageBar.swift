import SwiftUI

/// A thin bar for a share between 0 and 1. Always show the value as text next to it.
struct UsageBar: View {
    let value: Double
    let color: Color

    var body: some View {
        // Scaling needs no layout pass, which matters for many bars that change every few seconds.
        Rectangle()
            .fill(color)
            .scaleEffect(x: min(1, max(0, value)), anchor: .leading)
            .background(.quaternary)
            .frame(height: 6)
            .clipShape(.rect(cornerRadius: 2))
            .animation(.smooth, value: value)
            .accessibilityHidden(true)
    }
}

/// A title, a percentage, and a bar.
struct UsageRow: View {
    let title: LocalizedStringKey
    let value: Double
    let color: Color

    var body: some View {
        VStack(spacing: 5) {
            HStack {
                Text(title)
                Spacer()
                Text(value, format: .percent.precision(.fractionLength(0)))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            .font(.subheadline)
            UsageBar(value: value, color: color)
        }
        .accessibilityElement(children: .combine)
    }
}

extension Color {
    /// Green, orange from 70 %, and red from 90 %, like Unraid's defaults.
    static func usage(_ share: Double) -> Color {
        if share >= 0.9 { .red } else if share >= 0.7 { .orange } else { .green }
    }
}
