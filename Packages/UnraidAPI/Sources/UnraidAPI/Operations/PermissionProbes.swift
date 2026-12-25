/// A query that reads one resource's identifier to find out whether the API key may read that resource.
///
/// Each probe is its own request: the root fields are non-null in the schema, so one denied field would
/// discard the answers for all others.
protocol PermissionProbe: QueryOperation where Variables == NoVariables, Response == PermissionProbeResponse {
    init()
}

extension PermissionProbe {
    var variables: NoVariables { NoVariables() }
}

/// Whether the probed resource was returned. The identifier itself is not kept.
struct PermissionProbeResponse: Decodable, Sendable, Equatable {
    let isPresent: Bool

    private enum Keys: String, CodingKey {
        case probe
    }

    init(from decoder: any Decoder) throws {
        let root = try decoder.container(keyedBy: Keys.self)
        isPresent = try !root.decodeNil(forKey: .probe)
    }
}

/// Needs `ARRAY:READ_ANY`.
struct ArrayPermissionProbe: PermissionProbe {
    static let operationName = "ArrayedProbeArray"
    static let document = "query ArrayedProbeArray { probe: array { id } }"
}

/// Needs `DOCKER:READ_ANY`.
struct DockerPermissionProbe: PermissionProbe {
    static let operationName = "ArrayedProbeDocker"
    static let document = "query ArrayedProbeDocker { probe: docker { id } }"
}

/// Needs `NOTIFICATIONS:READ_ANY`.
struct NotificationsPermissionProbe: PermissionProbe {
    static let operationName = "ArrayedProbeNotifications"
    static let document = "query ArrayedProbeNotifications { probe: notifications { id } }"
}

/// Needs `VMS:READ_ANY`.
struct VMsPermissionProbe: PermissionProbe {
    static let operationName = "ArrayedProbeVMs"
    static let document = "query ArrayedProbeVMs { probe: vms { id } }"
}
