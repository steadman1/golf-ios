import XCTest

final class PlayTests: XCTestCase {
    private static let localServerURL = "http://127.0.0.1:8000/golf/"

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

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

    @MainActor
    func testAWholePracticeGame() {
        let app = launchLiveApp()
        ensureOnHomeWithPlaySolo(app)

        app.buttons["home.playSolo"].tap()
        XCTAssertTrue(app.buttons["card.mine.0"].waitForExistence(timeout: 15))
        attachScreenshot(name: "01-deal")

        let player = Player(app: app)
        var reachedResults = false
        for move in 1...60 {
            if !player.step() {
                reachedResults = true
                break
            }
            if move == 6 {
                attachScreenshot(name: "02-midgame")
            }
        }
        if !reachedResults {
            reachedResults = app.buttons["results.next"].waitForExistence(timeout: 10)
        }
        XCTAssertTrue(reachedResults, "Game did not reach results within 60 moves")
        attachScreenshot(name: "03-results")

        app.buttons["results.next"].tap()
        XCTAssertTrue(waitForPromptContaining("flip", in: app, timeout: 15))

        leaveTableFromMenu(app)
        XCTAssertTrue(app.buttons["home.playSolo"].waitForExistence(timeout: 15))
    }

    @MainActor
    func testATableIsStillThereAfterARelaunch() {
        let app = launchLiveApp()
        ensureOnHomeWithPlaySolo(app)

        app.buttons["home.playSolo"].tap()
        let card0 = app.buttons["card.mine.0"]
        let card1 = app.buttons["card.mine.1"]
        XCTAssertTrue(card0.waitForExistence(timeout: 15))

        card0.tap()
        card0.tap()
        XCTAssertTrue(waitUntilFaceUp(card0, timeout: 10))

        card1.tap()
        card1.tap()
        XCTAssertTrue(waitUntilFaceUp(card1, timeout: 10))

        app.terminate()
        app.launch()

        let resume = app.buttons["home.resume"]
        XCTAssertTrue(resume.waitForExistence(timeout: 15))
        resume.tap()

        XCTAssertTrue(card0.waitForExistence(timeout: 15))
        XCTAssertFalse(card0.label.contains("face-down"))
        XCTAssertFalse(card1.label.contains("face-down"))

        leaveTableFromMenu(app)
        XCTAssertTrue(app.buttons["home.playSolo"].waitForExistence(timeout: 15))
    }

    @MainActor
    private func launchLiveApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-api-base-url", Self.localServerURL, "-reduce-motion"]
        app.launch()
        return app
    }

    @MainActor
    private func ensureOnHomeWithPlaySolo(_ app: XCUIApplication) {
        let playSolo = app.buttons["home.playSolo"]
        let resume = app.buttons["home.resume"]
        let deadline = Date().addingTimeInterval(15)
        while Date() < deadline {
            if playSolo.exists { return }
            if resume.exists {
                resume.tap()
                if app.buttons["table.menu"].waitForExistence(timeout: 10) {
                    leaveTableFromMenu(app)
                }
                _ = playSolo.waitForExistence(timeout: 10)
                return
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }
        XCTFail("Neither Play Solo nor Resume appeared on Home")
    }

    @MainActor
    private func leaveTableFromMenu(_ app: XCUIApplication) {
        if app.buttons["results.quit"].exists {
            app.buttons["results.quit"].tap()
            return
        }
        let menu = app.buttons["table.menu"]
        XCTAssertTrue(menu.waitForExistence(timeout: 10))
        menu.tap()
        let leave = app.buttons["table.leave"]
        XCTAssertTrue(leave.waitForExistence(timeout: 10))
        leave.tap()
    }

    @MainActor
    private func waitUntilFaceUp(_ card: XCUIElement, timeout: TimeInterval) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if card.exists, !card.label.contains("face-down") {
                return true
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }
        return false
    }

    @MainActor
    private func waitForPromptContaining(
        _ needle: String,
        in app: XCUIApplication,
        timeout: TimeInterval
    ) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            let prompt = app.staticTexts["prompt"]
            if prompt.exists, prompt.label.lowercased().contains(needle) {
                return true
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }
        return false
    }

    @MainActor
    private func attachScreenshot(name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
