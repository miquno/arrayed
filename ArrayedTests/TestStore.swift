import Foundation
import LocalAuthentication
import Testing

@testable import ArrayedSecurity

/// A server store in the real Keychain, under its own service names. Everything is removed again with the instance.
final class TestStore {
    let store: ServerProfileStore
    private let namespace = "com.miquno.arrayed.tests.\(UUID().uuidString)"
    private let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)

    init(deviceOwner: any DeviceOwner = NoDeviceOwner()) {
        let marker = InstallationMarker(url: folder.appending(path: "installed"))
        store = ServerProfileStore(
            storage: Keychain(), marker: marker, deviceOwner: deviceOwner, namespace: namespace
        )
    }

    deinit {
        for kind in [".server-profile", ".server-secrets", ".last-server", ".app-lock"] {
            try? Keychain().removeAll(service: namespace + kind)
        }
        try? FileManager.default.removeItem(at: folder)
    }
}

/// For tests in which nobody may be asked.
struct NoDeviceOwner: DeviceOwner {
    func check(reason: String) async throws(AppLockError) -> sending LAContext {
        Issue.record("The device owner was asked")
        throw .failed
    }
}
