import LocalAuthentication
import Testing
import os

@testable import ArrayedSecurity

/// Answers the check without asking anybody.
final class TestDeviceOwner: DeviceOwner {
    private struct State {
        var failure: AppLockError?
        var checks = 0
        var duringCheck: (@Sendable () async -> Void)?
    }

    private let state = OSAllocatedUnfairLock(initialState: State())

    var checks: Int { state.withLock { $0.checks } }

    func fail(_ failure: AppLockError?) { state.withLock { $0.failure = failure } }

    /// Runs `action` while the system asks.
    func duringCheck(_ action: (@Sendable () async -> Void)?) { state.withLock { $0.duringCheck = action } }

    func check(reason: String) async throws(AppLockError) -> sending LAContext {
        let (failure, action) = state.withLock {
            $0.checks += 1
            return ($0.failure, $0.duringCheck)
        }
        await action?()
        if let failure { throw failure }
        return LAContext()
    }
}

/// For tests in which nobody may be asked.
struct NoDeviceOwner: DeviceOwner {
    func check(reason: String) async throws(AppLockError) -> sending LAContext {
        Issue.record("The device owner was asked")
        throw .failed
    }
}
