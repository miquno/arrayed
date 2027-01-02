import Observation
import SwiftUI
import UnraidAPI

/// Keeps the latest answer to one query, only in memory.
///
/// The last answer stays on screen if a later request fails, together with the error.
@MainActor
@Observable
final class QueryModel<Query: QueryOperation> where Query.Response: Equatable {
    private(set) var value: Query.Response?
    private(set) var error: UnraidAPIError?
    /// Grows with every ``retry()``, which restarts the updates.
    private(set) var attempt = 0
    @ObservationIgnored private var lastLoad: ContinuousClock.Instant?
    private let client: UnraidClient
    private let query: Query

    init(client: UnraidClient, query: Query) {
        self.client = client
        self.query = query
    }

    /// The error that replaces the content: nothing was loaded yet, or the server no longer lets Arrayed read it.
    var blockingError: UnraidAPIError? {
        guard let error, value == nil || error.needsUserAction else { return nil }
        return error
    }

    func load() async {
        do {
            let answer = try await client.send(query)
            // An equal answer changes nothing, so no view has to be drawn again.
            if answer != value { value = answer }
            if error != nil { error = nil }
        } catch {
            // A cancelled request says nothing about the server: the view that asked is gone.
            guard !Task.isCancelled else { return }
            if error != .cancelled, error != self.error { self.error = error }
        }
        lastLoad = .now
    }

    func retry() {
        error = nil
        lastLoad = nil
        attempt += 1
    }

    /// Loads whenever the last answer is older than `interval`, until the task is cancelled or only the user can
    /// solve the problem.
    func keepUpdated(every interval: Duration) async {
        while !Task.isCancelled, error?.needsUserAction != true {
            let pause = pause(for: interval)
            if let next = lastLoad?.advanced(by: pause), next > .now {
                // The tolerance lets the device wake up for several things at once, which saves energy.
                try? await Task.sleep(until: next, tolerance: pause / 10)
            } else {
                await load()
            }
        }
    }

    /// Asks less often in Low Power Mode, and gives a server with problems time to recover.
    private func pause(for interval: Duration) -> Duration {
        let interval = ProcessInfo.processInfo.isLowPowerModeEnabled ? interval * 3 : interval
        return switch error {
        case nil: interval
        case .rateLimited: max(interval, .seconds(60))
        default: max(interval, .seconds(15))
        }
    }
}

extension EnvironmentValues {
    /// Whether the window is in the background, where nothing is loaded.
    @Entry var isInBackground = false
}

extension View {
    /// Keeps `model` up to date while this view is on screen.
    func keepsUpdated<Query>(_ model: QueryModel<Query>, every interval: Duration) -> some View {
        modifier(Updates(model: model, interval: interval))
    }
}

private struct Updates<Query: QueryOperation>: ViewModifier where Query.Response: Equatable {
    private struct Trigger: Equatable {
        let attempt: Int
        let isInBackground: Bool
    }

    let model: QueryModel<Query>
    let interval: Duration
    @Environment(\.isInBackground) private var isInBackground

    func body(content: Content) -> some View {
        content.task(id: Trigger(attempt: model.attempt, isInBackground: isInBackground)) {
            if !isInBackground {
                await model.keepUpdated(every: interval)
            }
        }
    }
}
