import Observation
import SwiftUI
import UnraidAPI

/// The app's only way to change something on a server.
///
/// An action waits here until the user confirms it in the dialog of ``SwiftUICore/View/confirmsActions(_:permission:)``.
/// Only a mutation that can be undone in the app is sent right after the user's tap. Each confirmation sends one
/// request, and nothing is repeated.
@MainActor
@Observable
final class ActionRunner {
    struct Request {
        let summary: ConfirmationSummary
        /// The name of the container, VM, or other object, as the server reports it.
        let target: ServerText?
        fileprivate let run: @MainActor () async throws(UnraidAPIError) -> Void
        fileprivate let refresh: @MainActor () async -> Void
    }

    /// Waits for the user's decision.
    fileprivate(set) var request: Request?
    /// Why the last action failed, until the user has read it.
    fileprivate(set) var failure: UnraidAPIError?
    private(set) var isRunning = false
    private let client: UnraidClient

    init(client: UnraidClient) {
        self.client = client
    }

    /// Asks the user to confirm `mutation`. Nothing is sent before that.
    ///
    /// - Parameter refresh: Reads the new state from the server afterwards.
    func ask(
        for mutation: some MutationOperation,
        target: ServerText?,
        refresh: @escaping @MainActor () async -> Void
    ) {
        guard !isRunning else { return }
        request = makeRequest(for: mutation, target: target, refresh: refresh)
    }

    /// Sends a mutation that can be undone in the app. Call it only from the action of a button that names what
    /// happens. Any other mutation goes through the dialog instead.
    func performReversible(
        _ mutation: some MutationOperation,
        refresh: @escaping @MainActor () async -> Void
    ) async {
        guard mutation.confirmation.impact == .reversible else {
            return ask(for: mutation, target: nil, refresh: refresh)
        }
        await send(makeRequest(for: mutation, target: nil, refresh: refresh))
    }

    private func makeRequest(
        for mutation: some MutationOperation,
        target: ServerText?,
        refresh: @escaping @MainActor () async -> Void
    ) -> Request {
        let client = client
        return Request(
            summary: mutation.confirmation,
            target: target,
            run: { () async throws(UnraidAPIError) in
                let pending = client.prepare(mutation)
                _ = try await client.perform(pending.confirm())
            },
            refresh: refresh
        )
    }

    /// Sends the request that waits. Only the confirmation dialog calls this, after the user's tap.
    func userDidConfirm() async {
        guard let request else { return }
        self.request = nil
        await send(request)
    }

    private func send(_ request: Request) async {
        guard !isRunning else { return }
        isRunning = true
        defer { isRunning = false }
        do {
            try await request.run()
        } catch {
            failure = error
        }
        // The server may have acted even if its answer did not arrive, so the state is read in any case.
        await request.refresh()
    }

    func userDidCancel() {
        request = nil
    }
}

private struct ActionConfirmation: ViewModifier {
    let runner: ActionRunner
    let permission: String

    func body(content: Content) -> some View {
        content
            .alert(
                runner.request.map { Text($0.summary.title) } ?? Text(verbatim: ""),
                isPresented: Binding(get: { runner.request != nil }, set: { _ in }),
                presenting: runner.request
            ) { request in
                Button("Cancel", role: .cancel) { runner.userDidCancel() }
                Button(role: request.summary.impact == .destructive ? .destructive : nil) {
                    Task { await runner.userDidConfirm() }
                } label: {
                    Text(request.summary.confirmButton)
                }
                .accessibilityIdentifier("action.confirm")
            } message: { request in
                if let target = request.target {
                    Text(verbatim: "\(target.value.prefix(100))\n\n") + Text(request.summary.message)
                } else {
                    Text(request.summary.message)
                }
            }
            .alert(
                "Action Failed",
                isPresented: Binding(get: { runner.failure != nil }, set: { _ in }),
                presenting: runner.failure
            ) { _ in
                Button("OK", role: .cancel) { runner.failure = nil }
            } message: { failure in
                message(for: failure)
            }
    }

    private func message(for failure: UnraidAPIError) -> Text {
        switch failure {
        case .permissionDenied:
            Text("The API key may only read. To allow this action, add this permission to the key on your server:")
                + Text(verbatim: "\n\n\(permission)")
        case .graphQL, .httpStatus(400):
            Text("The server refused the action.")
        case .network(.timedOut), .network(.cannotConnect), .network(.other), .httpStatus(502), .httpStatus(504):
            Text("The server did not answer in time. Check its state before you try again.")
        default:
            Text(failure.advice)
        }
    }
}

extension View {
    /// Shows the confirmation dialog for the actions of `runner`, and why an action failed.
    ///
    /// - Parameter permission: The permission that the actions need, such as `DOCKER:UPDATE_ANY`.
    func confirmsActions(_ runner: ActionRunner, permission: String) -> some View {
        modifier(ActionConfirmation(runner: runner, permission: permission))
    }
}
