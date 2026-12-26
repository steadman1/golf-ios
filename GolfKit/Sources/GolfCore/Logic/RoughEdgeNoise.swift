import Foundation

/// The grain noise behind `roughPath` (ui.js:76-93) and the segment length
/// (ui.js:159). Split out of `RoughEdge.swift` so each file stays within the
/// lint budgets; the web keeps it all inside `roughPath` and its helpers.
/// `tools/design/roughen.py` carries the Python twin (roughen.py:40-67) —
/// the two must agree, so letters and icons have the same grain
/// (roughen.py:33-34).
extension RoughEdge {
    /// The grain hash: a 32-bit wrapped multiply-mix of the cell coordinates
    /// and the seed, in 0...1 (ui.js:76-80).
    ///
    /// `Math.imul` is a 32-bit wrapping multiply — `&*` on `Int32` — and the
    /// `>>> 0` steps reinterpret the result as unsigned, which `UInt32`'s
    /// logical `>>` reproduces. The three `Math.imul` products are summed as
    /// exact doubles in JS (each fits a double; the sum stays under 2^53)
    /// before `>>> 0`; `&+` on `Int32` computes the same value mod 2^32, and
    /// `UInt32(bitPattern:)` reinterprets the bits.
    static func grainHash(ix: Int32, iy: Int32, seed: Int32) -> Double {
        var state = UInt32(
            bitPattern: (ix &* 374_761_393) &+ (iy &* 668_265_263) &+ (seed &* 2_147_483_647)
        )
        state = (state ^ (state >> 13)) &* 1_274_126_177
        return Double((state ^ (state >> 16)) & 0xFFFF) / 65535.0
    }

    /// Smooth value noise in -1...1, one wave per unit: a bilinear blend of
    /// `grainHash` at the four surrounding integer cells, each fraction eased
    /// by `t·t·(3 − 2t)` (ui.js:81-95; roughen.py:52-59).
    static func grainNoise(
        _ horizontal: Double, _ vertical: Double, seed: Int32
    ) -> Double {
        let ix = Int32(floor(horizontal))
        let iy = Int32(floor(vertical))
        let fractionHorizontal = horizontal - Double(ix)
        let fractionVertical = vertical - Double(iy)
        let easedHorizontal =
            fractionHorizontal * fractionHorizontal * (3.0 - 2.0 * fractionHorizontal)
        let easedVertical =
            fractionVertical * fractionVertical * (3.0 - 2.0 * fractionVertical)
        // ui.js:88-93: `a`/`b` are the `iy` row, `c`/`d` the `iy + 1` row;
        // `top` blends `a`/`b`, `bottom` blends `c`/`d`, both eased by `fx`.
        let hashTopLeft = grainHash(ix: ix, iy: iy, seed: seed)
        let hashTopRight = grainHash(ix: ix + 1, iy: iy, seed: seed)
        let hashBottomLeft = grainHash(ix: ix, iy: iy + 1, seed: seed)
        let hashBottomRight = grainHash(ix: ix + 1, iy: iy + 1, seed: seed)
        let top = hashTopLeft + (hashTopRight - hashTopLeft) * easedHorizontal
        let bottom = hashBottomLeft + (hashBottomRight - hashBottomLeft) * easedHorizontal
        return (top + (bottom - top) * easedVertical) * 2.0 - 1.0
    }

    /// The segment length, `Math.hypot(deltaHorizontal, deltaVertical)`
    /// (ui.js:159). V8's two-argument hypot is not the direct `sqrt`: it
    /// scales both operands by their maximum first — `sqrt((a/max)² +
    /// (b/max)²) · max` — and the direct form drifts by 1 ULP on roughly
    /// four in ten of the icon segments, enough to flip a rounded
    /// coordinate. Ported from V8's `FastMathHypot` two-argument case
    /// (v8 `src/builtins/math.tq`), special cases included; verified
    /// bit-for-bit against all 81,863 segments of all 158 icons.
    static func segmentLength(
        deltaHorizontal: Double, deltaVertical: Double
    ) -> Double {
        let absoluteHorizontal = abs(deltaHorizontal)
        let absoluteVertical = abs(deltaVertical)
        if absoluteHorizontal.isInfinite || absoluteVertical.isInfinite {
            return .infinity
        }
        if absoluteHorizontal.isNaN || absoluteVertical.isNaN {
            return .nan
        }
        let maxMagnitude = max(absoluteHorizontal, absoluteVertical)
        if maxMagnitude == 0 {
            return 0
        }
        let scaledHorizontal = absoluteHorizontal / maxMagnitude
        let scaledVertical = absoluteVertical / maxMagnitude
        let scaledSquaredSum =
            scaledHorizontal * scaledHorizontal + scaledVertical * scaledVertical
        return scaledSquaredSum.squareRoot() * maxMagnitude
    }
}
