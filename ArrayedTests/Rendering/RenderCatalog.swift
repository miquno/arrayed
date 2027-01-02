import ArrayedDemo
import ArrayedSecurity
import SwiftUI
import Synchronization
import UnraidAPI

@testable import Arrayed

/// One view that `scripts/render-views.sh` renders to PNG.
struct RenderEntry {
    let name: String
    let make: @MainActor () async -> AnyView
}

/// A throwaway design mock in `scratch/mocks/`. The render script finds every type that conforms and
/// renders it next to the app's own views. Mocks are never committed.
protocol RenderMock: View {
    init()
    static var renderName: String { get }
}

/// Implemented by the catalog the render script writes into `scratch/mocks/` when mocks exist.
protocol RenderMockProviding: AnyObject {
    @MainActor static var entries: [RenderEntry] { get }
}

/// The demo server, which stops answering after its first answer.
private final class InterruptedTransport: UnraidTransport {
    private let hasAnswered = Mutex(false)

    func send(_ request: GraphQLRequest) async throws(UnraidAPIError) -> TransportResponse {
        let isFirst = hasAnswered.withLock { hasAnswered in
            defer { hasAnswered = true }
            return !hasAnswered
        }
        guard isFirst else { throw .network(.timedOut) }
        return try await DemoTransport().send(request)
    }
}

enum RenderCatalog {
    /// The app's views, always with demo data.
    @MainActor static var builtIn: [RenderEntry] {
        [
            RenderEntry(name: "Welcome") { AnyView(WelcomeView(model: AppModel())) },
            RenderEntry(name: "Dashboard") { await shell(.dashboard) },
            RenderEntry(name: "DashboardEmpty") { await shell(.dashboard, .empty) },
            RenderEntry(name: "DashboardUnusual") { await shell(.dashboard, .unusual) },
            RenderEntry(name: "Array") { await shell(.array) },
            RenderEntry(name: "ArrayEmpty") { await shell(.array, .empty) },
            RenderEntry(name: "ArrayUnusual") { await shell(.array, .unusual) },
            RenderEntry(name: "ArrayOutdated") {
                let client = UnraidClient(transport: InterruptedTransport())
                let data = ServerData(client: client)
                await data.array.load()
                await data.array.load()
                return AnyView(NavigationStack { ArrayView(data: data) })
            },
            RenderEntry(name: "Disk") { await disk("disk2") },
            RenderEntry(name: "DiskUnusual") { await disk("disk1", .unusual) },
            RenderEntry(name: "ParityChecks") { await parityChecks() },
            RenderEntry(name: "ParityChecksEmpty") { await parityChecks(.empty) },
            RenderEntry(name: "NoPermission") {
                AnyView(FailureView(error: .permissionDenied, permission: "ARRAY:READ_ANY", retry: {}))
            },
            RenderEntry(name: "Docker") { await shell(.docker) },
            RenderEntry(name: "Container") { await container("media-server") },
            RenderEntry(name: "ContainerStopped") { await container(nil) { $0.state == .exited } },
            RenderEntry(name: "ContainerReadOnly") { await container(nil, .unusual) },
            RenderEntry(name: "ContainerWebInterface") { await container(nil, .unusual) { $0.state == .running } },
            RenderEntry(name: "DockerEmpty") { await shell(.docker, .empty) },
            RenderEntry(name: "DockerUnusual") { await shell(.docker, .unusual) },
            RenderEntry(name: "DockerOff") {
                AnyView(
                    FailureView(
                        error: .graphQL,
                        permission: "DOCKER:READ_ANY",
                        serverErrorAdvice: "Docker may be turned off on the server.",
                        retry: {}
                    )
                )
            },
            RenderEntry(name: "VMs") { await shell(.virtualMachines) },
            RenderEntry(name: "VM") { await machine(.running) },
            RenderEntry(name: "VMStopped") { await machine(.shutOff) },
            RenderEntry(name: "VMsUnusual") { await shell(.virtualMachines, .unusual) },
            RenderEntry(name: "Notifications") { await notifications() },
            RenderEntry(name: "NotificationsEmpty") { await notifications(.empty) },
            RenderEntry(name: "NotificationsUnusual") { await notifications(.unusual) },
            RenderEntry(name: "Lock") {
                AnyView(LockView(method: .faceID, failure: nil, isChecking: false) {})
            },
            RenderEntry(name: "LockNoPasscode") {
                AnyView(LockView(method: .passcode, failure: .noPasscode, isChecking: false) {})
            },
            RenderEntry(name: "About") { AnyView(NavigationStack { AboutView() }) },
            RenderEntry(name: "Servers") { await servers() },
            RenderEntry(name: "ServersDemo") {
                let model = AppModel()
                model.openDemo()
                return AnyView(ServersView(model: model))
            },
            RenderEntry(name: "SetupForm") { await setup() },
            RenderEntry(name: "SetupWarnings") {
                await setup {
                    $0.allowsSelfSigned = true
                    $0.allowsPlainHTTP = true
                }
            },
            RenderEntry(name: "SetupKeyGuide") { await setup { $0.path = [.keyGuide] } },
            RenderEntry(name: "SetupHeaders") {
                await setup {
                    _ = $0.addHeader(name: "CF-Access-Client-Id", value: "not-real")
                    _ = $0.addHeader(name: "CF-Access-Client-Secret", value: "not-real")
                    $0.path = [.headers]
                }
            },
            RenderEntry(name: "SetupCertificate") {
                await setup(testing: .failed(.tlsProblem(.serverCertificateUntrusted))) { $0.allowsSelfSigned = true }
            },
            RenderEntry(name: "SetupConnected") {
                let demo = AppModel()
                demo.openDemo()
                guard let client = demo.session?.client else { return AnyView(EmptyView()) }
                return await setup(testing: ConnectionTest(client: client).run())
            },
            RenderEntry(name: "SetupUnreachable") { await setup(testing: .failed(.unreachable(.cannotConnect))) },
            RenderEntry(name: "SetupKeyRejected") { await setup(testing: .failed(.unauthenticated)) },
            RenderEntry(name: "SetupCertificateChanged") {
                await setup(testing: .failed(.tlsProblem(.serverCertificateChanged)))
            },
        ]
    }

    @MainActor private static func disk(_ name: String, _ scenario: DemoScenario = .standard) async -> AnyView {
        let data = ServerData(client: UnraidClient(transport: DemoTransport(scenario: scenario)))
        await data.array.load()
        guard let disk = data.array.value?.disks.first(where: { $0.name?.value == name }) else {
            return AnyView(EmptyView())
        }
        return AnyView(NavigationStack { DiskView(id: disk.id, model: data.array) })
    }

    @MainActor private static func parityChecks(_ scenario: DemoScenario = .standard) async -> AnyView {
        let data = ServerData(client: UnraidClient(transport: DemoTransport(scenario: scenario)))
        await data.array.load()
        await data.parityHistory.load()
        return AnyView(NavigationStack { ParityChecksView(data: data) })
    }

    /// The page of the named container, or of the first one that fits.
    @MainActor private static func container(
        _ name: String?,
        _ scenario: DemoScenario = .standard,
        where fits: (ContainersQuery.Container) -> Bool = { _ in true }
    ) async -> AnyView {
        let data = ServerData(client: UnraidClient(transport: DemoTransport(scenario: scenario)))
        await data.loadOverview()
        await data.versions.load()
        await data.keyRights.load()
        let match = data.containers.value?.containers.first { (name == nil || $0.name?.value == name) && fits($0) }
        guard let match else { return AnyView(EmptyView()) }
        return AnyView(NavigationStack { ContainerView(id: match.id, data: data) })
    }

    /// The page of the first virtual machine in the given state.
    @MainActor private static func machine(_ state: VirtualMachinesQuery.Machine.State) async -> AnyView {
        let data = ServerData(client: UnraidClient(transport: DemoTransport()))
        await data.machines.load()
        await data.keyRights.load()
        guard let match = data.machines.value?.machines.first(where: { $0.state == state }) else {
            return AnyView(EmptyView())
        }
        return AnyView(NavigationStack { MachineView(id: match.id, data: data) })
    }

    @MainActor private static func notifications(_ scenario: DemoScenario = .standard) async -> AnyView {
        let data = ServerData(client: UnraidClient(transport: DemoTransport(scenario: scenario)))
        await data.loadNotifications()
        await data.keyRights.load()
        return AnyView(NotificationsView(data: data))
    }

    /// A list with one server that is open, one that does not answer, and one with plain HTTP.
    @MainActor private static func servers() async -> AnyView {
        let keychain = TestStore()
        var unreachable: ServerEndpoint?
        let model = AppModel(store: keychain.store) { endpoint in
            // Holding on to the test store keeps the servers in the Keychain while the list is on screen.
            withExtendedLifetime(keychain) { () -> any UnraidTransport in
                endpoint == unreachable ? ScriptedTransport(.failure(.network(.timedOut))) : DemoTransport()
            }
        }
        let servers: [(String, String, ServerEndpoint.TransportSecurity)] = [
            ("Backup", "https://192.0.2.20", .https),
            ("Attic", "http://192.0.2.30", .plainHTTPAcknowledged),
            ("Tower", "https://tower.example", .https),
        ]
        for (name, address, security) in servers {
            guard let secrets = try? ServerSecrets(apiKey: "test-key-0000-not-real"), let url = URL(string: address),
                let profile = try? ServerProfile(name: name, address: url, security: security)
            else { continue }
            if name == "Backup" { unreachable = try? secrets.endpoint(for: profile) }
            try? await model.save(profile, secrets: secrets)
        }
        return AnyView(ServersView(model: model))
    }

    /// The form for a new server, or the outcome of its connection test.
    @MainActor private static func setup(
        testing result: ConnectionTestResult? = nil,
        prepare: (ServerSetupModel) -> Void = { _ in }
    ) async -> AnyView {
        let certificate = CertificateFingerprint(String(repeating: "ABCDEF01", count: 8))
        let model = ServerSetupModel(app: AppModel()) { _ in
            ConnectionReport(result: result ?? .versionUnknown, rejectedCertificate: certificate)
        }
        model.name = "Tower"
        model.address = "https://tower.local"
        model.apiKey = "test-key-0000-not-real"
        prepare(model)
        if result != nil {
            model.startTest()
            await model.runTest()
        }
        return AnyView(ServerSetupView(model: model))
    }

    @MainActor private static func shell(
        _ section: AppSection,
        _ scenario: DemoScenario = .standard
    ) async -> AnyView {
        let model = AppModel()
        model.openDemo(scenario)
        return AnyView(RootView(model: model, section: section))
    }

    @MainActor static var mocks: [RenderEntry] {
        let provider = NSClassFromString("ArrayedTests.ScratchMockCatalog") as? RenderMockProviding.Type
        return provider?.entries ?? []
    }
}
