import SwiftUI
import UnraidAPI

/// One container: its state, its actions, and what the server knows about it.
struct ContainerView: View {
    static let permission = "DOCKER:UPDATE_ANY"

    let id: ServerText
    let data: ServerData
    @State private var webInterface: QueryModel<ContainerWebInterfaceQuery>

    init(id: ServerText, data: ServerData) {
        self.id = id
        self.data = data
        _webInterface = State(initialValue: data.webInterface(of: id))
    }

    /// The address answers only while the container runs, and older servers do not know it.
    private var hasWebInterface: Bool {
        container?.state == .running && data.versions.value?.supportsContainerWebInterface == true
    }

    private var container: ContainersQuery.Container? {
        data.containers.value?.containers.first { $0.id == id }
    }

    var body: some View {
        Group {
            if let container {
                page(for: container)
            } else {
                // An update gives a container a new identifier.
                EmptySectionView(title: "This container no longer exists.", icon: "shippingbox")
            }
        }
        .keepsUpdated(data.containers, every: .seconds(15))
        .keepsUpdated(data.keyRights, every: .seconds(3600))
        .keepsUpdated(data.versions, every: .seconds(3600))
        .task(id: hasWebInterface) {
            if hasWebInterface { await webInterface.load() }
        }
        .navigationTitle(container?.name.map { Text(verbatim: $0.value) } ?? Text("Container"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func page(for container: ContainersQuery.Container) -> some View {
        let isReadOnly = data.isReadOnly(for: .docker)
        return List {
            Section {
                ActionHeader(
                    icon: "shippingbox",
                    state: container.runState,
                    isRunning: data.containerActions.isRunning,
                    buttons: buttons(for: container, isReadOnly: isReadOnly)
                )
            }
            if isReadOnly {
                ReadOnlyNotice(permission: Self.permission)
            }
            if hasWebInterface, let address = webInterface.value?.address {
                Section {
                    ExternalLink("Open Web Interface", destination: address, showsAddress: true)
                }
            }
            Section {
                DetailRow("Details", text: container.status)
                LabeledContent("Starts Automatically") {
                    Text(container.startsAutomatically ? "Yes" : "No")
                }
            }
            if !container.ports.isEmpty {
                Section("Ports") {
                    ForEach(container.uniquePorts, id: \.self) { PortRow(port: $0) }
                }
            }
            Section {
                DetailRow("Image", text: container.image)
                LabeledContent("Created") {
                    Text(container.creationDate, format: .dateTime.day().month().year())
                }
            }
        }
        .refreshable { await data.containers.load() }
    }

    private func buttons(for container: ContainersQuery.Container, isReadOnly: Bool) -> [ActionButton] {
        let supportsRestart = data.versions.value?.supportsContainerRestart == true
        let available = isReadOnly ? [] : container.availableActions(supportsRestart: supportsRestart)
        return ContainersQuery.Container.Action.allCases.map { action in
            ActionButton(
                title: action.title,
                icon: action.icon,
                id: "container.\(action)",
                ask: available.contains(action) ? { ask(for: action, on: container) } : nil
            )
        }
    }

    private func ask(for action: ContainersQuery.Container.Action, on container: ContainersQuery.Container) {
        let containers = data.containers
        data.containerActions.ask(for: container.mutation(for: action), target: container.name) {
            await containers.load()
        }
    }
}

/// A title and a text from the server, which may be long.
struct DetailRow: View {
    private let title: LocalizedStringKey
    private let text: ServerText
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(_ title: LocalizedStringKey, text: ServerText) {
        self.title = title
        self.text = text
    }

    var body: some View {
        LabeledContent(title) {
            Text(verbatim: text.value)
                .lineLimit(4)
                .multilineTextAlignment(dynamicTypeSize.isAccessibilitySize ? .leading : .trailing)
        }
    }
}

private struct PortRow: View {
    let port: ContainersQuery.Port

    var body: some View {
        LabeledContent {
            switch port.type {
            case .tcp: Text(verbatim: "TCP")
            case .udp: Text(verbatim: "UDP")
            case .unknown: EmptyView()
            }
        } label: {
            if let published = port.publicPort {
                Text(verbatim: "\(published) → \(inside)")
                    .accessibilityLabel("Port \(String(published)) on the server, \(inside) in the container")
            } else {
                Text("\(inside), not published")
            }
        }
        .monospacedDigit()
    }

    private var inside: String { port.privatePort.map(String.init) ?? "–" }
}

extension ContainersQuery.Container {
    /// Docker lists a port once for IPv4 and once for IPv6, in no particular order.
    fileprivate var uniquePorts: [ContainersQuery.Port] {
        Set(ports).sorted { first, second in
            let (a, b) = (first.publicPort ?? .max, second.publicPort ?? .max)
            guard a == b else { return a < b }
            return (first.privatePort ?? 0, first.type.rawValue) < (second.privatePort ?? 0, second.type.rawValue)
        }
    }
}

extension ContainersQuery.Container.Action {
    fileprivate var title: LocalizedStringKey {
        switch self {
        case .start: "Start"
        case .restart: "Restart"
        case .stop: "Stop"
        }
    }

    fileprivate var icon: String {
        switch self {
        case .start: "play.fill"
        case .restart: "arrow.clockwise"
        case .stop: "stop.fill"
        }
    }
}
