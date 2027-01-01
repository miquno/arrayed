import Observation
import UnraidAPI

/// Loads the versions of the open server.
@MainActor
@Observable
final class DashboardModel {
    enum State: Equatable {
        case idle
        case loading
        case loaded(ServerVersionsQuery.Response)
        case failed(UnraidAPIError)
    }

    private(set) var state: State = .idle
    private let client: UnraidClient

    init(client: UnraidClient) {
        self.client = client
    }

    func load() async {
        state = .loading
        do {
            state = .loaded(try await client.send(ServerVersionsQuery()))
        } catch .cancelled {
            state = .idle
        } catch {
            state = .failed(error)
        }
    }
}
