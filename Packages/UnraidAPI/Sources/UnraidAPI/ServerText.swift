import Foundation

/// Text that came from a server: names, labels, messages.
///
/// Server text is attacker-controlled (a container can choose its own name). Decoding truncates it to
/// ``ResponseLimits/maxStringLength`` and removes control characters and bidirectional overrides. Show it
/// with `Text(verbatim:)`, never as Markdown, HTML, or a link. `description` is redacted.
public struct ServerText: Sendable, Hashable, Decodable {
    public let value: String

    package init(sanitizing raw: String, maxLength: Int = ResponseLimits.standard.maxStringLength) {
        let cleaned = String(String.UnicodeScalarView(raw.unicodeScalars.filter(Self.isAllowed)))
        value = String(cleaned.prefix(maxLength))
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        self.init(sanitizing: raw, maxLength: decoder.responseLimits.maxStringLength)
    }

    private static func isAllowed(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x09, 0x0A: true  // tab, line feed
        case 0x00...0x1F, 0x7F...0x9F: false  // other C0 and C1 controls
        case 0x200E, 0x200F, 0x202A...0x202E, 0x2066...0x2069: false  // bidirectional marks and overrides
        default: true
        }
    }
}

extension ServerText: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    public var description: String { "ServerText(redacted)" }
    public var debugDescription: String { description }
    public var customMirror: Mirror { Mirror(self, children: [:]) }
}

extension Array {
    /// Sorted the way people read names, so that `vm2` comes before `vm10`. Elements without a name come last.
    func sorted(byName name: KeyPath<Element, ServerText?>) -> [Element] {
        sorted { first, second in
            switch (first[keyPath: name]?.value, second[keyPath: name]?.value) {
            case (let first?, let second?): first.localizedStandardCompare(second) == .orderedAscending
            case (_?, nil): true
            case (nil, _): false
            }
        }
    }
}

/// A list from a server, limited to ``ResponseLimits/maxListCount`` elements.
public struct BoundedList<Element: Decodable & Sendable>: Sendable, Decodable {
    public let elements: [Element]

    public init(from decoder: any Decoder) throws {
        let limit = decoder.responseLimits.maxListCount
        var container = try decoder.unkeyedContainer()
        if let count = container.count, count > limit {
            throw ListLimitExceeded()
        }
        var elements: [Element] = []
        while !container.isAtEnd {
            guard elements.count < limit else { throw ListLimitExceeded() }
            elements.append(try container.decode(Element.self))
        }
        self.elements = elements
    }
}

extension BoundedList: RandomAccessCollection {
    public var startIndex: Int { elements.startIndex }
    public var endIndex: Int { elements.endIndex }
    public subscript(position: Int) -> Element { elements[position] }
}

extension BoundedList: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    public var description: String { "BoundedList(count: \(elements.count))" }
    public var debugDescription: String { description }
    public var customMirror: Mirror { Mirror(self, children: [:]) }
}

/// A server enum that decodes values it does not know to ``unknown`` instead of failing.
public protocol UnknownCaseDecodable: RawRepresentable, Decodable, Sendable where RawValue == String {
    static var unknown: Self { get }
}

extension UnknownCaseDecodable {
    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        self = Self(rawValue: raw) ?? .unknown
    }
}
