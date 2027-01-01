import ArrayedSecurity
import SwiftUI
import UnraidAPI

@main
struct ArrayedApp: App {
    private let servers = ServerProfileStore()

    var body: some Scene {
        WindowGroup {
            RootView(model: AppModel(store: servers))
                .task { await prepareServers() }
        }
    }

    /// Removes servers and credentials that the Keychain kept from an earlier installation.
    private func prepareServers() async {
        do {
            try await servers.prepare()
        } catch {
            // The store does the same before every access, so nothing left over is used meanwhile.
            ArrayedLog(category: "servers").notice("Leftover servers could not be checked at launch")
        }
    }
}
