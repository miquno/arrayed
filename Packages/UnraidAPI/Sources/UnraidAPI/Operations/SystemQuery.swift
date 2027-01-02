import Foundation

/// Reads what stays the same while the server runs: its name, when it started, and its processor.
///
/// Needs `INFO:READ_ANY`. Ask rarely: for each answer, the server starts several programs, such as `lscpu` and
/// `dmidecode`. ``SystemLoadQuery`` has what changes.
public struct SystemQuery: QueryOperation {
    public static let operationName = "ArrayedSystem"
    public static let document = """
        query ArrayedSystem {
          info {
            os { hostname uptime }
            cpu { brand cores threads }
          }
        }
        """

    public var variables: NoVariables { NoVariables() }

    public init() {}

    public struct Response: Decodable, Sendable, Equatable, RedactedModel {
        public let serverName: ServerText?
        public let bootDate: Date?
        public let processor: Processor

        private enum Keys: String, CodingKey {
            case info, os, cpu, hostname, uptime
        }

        public init(from decoder: any Decoder) throws {
            let root = try decoder.container(keyedBy: Keys.self)
            let info = try root.nestedContainer(keyedBy: Keys.self, forKey: .info)
            let system = try info.nestedContainer(keyedBy: Keys.self, forKey: .os)
            serverName = try system.decodeIfPresent(ServerText.self, forKey: .hostname)
            // Despite its name, `uptime` is the time the server started.
            bootDate = try system.decodeDate(forKey: .uptime)
            processor = try info.decode(Processor.self, forKey: .cpu)
        }
    }

    public struct Processor: Decodable, Sendable, Equatable, RedactedModel {
        public let brand: ServerText?
        public let cores: Int?
        public let threads: Int?
    }
}
