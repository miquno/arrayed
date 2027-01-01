import SwiftUI
import UnraidAPI

/// What the list of servers says about the connection to one of them.
enum ServerStatus: Equatable {
    case checking
    case connected
    /// The server was not asked.
    case notConnected
    case failed(UnraidAPIError)

    /// A server that answers is connected, even if the API key does not allow what was asked.
    init(_ error: UnraidAPIError) {
        self = error == .permissionDenied ? .connected : .failed(error)
    }

    var title: LocalizedStringKey {
        switch self {
        case .checking: "Checking…"
        case .connected: "Connected"
        case .notConnected: "Not Connected"
        case .failed(let error): error.title
        }
    }

    var color: Color {
        switch self {
        case .checking, .notConnected: .gray
        case .connected: .green
        case .failed: .red
        }
    }
}
