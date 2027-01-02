import ArrayedSecurity
import Foundation
import Observation
import UnraidAPI

/// What a connection test found, and the server's certificate if it was the problem.
struct ConnectionReport: Sendable {
    let result: ConnectionTestResult
    var rejectedCertificate: CertificateFingerprint?

    static func test(_ endpoint: ServerEndpoint) async -> ConnectionReport {
        let transport = URLSessionTransport(endpoint: endpoint)
        let result = await ConnectionTest(client: UnraidClient(transport: transport)).run()
        return ConnectionReport(result: result, rejectedCertificate: transport.rejectedCertificate)
    }
}

/// The input for a new or changed server, its connection test, and the certificate the user confirmed.
///
/// Only what was tested can be saved. The one exception is a new name, which needs no test.
@MainActor
@Observable
final class ServerSetupModel {
    /// A custom header. The value is `nil` for a stored header, because the app does not show stored values.
    struct Header: Identifiable, Equatable, RedactedModel {
        let id = UUID()
        let name: String
        let value: String?
    }

    enum Problem: Error, Equatable {
        case name
        case address
        case plainHTTPNotAllowed
        case plainHTTPNotLocal
        case apiKey
        /// The stored credentials belong to another address and have to be entered again.
        case credentialsNeeded
        case headers
        case notSaved
    }

    enum Route: Hashable {
        case keyGuide
        case headers
        case test
    }

    enum Outcome: Equatable {
        case testing
        /// A self-signed certificate that the user has to compare before anything is sent.
        case certificate(CertificateFingerprint)
        case connected(ServerCapabilities)
        case failed(SetupFailure)
    }

    private struct Candidate {
        let profile: ServerProfile
        let secrets: ServerSecrets
    }

    /// A confirmed certificate counts only for the address it was confirmed for.
    private struct TrustedCertificate {
        let host: String?
        let port: Int?
        let fingerprint: CertificateFingerprint

        init(_ fingerprint: CertificateFingerprint, for address: URL) {
            host = address.host(percentEncoded: false)
            port = address.port
            self.fingerprint = fingerprint
        }

        func belongs(to address: URL) -> Bool {
            host == address.host(percentEncoded: false) && port == address.port
        }
    }

    /// The server to change, or `nil` for a new one.
    let original: ServerProfile?
    var name: String
    var address: String
    var apiKey = ""
    var allowsSelfSigned: Bool
    var allowsPlainHTTP: Bool
    var path: [Route] = []
    private(set) var headers: [Header] = []
    private(set) var problem: Problem?
    private(set) var outcome = Outcome.testing
    /// Grows with every test, which starts it in the view.
    private(set) var testNumber = 0

    private let app: AppModel
    private let connect: @Sendable (ServerEndpoint) async -> ConnectionReport
    private var stored: ServerSecrets?
    private var trusted: TrustedCertificate?
    private var candidate: Candidate?

    init(
        app: AppModel,
        original: ServerProfile? = nil,
        connect: @escaping @Sendable (ServerEndpoint) async -> ConnectionReport = ConnectionReport.test
    ) {
        self.app = app
        self.original = original
        self.connect = connect
        name = original?.name ?? ""
        address = original?.address.absoluteString ?? ""
        allowsPlainHTTP = original?.security == .plainHTTPAcknowledged
        if let original, case .pinnedCertificate(let fingerprint) = original.security {
            allowsSelfSigned = true
            trusted = TrustedCertificate(fingerprint, for: original.address)
        } else {
            allowsSelfSigned = false
        }
    }

    /// Whether the stored API key can be kept: only for the address it was entered for.
    var keepsStoredKey: Bool {
        guard let original, stored != nil else { return false }
        return ServerAddress.parse(address) == original.address
    }

    /// Whether only the name differs from the stored server, so that nothing has to be tested.
    var hasOnlyNewName: Bool {
        guard let original, keepsStoredKey, apiKey.isEmpty, headers.allSatisfy({ $0.value == nil }),
            headers.map(\.name) == stored?.headerNames
        else {
            return false
        }
        return (try? security(for: original.address)) == original.security
    }

    /// Whether leaving the form would lose input.
    var hasInput: Bool {
        guard let original else { return !(name + address + apiKey).isEmpty || !headers.isEmpty }
        return !hasOnlyNewName || name != original.name
    }

    /// Loads which credentials are stored for the server that is being changed.
    func loadStoredCredentials() async {
        guard let original, stored == nil, let secrets = try? await app.secrets(for: original.id) else { return }
        stored = secrets
        headers = secrets.headerNames.map { Header(name: $0, value: nil) }
    }

    /// Returns whether the header was added. It is refused if it cannot be sent or its name is taken.
    func addHeader(name: String, value: String) -> Bool {
        guard headers.count < ServerEndpoint.maxCustomHeaders, CustomHeader(name: name, value: value) != nil,
            !hasHeader(name)
        else {
            return false
        }
        headers.append(Header(name: name, value: value))
        return true
    }

    func hasHeader(_ name: String) -> Bool {
        headers.contains { $0.name.caseInsensitiveCompare(name) == .orderedSame }
    }

    func removeHeaders(at offsets: IndexSet) {
        headers.remove(atOffsets: offsets)
    }

    /// Checks the input and opens the connection test if it can be used.
    func startTest() {
        problem = nil
        do {
            candidate = try makeCandidate()
        } catch {
            problem = error
            path = []
            return
        }
        outcome = .testing
        testNumber += 1
        if path.last != .test {
            path.append(.test)
        }
    }

    /// Runs the test that ``startTest()`` prepared. Cancelling the task cancels the test.
    func runTest() async {
        guard let candidate else { return }
        let endpoint: ServerEndpoint
        do {
            endpoint = try candidate.secrets.endpoint(for: candidate.profile)
        } catch {
            problem = .address
            path = []
            return
        }
        let report = await connect(endpoint)
        guard !Task.isCancelled else { return }
        outcome = outcome(of: report, address: candidate.profile.address)
    }

    /// Shows a changed certificate, so that the user can compare it.
    func check(_ fingerprint: CertificateFingerprint) {
        outcome = .certificate(fingerprint)
    }

    /// The user compared the fingerprint on screen and trusts the certificate. The test starts again with it.
    func trustCertificate() {
        guard case .certificate(let fingerprint) = outcome, let candidate else { return }
        trusted = TrustedCertificate(fingerprint, for: candidate.profile.address)
        startTest()
    }

    /// Stores what was tested and opens the server, or stores only the new name. Returns whether that worked.
    func save() async -> Bool {
        problem = nil
        do {
            if path.last == .test, case .connected = outcome, let candidate {
                try await app.save(candidate.profile, secrets: candidate.secrets)
            } else if hasOnlyNewName {
                let renamed = try makeCandidate()
                try await app.rename(renamed.profile, secrets: renamed.secrets)
            } else {
                return false
            }
            return true
        } catch {
            problem = error as? Problem ?? .notSaved
            return false
        }
    }

    /// Removes the server that is being changed. Returns whether that worked.
    func remove() async -> Bool {
        guard let original else { return false }
        do {
            try await app.remove(original.id)
            return true
        } catch {
            problem = .notSaved
            return false
        }
    }

    private func makeCandidate() throws(Problem) -> Candidate {
        guard let url = ServerAddress.parse(address) else { throw .address }
        let security = try security(for: url)
        let secrets = try makeSecrets()
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            let profile = try ServerProfile(
                id: original?.id ?? UUID(),
                name: name.isEmpty ? url.host(percentEncoded: false) ?? name : name,
                address: url,
                security: security
            )
            return Candidate(profile: profile, secrets: secrets)
        } catch .invalidName {
            throw .name
        } catch {
            throw .address
        }
    }

    private func makeSecrets() throws(Problem) -> ServerSecrets {
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            if keepsStoredKey, let stored {
                return try stored.updated(apiKey: key.isEmpty ? nil : key, headers: headers.map { ($0.name, $0.value) })
            }
            guard !key.isEmpty else { throw original == nil ? Problem.apiKey : .credentialsNeeded }
            let complete = headers.compactMap { header in header.value.map { (header.name, $0) } }
            guard complete.count == headers.count else { throw Problem.credentialsNeeded }
            return try ServerSecrets(apiKey: key, headers: complete)
        } catch let problem as Problem {
            throw problem
        } catch ServerStoreError.invalidHeaders {
            throw .headers
        } catch {
            throw .apiKey
        }
    }

    private func security(for url: URL) throws(Problem) -> ServerEndpoint.TransportSecurity {
        guard url.scheme != "http" else {
            guard allowsPlainHTTP else { throw .plainHTTPNotAllowed }
            guard LocalNetwork.contains(url) else { throw .plainHTTPNotLocal }
            return .plainHTTPAcknowledged
        }
        guard allowsSelfSigned, let trusted, trusted.belongs(to: url) else { return .https }
        return .pinnedCertificate(trusted.fingerprint)
    }

    private func outcome(of report: ConnectionReport, address: URL) -> Outcome {
        switch report.result {
        case .connected(let capabilities):
            return .connected(capabilities)
        case .versionTooOld:
            return .failed(.versionTooOld)
        case .versionUnknown:
            return .failed(.unexpectedAnswer)
        case .failed(let failure):
            if let certificate = report.rejectedCertificate {
                if failure == .tlsProblem(.serverCertificateChanged) {
                    return .failed(.certificateChanged(certificate))
                }
                if allowsSelfSigned, LocalNetwork.contains(address) {
                    return .certificate(certificate)
                }
            }
            return .failed(SetupFailure(failure))
        }
    }
}
