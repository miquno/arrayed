import Foundation

/// Reads the current load of the processor and the memory. Cheap enough to ask every few seconds.
///
/// Needs `INFO:READ_ANY`.
public struct SystemLoadQuery: QueryOperation {
    public static let operationName = "ArrayedSystemLoad"
    public static let document = """
        query ArrayedSystemLoad {
          metrics {
            cpu { percentTotal cpus { percentTotal } }
            memory { total available percentTotal }
          }
        }
        """

    public var variables: NoVariables { NoVariables() }

    public init() {}

    public struct Response: Decodable, Sendable, Equatable, RedactedModel {
        /// `nil` if the server could not measure it.
        public let processor: ProcessorLoad?
        /// `nil` if the server could not measure it.
        public let memory: Memory?

        private enum Keys: String, CodingKey {
            case metrics, cpu, memory
        }

        public init(from decoder: any Decoder) throws {
            let root = try decoder.container(keyedBy: Keys.self)
            let metrics = try root.nestedContainer(keyedBy: Keys.self, forKey: .metrics)
            processor = try metrics.decodeIfPresent(ProcessorLoad.self, forKey: .cpu)
            memory = try metrics.decodeIfPresent(Memory.self, forKey: .memory)
        }
    }

    public struct ProcessorLoad: Decodable, Sendable, Equatable, RedactedModel {
        /// 0 through 100.
        public let percent: Double
        /// The load of each thread, 0 through 100.
        public let threadPercents: [Double]

        private enum Keys: String, CodingKey {
            case percentTotal, cpus
        }

        private struct Thread: Decodable {
            let percent: Double

            init(from decoder: any Decoder) throws {
                percent = try decoder.container(keyedBy: Keys.self).decodePercentage(forKey: .percentTotal)
            }
        }

        public init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: Keys.self)
            percent = try container.decodePercentage(forKey: .percentTotal)
            threadPercents = try container.decodeList(of: Thread.self, forKey: .cpus).map(\.percent)
        }
    }

    public struct Memory: Decodable, Sendable, Equatable, RedactedModel {
        public let totalBytes: Int64
        /// Memory that programs can still use, including caches the system can release.
        public let availableBytes: Int64
        /// The share that is not available, 0 through 100.
        public let usedPercent: Double

        private enum Keys: String, CodingKey {
            case total, available, percentTotal
        }

        public init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: Keys.self)
            totalBytes = try container.decode(WireInteger.self, forKey: .total).value
            availableBytes = try container.decode(WireInteger.self, forKey: .available).value
            usedPercent = try container.decodePercentage(forKey: .percentTotal)
        }
    }
}
