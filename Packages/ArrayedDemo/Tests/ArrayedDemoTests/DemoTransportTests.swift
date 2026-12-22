import Foundation
import Testing
import UnraidAPI

@testable import ArrayedDemo

@Suite("Demo server")
struct DemoTransportTests {
    @Test("The demo server answers the versions query through the real client")
    func versions() async throws {
        let versions = try await UnraidClient(transport: DemoTransport()).send(ServerVersionsQuery())
        #expect(versions.unraid?.value == "7.2.0")
        #expect(versions.api?.value == "4.37.14")
    }

    @Test("The demo server refuses mutations")
    func refusesMutations() async {
        let client = UnraidClient(transport: DemoTransport())
        await #expect(throws: UnraidAPIError.unsupportedOperation) {
            try await client.perform(client.prepare(DemoTestMutation()).confirm())
        }
    }

    @Test("Unknown operations and path-like names have no fixture")
    func unknownOperations() {
        #expect(DemoFixtures.response(for: "ArrayedServerVersions") != nil)
        #expect(DemoFixtures.response(for: "DoesNotExist") == nil)
        #expect(DemoFixtures.response(for: "../Fixtures/ArrayedServerVersions") == nil)
    }
}

private struct DemoTestMutation: MutationOperation {
    static let operationName = "ArrayedDemoTestMutation"
    static let document = "mutation ArrayedDemoTestMutation { notifications { archiveAll { total } } }"
    struct Response: Decodable, Sendable {}
    var variables: NoVariables { NoVariables() }
    var confirmation: ConfirmationSummary {
        ConfirmationSummary(title: "Archive", message: "Archive all?", confirmButton: "Archive", impact: .disruptive)
    }
}
