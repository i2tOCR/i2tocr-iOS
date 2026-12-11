import XCTest

final class i2tocrUITests: XCTestCase {
    @MainActor
    func testCompletingOnboardingOpensHomeAfterAuthentication() {
        let app = launch()
        let next = app.buttons["onboarding-next"]
        XCTAssertTrue(next.waitForExistence(timeout: 5))
        next.tap()
        XCTAssertTrue(app.staticTexts["Vision AI"].waitForExistence(timeout: 3))
        next.tap()
        XCTAssertTrue(app.staticTexts["Cloud OCR"].waitForExistence(timeout: 3))
        next.tap()
        XCTAssertTrue(app.buttons["add-scan"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testSkippingOnboardingOpensHomeAfterAuthentication() {
        let app = launch()
        XCTAssertTrue(app.buttons["Skip"].waitForExistence(timeout: 5))
        app.buttons["Skip"].tap()
        XCTAssertTrue(app.buttons["add-scan"].waitForExistence(timeout: 5))
    }

    @MainActor
    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing"]
        app.launch()
        return app
    }
}
