import Foundation

#if canImport(CoreGraphics)
    import CoreGraphics
#endif

/// The stickers' rough paper edge (B §4.4): every sticker's outline wanders a
/// little, like torn paper, by the same amount on screen whatever its size.
/// The wobble used to be a live SVG displacement filter (removed in 1.5.0,
/// it flickered in Safari); it is now cut into the shapes themselves —
/// "the same wobble is put into the shapes themselves, once" (roughen.py:1-9).
///
/// This is an exact port of the web's `roughPath` (ui.js:97-181), its noise
/// (`RoughEdgeNoise.swift`, ui.js:76-95), its tokenizer and number formatting
/// (`RoughEdgeTokenizing.swift`, ui.js:101, 149), and its parse loop
/// (`RoughEdgeParsing.swift`, ui.js:103-147), plus the rough-cut ladder for
/// text (ui.js:187-198). The web keeps it all in one `roughPath`; the port
/// splits it across four files so each stays within the lint budgets. The
/// grain lives in screen pixels, so an icon's edge scales with its size:
/// icons are roughened for the size they are drawn at (`perPx = 100 / size`,
/// ui.js:221-225), and sticker text takes the cut made for its size on screen
/// from a ladder of pre-roughened font sizes (B §4.4).
///
/// The Python twin of this algorithm is `tools/design/roughen.py` (its
/// `noise`/`displace` keep the same GRAIN, roughen.py:29-36) — the two must
/// agree, so letters and icons have the same grain (roughen.py:33-34).
///
/// **JS parity is the whole point.** The fixtures in
/// `Fixtures/logic/rough-paths.json` are the browser's own output for every
/// icon at every size in use, and the tests compare byte-for-byte. The traps
/// the port walks carefully around (DESIGN §6.1's Review Focus 1):
///
/// - `Math.round` rounds halves toward +∞ (`Math.round(-2.5) === -2`), so
///   `r(v)` is `floor(v * 10 + 0.5) / 10` — not Swift's `.rounded()`, which
///   goes away from zero (ui.js:149).
/// - `Math.imul` is a 32-bit *wrapping* multiply; the `>>> 0` steps make the
///   hash unsigned. `&*`/`&+` on `Int32` reinterpreted as `UInt32` reproduce
///   both exactly (ui.js:77-79).
/// - `Math.hypot` is **not** `sqrt(dx² + dy²)`: V8 scales both operands by
///   their maximum first (`segmentLength` in `RoughEdgeNoise.swift`), and
///   the direct form drifts by 1 ULP on roughly four in ten of the icon
///   segments — enough to flip a rounded coordinate.
///
/// `GolfCore` is Foundation + CoreGraphics only (DESIGN §5.1, §6.1).
public enum RoughEdge: Sendable {
    // MARK: - The grain (ui.js:75; roughen.py:29-36 keeps these in step)

    /// How far an edge strays at most, in screen pixels — `GRAIN.amplitude`.
    /// // web: ui.js:75
    static let grainAmplitudePixels: Double = 0.5

    /// The length of one wave along the edge, in screen pixels —
    /// `GRAIN.wavelength`. // web: ui.js:75
    static let grainWavelengthPixels: Double = 1.3

    /// How finely an outline is walked, in screen pixels — `GRAIN.step`.
    /// // web: ui.js:75
    static let grainStepPixels: Double = 0.42

    /// The rough-cut ladder for sticker text: the font sizes the web ships
    /// pre-roughened cuts for, in px (roughen.py cuts them at these sizes).
    /// // web: ui.js:185
    static let roughCuts: [Int] = [14, 20, 28, 40, 56, 80]

    // MARK: - Public API

    /// An SVG path (the absolute M L H V C Z subset the icons use), roughened
    /// at `perPx` units to a screen pixel: the outline is walked at an even
    /// step, each point pushed by two noise fields, coordinates rounded to
    /// 0.1 unit, and the result rendered as `"M x y l dx dy … z"` per contour.
    ///
    /// A command this does not know returns `d` unchanged — the path is drawn
    /// smooth (ui.js:146). A path with no tokens at all roughens to the empty
    /// string (ui.js:101: `d.match(...) || []`).
    ///
    /// - Parameters:
    ///   - pathData: the smooth path data.
    ///   - perPx: path units in one screen pixel (`100 / size` for an icon
    ///     drawn at `size` design px, ui.js:221-225).
    /// - Returns: the roughened path, exactly as the web renders it.
    /// web: ui.js:97-181 (roughPath)
    public static func roughPath(_ pathData: String, perPx: Double) -> String {
        guard let contours = roughenedContours(pathData, perPx: perPx) else {
            return pathData
        }
        return contours.map(formatContour).joined()
    }

    #if canImport(CoreGraphics)
        /// The same roughening as `roughPath`, rendering-ready: identical
        /// contours as a `CGPath`, with no string round-trip. Contours that walk
        /// to fewer than three points are dropped, exactly as `roughPath` drops
        /// them (ui.js:165); a path with an unknown command has no rough contours
        /// and yields an empty path (`roughPath` returns its input unchanged —
        /// callers drawing such a path smooth parse it with `IconPath` instead,
        /// M0 Task 9).
        ///
        /// - Parameters:
        ///   - pathData: the smooth path data.
        ///   - perPx: path units in one screen pixel.
        /// - Returns: the roughened contours, one closed subpath per contour.
        public static func roughContours(_ pathData: String, perPx: Double) -> CGPath {
            let contourPath = CGMutablePath()
            guard let contours = roughenedContours(pathData, perPx: perPx) else {
                return contourPath
            }
            for contour in contours {
                contourPath.move(to: contour[0])
                for point in contour.dropFirst() {
                    contourPath.addLine(to: point)
                }
                contourPath.closeSubpath()
            }
            // CGMutablePath is a CGPath (upcast); the object is built here and
            // never mutated afterwards, and the contract type is the immutable
            // CGPath. copy() would need an optional unwrap for an allocation
            // failure that cannot happen on a path this small (§14.2 bans them).
            return contourPath
        }
    #endif

    /// The rough-cut ladder for sticker text (ui.js:187-198): the cut made
    /// for the size nearest this one on screen, **by ratio** — a 34 px title
    /// is nearer 40 than 28. The changes come at the geometric midpoints of
    /// the ladder (16.73, 23.66, 33.47, 47.33, 66.93 px; B §4.4 rounds them
    /// to 16.7, 23.7, 33.5, 47.3, 66.9).
    ///
    /// Pure logic, so it lives here rather than in `Typography` (DESIGN
    /// §14.7); `StickerText` asks it for the cut (M0 Task 10). The web's
    /// `roughCut` skips a zero effective size before reducing (ui.js:193);
    /// callers guard that, the ladder itself always answers.
    ///
    /// - Parameters:
    ///   - size: the font size in CSS px (so `--u` is in it).
    ///   - grainScale: the element's `--grain-scale` (0.6 on a theme flag's
    ///     scaled-down logo, style.css:9674-9676; the only use).
    /// - Returns: the nearest step of `roughCuts`.
    /// web: ui.js:192-195 (the reduce)
    public static func cut(forFontSizePx size: Double, grainScale: Double = 1) -> Int {
        let effectiveSize = size * grainScale
        return roughCuts.reduce(roughCuts[0]) { best, step in
            let bestDistance = abs(log(Double(best) / effectiveSize))
            let stepDistance = abs(log(Double(step) / effectiveSize))
            return stepDistance < bestDistance ? step : best
        }
    }

    // MARK: - The port (ui.js:97-181)

    /// Parses `pathData` into contours (`RoughEdgeParsing.swift`), walks each
    /// at an even step, pushes every point by the two noise octaves, and
    /// rounds to 0.1 unit — the numbers `roughPath` formats and
    /// `roughContours` renders. Returns nil when the path carries a command
    /// this does not know (ui.js:146: the path is drawn smooth).
    private static func roughenedContours(
        _ pathData: String, perPx: Double
    ) -> [[CGPoint]]? {
        let amplitude = grainAmplitudePixels * perPx
        let wavelength = grainWavelengthPixels * perPx
        let walkStep = grainStepPixels * perPx
        guard let contours = parseContours(tokenizePath(pathData)) else {
            return nil
        }
        var roughened: [[CGPoint]] = []
        for contour in contours {
            let walked = walkContour(contour, step: walkStep)
            // ui.js:165: a contour that walks to fewer than three points is
            // dropped (its roughened string would be empty anyway).
            guard walked.count >= 3 else { continue }
            roughened.append(
                displaceContour(walked, amplitude: amplitude, wavelength: wavelength)
            )
        }
        return roughened
    }

    /// Walks a closed contour at an even `step` of length, keeping the
    /// corners: the first point, then a point every `step` along each
    /// segment, the carry rolling the remainder into the next segment
    /// (ui.js:152-164). The contour is closed for the walk by appending its
    /// first point (ui.js:155).
    private static func walkContour(_ contour: [CGPoint], step: Double) -> [CGPoint] {
        var walked = [contour[0]]
        var carry = 0.0
        let segments = contour + [contour[0]]
        for index in 1..<segments.count {
            let fromPoint = segments[index - 1]
            let toPoint = segments[index]
            let length = segmentLength(
                deltaHorizontal: toPoint.x - fromPoint.x,
                deltaVertical: toPoint.y - fromPoint.y
            )
            // ui.js:160: `if (!length) continue` — zero-length (and NaN)
            // segments are skipped.
            if length == 0 || length.isNaN { continue }
            var travelled = step - carry
            while travelled <= length {
                walked.append(
                    CGPoint(
                        x: fromPoint.x + ((toPoint.x - fromPoint.x) * travelled) / length,
                        y: fromPoint.y + ((toPoint.y - fromPoint.y) * travelled) / length
                    )
                )
                travelled += step
            }
            carry = length - (travelled - step)
        }
        return walked
    }

    /// Pushes each walked point by the two noise fields — one coarse octave
    /// (seeds 11 and 17) and one finer, fainter octave at 2.1× the frequency
    /// (seeds 13 and 19) — and rounds to 0.1 unit (ui.js:169-177).
    private static func displaceContour(
        _ walked: [CGPoint], amplitude: Double, wavelength: Double
    ) -> [CGPoint] {
        walked.map { point in
            let noiseHorizontal = point.x / wavelength
            let noiseVertical = point.y / wavelength
            let displacedHorizontal =
                point.x
                + (grainNoise(noiseHorizontal, noiseVertical, seed: 11) * 0.72
                    + grainNoise(noiseHorizontal * 2.1, noiseVertical * 2.1, seed: 13) * 0.28)
                * amplitude
            let displacedVertical =
                point.y
                + (grainNoise(noiseHorizontal, noiseVertical, seed: 17) * 0.72
                    + grainNoise(noiseHorizontal * 2.1, noiseVertical * 2.1, seed: 19) * 0.28)
                * amplitude
            return CGPoint(
                x: roundToTenths(displacedHorizontal),
                y: roundToTenths(displacedVertical)
            )
        }
    }

    /// Formats one roughened contour as the web renders it: `"M x y"` for the
    /// first point, then `" dx dy"` relative pairs, closed with `"z"`
    /// (ui.js:166-178). The deltas come from the *rounded* points, so the
    /// string's own arithmetic is what a browser would have done.
    private static func formatContour(_ contour: [CGPoint]) -> String {
        guard let firstPoint = contour.first else { return "" }
        var output = "M\(formatTenths(firstPoint.x)) \(formatTenths(firstPoint.y))l"
        var previousPoint = firstPoint
        for point in contour.dropFirst() {
            let deltaX = formatTenths(point.x - previousPoint.x)
            let deltaY = formatTenths(point.y - previousPoint.y)
            output += " \(deltaX) \(deltaY)"
            previousPoint = point
        }
        return output + "z"
    }
}
