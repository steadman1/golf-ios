import Foundation
import GolfCore
import Testing

/// M0 Task 6: `UnitBezier` — the CSS `cubic-bezier()` solver every easing in
/// the app goes through (DESIGN §6.1, §7.4): solve x→t by Newton-Raphson
/// with a bisection fallback, as browsers do, and allow control-point y
/// outside 0…1 so `--spring` (cubic-bezier(0.34, 1.56, 0.64, 1),
/// style.css:190; B §2.8) can overshoot.
///
/// The curves pinned below are the ones the web actually uses: the idle
/// drift's `ease-in-out` (style.css:866-881), the `--spring` overshoot, and
/// a steep curve whose near-zero slope forces the bisection fallback.

/// Known curves: the identity, CSS `ease-in-out` (endpoints, midpoint,
/// monotonicity, symmetry), the overshooting `--spring`, and a steep curve
/// that exercises the bisection fallback.
@Test func testUnitBezierSolvesKnownCurves() {
    // Linear (0, 0)-(1, 1): x(u) and y(u) are the same polynomial, so the
    // curve is the identity at every sample point.
    let linear = UnitBezier.cubicBezier(x1: 0, 0, x2: 1, 1)
    for progress in [0, 0.25, 0.5, 0.75, 1] {
        #expect(abs(linear(progress) - progress) <= 1e-6, "identity at \(progress)")
    }

    // CSS ease-in-out, cubic-bezier(0.42, 0, 0.58, 1) — the idle drift's
    // easing (style.css:866-881; DESIGN §8.3: use this curve, never
    // SwiftUI's .easeInOut preset).
    let easeInOut = UnitBezier.cubicBezier(x1: 0.42, 0, x2: 0.58, 1)
    #expect(easeInOut(0) == 0, "ease-in-out at 0")
    #expect(easeInOut(1) == 1, "ease-in-out at 1")
    #expect(abs(easeInOut(0.5) - 0.5) <= 1e-6, "ease-in-out is symmetric about (0.5, 0.5)")
    checkIncreasingAndBounded(easeInOut, name: "ease-in-out")

    // … symmetric about (0.5, 0.5): f(t) + f(1 - t) ≈ 1.
    var progress = 0.01
    while progress < 1.0 {
        #expect(abs(easeInOut(progress) + easeInOut(1 - progress) - 1) <= 1e-6, "symmetry")
        progress += 0.01
    }

    // --spring, cubic-bezier(0.34, 1.56, 0.64, 1) (style.css:190; B §2.8):
    // the overshooting ease — y1 = 1.56 pushes the curve above 1. "Peaks at
    // 1.098 (9.8% overshoot) at 57% of the duration", so the solver must
    // allow y outside 0…1 (DESIGN §7.4).
    let spring = UnitBezier.cubicBezier(x1: 0.34, 1.56, x2: 0.64, 1)
    #expect(spring(0) == 0, "spring at 0")
    #expect(spring(1) == 1, "spring at 1")
    #expect(
        spring(0.57) > 1.09 && spring(0.57) < 1.11,
        "spring should peak around 1.098 near 57% of the duration, got \(spring(0.57))"
    )

    // Steep curves: x1 > x2 (or y1 > y2 with x1 < x2) makes dx/du nearly
    // zero mid-curve, so Newton alone cannot converge — the bisection
    // fallback must still land in [0, 1] without NaN or hanging.
    for steep in [
        UnitBezier.cubicBezier(x1: 0.9, 0, x2: 0.1, 1),
        UnitBezier.cubicBezier(x1: 0, 1, x2: 1, 0),
    ] {
        #expect(steep(0) == 0, "steep curve at 0")
        #expect(steep(1) == 1, "steep curve at 1")
        checkIncreasingAndBounded(steep, name: "steep curve")
    }
}

/// Samples a curve across (0, 1): every value finite, strictly increasing,
/// and within [0, 1] (± 1e-9) — the shared sweep for ease-in-out and the
/// steep curves.
private func checkIncreasingAndBounded(
    _ curve: (Double) -> Double,
    name: String
) {
    var previous = curve(0)
    var progress = 0.005
    while progress < 1.0 {
        let value = curve(progress)
        #expect(value.isFinite, "\(name): non-finite value at \(progress)")
        #expect(value > previous, "\(name): not increasing at \(progress)")
        #expect(value >= -1e-9 && value <= 1 + 1e-9, "\(name): left [0, 1] at \(progress)")
        previous = value
        progress += 0.005
    }
}
