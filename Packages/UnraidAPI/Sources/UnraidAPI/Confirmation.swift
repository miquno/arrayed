/// A mutation that the client prepared and that waits for the user's decision.
///
/// Created only by ``UnraidClient/prepare(_:)``. The confirmation dialog shows ``summary``; only when the
/// user confirms does it call ``confirm()``. Calls to `confirm()` belong in the app's single confirmation
/// flow, and CI rejects them anywhere else.
public struct PendingMutation<Mutation: MutationOperation>: ~Copyable, Sendable {
    private let mutation: Mutation

    package init(mutation: Mutation) {
        self.mutation = mutation
    }

    /// What the confirmation dialog shows.
    public var summary: ConfirmationSummary { mutation.confirmation }

    /// Turns the pending mutation into a single-use token after the user confirmed it.
    public consuming func confirm() -> ConfirmedMutation<Mutation> {
        ConfirmedMutation(mutation: mutation)
    }
}

/// A mutation the user explicitly confirmed.
///
/// The type cannot be copied and ``UnraidClient/perform(_:)`` consumes it, so one confirmation sends at
/// most one request: no retries, no replays. It has no public initializer.
public struct ConfirmedMutation<Mutation: MutationOperation>: ~Copyable, Sendable {
    package let mutation: Mutation

    package init(mutation: Mutation) {
        self.mutation = mutation
    }
}
