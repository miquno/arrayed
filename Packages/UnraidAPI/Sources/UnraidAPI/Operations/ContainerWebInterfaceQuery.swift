import Foundation

/// Reads the address of a container's web interface, which the server makes from the container's template.
///
/// Needs `DOCKER:READ_ANY` and an API that has the field, see
/// ``ServerVersionsQuery/Response/supportsContainerWebInterface``.
public struct ContainerWebInterfaceQuery: QueryOperation {
    public static let operationName = "ArrayedContainerWebInterface"
    public static let document = """
        query ArrayedContainerWebInterface($id: PrefixedID!) { docker { container(id: $id) { webUiUrl } } }
        """

    public let variables: IdentifierVariables

    public init(id: ServerText) {
        variables = IdentifierVariables(id)
    }

    public struct Response: Decodable, Sendable, Equatable, RedactedModel {
        /// Only an address that is safe to open in a browser after a tap. `nil` if there is none.
        public let address: URL?

        private enum Keys: String, CodingKey {
            case docker, container, webUiUrl
        }

        public init(from decoder: any Decoder) throws {
            let root = try decoder.container(keyedBy: Keys.self)
            let docker = try root.nestedContainer(keyedBy: Keys.self, forKey: .docker)
            guard try docker.contains(.container) && !docker.decodeNil(forKey: .container) else {
                address = nil
                return
            }
            let container = try docker.nestedContainer(keyedBy: Keys.self, forKey: .container)
            address = try container.decodeIfPresent(ServerText.self, forKey: .webUiUrl).flatMap(Self.address)
        }

        /// The template's author wrote this text. Other schemes could open other apps, and a user name in front of the
        /// host could make the address look like another one.
        private static func address(from text: ServerText) -> URL? {
            guard let parts = URLComponents(string: text.value), let url = parts.url,
                ["http", "https"].contains(parts.scheme?.lowercased()),
                let host = parts.host, !host.isEmpty, parts.user == nil, parts.password == nil
            else { return nil }
            return url
        }
    }
}
