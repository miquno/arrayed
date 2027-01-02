import ArrayedSecurity
import Foundation
import Observation

/// The app lock, shared by all windows.
///
/// Locking hides everything at once and lets go of each window's server, client, and data. What is left is in the
/// Keychain, which asks for the device owner itself.
@MainActor
@Observable
final class AppLock {
    enum State {
        /// Nothing is known yet, so nothing is shown.
        case unknown
        case open
        case locked
    }

    private struct Window {
        weak var model: AppModel?
    }

    private(set) var state: State = .unknown
    private(set) var isEnabled = false
    /// How the system will probably ask. Only for texts.
    private(set) var method = OwnerCheckMethod.passcode
    /// Why the last check did not open or change anything. `nil` if the user ended it, which needs no explanation.
    private(set) var failure: AppLockError?
    /// Whether the system is asking right now.
    private(set) var isChecking = false
    @ObservationIgnored private var windows: [Window] = []
    /// Changes whenever the app is locked, so that an answer that arrives later opens nothing.
    @ObservationIgnored private var lockCount = 0
    /// Whether the app asked by itself since it was locked. After a cancelled check, it waits for the button.
    @ObservationIgnored private var hasAsked = false
    private let store: ServerProfileStore

    init(store: ServerProfileStore) {
        self.store = store
    }

    /// Lets go of the model's servers whenever the app is locked, also while its window is not on screen.
    func add(_ model: AppModel) {
        windows.removeAll { $0.model == nil || $0.model === model }
        windows.append(Window(model: model))
    }

    /// Finds out whether the lock is on. Without an answer, the app stays locked.
    func start() async {
        guard state == .unknown else { return }
        updateMethod()
        do {
            isEnabled = try await store.isLockEnabled()
            state = try await store.isLocked() ? .locked : .open
        } catch {
            isEnabled = true
            state = .locked
            failure = .store(error)
        }
    }

    /// Asks for the device owner and opens the app. `reason` is shown by the system.
    func unlock(reason: String) async {
        let count = lockCount
        await check { () async throws(AppLockError) in
            try await store.unlock(reason: reason)
            guard count == lockCount else { throw .cancelled }
            state = .open
        }
        // The app may have been locked only because the store did not answer at launch.
        if state == .open, let isEnabled = try? await store.isLockEnabled() { self.isEnabled = isEnabled }
    }

    /// Asks once after each time the app was locked, without a tap.
    func unlockOnce(reason: String) async {
        guard state == .locked, !hasAsked else { return }
        hasAsked = true
        await unlock(reason: reason)
    }

    /// The user may have changed Face ID or the passcode in the Settings app.
    func updateMethod() {
        method = .current
    }

    /// Turns the lock on or off. The app stays open.
    func setEnabled(_ isEnabled: Bool, reason: String) async {
        await check { () async throws(AppLockError) in
            try await store.setLockEnabled(isEnabled, reason: reason)
        }
        // After a failure, only the store knows how far the change got.
        self.isEnabled = (try? await store.isLockEnabled()) ?? true
    }

    /// Locks the app if the lock is on. Called when the user leaves the app.
    func lock() async {
        guard isEnabled else { return }
        lockCount += 1
        hasAsked = false
        // What is on screen and in memory goes first, without waiting for anything.
        state = .locked
        failure = nil
        for window in windows { window.model?.close() }
        await store.lock()
    }

    private func check(_ action: () async throws(AppLockError) -> Void) async {
        guard !isChecking else { return }
        isChecking = true
        failure = nil
        defer { isChecking = false }
        do {
            try await action()
        } catch {
            if error != .cancelled { failure = error }
        }
    }
}
