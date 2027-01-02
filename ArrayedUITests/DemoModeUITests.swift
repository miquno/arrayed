import XCTest

/// UI tests run in demo mode only. They never configure a real server.
final class DemoModeUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testDemoServerCanBeOpenedAndLeft() {
        let app = XCUIApplication()
        app.launch()

        let demoEntry = app.buttons["welcome.demo"]
        XCTAssertTrue(demoEntry.waitForExistence(timeout: 10))
        demoEntry.tap()

        let version = app.descendants(matching: .any)["dashboard.unraidVersion"].firstMatch
        XCTAssertTrue(version.waitForExistence(timeout: 10))
        XCTAssertTrue(version.label.contains("7.2.0"), "expected the synthetic demo version")

        for section in ["Array", "Docker", "VMs"] {
            app.buttons[section].firstMatch.tap()
            XCTAssertTrue(app.navigationBars[section].waitForExistence(timeout: 10))
            XCTAssertTrue(app.buttons["shell.servers"].label.contains("Demo"), "demo mode must stay labeled")
        }

        app.buttons["shell.servers"].tap()
        let leave = app.buttons["servers.leaveDemo"]
        XCTAssertTrue(leave.waitForExistence(timeout: 10))
        leave.tap()
        XCTAssertTrue(demoEntry.waitForExistence(timeout: 10))
    }
}
