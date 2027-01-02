/// Reads the virtual machines.
///
/// Needs `VMS:READ_ANY`. Fails with ``UnraidAPIError/graphQL`` while the VM service is turned off.
public struct VirtualMachinesQuery: QueryOperation {
    public static let operationName = "ArrayedVirtualMachines"
    public static let document = "query ArrayedVirtualMachines { vms { domains { id name state } } }"

    public var variables: NoVariables { NoVariables() }

    public init() {}

    public struct Response: Decodable, Sendable, Equatable, RedactedModel {
        /// Sorted by name.
        public let machines: [Machine]

        private enum Keys: String, CodingKey {
            case vms, domains
        }

        public init(from decoder: any Decoder) throws {
            let root = try decoder.container(keyedBy: Keys.self)
            let vms = try root.nestedContainer(keyedBy: Keys.self, forKey: .vms)
            let domains = try vms.decodeIfPresent(BoundedList<Machine>.self, forKey: .domains)?.elements ?? []
            machines = domains.sorted(byName: \.name)
        }
    }

    public struct Machine: Decodable, Sendable, Equatable, Identifiable, RedactedModel {
        public enum State: String, UnknownCaseDecodable {
            case noState = "NOSTATE"
            case running = "RUNNING"
            case idle = "IDLE"
            case paused = "PAUSED"
            case shuttingDown = "SHUTDOWN"
            case shutOff = "SHUTOFF"
            case crashed = "CRASHED"
            case suspended = "PMSUSPENDED"
            case unknown
        }

        public let id: ServerText
        public let name: ServerText?
        public let state: State
    }
}
