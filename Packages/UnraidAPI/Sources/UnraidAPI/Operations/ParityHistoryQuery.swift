import Foundation

/// Reads the finished parity checks, the latest first.
///
/// Needs `ARRAY:READ_ANY`. Fails with ``UnraidAPIError/graphQL`` on a server that never finished a check, because its
/// history file does not exist yet.
public struct ParityHistoryQuery: QueryOperation {
    public static let operationName = "ArrayedParityHistory"
    public static let document = """
        query ArrayedParityHistory {
          parityHistory { status speed date duration errors }
        }
        """

    public var variables: NoVariables { NoVariables() }

    public init() {}

    public struct Response: Decodable, Sendable, Equatable, RedactedModel {
        public let checks: [Check]

        private enum Keys: String, CodingKey {
            case parityHistory
        }

        public init(from decoder: any Decoder) throws {
            let root = try decoder.container(keyedBy: Keys.self)
            // The API turns an empty history file into one failed check without a date.
            checks = try root.decodeList(of: Check.self, forKey: .parityHistory).filter { $0.endDate != nil }
        }
    }

    /// A finished check. The server also lists rebuilds here, and the API does not tell them apart.
    public struct Check: Decodable, Sendable, Equatable, RedactedModel {
        public let status: ArrayStatusQuery.ParityCheck.Status
        /// Unlike ``ArrayStatusQuery/ParityCheck/startDate``, the history has the end of the check.
        public let endDate: Date?
        public let durationSeconds: Int?
        /// The average speed. `nil` if unknown, for example after a cancelled check.
        public let bytesPerSecond: Int64?
        public let errorCount: Int?

        private enum Keys: String, CodingKey {
            case status, speed, date, duration, errors
        }

        public init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: Keys.self)
            status = try container.decode(ArrayStatusQuery.ParityCheck.Status.self, forKey: .status)
            endDate = try container.decodeDate(forKey: .date)
            durationSeconds = try container.decodeIfPresent(Int.self, forKey: .duration).flatMap { $0 > 0 ? $0 : nil }
            bytesPerSecond = try container.decodeIfPresent(String.self, forKey: .speed).flatMap(Self.bytesPerSecond)
            errorCount = try container.decodeIfPresent(Int.self, forKey: .errors)
        }

        /// Reads both notations of the history file: bytes per second, and `183.6 MB/s` from older Unraid versions.
        private static func bytesPerSecond(_ text: String) -> Int64? {
            let units: [(suffix: String, factor: Double)] = [(" MB/s", 1_000_000), (" GB/s", 1_000_000_000), ("", 1)]
            guard let unit = units.first(where: { text.hasSuffix($0.suffix) }),
                let number = Double(text.dropLast(unit.suffix.count)),
                // Also keeps the conversion below from overflowing.
                (1..<1_000_000_000_000).contains(number * unit.factor)
            else { return nil }
            return Int64(number * unit.factor)
        }
    }
}
