import XCTest

/// Takes the pictures for the App Store in demo mode. Runs only through `scripts/app-store-screenshots.sh`.
final class AppStoreScreenshots: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testScreenshots() throws {
        guard let path = ProcessInfo.processInfo.environment["ARRAYED_SCREENSHOT_DIR"] else {
            throw XCTSkip("Only for scripts/app-store-screenshots.sh")
        }
        let folder = URL(filePath: path, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let app = XCUIApplication()
        app.launch()

        let demo = app.buttons["welcome.demo"]
        XCTAssertTrue(demo.waitForExistence(timeout: 20))
        demo.tap()
        let version = app.descendants(matching: .any)["dashboard.unraidVersion"].firstMatch
        XCTAssertTrue(version.waitForExistence(timeout: 20))
        try save("1-dashboard", to: folder)
        for (number, section) in ["Array", "Docker", "VMs"].enumerated() {
            app.buttons[section].firstMatch.tap()
            XCTAssertTrue(app.navigationBars[section].waitForExistence(timeout: 20))
            try save("\(number + 2)-\(section.lowercased())", to: folder)
        }
    }

    @MainActor
    private func save(_ name: String, to folder: URL) throws {
        // Lets animations and the first numbers settle.
        Thread.sleep(forTimeInterval: 2)
        let picture = XCUIScreen.main.screenshot().pngRepresentation
        try picture.write(to: folder.appending(path: "\(name).png"))
    }
}
