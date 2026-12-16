import ArrayedDemo
import Observation
import UnraidAPI

/// Loads the demo server's versions through the real client.
@MainActor
@Observable
final class DemoModel {
    enum State: Equatable {
        case idle
        case loading
        case loaded(ServerVersionsQuery.Response)
        case failed(UnraidAPIError)
    }

    private(set) var state: State = .idle
    private let client: UnraidClient

    init(client: UnraidClient = UnraidClient(transport: DemoTransport())) {
        self.client = client
    }

    func load() async {
        state = .loading
        do {
            state = .loaded(try await client.send(ServerVersionsQuery()))
        } catch {
            state = .failed(error)
        }
    }
}
