import Foundation
import LocalAuthentication

/// Asks for Face ID, Touch ID, or the device passcode. Tests replace it.
protocol DeviceOwner: Sendable {
    /// Returns the successful check. Only the Keychain items read with it are open, and only until it is invalidated.
    ///
    /// - Parameter reason: Shown by the system. Must not contain server data.
    func check(reason: String) async throws(AppLockError) -> sending LAContext
}

/// Why the app stays locked. No case opens anything.
public enum AppLockError: Error, Sendable, Equatable {
    /// The user or the system ended the check, or the app was locked again meanwhile.
    case cancelled
    /// The check did not succeed.
    case failed
    /// The device has no passcode, so there is nothing to check against.
    case noPasscode
    /// The check succeeded, but the servers could not be read or protected.
    case store(ServerStoreError)
}

struct LocalDeviceOwner: DeviceOwner {
    func check(reason: String) async throws(AppLockError) -> sending LAContext {
        let context = LAContext()
        do {
            guard try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) else {
                throw AppLockError.failed
            }
        } catch {
            throw Self.reason(for: error)
        }
        // From here on, the Keychain answers or fails. It must not ask again at a moment the user does not expect.
        context.interactionNotAllowed = true
        return context
    }

    static func reason(for error: any Error) -> AppLockError {
        switch (error as? LAError)?.code {
        case .userCancel, .appCancel, .systemCancel, .notInteractive: .cancelled
        case .passcodeNotSet: .noPasscode
        default: .failed
        }
    }
}
