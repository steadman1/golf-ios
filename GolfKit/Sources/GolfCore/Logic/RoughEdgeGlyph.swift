import CoreGraphics
import Foundation

/// The glyph half of the rough paper edge (B §4.4) — M0 Task 9.
///
/// An icon is roughened for the size it is drawn at (`perPx = 100 / size`,
/// ui.js:221-225 — `RoughEdge.roughPath`); a glyph is roughened in font units
/// at `perPx = unitsPerEm / size` (roughen.py:324), walking the same GRAIN
/// (roughen.py:33-36: the two must agree, so letters and icons have the same
/// grain). The walk — resample, displace, round, dedupe — is an exact port of
/// `tools/design/roughen.py`'s `resample`/`displace`/`roughen_contour`
/// (roughen.py:60-118) and `RoughPen.closePath` (roughen.py:278-296).
///
/// The one thing the glyph half does differently from the icon walk is the
/// output: `roughPath` renders a roughened polygon, but a glyph's roughened
/// points become ONE smooth closed quadratic B-spline — `qCurveTo(*unique,
/// None)`'s semantics — because a polygon's many small corners each threw a
/// spike out of a thick text outline (roughen.py:282-286). The emission was
/// verified against the committed rough-cut fonts (the comparison reference,
/// DESIGN §8.3): they store each contour as nothing but off-curve points (how
/// `TTGlyphPen.qCurveTo` records the None-terminated call), and CoreText —
/// the rasterizer family iOS uses — renders such a contour as exactly this
/// B-spline, checked element-for-element against glyph "A" of
/// `seurat-pro-b-rough-40.woff2` (359 of 359 quad elements; CoreText floors
/// the implied midpoints to whole font units, ≤ 0.5 unit — invisible against
/// a 12.5-unit grain amplitude at a 40 px cut).
///
/// `GolfCore` is Foundation + CoreGraphics only (DESIGN §5.1, §6.1).
extension RoughEdge {
    /// A glyph outline, roughened the way `tools/design/roughen.py` roughens
    /// the sticker fonts': every contour is walked at an even step (corners
    /// kept; a contour too small to walk is kept as it was, only nudged —
    /// roughen.py:115-116), each point pushed by the same two noise octaves
    /// the icons use, the points rounded to whole font units and deduped, and
    /// each contour re-emitted as ONE smooth closed quadratic B-spline through
    /// them — not a polygon, whose corners spike thick text outlines
    /// (roughen.py:278-296).
    ///
    /// - Parameters:
    ///   - path: the smooth glyph outline in font units — subpaths of moves,
    ///     lines, quadratics, and cubics (a Core Text `CTFontCreatePathForGlyph`
    ///     result, the source `StickerText` roughens; DESIGN §8.3).
    ///   - perPx: font units in one screen pixel — `unitsPerEm / size` for the
    ///     cut the glyph is drawn at (roughen.py:324; the cut itself comes
    ///     from `RoughEdge.cut(forFontSizePx:)`, ui.js:187-198).
    /// - Returns: the roughened outline, one smooth closed subpath per contour
    ///     that walks to at least three whole-unit points (a contour that
    ///     dedupes to fewer than three emits nothing — roughen.py:293, the
    ///     same drop `roughPath` applies to small icon contours, ui.js:165).
    public static func roughGlyphPath(_ path: CGPath, perPx: Double) -> CGPath {
        let amplitude = grainAmplitudePixels * perPx
        let wavelength = grainWavelengthPixels * perPx
        let walkStep = grainStepPixels * perPx
        let output = CGMutablePath()
        for contour in decomposeGlyphPath(path) {
            appendRoughenedContour(
                contour,
                amplitude: amplitude,
                wavelength: wavelength,
                step: walkStep,
                into: output
            )
        }
        return output
    }
}

// MARK: - The contour model

/// One segment of a glyph contour — the shapes a `CGPath` subpath is made of
/// and `RoughPen` records (roughen.py:255-276: lineTo, curveTo, qCurveTo).
private enum GlyphSegment {
    case line(CGPoint)
    case quadratic(control: CGPoint, end: CGPoint)
    case cubic(controlOne: CGPoint, controlTwo: CGPoint, end: CGPoint)

    /// The segment's end point — the fallback's "segment endpoints"
    /// (roughen.py:116: `[start] + [s[1][-1] for s in segments]`).
    var endPoint: CGPoint {
        switch self {
        case .line(let end):
            return end
        case .quadratic(_, let end):
            return end
        case .cubic(_, _, let end):
            return end
        }
    }
}

/// A glyph contour: its start point and the segments that follow — what
/// `RoughPen.moveTo`/`lineTo`/`curveTo`/`qCurveTo` accumulate between two
/// `closePath` calls (roughen.py:249-296).
private struct GlyphContour {
    let start: CGPoint
    var segments: [GlyphSegment]
}

// MARK: - The port (roughen.py:60-118, 278-296)

extension RoughEdge {
    /// Decomposes a `CGPath` into contours the way `RoughPen` receives them:
    /// each subpath's start point and segments. A `closeSubpath` ends its
    /// contour; the closing segment back to the start is implicit — the walk
    /// adds it (roughen.py:95-96), exactly as `closePath` relies on it. A new
    /// move ends a contour still open (roughen.py:147-148: `if current:
    /// contours.append`), and so does the end of the path (roughen.py:170).
    /// Coordinate elements with no contour to append to are ignored — a
    /// well-formed path never has them, and the port stays total.
    private static func decomposeGlyphPath(_ path: CGPath) -> [GlyphContour] {
        var contours: [GlyphContour] = []
        var current: GlyphContour?
        path.applyWithBlock { pointer in
            let element = pointer.pointee
            switch element.type {
            case .moveToPoint:
                if let inProgress = current {
                    contours.append(inProgress)
                }
                current = GlyphContour(start: element.points[0], segments: [])
            case .addLineToPoint:
                current?.segments.append(.line(element.points[0]))
            case .addQuadCurveToPoint:
                current?.segments.append(
                    .quadratic(control: element.points[0], end: element.points[1])
                )
            case .addCurveToPoint:
                current?.segments.append(
                    .cubic(
                        controlOne: element.points[0],
                        controlTwo: element.points[1],
                        end: element.points[2]
                    )
                )
            case .closeSubpath:
                if let inProgress = current {
                    contours.append(inProgress)
                    current = nil
                }
            @unknown default:
                break
            }
        }
        if let open = current {
            contours.append(open)
        }
        return contours
    }

    /// Walks, displaces, rounds, dedupes, and emits one contour — the whole
    /// of `RoughPen.closePath` (roughen.py:278-296). A contour whose rounded
    /// points dedupe to fewer than three emits nothing (roughen.py:293).
    private static func appendRoughenedContour(
        _ contour: GlyphContour,
        amplitude: Double,
        wavelength: Double,
        step: Double,
        into path: CGMutablePath
    ) {
        let displaced = roughGlyphContourPoints(
            contour.start,
            segments: contour.segments,
            amplitude: amplitude,
            wavelength: wavelength,
            step: step
        )
        let unique = uniqueRoundedGlyphPoints(displaced)
        guard unique.count >= 3 else { return }
        appendClosedQuadraticSpline(unique, into: path)
    }

    /// The contour's displaced points — roughen.py:113-118
    /// `roughen_contour`: resample, and when the walk found fewer than three
    /// points (the contour is shorter than two steps), keep the contour as it
    /// was — its start plus each segment's end point — only nudged by the
    /// noise (roughen.py:115-116: "too small to walk: kept as it was").
    private static func roughGlyphContourPoints(
        _ start: CGPoint,
        segments: [GlyphSegment],
        amplitude: Double,
        wavelength: Double,
        step: Double
    ) -> [CGPoint] {
        var points = resampleGlyphContour(start, segments: segments, step: step)
        if points.count < 3 {
            points = [start] + segments.map(\.endPoint)
        }
        return points.map {
            displaceGlyphPoint($0, amplitude: amplitude, wavelength: wavelength)
        }
    }

    /// A closed contour as points an even `step` apart, the corners kept —
    /// roughen.py:90-111 `resample`: the segments flattened dense, the loop
    /// closed if its end is more than an epsilon from the start, then a point
    /// every `step` of length with the remainder carried into the next
    /// segment; a last point within half a step of the start is dropped (it
    /// would double up on the closure). The distances are `math.dist` —
    /// libm's `hypot`, bit-for-bit the same function CPython's `math.dist`
    /// calls here (verified: 200,000 random pairs, 0 mismatches) — **not**
    /// the V8-hypot port `segmentLength` carries, which tracks the browser's
    /// engine for the icon walk's byte-exact fixtures instead.
    private static func resampleGlyphContour(
        _ start: CGPoint, segments: [GlyphSegment], step: Double
    ) -> [CGPoint] {
        var dense = [start]
        for segment in segments {
            dense.append(
                contentsOf: fineGlyphSegmentPoints(segment, from: dense[dense.count - 1])
            )
        }
        let lastDense = dense[dense.count - 1]
        if hypot(lastDense.x - start.x, lastDense.y - start.y) > 1e-6 {
            dense.append(start)
        }
        var walked = [start]
        var carry = 0.0
        for index in 1..<dense.count {
            let fromPoint = dense[index - 1]
            let toPoint = dense[index]
            let length = hypot(toPoint.x - fromPoint.x, toPoint.y - fromPoint.y)
            // roughen.py:100 — `if length == 0: continue` (the carry does not
            // roll over a zero-length segment).
            if length == 0 { continue }
            var travelled = step - carry
            while travelled <= length {
                let fraction = travelled / length
                walked.append(
                    CGPoint(
                        x: fromPoint.x + (toPoint.x - fromPoint.x) * fraction,
                        y: fromPoint.y + (toPoint.y - fromPoint.y) * fraction
                    )
                )
                travelled += step
            }
            carry = length - (travelled - step)
        }
        if walked.count > 1 {
            let lastWalked = walked[walked.count - 1]
            if hypot(lastWalked.x - start.x, lastWalked.y - start.y) < step * 0.5 {
                walked.removeLast()
            }
        }
        return walked
    }

    /// A segment as many short straight pieces — its end points, not its
    /// start — roughen.py:81-88 `_fine`: a line contributes its endpoint; a
    /// curve is flattened at 24 pieces, `t = i / 24` for i in 1...24 (the icon
    /// walk keeps cubics at the same 24, ui.js:139-143). The expression order
    /// matches roughen.py's term for term; `s ** 3` and `t ** 3` go through
    /// `pow` because plain multiplication drifts 1 ULP from CPython's `**` on
    /// these values (verified: 13 of the 24 subdivisions differ), and the two
    /// implementations must agree (roughen.py:33-34).
    private static func fineGlyphSegmentPoints(
        _ segment: GlyphSegment, from startPoint: CGPoint
    ) -> [CGPoint] {
        switch segment {
        case .line(let end):
            return [end]
        case .quadratic(let control, let end):
            return (1...24).map { subdivision in
                let t = Double(subdivision) / 24.0
                let s = 1.0 - t
                return CGPoint(
                    x: s * s * startPoint.x + 2.0 * s * t * control.x + t * t * end.x,
                    y: s * s * startPoint.y + 2.0 * s * t * control.y + t * t * end.y
                )
            }
        case .cubic(let controlOne, let controlTwo, let end):
            return (1...24).map { subdivision in
                let t = Double(subdivision) / 24.0
                let s = 1.0 - t
                return CGPoint(
                    x: pow(s, 3) * startPoint.x + 3.0 * s * s * t * controlOne.x
                        + 3.0 * s * t * t * controlTwo.x + pow(t, 3) * end.x,
                    y: pow(s, 3) * startPoint.y + 3.0 * s * s * t * controlOne.y
                        + 3.0 * s * t * t * controlTwo.y + pow(t, 3) * end.y
                )
            }
        }
    }

    /// Where a point lands once roughened — roughen.py:60-67 `displace`: the
    /// same two noise octaves the icons use (seeds 11/13 for x, 17/19 for y;
    /// the finer octave at 2.1× the frequency and 0.28 the weight), in the
    /// shape's own units. The grain lives in screen pixels, so `amplitude` and
    /// `wavelength` arrive already scaled by `perPx` (roughen.py:325).
    private static func displaceGlyphPoint(
        _ point: CGPoint, amplitude: Double, wavelength: Double
    ) -> CGPoint {
        let u = point.x / wavelength
        let v = point.y / wavelength
        let deltaHorizontal =
            grainNoise(u, v, seed: 11) * 0.72 + grainNoise(u * 2.1, v * 2.1, seed: 13) * 0.28
        let deltaVertical =
            grainNoise(u, v, seed: 17) * 0.72 + grainNoise(u * 2.1, v * 2.1, seed: 19) * 0.28
        return CGPoint(
            x: point.x + deltaHorizontal * amplitude,
            y: point.y + deltaVertical * amplitude
        )
    }

    /// The displaced points rounded to whole font units and deduped —
    /// roughen.py:287-292: `_round` each point (Python's `round` — halves to
    /// even, which `.rounded(.toNearestOrEven)` matches), drop consecutive
    /// duplicates, and drop a trailing point equal to the first (the closure
    /// would double it). `-0.0` normalizes to `0`, as Python's int `round`
    /// never carries a negative zero.
    private static func uniqueRoundedGlyphPoints(_ displaced: [CGPoint]) -> [CGPoint] {
        var unique: [CGPoint] = []
        for point in displaced {
            let roundedX = point.x.rounded(.toNearestOrEven)
            let roundedY = point.y.rounded(.toNearestOrEven)
            let rounded = CGPoint(
                x: roundedX == 0 ? 0 : roundedX,
                y: roundedY == 0 ? 0 : roundedY
            )
            if unique.last != rounded {
                unique.append(rounded)
            }
        }
        if unique.count > 1, unique.first == unique.last {
            unique.removeLast()
        }
        return unique
    }

    /// One smooth closed quadratic B-spline through the points —
    /// `qCurveTo(*unique, None)`'s semantics (roughen.py:294), the emission
    /// CoreText renders from the committed rough-cut fonts (see the file
    /// header): move to the midpoint of the last and first points, then one
    /// quadratic per point — control `unique[i]`, to the midpoint of
    /// consecutive points — closed. The curve wanders through the points
    /// without a single corner (roughen.py:282-286).
    private static func appendClosedQuadraticSpline(
        _ unique: [CGPoint], into path: CGMutablePath
    ) {
        guard let first = unique.first, let last = unique.last else { return }
        path.move(to: CGPoint(x: (last.x + first.x) / 2, y: (last.y + first.y) / 2))
        for index in unique.indices {
            let control = unique[index]
            let next = unique[(index + 1) % unique.count]
            path.addQuadCurve(
                to: CGPoint(x: (control.x + next.x) / 2, y: (control.y + next.y) / 2),
                control: control
            )
        }
        path.closeSubpath()
    }
}
