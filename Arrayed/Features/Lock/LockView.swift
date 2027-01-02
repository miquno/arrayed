import ArrayedSecurity
import SwiftUI

/// Shown instead of everything else while the app is locked.
struct LockView: View {
    let method: OwnerCheckMethod
    let failure: AppLockError?
    let isChecking: Bool
    let unlock: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Image(systemName: "lock")
                        .font(.system(size: 44))
                        .foregroundStyle(.tint)
                        .accessibilityHidden(true)
                    Text("Arrayed Is Locked")
                        .font(.largeTitle.bold())
                        .accessibilityAddTraits(.isHeader)
                    Text("Your servers and API keys stay hidden until you unlock the app.")
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 32)
                Button(method.unlockTitle, action: unlock)
                    .buttonStyle(MainButtonStyle())
                    .disabled(isChecking)
                    .accessibilityIdentifier("lock.unlock")
                if let failure {
                    AppLockFailureLabel(failure: failure)
                }
            }
            .frame(maxWidth: 480)
            .padding(20)
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground))
    }
}

/// The switch for the app lock.
struct AppLockSection: View {
    let lock: AppLock

    var body: some View {
        Section {
            Toggle(lock.method.requireTitle, isOn: isOn)
                .disabled(lock.isChecking)
                .accessibilityIdentifier("servers.appLock")
            if let failure = lock.failure {
                AppLockFailureLabel(failure: failure)
            }
        } footer: {
            Text("Arrayed locks as soon as you leave it. Its API keys can then be read only after you unlock it.")
        }
    }

    /// Shows what is stored, and changes only after the system has checked the device owner.
    private var isOn: Binding<Bool> {
        Binding {
            lock.isEnabled
        } set: { isOn in
            let reason =
                isOn ? String(localized: "Turn on the app lock.") : String(localized: "Turn off the app lock.")
            Task { await lock.setEnabled(isOn, reason: reason) }
        }
    }
}

private struct AppLockFailureLabel: View {
    let failure: AppLockError

    var body: some View {
        Label {
            switch failure {
            case .noPasscode: Text("This device has no passcode. Set one in the Settings app first.")
            case .store: Text("Your saved servers could not be opened.")
            case .failed, .cancelled: Text("That did not work. Try again.")
            }
        } icon: {
            Image(systemName: "exclamationmark.triangle")
        }
        .font(.subheadline)
        .foregroundStyle(Color.warningText)
    }
}

extension OwnerCheckMethod {
    fileprivate var unlockTitle: LocalizedStringKey {
        switch self {
        case .faceID: "Unlock with Face ID"
        case .touchID: "Unlock with Touch ID"
        case .passcode: "Unlock with Passcode"
        }
    }

    fileprivate var requireTitle: LocalizedStringKey {
        switch self {
        case .faceID: "Require Face ID"
        case .touchID: "Require Touch ID"
        case .passcode: "Require Passcode"
        }
    }
}
