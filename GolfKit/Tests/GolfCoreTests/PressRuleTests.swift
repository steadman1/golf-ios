import Foundation
import GolfCore
import Testing

#if canImport(CoreGraphics)
    import CoreGraphics
#endif

// M0 Task 13 contract: `PressRule` — the web's press rule, ported once
// (DESIGN §8.6; ui.js:497-555; E §4.2): a control activates only when the
// press began and ended on it and travelled ≤ 12 px, so a finger sliding
// across buttons never fires them; since 1.7.0 a control redrawn under the
// finger still counts when its replacement does the same thing (Rematch →
// Accept rematch counts) and is dropped when it does not (ui.js:505-506's
// `pressedControl`).
//
// The web's exact logic, line by line:
// - ui.js:526 — `Math.hypot(dx, dy) > 12` marks the press moved (once moved,
//   it stays moved: the flag is never reset while the press lives).
// - ui.js:505-506 — the click is blocked unless `pressedControl(began, ended)`:
//   the same control object survived (`pressed === clicked`), OR the began
//   control left the document AND the replacement does the same thing
//   (`controlDoes` equal — the 1.7.0 redraw refinement).
// - ui.js:537-541 — a click with no press behind it (keyboard, scripted) is
//   not gated by this rule at all; `endedOn == nil` models "the press ended
//   on no control" (it slid off and released over nothing).

// MARK: - The limit

/// The travel limit is the web's 12 px (ui.js:526).
@Test func testPressRuleMaxTravelIsTwelvePoints() {
    // swift-testing's `#expect` has a known bug comparing `CGFloat == Double`;
    // the wrap is the established workaround (the handoff brief pins it).
    #expect(Double(PressRule.maxTravel) == 12.0)
}

// MARK: - Acceptance paths

/// The press began and ended on the same control without travelling: the tap
/// counts (ui.js:505's `pressed === clicked`, travel 0 ≤ 12).
@Test func testPressRuleAcceptsSameControlWithoutTravel() {
    #expect(
        PressRule.accepts(
            beganOn: "ok-button", endedOn: "ok-button", travel: 0,
            actionBegan: "press-ok", actionEnded: "press-ok"
        )
    )
}

/// Travel exactly at the limit counts — the web rejects only `> 12`
/// (ui.js:526), so 12 is still "without traveling" enough.
@Test func testPressRuleAcceptsTravelAtTheLimit() {
    #expect(
        PressRule.accepts(
            beganOn: "ok-button", endedOn: "ok-button", travel: 12,
            actionBegan: "press-ok", actionEnded: "press-ok"
        )
    )
}

/// A control redrawn under the finger still counts when its replacement does
/// the same thing — the 1.7.0 refinement (ui.js:505-506): a tap on Rematch
/// counts though it became Accept rematch in that instant.
@Test func testPressRuleAcceptsRedrawnControlDoingTheSameThing() {
    #expect(
        PressRule.accepts(
            beganOn: "rematch-button", endedOn: "accept-rematch-button", travel: 3,
            actionBegan: "accept-rematch", actionEnded: "accept-rematch"
        )
    )
}

/// The same control surviving short-circuits the rule even when what it does
/// changed underneath — the web's `pressed === clicked` branch returns true
/// without consulting `controlDoes` (ui.js:505-506).
@Test func testPressRuleAcceptsSameControlEvenIfItsActionChanged() {
    #expect(
        PressRule.accepts(
            beganOn: "results-button", endedOn: "results-button", travel: 0,
            actionBegan: "show-results", actionEnded: "hide-results"
        )
    )
}

// MARK: - Rejection paths

/// A press that travelled past the limit never activates, whatever it ended
/// on — "a drag that passes over a button … must never activate it"
/// (ui.js:493-496, 526).
@Test func testPressRuleRejectsTravelOverTheLimit() {
    #expect(
        !PressRule.accepts(
            beganOn: "ok-button", endedOn: "ok-button", travel: 12.1,
            actionBegan: "press-ok", actionEnded: "press-ok"
        )
    )
}

/// A press that slid off and ended on no control never activates (the click
/// handler's `pressedControl` finds no control to match — ui.js:537-541).
@Test func testPressRuleRejectsPressEndedOnNoControl() {
    #expect(
        !PressRule.accepts(
            beganOn: "ok-button", endedOn: nil, travel: 0,
            actionBegan: "press-ok", actionEnded: "press-ok"
        )
    )
}

/// End on a different control that does something else: dropped — the redraw
/// refinement only rescues a replacement that does the same thing
/// (ui.js:505-506's `controlDoes(pressed) === controlDoes(clicked)`).
@Test func testPressRuleRejectsDifferentControlDoingADifferentThing() {
    #expect(
        !PressRule.accepts(
            beganOn: "rematch-button", endedOn: "quit-button", travel: 2,
            actionBegan: "rematch", actionEnded: "quit"
        )
    )
}

/// The redraw rescue also needs the travel limit honoured — a slid-across
/// press over a redrawn control still never fires (ui.js:537-541 checks
/// `press.moved` first).
@Test func testPressRuleRejectsRedrawnControlWhenTravelExceeded() {
    #expect(
        !PressRule.accepts(
            beganOn: "rematch-button", endedOn: "accept-rematch-button", travel: 40,
            actionBegan: "accept-rematch", actionEnded: "accept-rematch"
        )
    )
}
