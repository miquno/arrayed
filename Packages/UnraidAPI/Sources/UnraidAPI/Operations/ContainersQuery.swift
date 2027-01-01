import Foundation

/// Reads the Docker containers, running or not.
///
/// Needs `DOCKER:READ_ANY`.
public struct ContainersQuery: QueryOperation {
    public static let operationName = "ArrayedContainers"
    public static let document = """
        query ArrayedContainers {
          docker {
            containers {
              id names image state status created autoStart
              ports { privatePort publicPort type }
            }
          }
        }
        """

    public var variables: NoVariables { NoVariables() }

    public init() {}

    public struct Response: Decodable, Sendable, Equatable, RedactedModel {
        /// Sorted by name. Docker's own order changes whenever a container is updated.
        public let containers: [Container]

        private enum Keys: String, CodingKey {
            case docker, containers
        }

        public init(from decoder: any Decoder) throws {
            let root = try decoder.container(keyedBy: Keys.self)
            let docker = try root.nestedContainer(keyedBy: Keys.self, forKey: .docker)
            containers = try docker.decodeList(of: Container.self, forKey: .containers).sorted(byName: \.name)
        }
    }

    public struct Container: Decodable, Sendable, Equatable, Identifiable, RedactedModel {
        public enum State: String, UnknownCaseDecodable {
            case running = "RUNNING"
            /// Older API versions report a paused container as ``exited``.
            case paused = "PAUSED"
            case exited = "EXITED"
            case unknown
        }

        public let id: ServerText
        /// The container's first name, without the leading slash Docker adds.
        public let name: ServerText?
        public let image: ServerText
        public let state: State
        /// Docker's own description, such as `Up 3 days (healthy)`. Always English.
        public let status: ServerText
        public let creationDate: Date
        public let startsAutomatically: Bool
        public let ports: [Port]

        /// Whether Docker's health check fails. Docker reports this only as a part of ``status``.
        public var isUnhealthy: Bool { state == .running && status.value.hasSuffix("(unhealthy)") }

        private enum Keys: String, CodingKey {
            case id, names, image, state, status, created, autoStart, ports
        }

        public init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: Keys.self)
            id = try container.decode(ServerText.self, forKey: .id)
            name = try container.decodeList(of: ServerText.self, forKey: .names).first.map { first in
                first.value.hasPrefix("/") ? ServerText(sanitizing: String(first.value.dropFirst())) : first
            }
            image = try container.decode(ServerText.self, forKey: .image)
            state = try container.decode(State.self, forKey: .state)
            status = try container.decode(ServerText.self, forKey: .status)
            creationDate = Date(timeIntervalSince1970: try container.decode(Double.self, forKey: .created))
            startsAutomatically = try container.decode(Bool.self, forKey: .autoStart)
            ports = try container.decodeList(of: Port.self, forKey: .ports)
        }
    }

    public struct Port: Decodable, Sendable, Equatable, RedactedModel {
        public enum Kind: String, UnknownCaseDecodable {
            case tcp = "TCP"
            case udp = "UDP"
            case unknown
        }

        public let privatePort: Int?
        /// The port on the server. `nil` if the container's port is not published.
        public let publicPort: Int?
        public let type: Kind
    }
}
