import XCTest

@MainActor
struct Player {
    let app: XCUIApplication

    /// Plays one step by reading the screen as a person would.
    /// Returns `false` when the results overlay is already up.
    func step() -> Bool {
        if app.buttons["results.next"].exists || app.buttons["results.quit"].exists {
            return false
        }

        if app.buttons["choice.rank.1"].exists {
            app.buttons["choice.rank.7"].tap()
            return true
        }
        if app.buttons["choice.keepLayout"].exists {
            app.buttons["choice.keepLayout"].tap()
            return true
        }

        let promptText = currentPrompt()
        let lowerPrompt = promptText.lowercased()

        if lowerPrompt.contains("flip"), let card = firstFaceDownMine() {
            card.doubleTap()
            return true
        }

        if app.buttons["action.discard"].exists, app.buttons["held"].exists {
            if lowerPrompt.contains("flipped"), app.buttons["action.discard"].exists {
                app.buttons["action.discard"].tap()
                return true
            }
            if let card = firstFaceDownMine() {
                app.buttons["held"].tap()
                card.tap()
                if !app.buttons["held"].exists {
                    return true
                }
            }
            if app.buttons["action.discard"].exists {
                app.buttons["action.discard"].tap()
                return true
            }
        }

        if app.buttons["action.draw"].exists {
            app.buttons["action.draw"].tap()
            return true
        }
        if app.buttons["action.discard"].exists {
            app.buttons["action.discard"].tap()
            return true
        }
        if app.buttons["action.endTurn"].exists {
            app.buttons["action.endTurn"].tap()
            return true
        }

        if isSinglePickPrompt(lowerPrompt) {
            return playSinglePick(startingPrompt: promptText, faceDownOnly: lowerPrompt.contains("peek"))
        }
        if isPairPrompt(lowerPrompt) {
            return playPairSwap(startingPrompt: promptText)
        }

        waitForChange(from: promptText, timeout: 15)
        return true
    }

    func currentPrompt() -> String {
        let prompt = app.staticTexts["prompt"]
        return prompt.exists ? prompt.label : ""
    }

    func firstFaceDownMine() -> XCUIElement? {
        for index in 0..<6 {
            let card = app.buttons["card.mine.\(index)"]
            if card.exists, card.label.contains("face-down") {
                return card
            }
        }
        return nil
    }

    private func isSinglePickPrompt(_ lower: String) -> Bool {
        lower.contains("peek") || lower.contains("lock") || lower.contains("burn")
    }

    private func isPairPrompt(_ lower: String) -> Bool {
        lower.contains("bonus") || lower.contains("trade") || lower.contains("socialism")
    }

    private func playSinglePick(startingPrompt: String, faceDownOnly: Bool) -> Bool {
        let prefixes = ["card.mine.", "card.theirs."]
        for prefix in prefixes {
            for index in 0..<6 {
                let card = app.buttons["\(prefix)\(index)"]
                guard card.exists else { continue }
                if faceDownOnly, !card.label.contains("face-down") { continue }
                card.tap()
                if promptChangedOrFinished(from: startingPrompt) {
                    return true
                }
            }
        }
        return true
    }

    private func playPairSwap(startingPrompt: String) -> Bool {
        var attempts = 0
        for index in 0..<6 {
            let mine = app.buttons["card.mine.\(index)"]
            guard mine.exists else { continue }
            for oppIndex in 0..<6 {
                let theirs = app.buttons["card.theirs.\(oppIndex)"]
                guard theirs.exists else { continue }
                mine.tap()
                theirs.tap()
                attempts += 1
                if promptChangedOrFinished(from: startingPrompt) || attempts >= 12 {
                    return true
                }
            }
        }
        return true
    }

    private func promptChangedOrFinished(from previous: String) -> Bool {
        if app.buttons["results.next"].exists || app.buttons["results.quit"].exists {
            return true
        }
        return currentPrompt() != previous
    }

    private func waitForChange(from previous: String, timeout: TimeInterval) {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if promptChangedOrFinished(from: previous) {
                return
            }
            if app.buttons["choice.rank.1"].exists || app.buttons["choice.keepLayout"].exists {
                return
            }
            if app.buttons["action.draw"].exists || app.buttons["held"].exists {
                return
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }
    }
}
