import Foundation

/// A whole number the API sends as a JSON number or, when it is too large for JavaScript, as a string.
struct WireInteger: Decodable {
    let value: Int64

    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let number = try? container.decode(Int64.self) {
            value = number
        } else if let number = Int64(try container.decode(String.self)) {
            value = number
        } else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Not a whole number")
        }
    }
}

/// The unit in which the API reports a size.
enum WireSizeUnit: Int64 {
    case kilobytes = 1000
    case kibibytes = 1024
}

extension KeyedDecodingContainer {
    /// Decodes a size as bytes. A negative size or one that does not fit counts as absent.
    func decodeBytes(in unit: WireSizeUnit, forKey key: Key) throws -> Int64? {
        guard let size = try decodeIfPresent(WireInteger.self, forKey: key)?.value, size >= 0 else { return nil }
        let (bytes, overflow) = size.multipliedReportingOverflow(by: unit.rawValue)
        return overflow ? nil : bytes
    }

    /// Decodes an ISO 8601 date. A date that cannot be read counts as absent.
    func decodeDate(forKey key: Key) throws -> Date? {
        guard let text = try decodeIfPresent(String.self, forKey: key) else { return nil }
        return (try? Date(text, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true)))
            ?? (try? Date(text, strategy: .iso8601))
    }

    /// Decodes a percentage, limited to 0 through 100.
    func decodePercentage(forKey key: Key) throws -> Double {
        min(100, max(0, try decode(Double.self, forKey: key)))
    }

    /// Decodes a list within the response limits.
    func decodeList<Element: Decodable & Sendable>(of type: Element.Type, forKey key: Key) throws -> [Element] {
        try decode(BoundedList<Element>.self, forKey: key).elements
    }
}
