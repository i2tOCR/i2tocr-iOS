import XCTest

final class i2tocrUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testOnboardingDescribesBothEngines() {
        let app = XCUIApplication()
        app.launchArguments = ["-hasSeenOnboarding", "NO"]
        app.launch()
        let next = app.buttons["Next"]
        XCTAssertTrue(next.waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Smart Text Reader"].exists)
        next.tap()
        XCTAssertTrue(app.staticTexts["Local Processing"].waitForExistence(timeout: 5))
        next.tap()
        XCTAssertTrue(app.buttons["Get Started"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Server Processing"].exists)
    }

    func testReturningUserStartsAtAuthentication() {
        let app = XCUIApplication()
        app.launchArguments = ["-hasSeenOnboarding", "YES"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Login to App"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["New scan"].exists)
    }

    func testCloudOCRExplainsUploadBeforeOpeningPhotoPicker() {
        let app = XCUIApplication()
        app.launchArguments = ["--test-empty-home"]
        app.launch()
        XCTAssertTrue(app.buttons["OCR settings"].waitForExistence(timeout: 8))
        app.buttons["OCR settings"].tap()
        app.buttons["Cloud OCR"].tap()
        app.buttons["New scan"].tap()
        app.buttons["Gallery"].tap()

        let consent = app.alerts["Use Cloud OCR?"]
        XCTAssertTrue(consent.waitForExistence(timeout: 5))
        XCTAssertTrue(consent.buttons["Use on-device OCR"].exists)
        consent.buttons["Cancel"].tap()
        XCTAssertTrue(app.staticTexts["No scans yet"].exists)
    }

    func testLaunchPerformance() {
        let app = XCUIApplication()
        app.launchArguments = ["-hasSeenOnboarding", "NO"]
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            app.launch()
        }
    }
}
