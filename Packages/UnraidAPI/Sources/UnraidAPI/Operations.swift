import Foundation

/// A GraphQL operation with a fixed document and typed variables and response.
///
/// Conform to ``QueryOperation`` or ``MutationOperation``, never to this protocol directly.
public protocol GraphQLOperation: Sendable {
    associatedtype Variables: Encodable & Sendable
    associatedtype Response: Decodable & Sendable

    /// A unique operation name, also used to pick demo fixtures.
    static var operationName: String { get }
    /// The GraphQL document. It must define exactly this one operation.
    static var document: String { get }
    var variables: Variables { get }
}

/// An operation that only reads server state. The client sends queries freely.
public protocol QueryOperation: GraphQLOperation {}

/// An operation that changes server state.
///
/// A mutation can only be sent as a ``ConfirmedMutation``, which only the confirmation flow can create.
public protocol MutationOperation: GraphQLOperation {
    /// What the confirmation dialog shows before the user confirms.
    var confirmation: ConfirmationSummary { get }
}

/// The variables of an operation that takes none.
public struct NoVariables: Encodable, Sendable, Equatable {
    public init() {}
}

/// What a confirmation dialog tells the user before a mutation runs.
public struct ConfirmationSummary: Sendable, Equatable {
    public enum Impact: Sendable, Equatable {
        /// Interrupts nothing and can be undone in the app (for example, archiving a notification). The user's tap is
        /// the confirmation; no dialog appears.
        case reversible
        /// Changes state but loses nothing (for example, starting a container).
        case disruptive
        /// Can lose data or interrupt running work (for example, stopping the array).
        case destructive
    }

    public let title: LocalizedStringResource
    public let message: LocalizedStringResource
    public let confirmButton: LocalizedStringResource
    public let impact: Impact

    public init(
        title: LocalizedStringResource,
        message: LocalizedStringResource,
        confirmButton: LocalizedStringResource,
        impact: Impact
    ) {
        self.title = title
        self.message = message
        self.confirmButton = confirmButton
        self.impact = impact
    }
}

/// Classifies GraphQL documents so a query can never carry a mutation.
enum OperationDocument {
    static func kind(of document: String) -> OperationKind? {
        let lines = document.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
        let meaningful = lines.filter { !$0.isEmpty && !$0.hasPrefix("#") }.joined(separator: " ")
        if meaningful.hasPrefix("mutation ") || meaningful.hasPrefix("mutation{") {
            return containsWord("subscription", in: meaningful) ? nil : .mutation
        }
        if meaningful.hasPrefix("query ") || meaningful.hasPrefix("query{") || meaningful.hasPrefix("{") {
            let isClean = !containsWord("mutation", in: meaningful) && !containsWord("subscription", in: meaningful)
            return isClean ? .query : nil
        }
        return nil
    }

    private static func containsWord(_ word: String, in text: String) -> Bool {
        text.split(whereSeparator: { !($0.isLetter || $0.isNumber || $0 == "_") }).contains { $0 == word }
    }
}
