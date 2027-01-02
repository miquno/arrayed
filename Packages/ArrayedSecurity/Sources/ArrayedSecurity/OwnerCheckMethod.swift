import LocalAuthentication

/// How the device checks its owner, to name it in the app. The system decides what it really asks for.
public enum OwnerCheckMethod: Sendable {
    case faceID
    case touchID
    case passcode

    /// Asks the system, without a prompt.
    public static var current: OwnerCheckMethod {
        let context = LAContext()
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil) else { return .passcode }
        return switch context.biometryType {
        case .faceID: .faceID
        case .touchID: .touchID
        default: .passcode
        }
    }
}
