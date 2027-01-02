import SwiftUI

/// A hidden input for an API key or the value of a header.
///
/// iOS takes every hidden input for a password. When the page with the input goes away, it offers to save the text in
/// the Passwords app, which can sync it to other devices. So the input holds the text only while the user types, and
/// shows dots the rest of the time. Neither an empty content type nor the one for one-time codes keeps iOS from
/// asking.
struct SecretField: View {
    private let title: LocalizedStringKey
    @Binding private var text: String
    private let prompt: Text
    @FocusState private var isFocused: Bool

    init(_ title: LocalizedStringKey, text: Binding<String>, prompt: Text) {
        self.title = title
        _text = text
        self.prompt = prompt
    }

    var body: some View {
        let isHidden = !isFocused && !text.isEmpty
        SecureField(title, text: typedText, prompt: isHidden ? dots : prompt)
            .focused($isFocused)
            .accessibilityValue(isHidden ? Text("Hidden value") : Text(verbatim: ""))
            // If the next page opens while the user types, SwiftUI empties the input too late.
            .onReceive(NotificationCenter.default.publisher(for: UITextField.textDidEndEditingNotification)) { ended in
                guard let input = ended.object as? UITextField, input.isSecureTextEntry else { return }
                input.text = ""
            }
    }

    private var dots: Text {
        Text(verbatim: "••••••••••••").foregroundStyle(Color.primary)
    }

    private var typedText: Binding<String> {
        Binding {
            isFocused ? text : ""
        } set: { newText in
            // Emptying the input after the user has left it must not clear the text.
            if isFocused || !newText.isEmpty { text = newText }
        }
    }
}
