import SwiftUI
import UIKit

extension View {
    /// Covers the window while the app is locked, and, with the lock on, whenever the app is not in front, so that
    /// the app switcher shows nothing.
    func covered(by lock: AppLock) -> some View {
        modifier(LockCover(lock: lock))
    }
}

private struct LockCover: ViewModifier {
    let lock: AppLock
    @Environment(\.scenePhase) private var scenePhase

    private var isLocked: Bool { lock.state == .locked }

    func body(content: Content) -> some View {
        content
            .background {
                // The system's own prompt also makes the app inactive.
                WindowCover(isShown: isLocked || (lock.isEnabled && scenePhase != .active && !lock.isChecking)) {
                    if isLocked {
                        LockView(method: lock.method, failure: lock.failure, isChecking: lock.isChecking) {
                            Task { await lock.unlock(reason: Self.reason) }
                        }
                    } else {
                        Color(.systemGroupedBackground).ignoresSafeArea()
                    }
                }
                .accessibilityHidden(true)
            }
            .onChange(of: isLocked && scenePhase == .active, initial: true) { _, canAsk in
                if canAsk { Task { await lock.unlockOnce(reason: Self.reason) } }
            }
    }

    private static var reason: String { String(localized: "Unlock Arrayed to see your servers.") }
}

/// A window above this view's window. A view on top of the content would stay below its sheets and alerts.
private struct WindowCover<Cover: View>: UIViewRepresentable {
    let isShown: Bool
    @ViewBuilder let cover: Cover

    func makeUIView(context: Context) -> Anchor { Anchor() }

    func updateUIView(_ anchor: Anchor, context: Context) {
        anchor.cover = isShown ? cover : nil
    }

    static func dismantleUIView(_ anchor: Anchor, coordinator: ()) {
        anchor.cover = nil
    }

    final class Anchor: UIView {
        var cover: Cover? {
            didSet { update() }
        }
        private var coverWindow: UIWindow?
        private var host: UIHostingController<Cover>?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            update()
        }

        private func update() {
            guard let cover, let scene = window?.windowScene else {
                coverWindow?.isHidden = true
                coverWindow = nil
                host = nil
                return
            }
            if let host {
                host.rootView = cover
                return
            }
            let host = UIHostingController(rootView: cover)
            host.view.accessibilityViewIsModal = true
            let coverWindow = UIWindow(windowScene: scene)
            coverWindow.windowLevel = .alert + 1
            coverWindow.rootViewController = host
            coverWindow.isHidden = false
            self.host = host
            self.coverWindow = coverWindow
        }
    }
}
