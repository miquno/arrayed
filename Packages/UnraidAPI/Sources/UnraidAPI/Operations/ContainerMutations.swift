import Foundation

/// Starts a stopped container.
///
/// Needs `DOCKER:UPDATE_ANY`.
public struct StartContainerMutation: MutationOperation {
    public typealias Response = ActionResponse

    public static let operationName = "ArrayedStartContainer"
    public static let document = "mutation ArrayedStartContainer($id: PrefixedID!) { docker { start(id: $id) { id } } }"

    public let variables: IdentifierVariables

    public init(id: ServerText) {
        variables = IdentifierVariables(id)
    }

    public var confirmation: ConfirmationSummary {
        ConfirmationSummary(
            title: "Start Container?",
            message: "The container starts on your server.",
            confirmButton: "Start",
            impact: .disruptive
        )
    }
}

/// Stops a running container.
///
/// Needs `DOCKER:UPDATE_ANY`.
public struct StopContainerMutation: MutationOperation {
    public typealias Response = ActionResponse

    public static let operationName = "ArrayedStopContainer"
    public static let document = "mutation ArrayedStopContainer($id: PrefixedID!) { docker { stop(id: $id) { id } } }"

    public let variables: IdentifierVariables

    public init(id: ServerText) {
        variables = IdentifierVariables(id)
    }

    public var confirmation: ConfirmationSummary {
        ConfirmationSummary(
            title: "Stop Container?",
            message: "Its services are not available until you start it again.",
            confirmButton: "Stop",
            impact: .destructive
        )
    }
}

/// Restarts a running container. Older API versions, such as 4.25.3, do not know this action.
///
/// Needs `DOCKER:UPDATE_ANY`.
public struct RestartContainerMutation: MutationOperation {
    public typealias Response = ActionResponse

    public static let operationName = "ArrayedRestartContainer"
    public static let document =
        "mutation ArrayedRestartContainer($id: PrefixedID!) { docker { restart(id: $id) { id } } }"

    public let variables: IdentifierVariables

    public init(id: ServerText) {
        variables = IdentifierVariables(id)
    }

    public var confirmation: ConfirmationSummary {
        ConfirmationSummary(
            title: "Restart Container?",
            message: "Its services are interrupted for a moment.",
            confirmButton: "Restart",
            impact: .destructive
        )
    }
}

extension ContainersQuery.Container {
    public enum Action: Sendable, CaseIterable {
        case start
        case restart
        case stop
    }

    /// The actions that the server accepts in the current state.
    ///
    /// - Parameter supportsRestart: See ``ServerVersionsQuery/Response/supportsContainerRestart``.
    public func availableActions(supportsRestart: Bool) -> [Action] {
        switch state {
        case .running: supportsRestart ? [.restart, .stop] : [.stop]
        // Docker refuses to start a paused container.
        case .paused: [.stop]
        case .exited: [.start]
        case .unknown: []
        }
    }

    public func mutation(for action: Action) -> any MutationOperation {
        switch action {
        case .start: StartContainerMutation(id: id)
        case .restart: RestartContainerMutation(id: id)
        case .stop: StopContainerMutation(id: id)
        }
    }
}
