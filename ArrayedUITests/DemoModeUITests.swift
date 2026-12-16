import XCTest

/// UI tests run in demo mode only. They never configure a real server.
final class DemoModeUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testDemoServerShowsSyntheticVersion() {
        let app = XCUIApplication()
        app.launch()

        let demoEntry = app.buttons["home.demo"]
        XCTAssertTrue(demoEntry.waitForExistence(timeout: 10))
        demoEntry.tap()

        let version = app.staticTexts["demo.unraidVersion"]
        XCTAssertTrue(version.waitForExistence(timeout: 10))
        XCTAssertTrue(version.label.contains("7.2.0"), "expected the synthetic demo version")
    }
}
