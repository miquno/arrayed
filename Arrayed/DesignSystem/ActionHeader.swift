import SwiftUI
import UnraidAPI

/// One button of an ``ActionHeader``.
struct ActionButton: Identifiable {
    let title: LocalizedStringKey
    let icon: String
    /// For UI tests.
    let id: String
    /// Asks the user to confirm. `nil` if the server does not accept the action in the current state.
    let ask: (() -> Void)?
}

/// The top of the page of a container or VM: what it is doing, and what the user can do with it.
struct ActionHeader: View {
    let icon: String
    let state: RunState
    let isRunning: Bool
    let buttons: [ActionButton]
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: icon)
                .font(.largeTitle)
                .imageScale(.large)
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
            HStack(spacing: 6) {
                if isRunning {
                    ProgressView()
                    Text("One Moment…")
                } else {
                    Image(systemName: state.symbol)
                        .font(.footnote)
                        .foregroundStyle(state.color)
                        .accessibilityHidden(true)
                    Text(state.title)
                }
            }
            .font(.headline)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("action.state")
            layout {
                ForEach(buttons) { button in
                    Button {
                        button.ask?()
                    } label: {
                        ActionLabel(title: button.title, icon: button.icon)
                    }
                    .buttonStyle(ActionButtonStyle())
                    .disabled(button.ask == nil || isRunning)
                    .accessibilityIdentifier(button.id)
                }
            }
            .frame(maxWidth: 480)
        }
        .frame(maxWidth: .infinity)
        // The list cuts off the corners of the row, which must not reach the buttons.
        .padding(.bottom, 14)
        .plainFormRow()
    }

    /// Large text needs the full width for each button.
    private var layout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
    }
}

private struct ActionLabel: View {
    let title: LocalizedStringKey
    let icon: String

    var body: some View {
        VStack(spacing: 6) {
            // Symbols differ in height, the buttons must not.
            Text(verbatim: "X").hidden().accessibilityHidden(true)
                .overlay { Image(systemName: icon).accessibilityHidden(true) }
                .font(.title3)
            Text(title)
                .font(.caption)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }
}

private struct ActionButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(isEnabled ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary))
            .padding(.vertical, 12)
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 12))
            .contentShape(.rect)
            .opacity(configuration.isPressed ? 0.5 : 1)
    }
}

/// Explains why the buttons of an ``ActionHeader`` are disabled if the API key may only read.
struct ReadOnlyNotice: View {
    let permission: String

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: "lock").foregroundStyle(.tint).accessibilityHidden(true)
                    Text("The API key may only read.")
                }
                Text("To allow actions, add this permission to the key on your server:")
                    .foregroundStyle(.secondary)
                Text(verbatim: permission).monospaced()
            }
            .font(.footnote)
            .accessibilityElement(children: .combine)
        }
    }
}
