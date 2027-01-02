import SwiftUI

extension View {
    /// Keeps forms readable on a wide screen.
    func readableFormWidth() -> some View {
        frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
            .background(Color(.systemGroupedBackground))
    }

    /// Closes the keyboard as soon as the user scrolls, because it covers the main button at the end of a form.
    func scrollingClosesKeyboard() -> some View {
        scrollDismissesKeyboard(.immediately)
    }

    /// Shows a button of a form at full width, without the background of a row.
    func plainFormRow() -> some View {
        listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
    }
}

/// The quieter button below the main one.
struct SecondButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.tint)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .contentShape(.rect)
            .opacity(configuration.isPressed ? 0.5 : 1)
    }
}
