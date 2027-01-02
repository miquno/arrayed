import SwiftUI
import UnraidAPI

/// What a container or virtual machine is doing, in the words and colors of Unraid.
enum RunState {
    case started
    case unhealthy
    case paused
    case suspended
    case shuttingDown
    case stopped
    case crashed
    case unknown

    var title: LocalizedStringKey {
        switch self {
        case .started: "Started"
        case .unhealthy: "Unhealthy"
        case .paused: "Paused"
        case .suspended: "Suspended"
        case .shuttingDown: "Shutting Down"
        case .stopped: "Stopped"
        case .crashed: "Crashed"
        case .unknown: "Unknown Status"
        }
    }

    var symbol: String {
        switch self {
        case .started: "play.fill"
        case .unhealthy, .crashed: "exclamationmark.triangle.fill"
        case .paused, .suspended: "pause.fill"
        case .shuttingDown, .stopped: "stop.fill"
        case .unknown: "questionmark"
        }
    }

    var color: Color {
        switch self {
        case .started: .green
        case .unhealthy, .paused, .suspended, .shuttingDown: .orange
        case .stopped, .crashed: .red
        case .unknown: .gray
        }
    }
}

/// One container or virtual machine in a list.
struct StateRow: View {
    let icon: String
    let name: ServerText?
    let state: RunState
    var port: Int?

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(.secondary)
                .frame(minWidth: 30)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                ServerTextLabel(name)
                    .fontWeight(.medium)
                    .lineLimit(2)
                HStack(spacing: 5) {
                    Image(systemName: state.symbol)
                        .font(.caption2)
                        .foregroundStyle(state.color)
                        .accessibilityHidden(true)
                    Text(state.title)
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            if let port {
                // A port is not a quantity, so it has no thousands separator.
                Text(verbatim: ":\(port)")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("Port \(String(port))")
            }
        }
        .accessibilityElement(children: .combine)
    }
}
