import SwiftUI
import UnraidAPI

/// One virtual machine: its state and its actions. The server reports nothing else about it.
struct MachineView: View {
    static let permission = "VMS:UPDATE_ANY"

    let id: ServerText
    let data: ServerData

    private var machine: VirtualMachinesQuery.Machine? {
        data.machines.value?.machines.first { $0.id == id }
    }

    var body: some View {
        Group {
            if let machine {
                page(for: machine)
            } else {
                EmptySectionView(title: "This VM no longer exists.", icon: "desktopcomputer")
            }
        }
        .keepsUpdated(data.machines, every: .seconds(15))
        .keepsUpdated(data.keyRights, every: .seconds(3600))
        .navigationTitle(machine?.name.map { Text(verbatim: $0.value) } ?? Text("VM"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func page(for machine: VirtualMachinesQuery.Machine) -> some View {
        let isReadOnly = data.keyRights.value?.allowsChanges(to: .virtualMachines) == false
        let available = isReadOnly ? [] : machine.availableActions
        return List {
            Section {
                ActionHeader(
                    icon: "desktopcomputer",
                    state: machine.state.runState,
                    isRunning: data.machineActions.isRunning,
                    buttons: [machine.state.switchAction, .restart, .shutDown].map { action in
                        ActionButton(
                            title: action.title,
                            icon: action.icon,
                            id: "machine.\(action)",
                            ask: available.contains(action) ? { ask(for: action, on: machine) } : nil
                        )
                    }
                )
            }
            if isReadOnly {
                ReadOnlyNotice(permission: Self.permission)
            }
            if available.contains(.forceStop) {
                Section {
                    Button(role: .destructive) {
                        ask(for: .forceStop, on: machine)
                    } label: {
                        Text("Force Stop").foregroundStyle(Color.warningText)
                    }
                    .disabled(data.machineActions.isRunning)
                    .accessibilityIdentifier("machine.forceStop")
                } footer: {
                    Text("Only if the VM no longer responds.")
                }
            }
        }
        .refreshable { await data.machines.load() }
    }

    private func ask(for action: VirtualMachinesQuery.Machine.Action, on machine: VirtualMachinesQuery.Machine) {
        let machines = data.machines
        data.machineActions.ask(for: machine.mutation(for: action), target: machine.name) {
            await machines.load()
        }
    }
}

extension VirtualMachinesQuery.Machine.State {
    /// The first button changes with the state, so that there are never more than three.
    fileprivate var switchAction: VirtualMachinesQuery.Machine.Action {
        switch self {
        case .running, .idle: .pause
        case .paused: .resume
        case .shutOff, .crashed, .shuttingDown, .suspended, .noState, .unknown: .start
        }
    }
}

extension VirtualMachinesQuery.Machine.Action {
    fileprivate var title: LocalizedStringKey {
        switch self {
        case .start: "Start"
        case .resume: "Resume"
        case .restart: "Restart"
        case .pause: "Pause"
        case .shutDown: "Shut Down"
        case .forceStop: "Force Stop"
        }
    }

    fileprivate var icon: String {
        switch self {
        case .start, .resume: "play.fill"
        case .restart: "arrow.clockwise"
        case .pause: "pause.fill"
        case .shutDown: "stop.fill"
        case .forceStop: "bolt.slash.fill"
        }
    }
}
