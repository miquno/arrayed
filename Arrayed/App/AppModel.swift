import ArrayedDemo
import ArrayedSecurity
import Foundation
import Observation
import UnraidAPI

/// Which server the app shows: the demo server, one the user added, or none yet.
@MainActor
@Observable
final class AppModel {
    /// The server on screen, with the client that talks to it.
    struct Session: Identifiable {
        enum ServerID: Hashable {
            case demo
            case server(ServerProfile.ID)
        }

        /// New each time a server is opened, so that no screen keeps the client of an earlier session.
        let id = UUID()
        let server: ServerID
        /// The name the user gave the server. The demo server has none.
        fileprivate(set) var name: String?
        let client: UnraidClient
        let data: ServerData

        @MainActor
        init(server: ServerID, name: String?, client: UnraidClient) {
            self.server = server
            self.name = name
            self.client = client
            data = ServerData(client: client)
        }

        var isDemo: Bool { server == .demo }
    }

    enum State {
        /// Nothing is loaded: the app is starting or locked.
        case loading
        case noServers
        case failed
        case open(Session)
    }

    private(set) var state: State = .loading
    private(set) var profiles: [ServerProfile] = []
    /// The server that opens at every launch. `nil` opens the last one.
    private(set) var startServer: ServerProfile.ID?
    /// Stored servers whose data is damaged. They can only be removed.
    private(set) var unreadable: [ServerProfile.ID] = []
    /// Changes with every ``close()``, so that an answer that arrives later brings nothing back.
    @ObservationIgnored private var closeCount = 0
    /// Shared by all windows.
    let lock: AppLock
    private let store: ServerProfileStore
    private let connect: (ServerEndpoint) -> any UnraidTransport

    /// - Parameters:
    ///   - lock: The lock of the same store.
    ///   - connect: Makes the connection to a stored server. Tests use one without a network.
    init(
        store: ServerProfileStore = ServerProfileStore(),
        lock: AppLock? = nil,
        connect: @escaping (ServerEndpoint) -> any UnraidTransport = { URLSessionTransport(endpoint: $0) }
    ) {
        self.store = store
        self.lock = lock ?? AppLock(store: store)
        self.connect = connect
    }

    var session: Session? {
        if case .open(let session) = state { session } else { nil }
    }

    /// Loads the stored servers and opens the one chosen for the start, the one that was open last, or the first one.
    func load() async {
        state = .loading
        let count = closeCount
        do {
            try await readServers()
        } catch {
            if count == closeCount { await fail(error) }
            return
        }
        let last = try? await store.lastOpened()
        guard count == closeCount else { return }
        let preferred = [startServer, last].lazy.compactMap { id in self.profiles.first { $0.id == id } }
        if let profile = preferred.first ?? profiles.first {
            await open(profile)
        } else {
            state = unreadable.isEmpty ? .noServers : .failed
        }
    }

    /// Lets go of everything that was read from the store or a server. ``load()`` starts again.
    func close() {
        closeCount += 1
        state = .loading
        profiles = []
        startServer = nil
        unreadable = []
    }

    func open(_ profile: ServerProfile) async {
        let count = closeCount
        do {
            let client = try await client(for: profile.id)
            guard count == closeCount else { return }
            state = .open(Session(server: .server(profile.id), name: profile.name, client: client))
        } catch {
            if count == closeCount { await fail(error) }
            return
        }
        // If this fails, another server opens at the next launch, which is no reason to bother anyone.
        try? await store.setLastOpened(profile.id)
    }

    func openDemo(_ scenario: DemoScenario = .standard) {
        let client = UnraidClient(transport: DemoTransport(scenario: scenario))
        state = .open(Session(server: .demo, name: nil, client: client))
    }

    /// Asks a stored server for its versions to see whether the connection works.
    ///
    /// A server with plain HTTP is asked only while it is open. Its API key travels unencrypted, which a look at
    /// the list does not justify.
    func status(of profile: ServerProfile) async -> ServerStatus {
        let client: UnraidClient
        if let session, session.server == .server(profile.id) {
            client = session.client
        } else if profile.security != .plainHTTPAcknowledged, let other = try? await self.client(for: profile.id) {
            client = other
        } else {
            return .notConnected
        }
        do {
            _ = try await client.send(ServerVersionsQuery())
            return .connected
        } catch {
            return ServerStatus(error)
        }
    }

    /// Updates the list of servers, for example after another window changed it.
    func refreshServers() async {
        try? await readServers()
        if case .server(let id) = session?.server, !profiles.contains(where: { $0.id == id }) {
            await load()
        }
    }

    /// The credentials of a stored server, to change the server without entering them again.
    func secrets(for id: ServerProfile.ID) async throws(ServerStoreError) -> ServerSecrets {
        try await store.secrets(for: id)
    }

    /// Stores a new or changed server and opens it.
    func save(_ profile: ServerProfile, secrets: ServerSecrets) async throws(ServerStoreError) {
        try await store.save(profile, secrets: secrets)
        try? await readServers()
        await open(profile)
    }

    /// Stores a new name. An open server stays open, with its connection and its data.
    func rename(_ profile: ServerProfile, secrets: ServerSecrets) async throws(ServerStoreError) {
        try await store.save(profile, secrets: secrets)
        try? await readServers()
    }

    /// Removes a server with its credentials from this device. Nothing changes on the server itself.
    func remove(_ id: ServerProfile.ID) async throws(ServerStoreError) {
        try await store.remove(id)
        try? await readServers()
        // Opening something else also lets go of the client, which holds the API key.
        let isOpen = session?.server == .server(id)
        if isOpen || session == nil {
            await load()
        }
    }

    /// Chooses the server that opens at every launch, or `nil` for the last one. What is open now stays open.
    func setStartServer(_ id: ServerProfile.ID?) async {
        startServer = id
        try? await store.setStartServer(id)
        // If that failed, this shows what is really stored.
        try? await readServers()
    }

    private func fail(_ error: ServerStoreError) async {
        if error == .locked, lock.isEnabled {
            // The Keychain no longer accepts the last check, so the app has to ask again.
            await lock.lock()
        } else {
            state = .failed
        }
    }

    private func client(for id: ServerProfile.ID) async throws(ServerStoreError) -> UnraidClient {
        UnraidClient(transport: connect(try await store.endpoint(for: id)))
    }

    private func readServers() async throws(ServerStoreError) {
        let count = closeCount
        let contents = try await store.contents()
        let startServer = try await store.startServer()
        guard count == closeCount else { throw .locked }
        profiles = contents.profiles
        self.startServer = startServer
        unreadable = contents.unreadable
        // The open server may have got a new name, here or in another window.
        if case .open(var session) = state, let profile = profiles.first(where: { .server($0.id) == session.server }),
            session.name != profile.name
        {
            session.name = profile.name
            state = .open(session)
        }
    }
}
