import Foundation
import Synchronization
import UnraidAPI

/// Answers each request with the next of its scripted answers, then repeats the last one. Uses no network.
final class ScriptedTransport: UnraidTransport {
    private let answers: [Result<String, UnraidAPIError>]
    private let count = Mutex(0)

    init(_ answers: Result<String, UnraidAPIError>...) {
        self.answers = answers
    }

    var requestCount: Int { count.withLock { $0 } }

    func send(_ request: GraphQLRequest) async throws(UnraidAPIError) -> TransportResponse {
        let index = count.withLock { count in
            defer { count += 1 }
            return min(count, answers.count - 1)
        }
        return TransportResponse(statusCode: 200, body: Data(try answers[index].get().utf8))
    }
}
