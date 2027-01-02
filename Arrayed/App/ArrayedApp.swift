import ArrayedSecurity
import SwiftUI
import UnraidAPI

@main
struct ArrayedApp: App {
    private let servers: ServerProfileStore
    private let lock: AppLock
    /// Of all windows together, so that the app stays open while one of them is in front.
    @Environment(\.scenePhase) private var scenePhase

    init() {
        servers = ServerProfileStore()
        lock = AppLock(store: servers)
    }

    var body: some Scene {
        WindowGroup {
            RootView(model: AppModel(store: servers, lock: lock))
                .modifier(BackgroundTracking())
                .task { await prepareServers() }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .background: Task { await lock.lock() }
            case .active: lock.updateMethod()
            default: break
            }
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

/// Tells the views of a window when it is in the background.
private struct BackgroundTracking: ViewModifier {
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content.environment(\.isInBackground, scenePhase == .background)
    }
}
