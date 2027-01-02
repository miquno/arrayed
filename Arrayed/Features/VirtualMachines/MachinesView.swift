import SwiftUI
import UnraidAPI

/// The virtual machines of the open server.
struct MachinesView: View {
    let data: ServerData

    var body: some View {
        QueryContent(
            data.machines,
            permission: "VMS:READ_ANY",
            serverErrorAdvice: "The VM service may be turned off on the server."
        ) { answer in
            if answer.machines.isEmpty {
                EmptySectionView(title: "No VMs", icon: "desktopcomputer")
            } else {
                List(answer.machines) { machine in
                    NavigationLink(value: MachineLink(id: machine.id)) {
                        StateRow(icon: "desktopcomputer", name: machine.name, state: machine.state.runState)
                    }
                }
            }
        }
        .keepsUpdated(data.machines, every: .seconds(15))
        .navigationTitle("VMs")
        .navigationDestination(for: MachineLink.self) { MachineView(id: $0.id, data: data) }
    }
}

private struct MachineLink: Hashable {
    let id: ServerText
}

extension VirtualMachinesQuery.Machine.State {
    var runState: RunState {
        switch self {
        case .running, .idle: .started
        case .paused: .paused
        case .suspended: .suspended
        case .shuttingDown: .shuttingDown
        case .shutOff: .stopped
        case .crashed: .crashed
        case .noState, .unknown: .unknown
        }
    }
}
