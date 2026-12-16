import Testing
import UnraidAPI

@testable import Arrayed

@MainActor
@Suite("Demo model")
struct DemoModelTests {
    @Test("Loading the demo server shows the synthetic versions")
    func loadsDemoVersions() async {
        let model = DemoModel()
        #expect(model.state == .idle)
        await model.load()
        guard case .loaded(let versions) = model.state else {
            Issue.record("expected loaded state")
            return
        }
        #expect(versions.unraid?.value == "7.2.0")
    }
}
