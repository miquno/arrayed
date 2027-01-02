import Foundation

/// Reads the server address the user typed or pasted.
enum ServerAddress {
    /// Pages of the Unraid web interface and the API, which are not part of the base address.
    private static let pages: Set<String> = [
        "apps", "dashboard", "docker", "graphql", "login", "main", "plugins", "settings", "shares", "tools",
        "users", "vms",
    ]

    /// Returns the base address, or `nil` if the text is not one.
    ///
    /// Adds `https` if no scheme was typed, and removes the page if the address was copied from the web interface.
    /// An address with a user name or password is refused, because Arrayed never uses them.
    static func parse(_ text: String) -> URL? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let complete = text.contains("://") ? text : "https://" + text
        guard let typed = URLComponents(string: complete, encodingInvalidCharacters: false),
            let scheme = typed.scheme?.lowercased(), ["http", "https"].contains(scheme),
            let host = typed.host?.lowercased(), !host.isEmpty,
            typed.user == nil, typed.password == nil
        else {
            return nil
        }
        var address = URLComponents()
        address.scheme = scheme
        address.host = host
        address.port = typed.port
        let path = typed.path.split(separator: "/").prefix { !pages.contains($0.lowercased()) }
        address.path = path.isEmpty ? "" : "/" + path.joined(separator: "/")
        return address.url
    }
}
