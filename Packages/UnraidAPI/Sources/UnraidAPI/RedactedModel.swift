/// A decoded server response whose values never appear in `description`, `debugDescription`, or reflection.
public protocol RedactedModel: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {}

extension RedactedModel {
    public var description: String { "\(Self.self)(redacted)" }
    public var debugDescription: String { description }
    public var customMirror: Mirror { Mirror(self, children: [:]) }
}
