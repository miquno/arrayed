import ArrayedDemo
import ArrayedSecurity
import Observation
import UnraidAPI

/// Which server the app shows: the demo server, one the user added, or none yet.
@MainActor
@Observable
final class AppModel {
    /// The server on screen, with the client that talks to it.
    struct Session: Identifiable {
        enum ID: Hashable {
            case demo
            case server(ServerProfile.ID)
        }

        let id: ID
        /// The name the user gave the server. The demo server has none.
        let name: String?
        let client: UnraidClient

        var isDemo: Bool { id == .demo }
    }

    enum State {
        case loading
        case noServers
        case failed
        case open(Session)
    }

    private(set) var state: State = .loading
    private(set) var profiles: [ServerProfile] = []
    private let store: ServerProfileStore

    init(store: ServerProfileStore = ServerProfileStore()) {
        self.store = store
    }

    var session: Session? {
        if case .open(let session) = state { session } else { nil }
    }

    /// Loads the stored servers and opens the first one.
    func load() async {
        state = .loading
        do {
            profiles = try await store.contents().profiles
        } catch {
            state = .failed
            return
        }
        if let first = profiles.first {
            await open(first)
        } else {
            state = .noServers
        }
    }

    func open(_ profile: ServerProfile) async {
        do {
            let endpoint = try await store.endpoint(for: profile.id)
            let client = UnraidClient(transport: URLSessionTransport(endpoint: endpoint))
            state = .open(Session(id: .server(profile.id), name: profile.name, client: client))
        } catch {
            state = .failed
        }
    }

    func openDemo() {
        state = .open(Session(id: .demo, name: nil, client: UnraidClient(transport: DemoTransport())))
    }
}
