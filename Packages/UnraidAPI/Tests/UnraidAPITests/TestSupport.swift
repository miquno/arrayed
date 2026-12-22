import Foundation

@testable import UnraidAPI

/// Synthetic values only: documentation host names, fake keys.
enum Fixture {
    static let host = "tower.example"
    static let apiKey = "test-key-0000-not-real"
    static let credential = APICredential(apiKey)!
    static let endpoint = try! ServerEndpoint(baseURL: URL(string: "https://tower.example")!, credential: credential)

    static func json(_ string: String) -> Data { Data(string.utf8) }

    static let versionsResponse = json(#"{"data":{"info":{"versions":{"core":{"unraid":"7.2.0","api":"4.37.14"}}}}}"#)
}

/// A transport that answers with fixed responses and records what it was asked to send.
final class StubTransport: UnraidTransport, @unchecked Sendable {
    typealias Answer = Result<TransportResponse, UnraidAPIError>

    private let lock = NSLock()
    private var _requests: [GraphQLRequest] = []
    private let answer: @Sendable (_ operationName: String) -> Answer

    init(answer: @escaping @Sendable (_ operationName: String) -> Answer) {
        self.answer = answer
    }

    convenience init(statusCode: Int = 200, body: Data) {
        self.init { _ in .success(TransportResponse(statusCode: statusCode, body: body)) }
    }

    var requests: [GraphQLRequest] { lock.withLock { _requests } }

    func send(_ request: GraphQLRequest) async throws(UnraidAPIError) -> TransportResponse {
        lock.withLock { _requests.append(request) }
        return try answer(request.operationName).get()
    }
}

/// A test-only mutation; the app defines real mutations in later features.
struct RestartTestContainer: MutationOperation {
    static let operationName = "ArrayedTestRestart"
    static let document = """
        mutation ArrayedTestRestart($id: PrefixedID!) {
          docker { restart(id: $id) { id } }
        }
        """
    struct Variables: Encodable, Sendable { let id: String }
    struct Response: Decodable, Sendable {}

    var variables: Variables { Variables(id: "container:notes") }
    var confirmation: ConfirmationSummary {
        ConfirmationSummary(title: "Restart", message: "Restart notes?", confirmButton: "Restart", impact: .disruptive)
    }
}

/// A query whose document is actually a mutation. The client must refuse to send it.
struct DisguisedMutation: QueryOperation {
    static let operationName = "ArrayedDisguised"
    static let document = "mutation ArrayedDisguised { docker { stop(id: \"x\") { id } } }"
    struct Response: Decodable, Sendable {}
    var variables: NoVariables { NoVariables() }
}

/// A query that smuggles a mutation into the same document.
struct SmuggledMutation: QueryOperation {
    static let operationName = "ArrayedSmuggled"
    static let document = """
        query ArrayedSmuggled { info { versions { core { api } } } }
        mutation Other { docker { stop(id: "x") { id } } }
        """
    struct Response: Decodable, Sendable {}
    var variables: NoVariables { NoVariables() }
}

enum TestContainerState: String, UnknownCaseDecodable {
    case running = "RUNNING"
    case exited = "EXITED"
    case unknown
}

struct ContainerListQuery: QueryOperation {
    static let operationName = "ArrayedTestContainers"
    static let document = "query ArrayedTestContainers { docker { containers { names state } } }"
    var variables: NoVariables { NoVariables() }

    struct Response: Decodable, Sendable {
        struct Docker: Decodable, Sendable { let containers: BoundedList<Container> }
        struct Container: Decodable, Sendable {
            let names: BoundedList<ServerText>
            let state: TestContainerState
        }
        let docker: Docker
    }
}
