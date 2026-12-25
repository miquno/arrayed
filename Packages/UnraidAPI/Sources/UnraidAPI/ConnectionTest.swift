/// Checks a server before it is saved: reachability, authentication, versions, and what the API key may read.
///
/// The test only sends queries, sends each one once, and never asks for broader permissions.
public struct ConnectionTest: Sendable {
    private let client: UnraidClient

    public init(client: UnraidClient) {
        self.client = client
    }

    public func run() async -> ConnectionTestResult {
        let versions: ServerVersionsQuery.Response
        do {
            versions = try await client.send(ServerVersionsQuery())
        } catch {
            return .failed(ConnectionFailure(error))
        }

        guard let unraid = versions.unraid.flatMap(ServerVersion.init),
            let api = versions.api.flatMap(ServerVersion.init)
        else {
            return .versionUnknown
        }
        guard unraid.isAtLeast(.minimumUnraid) else {
            return .versionTooOld(.unraid, versions)
        }
        guard api.isAtLeast(.minimumAPI) else {
            return .versionTooOld(.api, versions)
        }

        async let array = access(ArrayPermissionProbe())
        async let docker = access(DockerPermissionProbe())
        async let notifications = access(NotificationsPermissionProbe())
        async let virtualMachines = access(VMsPermissionProbe())
        let capabilities = await ServerCapabilities(
            versions: versions,
            // The versions query already needed `INFO:READ_ANY`, the only permission the dashboard needs.
            access: [
                .dashboard: .allowed,
                .array: array,
                .docker: docker,
                .notifications: notifications,
                .virtualMachines: virtualMachines,
            ]
        )
        return Task.isCancelled ? .failed(.cancelled) : .connected(capabilities)
    }

    private func access(_ probe: some PermissionProbe) async -> FeatureAccess {
        do {
            return try await client.send(probe).isPresent ? .allowed : .undetermined
        } catch .permissionDenied {
            return .permissionDenied
        } catch {
            return .undetermined
        }
    }
}

/// The outcome of a ``ConnectionTest``.
public enum ConnectionTestResult: Sendable, Equatable {
    /// The server answered, accepted the key, and is recent enough.
    case connected(ServerCapabilities)
    /// The server works but is older than Arrayed supports.
    case versionTooOld(ServerComponent, ServerVersionsQuery.Response)
    /// The server answered but did not report versions Arrayed can read.
    case versionUnknown
    case failed(ConnectionFailure)
}

/// The part of the server that a version belongs to.
public enum ServerComponent: Sendable, Equatable {
    case unraid
    case api
}

/// Why a ``ConnectionTest`` could not read the server's versions. Carries no server data.
public enum ConnectionFailure: Error, Sendable, Equatable {
    /// The server could not be reached.
    case unreachable(UnraidAPIError.NetworkFailure)
    /// The secure connection failed, the certificate is not trusted or has changed, or plain HTTP was blocked.
    case tlsProblem(UnraidAPIError.NetworkFailure)
    /// The API key is wrong or revoked.
    case unauthenticated
    /// The API key is valid but lacks `INFO:READ_ANY`, which the test needs to read the versions.
    case infoPermissionMissing
    case rateLimited
    case cancelled
    /// Something answered, but not like the Unraid API does (for example, a login page or a proxy error).
    case unexpectedResponse(UnraidAPIError)

    init(_ error: UnraidAPIError) {
        switch error {
        case .network(let failure):
            switch failure {
            case .secureConnectionFailed, .serverCertificateUntrusted, .serverCertificateChanged, .plainHTTPBlocked:
                self = .tlsProblem(failure)
            case .timedOut, .cannotConnect, .notConnectedToInternet, .other:
                self = .unreachable(failure)
            }
        case .unauthenticated: self = .unauthenticated
        case .permissionDenied: self = .infoPermissionMissing
        case .rateLimited: self = .rateLimited
        case .cancelled: self = .cancelled
        case .invalidEndpoint, .redirectRejected, .responseTooLarge, .httpStatus, .graphQL, .missingData, .decoding,
            .limitExceeded, .operationKindMismatch, .unsupportedOperation:
            self = .unexpectedResponse(error)
        }
    }
}

/// What a tested server runs and which features its API key can read.
public struct ServerCapabilities: Sendable, Equatable {
    public let versions: ServerVersionsQuery.Response
    private let access: [ServerFeature: FeatureAccess]

    init(versions: ServerVersionsQuery.Response, access: [ServerFeature: FeatureAccess]) {
        self.versions = versions
        self.access = access
    }

    /// Whether the API key may read `feature`. Says nothing about actions that change the server.
    public func access(to feature: ServerFeature) -> FeatureAccess {
        access[feature] ?? .undetermined
    }
}

/// A feature whose availability depends on the API key's permissions.
public enum ServerFeature: Sendable, Hashable, CaseIterable {
    case dashboard
    case array
    case docker
    case notifications
    case virtualMachines
}

/// Whether the API key may read a feature's data.
public enum FeatureAccess: Sendable, Equatable {
    case allowed
    case permissionDenied
    /// The check itself failed, for example because of a timeout. The key may or may not have the permission.
    case undetermined
}
