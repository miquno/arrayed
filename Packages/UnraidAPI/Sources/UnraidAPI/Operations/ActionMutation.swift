/// The variables of a mutation that changes one object.
public struct IdentifierVariables: Encodable, Sendable, Equatable, RedactedModel {
    let id: String

    init(_ id: ServerText) {
        self.id = id.value
    }
}

/// The answer to a mutation whose result is not used. The app reads the new state with a query instead.
public struct ActionResponse: Decodable, Sendable, Equatable {
    public init(from decoder: any Decoder) throws {}
}
