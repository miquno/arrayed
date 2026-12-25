import Foundation
import Testing

@testable import UnraidAPI

@Suite("Connection test")
struct ConnectionTestTests {
    private static let forbidden = Fixture.json(
        #"{"errors":[{"message":"Forbidden resource","extensions":{"code":"FORBIDDEN"}}],"data":null}"#
    )

    private static func ok(_ json: String) -> StubTransport.Answer {
        .success(TransportResponse(statusCode: 200, body: Fixture.json(json)))
    }

    private static func versions(unraid: String, api: String) -> StubTransport.Answer {
        ok(#"{"data":{"info":{"versions":{"core":{"unraid":"\#(unraid)","api":"\#(api)"}}}}}"#)
    }

    /// Answers the versions query with `versions` and every probe from `probes`, or with success.
    private func transport(
        versions: StubTransport.Answer = Self.versions(unraid: "7.2.0", api: "4.25.3"),
        probes: [String: StubTransport.Answer] = [:]
    ) -> StubTransport {
        StubTransport { name in
            if name == ServerVersionsQuery.operationName { return versions }
            return probes[name] ?? Self.ok(#"{"data":{"probe":{"id":"synthetic"}}}"#)
        }
    }

    private func run(_ transport: StubTransport) async -> ConnectionTestResult {
        await ConnectionTest(client: UnraidClient(transport: transport)).run()
    }

    @Test("A supported server with a full read key is connected, using one query per check")
    func connected() async throws {
        let transport = transport()
        let result = await run(transport)
        guard case .connected(let capabilities) = result else {
            Issue.record("expected a connected server")
            return
        }
        #expect(capabilities.versions.unraid?.value == "7.2.0")
        #expect(capabilities.versions.api?.value == "4.25.3")
        for feature in ServerFeature.allCases {
            #expect(capabilities.access(to: feature) == .allowed)
        }
        #expect(
            transport.requests.map(\.operationName).sorted() == [
                "ArrayedProbeArray", "ArrayedProbeDocker", "ArrayedProbeNotifications", "ArrayedProbeVMs",
                "ArrayedServerVersions",
            ]
        )
        #expect(transport.requests.allSatisfy { $0.kind == .query })
    }

    @Test("Denied, failed, and empty probes are reported per feature without failing the test")
    func partialAccess() async {
        let transport = transport(probes: [
            "ArrayedProbeDocker": .success(TransportResponse(statusCode: 200, body: Self.forbidden)),
            "ArrayedProbeNotifications": .failure(.network(.timedOut)),
            "ArrayedProbeVMs": Self.ok(#"{"data":{"probe":null}}"#),
        ])
        guard case .connected(let capabilities) = await run(transport) else {
            Issue.record("expected a connected server")
            return
        }
        #expect(capabilities.access(to: .dashboard) == .allowed)
        #expect(capabilities.access(to: .array) == .allowed)
        #expect(capabilities.access(to: .docker) == .permissionDenied)
        #expect(capabilities.access(to: .notifications) == .undetermined)
        #expect(capabilities.access(to: .virtualMachines) == .undetermined)
        #expect(transport.requests.count == 5, "a failed probe must not be retried")
    }

    @Test(
        "Failures map to clear states, and nothing else is sent",
        arguments: [
            (UnraidAPIError.network(.cannotConnect), ConnectionFailure.unreachable(.cannotConnect)),
            (.network(.timedOut), .unreachable(.timedOut)),
            (.network(.notConnectedToInternet), .unreachable(.notConnectedToInternet)),
            (.network(.serverCertificateUntrusted), .tlsProblem(.serverCertificateUntrusted)),
            (.network(.secureConnectionFailed), .tlsProblem(.secureConnectionFailed)),
            (.unauthenticated, .unauthenticated),
            (.permissionDenied, .infoPermissionMissing),
            (.rateLimited, .rateLimited),
            (.cancelled, .cancelled),
            (.redirectRejected, .unexpectedResponse(.redirectRejected)),
            (.httpStatus(502), .unexpectedResponse(.httpStatus(502))),
        ]
    )
    func failures(error: UnraidAPIError, expected: ConnectionFailure) async {
        let transport = transport(versions: .failure(error))
        #expect(await run(transport) == .failed(expected))
        #expect(transport.requests.count == 1)
    }

    @Test("A web page instead of the API is an unexpected response")
    func notTheAPI() async {
        let transport = transport(versions: Self.ok("<html>Sign in</html>"))
        #expect(await run(transport) == .failed(.unexpectedResponse(.decoding)))
    }

    @Test(
        "Old servers are named by the outdated component and not probed",
        arguments: [
            ("7.1.4", "4.37.14", ServerComponent.unraid),
            ("7.2.0-rc.1", "4.25.3", .unraid),
            ("7.2.0", "4.25.2", .api),
        ]
    )
    func tooOld(unraid: String, api: String, component: ServerComponent) async {
        let transport = transport(versions: Self.versions(unraid: unraid, api: api))
        guard case .versionTooOld(let outdated, let versions) = await run(transport) else {
            Issue.record("expected an outdated server")
            return
        }
        #expect(outdated == component)
        #expect(versions.unraid?.value == unraid)
        #expect(transport.requests.count == 1)
    }

    @Test("Missing or unreadable versions are not treated as supported")
    func unknownVersion() async {
        #expect(await run(transport(versions: Self.versions(unraid: "unknown", api: "4.25.3"))) == .versionUnknown)
        #expect(await run(transport(versions: Self.versions(unraid: "7.2.0", api: ""))) == .versionUnknown)
        let absent = Self.ok(#"{"data":{"info":{"versions":{"core":{}}}}}"#)
        #expect(await run(transport(versions: absent)) == .versionUnknown)
    }

    @Test(
        "Version numbers compare numerically",
        arguments: [
            ("7.2.0", true), ("7.2", true), ("7.10.0", true), ("8.0.0", true), ("7.3.0-beta.1", true),
            ("7.2.0+build.5", true), ("7.2.0+build-5", true), ("7.2.0-rc.1", false), ("7.1.99", false),
            ("6.12.15", false),
        ]
    )
    func versionComparison(text: String, isSupported: Bool) throws {
        let version = try #require(ServerVersion(ServerText(sanitizing: text)))
        #expect(version.isAtLeast(.minimumUnraid) == isSupported)
    }

    @Test(
        "Text that is not a version is rejected",
        arguments: ["", "7", "7.", ".2", "7.2.0.1", "v7.2.0", "7.-2", "7.x", "٧.٢", "99999999999999999999.0"]
    )
    func invalidVersions(text: String) {
        #expect(ServerVersion(ServerText(sanitizing: text)) == nil)
    }

    @Test("Results do not reveal server data")
    func redactedResult() async {
        let result = await run(transport())
        var dumped = ""
        dump(result, to: &dumped)
        for rendering in [String(describing: result), String(reflecting: result), dumped] {
            #expect(!rendering.contains("7.2.0"))
            #expect(!rendering.contains("4.25.3"))
        }
    }
}
