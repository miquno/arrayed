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

    /// iOS offers to save a hidden input as a password, and the Passwords app can sync it to other devices.
    @MainActor
    func testKeyIsNotOfferedToThePasswordsApp() {
        let app = XCUIApplication()
        app.launch()
        let add = app.buttons["welcome.addServer"]
        XCTAssertTrue(add.waitForExistence(timeout: 10))
        add.tap()

        // Without a text before the hidden input, iOS does not ask. Nothing connects to this address.
        let address = app.textFields["setup.address"]
        XCTAssertTrue(address.waitForExistence(timeout: 10))
        address.tap()
        address.typeText("192.0.2.10")
        let key = app.secureTextFields["setup.apiKey"]
        key.tap()
        key.typeText("test-key-0000-not-real")
        // The next page opens while the input still has the focus.
        app.buttons["setup.keyGuide"].tap()

        let refusal = NSPredicate(format: "label IN {'Not Now', 'Später'}")
        for owner in [app, XCUIApplication(bundleIdentifier: "com.apple.springboard")] {
            let question = owner.buttons.matching(refusal).firstMatch
            XCTAssertFalse(question.waitForExistence(timeout: 3), "iOS offers to save the API key")
        }
    }
}
