import XCTest

final class PlayTests: XCTestCase {
    @MainActor
    func testGalleryLaunches() {
        let app = XCUIApplication()
        app.launchArguments = ["-gallery", "-reduce-motion"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Component gallery"].waitForExistence(timeout: 15))
    }
}
