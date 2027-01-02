import SwiftUI
import UnraidAPI

/// The Docker containers of the open server.
struct ContainersView: View {
    let model: QueryModel<ContainersQuery>

    var body: some View {
        QueryContent(
            model,
            permission: "DOCKER:READ_ANY",
            serverErrorAdvice: "Docker may be turned off on the server."
        ) { answer in
            if answer.containers.isEmpty {
                EmptySectionView(title: "No Containers", icon: "shippingbox")
            } else {
                List(answer.containers) { container in
                    StateRow(
                        icon: "shippingbox",
                        name: container.name,
                        state: container.runState,
                        port: container.mainPort
                    )
                }
            }
        }
        .keepsUpdated(model, every: .seconds(15))
        .navigationTitle("Docker")
    }
}

extension ContainersQuery.Container {
    var runState: RunState {
        switch state {
        case .running: isUnhealthy ? .unhealthy : .started
        case .paused: .paused
        case .exited: .stopped
        case .unknown: .unknown
        }
    }

    /// The lowest TCP port the container offers on the server, where its web interface usually is, or else the
    /// lowest of any kind. Docker lists the ports in no particular order.
    var mainPort: Int? {
        let published = ports.filter { $0.publicPort != nil }
        let preferred = published.filter { $0.type == .tcp }
        return (preferred.isEmpty ? published : preferred).compactMap(\.publicPort).min()
    }
}
