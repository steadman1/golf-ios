import Foundation

#if canImport(CoreGraphics)
    import CoreGraphics
#endif

/// A sticker's idle drift (B §4.7): the per-sticker sway that keeps every
/// sticker moving on its own slightly different loop, so nothing moves in
/// unison (ui.js:26-31). The parameters come from the web's `idleStyle`
/// generator — FNV-1a over `seed#nth` feeding mulberry32, five draws into x,
/// y, rotation, period and phase (ui.js:41-50) — and the pose is the closed
/// form of the CSS `@keyframes idle` alternating `ease-in-out` loop
/// (style.css:866-881; B §4.7).
///
/// The pose is a pure function of (seed, nth, time): the phase already
/// folds in the page's age, so redrawing a sticker continues its drift
/// instead of restarting it somewhere else (B §4.7 "One shared clock").
public struct IdleDrift: Sendable, Equatable {
    // MARK: - Parameters

    /// Horizontal drift amplitude, rem (0.070–0.170). // web: ui.js:50 (--ix)
    public let x: Double

    /// Vertical drift amplitude, rem (0.100–0.230). // web: ui.js:50 (--iy)
    public let y: Double

    /// Drift rotation about the sticker's center, degrees (1.40–3.60).
    /// // web: ui.js:50 (--ir)
    public let rotation: Double

    /// Seconds per leg of the drift loop (3.00–5.80); a full there-and-back
    /// cycle is twice this. // web: ui.js:50 (--idle-d)
    public let period: Double

    /// The seeded phase offset, seconds (`r5 · 6`, in [0, 6]). The web ships
    /// it as `--idle-delay: -(r5 * 6 + age)`; the fixture carries the age
    /// folded out again (ui.js:50).
    public let phase: Double

    /// Creates drift parameters directly — the memberwise init the fixtures,
    /// previews and Task 11's view layer use.
    ///
    /// - Parameters:
    ///   - x: horizontal amplitude, rem.
    ///   - y: vertical amplitude, rem.
    ///   - rotation: rotation amplitude, degrees.
    ///   - period: seconds per leg.
    ///   - phase: seeded phase offset, seconds.
    public init(x: Double, y: Double, rotation: Double, period: Double, phase: Double) {
        self.x = x
        self.y = y
        self.rotation = rotation
        self.period = period
        self.phase = phase
    }

    // MARK: - The seeded generator

    /// CSS `ease-in-out` — `cubic-bezier(0.42, 0, 0.58, 1)`, the idle
    /// keyframes' timing function. Never SwiftUI's `.easeInOut` preset
    /// (DESIGN §8.3). // web: style.css:866-881; B §4.7
    private static let easeInOut: @Sendable (Double) -> Double = UnitBezier.cubicBezier(
        x1: 0.42, 0, x2: 0.58, 1
    )

    /// The web's `idleStyle(seed)` parameters (ui.js:33-51): FNV-1a over the
    /// UTF-16 code units of `seed#nth`, then mulberry32's five draws in the
    /// web's order — x, y, rotation, period, phase (ui.js:50).
    ///
    /// - Parameters:
    ///   - seed: what the sticker is (its call-site key, e.g. `"gear@44"`,
    ///     `"logo:G"`, `"tab-title:home:Flags:0"` — B §4.7).
    ///   - nth: how many stickers with the same seed came before this one in
    ///     the render (ui.js:34-39), so duplicate icons still drift
    ///     differently.
    /// - Returns: the drift parameters for this sticker.
    public static func parameters(seed: String, nth: Int = 0) -> IdleDrift {
        // FNV-1a: state = Math.imul(state ^ charCodeAt(0), 16777619) from
        // 2166136261, over every UTF-16 unit of "seed#nth" (ui.js:43-44).
        // All web seeds are BMP text, so `.utf16` matches charCodeAt.
        var state = UInt32(2_166_136_261)
        for unit in "\(seed)#\(nth)".utf16 {
            state = (state ^ UInt32(unit)) &* 16_777_619
        }
        // mulberry32 (ui.js:45-50). The `>>> 0` steps and `Math.imul` are
        // exact 32-bit wrapping ops, reproduced by UInt32's `>>` and `&*`.
        var generator = state
        func nextDraw() -> Double {
            generator = generator &+ 0x6d2b_79f5
            var mixed = (generator ^ (generator >> 15)) &* (generator | 1)
            mixed = (mixed &+ ((mixed ^ (mixed >> 7)) &* (61 | mixed))) ^ mixed
            return Double(mixed ^ (mixed >> 14)) / 4_294_967_296
        }
        // Drawn in sequence into locals: the generator is stateful, and
        // argument evaluation order is unspecified — the web draws its five
        // values (r1…r5 in B §4.7) in this exact order (ui.js:50).
        let xDraw = nextDraw()
        let yDraw = nextDraw()
        let rotationDraw = nextDraw()
        let periodDraw = nextDraw()
        let phaseDraw = nextDraw()
        return IdleDrift(
            x: 0.07 + xDraw * 0.1,
            y: 0.1 + yDraw * 0.13,
            rotation: 1.4 + rotationDraw * 2.2,
            period: 3 + periodDraw * 2.8,
            phase: phaseDraw * 6
        )
    }

    // MARK: - The pose

    /// The drift pose at `time` seconds on the shared clock — the closed
    /// form of the `@keyframes idle` loop (B §4.7):
    ///
    /// ```
    /// elapsed = T + phase
    /// n       = floor(elapsed / period);  f = frac(elapsed / period)
    /// if n odd: f = 1 - f                 // alternate
    /// k       = easeInOut(f)
    /// pose    = (-(x) + 2x·k, -(y) + 2y·k, -rotation + 2·rotation·k) · scale
    /// ```
    ///
    /// - Parameters:
    ///   - time: seconds on the shared clock (the page-load clock on the
    ///     web; any continuous value here — negative times land mid-loop).
    ///   - scale: turns the whole motion down — 0 under Reduce Motion / Low
    ///     Power (the view layer, Task 11), 0.5 for arched titles
    ///     (`--idle-scale: 0.5`, style.css:7307-7313; B §4.7).
    /// - Returns: the pose at that moment.
    public func pose(at time: TimeInterval, scale: Double = 1) -> DriftPose {
        let elapsed = time + phase
        let progress = elapsed / period
        // Int64(floor(...)) keeps the parity honest for negative times too:
        // floor(-0.3) = -1 is odd, so the loop is already on its way back.
        let leg = Int64(floor(progress))
        var fraction = progress - Double(leg)
        if leg & 1 != 0 {
            fraction = 1 - fraction
        }
        let eased = Self.easeInOut(fraction)
        return DriftPose(
            translation: CGPoint(
                x: (-x + 2 * x * eased) * scale,
                y: (-y + 2 * y * eased) * scale
            ),
            rotationDegrees: (-rotation + 2 * rotation * eased) * scale
        )
    }
}

/// One sticker's pose at a moment of its drift loop (B §4.7).
public struct DriftPose: Sendable, Equatable {
    /// Translation from the sticker's resting spot, in **rem** — the drift's
    /// unit on the web (`--ix`/`--iy` are rem, ui.js:50). Multiply by
    /// `Unit.remFactor` and the context's `--u` for points (B §1.2).
    public var translation: CGPoint

    /// Rotation about the sticker's center, degrees, from −rotation to
    /// +rotation across the loop.
    public var rotationDegrees: Double

    /// Creates a drift pose.
    ///
    /// - Parameters:
    ///   - translation: the offset from rest, rem.
    ///   - rotationDegrees: the rotation about center, degrees.
    public init(translation: CGPoint, rotationDegrees: Double) {
        self.translation = translation
        self.rotationDegrees = rotationDegrees
    }
}
