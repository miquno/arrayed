import SwiftUI

/// A thin bar for a share between 0 and 1. Always show the value as text next to it.
struct UsageBar: View {
    let value: Double
    let color: Color

    var body: some View {
        GeometryReader { box in
            ZStack(alignment: .leading) {
                Rectangle().fill(.quaternary)
                Rectangle()
                    .fill(color)
                    .frame(width: box.size.width * min(1, max(0, value)))
            }
        }
        .frame(height: 6)
        .clipShape(.rect(cornerRadius: 2))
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
