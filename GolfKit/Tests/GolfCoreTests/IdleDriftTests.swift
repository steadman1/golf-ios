import Foundation
import GolfCore
import Testing

#if canImport(CoreGraphics)
    import CoreGraphics
#endif

/// M0 Task 6: `IdleDrift` — the per-sticker idle drift (B §4.7), an exact
/// port of the web's `idleStyle` generator (ui.js:33-51): FNV-1a over
/// `seed#nth` feeding mulberry32, whose five draws become x, y, rotation,
/// period and phase, and the closed-form alternating `ease-in-out` pose the
/// CSS `@keyframes idle` produces (style.css:866-881).
///
/// `Fixtures/logic/idle-drift.json` is the web's own output for nine seeds —
/// four of them the same seed `"gear@44"` at nth 0–3 — captured at a fixed
/// clock with `phase = -delay - age` (FixtureSupport.swift). The fixture
/// stores the web's display rounding (3 decimals for ix/iy, 2 for ir/d/
/// phase, ui.js:50), so comparisons use half the last displayed decimal
/// (5e-4 / 5e-3) — DESIGN §15.2: the tests assert against code a browser
/// actually ran.

/// Every fixture entry: `IdleDrift.parameters(seed:nth:)` must reproduce the
/// web's five values within the fixture's display rounding.
@Test func testIdleDriftParametersMatchFixtures() throws {
    let captures = try Fixtures.idleDrift()
    #expect(captures.count == 9, "idle-drift.json should carry all nine captures")

    for capture in captures {
        let drift = IdleDrift.parameters(seed: capture.seed, nth: capture.nth)
        // ix/iy are displayed at 3 decimals (.toFixed(3), ui.js:50).
        #expect(
            abs(drift.x - capture.ix) <= 5e-4,
            "\(capture.seed)#\(capture.nth): x \(drift.x) vs fixture \(capture.ix)"
        )
        #expect(
            abs(drift.y - capture.iy) <= 5e-4,
            "\(capture.seed)#\(capture.nth): y \(drift.y) vs fixture \(capture.iy)"
        )
        // ir/d/phase are displayed at 2 decimals (.toFixed(2), ui.js:50).
        #expect(
            abs(drift.rotation - capture.ir) <= 5e-3,
            "\(capture.seed)#\(capture.nth): rotation \(drift.rotation) vs fixture \(capture.ir)"
        )
        #expect(
            abs(drift.period - capture.d) <= 5e-3,
            "\(capture.seed)#\(capture.nth): period \(drift.period) vs fixture \(capture.d)"
        )
        #expect(
            abs(drift.phase - capture.phase) <= 5e-3,
            "\(capture.seed)#\(capture.nth): phase \(drift.phase) vs fixture \(capture.phase)"
        )
    }
}

/// `nth` counts how many stickers with the same seed came before this one in
/// a render (the counter resets each microtask, ui.js:34-39), so duplicate
/// icons still drift differently: nth 0–3 of `"gear@44"` give four distinct
/// parameter sets — the same four the fixture carries.
@Test func testDuplicateSeedsDecorrelate() {
    let drifts = (0...3).map { IdleDrift.parameters(seed: "gear@44", nth: $0) }
    for (index, drift) in drifts.enumerated() {
        for other in drifts.dropFirst(index + 1) {
            #expect(drift != other, "nth \(index) and a later draw of gear@44 collide")
        }
    }
}

/// The pose is a pure function of (seed, nth, T): the phase already folds in
/// the page's age, so redrawing a sticker continues its drift instead of
/// restarting it somewhere else (ui.js:26-31; B §4.7 "One shared clock").
/// Intervening calls at other times, seeds and scales must not shift it.
@Test func testDriftPoseIsContinuousAcrossRedraw() {
    let drift = IdleDrift.parameters(seed: "gear@44", nth: 0)
    let before = drift.pose(at: 7.3)

    // Intervening drifts at other times, seeds and scales.
    _ = IdleDrift.parameters(seed: "gear@44", nth: 1).pose(at: 3.1)
    _ = IdleDrift.parameters(seed: "logo:G").pose(at: 11.0, scale: 0.5)
    _ = IdleDrift.parameters(seed: "text::.score:Play").pose(at: -2.0)

    let after = IdleDrift.parameters(seed: "gear@44", nth: 0).pose(at: 7.3)
    #expect(before == after, "a redrawn sticker must continue its drift, not restart it")

    // Leg reversal: at t = -phase the drift sits exactly at the keyframe
    // `from` (-(x, y, rotation)); one leg later, at t = period - phase, it
    // reaches the keyframe `to` (+(x, y, rotation)) — the `alternate` flip
    // (style.css:867, 872-881; B §4.7's closed form).
    let legStart = drift.pose(at: -drift.phase)
    // Double(...) on the left side: swift-testing 2503's #expect mis-evaluates
    // a `==` between a CGFloat and a Double — it reports false for
    // bit-identical values (verified with bitPattern probes: the same
    // comparison evaluates true outside the macro). Same-type comparison
    // avoids the quirk; the values are exact at the keyframe endpoints.
    #expect(Double(legStart.translation.x) == -drift.x, "leg start x")
    #expect(Double(legStart.translation.y) == -drift.y, "leg start y")
    #expect(legStart.rotationDegrees == -drift.rotation, "leg start rotation")

    let legEnd = drift.pose(at: drift.period - drift.phase)
    #expect(abs(legEnd.translation.x - drift.x) <= 1e-9, "leg end x")
    #expect(abs(legEnd.translation.y - drift.y) <= 1e-9, "leg end y")
    #expect(abs(legEnd.rotationDegrees - drift.rotation) <= 1e-9, "leg end rotation")
}

/// The view layer (Task 11) passes scale 0 under Reduce Motion / Low Power
/// and 0.5 for arched titles (`--idle-scale: 0.5`, style.css:7307-7313;
/// B §4.7): scale 0 must be the identity pose, and any other scale turns the
/// whole motion down linearly.
@Test func testDriftPoseIsStillWhenMotionReduced() {
    let drift = IdleDrift.parameters(seed: "gear@44", nth: 0)
    #expect(
        drift.pose(at: 12.5, scale: 0) == DriftPose(translation: .zero, rotationDegrees: 0),
        "scale 0 must be the identity pose"
    )

    let full = drift.pose(at: 12.5)
    let half = drift.pose(at: 12.5, scale: 0.5)
    #expect(abs(half.translation.x - full.translation.x * 0.5) <= 1e-12, "half scale x")
    #expect(abs(half.translation.y - full.translation.y * 0.5) <= 1e-12, "half scale y")
    #expect(abs(half.rotationDegrees - full.rotationDegrees * 0.5) <= 1e-12, "half scale rotation")
}
