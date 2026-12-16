import Foundation

/// Sends typed GraphQL operations through one ``UnraidTransport``.
///
/// - Queries go out through ``send(_:)``.
/// - Mutations go out only through ``perform(_:)``, which takes a ``ConfirmedMutation``. That token exists
///   only after ``prepare(_:)`` and the user's confirmation.
/// - Nothing is retried, and no response body or server text ends up in an error.
public final class UnraidClient: Sendable {
    private let transport: any UnraidTransport
    private let log = ArrayedLog(category: "api")
    public let limits: ResponseLimits

    public init(transport: any UnraidTransport, limits: ResponseLimits = .standard) {
        self.transport = transport
        self.limits = limits
    }

    /// Sends a query.
    public func send<Query: QueryOperation>(_ query: Query) async throws(UnraidAPIError) -> Query.Response {
        try await execute(query, as: .query)
    }

    /// Prepares a mutation for the confirmation flow. Nothing is sent.
    public func prepare<Mutation: MutationOperation>(_ mutation: Mutation) -> PendingMutation<Mutation> {
        PendingMutation(mutation: mutation)
    }

    /// Sends a mutation the user confirmed. The token is consumed: one confirmation, one request.
    public func perform<Mutation: MutationOperation>(
        _ confirmed: consuming ConfirmedMutation<Mutation>
    ) async throws(UnraidAPIError) -> Mutation.Response {
        let mutation = confirmed.mutation
        return try await execute(mutation, as: .mutation)
    }

    private func execute<Operation: GraphQLOperation>(
        _ operation: Operation,
        as kind: OperationKind
    ) async throws(UnraidAPIError) -> Operation.Response {
        do {
            guard OperationDocument.kind(of: Operation.document) == kind else {
                throw UnraidAPIError.operationKindMismatch
            }
            let request = GraphQLRequest(
                operationName: Operation.operationName,
                kind: kind,
                body: try encodeBody(of: operation),
                maxResponseBytes: limits.maxResponseBytes
            )
            let response = try await transport.send(request)
            return try decode(Operation.Response.self, from: response)
        } catch {
            let apiError = UnraidAPIError.from(error)
            log.failure("Request failed", apiError)
            throw apiError
        }
    }

    private func encodeBody<Operation: GraphQLOperation>(of operation: Operation) throws(UnraidAPIError) -> Data {
        let body = RequestBody(
            query: Operation.document,
            operationName: Operation.operationName,
            variables: operation.variables
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        do {
            return try encoder.encode(body)
        } catch {
            throw .decoding
        }
    }

    private func decode<Response: Decodable>(
        _ type: Response.Type,
        from response: TransportResponse
    ) throws(UnraidAPIError) -> Response {
        guard response.body.count <= limits.maxResponseBytes else { throw .responseTooLarge }
        switch response.statusCode {
        case 200..<300, 400:
            break
        case 300..<400:
            throw .redirectRejected
        case 401:
            throw .unauthenticated
        case 403:
            throw .permissionDenied
        case 429:
            throw .rateLimited
        default:
            throw .httpStatus(response.statusCode)
        }

        let decoder = JSONDecoder()
        if let key = CodingUserInfoKey.responseLimits {
            decoder.userInfo[key] = limits
        }
        let envelope: Envelope<Response>
        do {
            envelope = try decoder.decode(Envelope<Response>.self, from: response.body)
        } catch is ListLimitExceeded {
            throw .limitExceeded
        } catch DecodingError.dataCorrupted(let context) where context.underlyingError is ListLimitExceeded {
            throw .limitExceeded
        } catch {
            throw .decoding
        }

        if let errors = envelope.errors, !errors.isEmpty {
            let codes = Set(errors.compactMap { $0.extensions?.code })
            if codes.contains("UNAUTHENTICATED") { throw .unauthenticated }
            if codes.contains("FORBIDDEN") { throw .permissionDenied }
            throw .graphQL
        }
        if response.statusCode == 400 { throw .httpStatus(400) }
        guard let data = envelope.data else { throw .missingData }
        return data
    }
}

private struct RequestBody<Variables: Encodable>: Encodable {
    let query: String
    let operationName: String
    let variables: Variables
}

/// The GraphQL response envelope. Error messages are server text and are deliberately not decoded.
private struct Envelope<Payload: Decodable>: Decodable {
    let data: Payload?
    let errors: BoundedList<GraphQLErrorItem>?
}

private struct GraphQLErrorItem: Decodable, Sendable {
    struct Extensions: Decodable, Sendable {
        let code: String?
    }

    let extensions: Extensions?
}
