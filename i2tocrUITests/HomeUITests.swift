import XCTest

final class HomeUITests: XCTestCase {
    @MainActor
    func testImageSourcesAndCloudAvailability() {
        let app = launchHome()
        XCTAssertTrue(app.staticTexts["No scans yet"].waitForExistence(timeout: 5))
        app.buttons["add-scan"].tap()
        XCTAssertTrue(app.buttons["File"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["Gallery"].exists)
        XCTAssertTrue(app.buttons["Camera"].exists)
        app.buttons["add-scan"].tap()
        app.buttons["ocr-settings"].tap()
        let cloud = app.buttons["ocr-mode-server"]
        XCTAssertTrue(cloud.waitForExistence(timeout: 3))
        cloud.tap()
        XCTAssertTrue(app.alerts["Coming Soon"].waitForExistence(timeout: 3))
    }

    @MainActor
    func testOpensCopiesAndDeletesHistoryItem() {
        let app = launchHome(history: true)
        let historyItem = app.buttons["ocr-history-item"].firstMatch
        XCTAssertTrue(historyItem.waitForExistence(timeout: 5))
        historyItem.tap()
        XCTAssertTrue(app.staticTexts["Sample OCR text"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["share-ocr-text"].exists)
        let copy = app.buttons["copy-ocr-text"]
        copy.tap()
        XCTAssertTrue(copy.staticTexts["Copied"].exists || copy.label.contains("Copied"))
        let back = app.navigationBars["Extracted Text"].buttons
            .matching(NSPredicate(format: "identifier != %@", "share-ocr-text")).firstMatch
        back.tap()
        XCTAssertTrue(historyItem.waitForExistence(timeout: 5))
        historyItem.press(forDuration: 1)
        app.buttons["Delete"].tap()
        XCTAssertTrue(app.staticTexts["No scans yet"].waitForExistence(timeout: 5))
    }

    #if targetEnvironment(simulator)
    @MainActor
    func testUnavailableCameraDisplaysError() {
        let app = launchHome()
        app.buttons["add-scan"].tap()
        app.buttons["Camera"].tap()
        XCTAssertTrue(app.alerts["Error"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.alerts.staticTexts["The camera is unavailable on this device."].exists)
    }
    #endif

    @MainActor
    private func launchHome(history: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--ui-home"]
        if history { app.launchArguments.append("--ui-history") }
        app.launch()
        return app
    }
}
