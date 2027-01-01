import SwiftUI

extension Color {
    /// The bright orange of filled controls. Text and icons use the accent color, which is easier to read.
    static let controlOrange = Color(red: 1, green: 0.55, blue: 0.18)
}

/// The one prominent button of a screen: black on orange, because white on orange is hard to read.
struct MainButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.black)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .padding(.horizontal, 16)
            .background(Color.controlOrange, in: .capsule)
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}
