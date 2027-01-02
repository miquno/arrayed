import Foundation

@testable import ArrayedSecurity

/// A server store in the real Keychain, under its own service names. Everything is removed again with the instance.
final class TestStore {
    let store: ServerProfileStore
    private let namespace = "com.miquno.arrayed.tests.\(UUID().uuidString)"
    private let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)

    init() {
        let marker = InstallationMarker(url: folder.appending(path: "installed"))
        store = ServerProfileStore(storage: Keychain(), marker: marker, namespace: namespace)
    }

    deinit {
        for kind in [".server-profile", ".server-secrets", ".last-server"] {
            try? Keychain().removeAll(service: namespace + kind)
        }
        try? FileManager.default.removeItem(at: folder)
    }
}
