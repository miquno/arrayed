import Foundation

/// Starts a virtual machine that is shut off.
///
/// Needs `VMS:UPDATE_ANY`.
public struct StartMachineMutation: MutationOperation {
    public typealias Response = ActionResponse

    public static let operationName = "ArrayedStartMachine"
    public static let document = "mutation ArrayedStartMachine($id: PrefixedID!) { vm { start(id: $id) } }"

    public let variables: IdentifierVariables

    public init(id: ServerText) {
        variables = IdentifierVariables(id)
    }

    public var confirmation: ConfirmationSummary {
        ConfirmationSummary(
            title: "Start VM?",
            message: "The VM starts on your server.",
            confirmButton: "Start",
            impact: .disruptive
        )
    }
}

/// Shuts a virtual machine down. The server waits about 10 seconds for it and then turns it off.
///
/// Needs `VMS:UPDATE_ANY`.
public struct ShutDownMachineMutation: MutationOperation {
    public typealias Response = ActionResponse

    public static let operationName = "ArrayedShutDownMachine"
    public static let document = "mutation ArrayedShutDownMachine($id: PrefixedID!) { vm { stop(id: $id) } }"

    public let variables: IdentifierVariables

    public init(id: ServerText) {
        variables = IdentifierVariables(id)
    }

    public var confirmation: ConfirmationSummary {
        ConfirmationSummary(
            title: "Shut Down VM?",
            message: "If the VM needs longer than about 10 seconds, the server turns it off, and unsaved work is lost.",
            confirmButton: "Shut Down",
            impact: .destructive
        )
    }
}

/// Shuts a virtual machine down and starts it again. The server starts it only if it shuts down within about
/// 10 seconds.
///
/// Needs `VMS:UPDATE_ANY`.
public struct RestartMachineMutation: MutationOperation {
    public typealias Response = ActionResponse

    public static let operationName = "ArrayedRestartMachine"
    public static let document = "mutation ArrayedRestartMachine($id: PrefixedID!) { vm { reboot(id: $id) } }"

    public let variables: IdentifierVariables

    public init(id: ServerText) {
        variables = IdentifierVariables(id)
    }

    public var confirmation: ConfirmationSummary {
        ConfirmationSummary(
            title: "Restart VM?",
            message: "If the VM needs longer than about 10 seconds to shut down, you have to start it again yourself.",
            confirmButton: "Restart",
            impact: .destructive
        )
    }
}

/// Pauses a running virtual machine.
///
/// Needs `VMS:UPDATE_ANY`.
public struct PauseMachineMutation: MutationOperation {
    public typealias Response = ActionResponse

    public static let operationName = "ArrayedPauseMachine"
    public static let document = "mutation ArrayedPauseMachine($id: PrefixedID!) { vm { pause(id: $id) } }"

    public let variables: IdentifierVariables

    public init(id: ServerText) {
        variables = IdentifierVariables(id)
    }

    public var confirmation: ConfirmationSummary {
        ConfirmationSummary(
            title: "Pause VM?",
            message: "The VM does not respond until you resume it.",
            confirmButton: "Pause",
            impact: .disruptive
        )
    }
}

/// Resumes a paused virtual machine.
///
/// Needs `VMS:UPDATE_ANY`.
public struct ResumeMachineMutation: MutationOperation {
    public typealias Response = ActionResponse

    public static let operationName = "ArrayedResumeMachine"
    public static let document = "mutation ArrayedResumeMachine($id: PrefixedID!) { vm { resume(id: $id) } }"

    public let variables: IdentifierVariables

    public init(id: ServerText) {
        variables = IdentifierVariables(id)
    }

    public var confirmation: ConfirmationSummary {
        ConfirmationSummary(
            title: "Resume VM?",
            message: "The VM continues where it was paused.",
            confirmButton: "Resume",
            impact: .disruptive
        )
    }
}

/// Turns a virtual machine off without shutting it down.
///
/// Needs `VMS:UPDATE_ANY`.
public struct ForceStopMachineMutation: MutationOperation {
    public typealias Response = ActionResponse

    public static let operationName = "ArrayedForceStopMachine"
    public static let document = "mutation ArrayedForceStopMachine($id: PrefixedID!) { vm { forceStop(id: $id) } }"

    public let variables: IdentifierVariables

    public init(id: ServerText) {
        variables = IdentifierVariables(id)
    }

    public var confirmation: ConfirmationSummary {
        ConfirmationSummary(
            title: "Force Stop VM?",
            message: "This is like pulling the plug. Unsaved work is lost, and data in the VM can be damaged.",
            confirmButton: "Force Stop",
            impact: .destructive
        )
    }
}

extension VirtualMachinesQuery.Machine {
    public enum Action: Sendable, CaseIterable {
        case start
        case resume
        case restart
        case pause
        case shutDown
        case forceStop
    }

    /// The actions that have an effect in the current state. The API refuses or silently ignores the others.
    public var availableActions: [Action] {
        switch state {
        case .running: [.restart, .pause, .shutDown, .forceStop]
        // The API ignores a request to shut down while it reports this state.
        case .idle: [.restart, .forceStop]
        // A paused machine cannot react to a request to shut down.
        case .paused: [.resume, .forceStop]
        case .shutOff: [.start]
        // A crashed machine has to be turned off before it can start again.
        case .crashed, .shuttingDown, .suspended: [.forceStop]
        case .noState, .unknown: []
        }
    }

    public func mutation(for action: Action) -> any MutationOperation {
        switch action {
        case .start: StartMachineMutation(id: id)
        case .resume: ResumeMachineMutation(id: id)
        case .restart: RestartMachineMutation(id: id)
        case .pause: PauseMachineMutation(id: id)
        case .shutDown: ShutDownMachineMutation(id: id)
        case .forceStop: ForceStopMachineMutation(id: id)
        }
    }
}
