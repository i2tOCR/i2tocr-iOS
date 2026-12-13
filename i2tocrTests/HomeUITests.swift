import XCTest

final class HomeUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["--test-empty-home"]
        app.launch()
        XCTAssertTrue(app.buttons["New scan"].waitForExistence(timeout: 10))
    }

    func testEmptyHomeShowsVisionByDefault() {
        XCTAssertTrue(app.staticTexts["Vision AI"].exists)
        XCTAssertTrue(app.staticTexts["No scans yet"].exists)
        XCTAssertTrue(app.buttons["New scan"].isHittable)
    }

    func testScanOptionsCanBeOpenedAndClosed() {
        app.buttons["New scan"].tap()
        XCTAssertTrue(app.buttons["Camera"].waitForExistence(timeout: 3))
        for source in ["Camera", "Gallery", "File"] {
            XCTAssertTrue(app.buttons[source].isHittable, source)
        }
        app.buttons["Close scan options"].tap()
        XCTAssertTrue(app.buttons["Camera"].waitForNonExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["No scans yet"].exists)
    }

    func testCloudAndVisionCanBeSelectedWithoutAKey() {
        app.buttons["OCR settings"].tap()
        let cloud = app.buttons["Cloud OCR"]
        XCTAssertTrue(cloud.waitForExistence(timeout: 5))
        cloud.tap()
        XCTAssertTrue(app.staticTexts["Cloud OCR"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.secureTextFields.firstMatch.exists)
        XCTAssertTrue(cloud.waitForNonExistence(timeout: 3))

        app.buttons["OCR settings"].tap()
        let vision = app.buttons["Vision AI"]
        XCTAssertTrue(vision.waitForExistence(timeout: 5))
        vision.tap()
        XCTAssertTrue(app.staticTexts["Vision AI"].waitForExistence(timeout: 5))
        XCTAssertTrue(vision.waitForNonExistence(timeout: 3))
    }

    func testCancellingCameraOrDismissingUnavailableMessageKeepsHistoryEmpty() {
        app.buttons["New scan"].tap()
        app.buttons["Camera"].tap()

        let alert = app.alerts.firstMatch
        if alert.waitForExistence(timeout: 2) {
            XCTAssertTrue(alert.staticTexts["Camera unavailable. Choose an image from Gallery or File."].exists)
            alert.buttons["Ok"].tap()
        } else {
            let shutter = app.buttons["PhotoCapture"]
            XCTAssertTrue(shutter.waitForExistence(timeout: 8))
            app.buttons["DismissButton"].tap()
            XCTAssertTrue(shutter.waitForNonExistence(timeout: 5))
        }
        XCTAssertTrue(app.staticTexts["No scans yet"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["New scan"].isHittable)
    }
}
