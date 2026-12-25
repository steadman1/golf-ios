import XCTest

final class PlayTests: XCTestCase {
    @MainActor
    func testGalleryLaunches() {
        let app = XCUIApplication()
        app.launchArguments = ["-gallery", "-reduce-motion"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Component gallery"].waitForExistence(timeout: 15))
    }

    @MainActor
    func testUnreachableServerShowsRetry() {
        let app = XCUIApplication()
        app.launchArguments = ["-api-base-url", "http://localhost:1/", "-reduce-motion"]
        app.launch()
        XCTAssertTrue(
            app.staticTexts["Can't reach Golf. Check your connection."]
                .waitForExistence(timeout: 15)
        )
        XCTAssertTrue(app.buttons["launch.retry"].waitForExistence(timeout: 5))
    }
}
