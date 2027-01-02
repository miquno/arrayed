/// A parsed version number, such as `7.2.0`, `7.3.0-rc.1`, or `4.25.3+build`.
struct ServerVersion: Sendable, Equatable {
    let major: Int
    let minor: Int
    let patch: Int
    let isPrerelease: Bool

    init(major: Int, minor: Int, patch: Int) {
        self.major = major
        self.minor = minor
        self.patch = patch
        isPrerelease = false
    }

    /// Returns `nil` unless the text starts with two or three numeric components.
    init?(_ text: ServerText) {
        let withoutBuild = text.value.prefix { $0 != "+" }
        let numbers = withoutBuild.prefix { $0 != "-" }
        let components = numbers.split(separator: ".", omittingEmptySubsequences: false)
        guard (2...3).contains(components.count) else { return nil }
        var parsed: [Int] = []
        for component in components {
            guard component.allSatisfy({ ("0"..."9").contains($0) }), let number = Int(component) else { return nil }
            parsed.append(number)
        }
        major = parsed[0]
        minor = parsed[1]
        patch = parsed.count == 3 ? parsed[2] : 0
        isPrerelease = numbers.count < withoutBuild.count
    }

    /// Whether this version is at least `minimum`. A prerelease of `minimum` itself is older than it.
    func isAtLeast(_ minimum: ServerVersion) -> Bool {
        let own = (major, minor, patch)
        let required = (minimum.major, minimum.minor, minimum.patch)
        return own == required ? !isPrerelease : own > required
    }
}

extension ServerVersion {
    static let minimumUnraid = ServerVersion(major: 7, minor: 2, patch: 0)
    /// The API version that ships with Unraid 7.2.0.
    static let minimumAPI = ServerVersion(major: 4, minor: 25, patch: 3)
    /// The first API version with the address of a container's web interface.
    static let containerWebInterface = ServerVersion(major: 4, minor: 29, patch: 0)
    /// The first API version with an action to restart a container.
    static let containerRestart = ServerVersion(major: 4, minor: 36, patch: 0)
}

extension ServerVersion: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    var description: String { "ServerVersion(redacted)" }
    var debugDescription: String { description }
    var customMirror: Mirror { Mirror(self, children: [:]) }
}
