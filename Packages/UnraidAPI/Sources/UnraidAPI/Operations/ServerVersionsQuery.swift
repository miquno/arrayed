/// Reads the Unraid OS and API versions. Used for connection tests and capability detection.
///
/// Needs read access to `INFO` (the `VIEWER` role is enough).
public struct ServerVersionsQuery: QueryOperation {
    public static let operationName = "ArrayedServerVersions"
    public static let document = """
        query ArrayedServerVersions {
          info {
            versions {
              core {
                unraid
                api
              }
            }
          }
        }
        """

    public var variables: NoVariables { NoVariables() }

    public init() {}

    public struct Response: Decodable, Sendable, Equatable {
        /// The Unraid OS version, if the server reports it.
        public let unraid: ServerText?
        /// The Unraid API version, if the server reports it.
        public let api: ServerText?

        /// Whether the API can restart containers.
        public var supportsContainerRestart: Bool {
            api.flatMap(ServerVersion.init)?.isAtLeast(.containerRestart) ?? false
        }

        /// Whether the API knows the address of a container's web interface.
        public var supportsContainerWebInterface: Bool {
            api.flatMap(ServerVersion.init)?.isAtLeast(.containerWebInterface) ?? false
        }

        private enum Keys: String, CodingKey {
            case info, versions, core, unraid, api
        }

        public init(from decoder: any Decoder) throws {
            let root = try decoder.container(keyedBy: Keys.self)
            let info = try root.nestedContainer(keyedBy: Keys.self, forKey: .info)
            let versions = try info.nestedContainer(keyedBy: Keys.self, forKey: .versions)
            let core = try versions.nestedContainer(keyedBy: Keys.self, forKey: .core)
            unraid = try core.decodeIfPresent(ServerText.self, forKey: .unraid)
            api = try core.decodeIfPresent(ServerText.self, forKey: .api)
        }
    }
}
