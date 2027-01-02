import SwiftUI

/// A colored dot next to a text that says the same, because color is never the only signal.
struct StatusDot: View {
    let color: Color

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: 9, height: 9)
            .accessibilityHidden(true)
    }
}
