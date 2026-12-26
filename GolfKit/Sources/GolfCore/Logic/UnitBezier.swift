import Foundation

/// The CSS `cubic-bezier()` easing solver (DESIGN §6.1): solve x→t by
/// Newton-Raphson with a bisection fallback, as browsers do, then evaluate
/// the y curve at the solved parameter. Control-point *y* is allowed outside
/// 0…1, so `--spring` (`cubic-bezier(0.34, 1.56, 0.64, 1)`, style.css:190)
/// can overshoot past 1 (DESIGN §7.4: "`UnitBezier` must allow control-point
/// y outside 0…1").
///
/// Every easing in the app goes through here — the idle drift's
/// `ease-in-out` (style.css:866-881), the entrance and press overshoot, the
/// flyers' `bezier(0.3, 0.7, 0.25, 1)` (C1 §4) — because SwiftUI's easing
/// presets are not the same curves (DESIGN §8.3).
public enum UnitBezier: Sendable {
    // MARK: - Solver constants

    /// Newton-Raphson iterations before falling back to bisection.
    private static let newtonIterations = 8

    /// Below this slope Newton-Raphson is untrustworthy — bisect instead.
    private static let minimumSlope = 1e-6

    /// Solver tolerance, on the curve's x and on the parameter u.
    private static let tolerance = 1e-7

    // MARK: - The curve

    /// Builds the CSS `cubic-bezier(x1, y1, x2, y2)` timing function: given
    /// a progress `t`, returns the eased value.
    ///
    /// - Parameters:
    ///   - x1: the first control point's x (clamped to [0, 1] by CSS).
    ///   - y1: the first control point's y — may leave [0, 1] (`--spring`).
    ///   - x2: the second control point's x.
    ///   - y2: the second control point's y — may leave [0, 1].
    /// - Returns: a function from progress in [0, 1] to the eased value;
    ///   progress outside [0, 1] clamps to the endpoints, and the returned
    ///   value may leave [0, 1] when the control points do.
    public static func cubicBezier(
        x1: Double, _ y1: Double, x2: Double, _ y2: Double
    ) -> @Sendable (Double) -> Double {
        let xCurve = Polynomial(control1: x1, control2: x2)
        let yCurve = Polynomial(control1: y1, control2: y2)
        return { progress in
            if progress <= 0 { return 0 }
            if progress >= 1 { return 1 }
            let parameter = solveParameter(forX: progress, curve: xCurve)
            return yCurve.value(at: parameter)
        }
    }

    // MARK: - Solving

    /// Solves `curve.value(at: u) = x` for the curve parameter u in [0, 1],
    /// the way browsers do (DESIGN §6.1): Newton-Raphson first — fast when
    /// the slope is healthy — then bisection on [0, 1] when the slope is
    /// near zero or Newton wanders.
    private static func solveParameter(forX targetX: Double, curve: Polynomial) -> Double {
        var parameter = targetX
        var iteration = 0
        while iteration < newtonIterations {
            let slope = curve.derivative(at: parameter)
            guard abs(slope) >= minimumSlope else { break }
            let error = curve.value(at: parameter) - targetX
            if abs(error) <= tolerance {
                return parameter
            }
            parameter -= error / slope
            iteration += 1
        }
        // Bisection fallback: the x curve is monotonic on [0, 1] for every
        // CSS easing (control x's live in [0, 1]), so halving the bracket
        // always converges — even where Newton cannot.
        var lowerBound = 0.0
        var upperBound = 1.0
        parameter = targetX
        while upperBound - lowerBound > tolerance {
            parameter = (lowerBound + upperBound) / 2
            if curve.value(at: parameter) < targetX {
                lowerBound = parameter
            } else {
                upperBound = parameter
            }
        }
        return parameter
    }
}

/// One coordinate of a cubic Bézier with fixed endpoints 0 and 1, expanded
/// as `a·u³ + b·u² + c·u` (the standard cubic-bezier expansion, as the
/// browsers' UnitBezier does).
private struct Polynomial {
    let cubic: Double
    let quadratic: Double
    let linear: Double

    init(control1: Double, control2: Double) {
        linear = 3 * control1
        quadratic = 3 * control2 - 6 * control1
        cubic = 1 - linear - quadratic
    }

    /// The coordinate at parameter `u`.
    func value(at parameter: Double) -> Double {
        ((cubic * parameter + quadratic) * parameter + linear) * parameter
    }

    /// d/du of `value(at:)`.
    func derivative(at parameter: Double) -> Double {
        (3 * cubic * parameter + 2 * quadratic) * parameter + linear
    }
}
