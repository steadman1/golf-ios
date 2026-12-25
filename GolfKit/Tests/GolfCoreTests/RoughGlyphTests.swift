import CoreGraphics
import Foundation
import GolfCore
import Testing

/// M0 Task 9: `RoughEdge.roughGlyphPath` — the glyph half of the rough paper
/// edge (B §4.4): an exact port of `roughen.py`'s `RoughPen.closePath`
/// (tools/design/roughen.py:278-296) — resample at an even step (corners kept,
/// the "too small to walk" fallback of roughen.py:115-116), displace with the
/// same two noise octaves the icons use, round to whole font units, dedupe,
/// then emit ONE smooth closed quadratic B-spline through the points, not a
/// polygon: a polygon's many small corners each threw a spike out of a thick
/// text outline (roughen.py:282-286).
///
/// The B-spline emission is `qCurveTo(*unique, None)`'s semantics, verified
/// against the committed rough-cut fonts: they store each contour as nothing
/// but off-curve points (how `TTGlyphPen.qCurveTo` records the None-terminated
/// call), and CoreText — the same rasterizer family iOS uses — renders such a
/// contour as exactly `move(midpoint(last, first))` then one quadratic per
/// point (`control: unique[i]`, `to: midpoint(unique[i], unique[i+1])`),
/// checked element-for-element against glyph "A" of `seurat-pro-b-rough-40`.
///
/// The expected point counts and first/last control points below come from
/// running the real `roughen.py` (its `resample`/`displace`/`RoughPen`) over
/// the same inputs — the Python twin is the algorithm's authority
/// (roughen.py:33-34: the two must agree, so letters and icons have the same
/// grain).

/// A plain 1000-UPM square, roughened at a 40 px cut (`perPx = 1000/40 = 25`):
/// the output is one closed subpath of 381 quadratic curves — no line element
/// anywhere — whose control points are the whole-unit displaced resampled
/// points (the first and last pinned to the Python reference's output), whose
/// on-curve points are the midpoints between consecutive controls, and whose
/// extent stays within `amplitude + 1` of the input's bounds.
@Test func testRoughGlyphPathIsSmoothClosedCurve() {
    let perPx = 1000.0 / 40.0
    let amplitude = 0.5 * perPx  // GRAIN.amplitude (ui.js:75; roughen.py:33)
    let square = CGMutablePath()
    square.move(to: CGPoint(x: 0, y: 0))
    square.addLine(to: CGPoint(x: 1000, y: 0))
    square.addLine(to: CGPoint(x: 1000, y: 1000))
    square.addLine(to: CGPoint(x: 0, y: 1000))
    square.closeSubpath()

    let rough = RoughEdge.roughGlyphPath(square, perPx: perPx)
    let elements = records(of: rough)

    // The shape contract: one move, 381 quads, one close — and not a single
    // line or cubic (polygon corners spike thick text outlines).
    #expect(elements.count == 383, "move + 381 quads + close (roughen.py reference)")
    #expect(
        elements.filter { $0.kind == .line }.isEmpty,
        "a rough glyph has no polygon corners — zero line elements"
    )
    #expect(elements.filter { $0.kind == .curve }.isEmpty, "the output is quadratic curves only")
    let quads = elements.filter { $0.kind == .quad }
    #expect(quads.count == 381, "381 displaced resampled points, one quad each")
    #expect(elements.filter { $0.kind == .close }.count == 1, "the contour is closed")
    #expect(elements.first?.kind == .move, "the contour starts with a move")

    // The control points are the displaced resampled points, rounded to whole
    // font units — the first and last pinned to the roughen.py reference run
    // (square @ perPx 25: unique[0] = (7, -6), unique[-1] = (2, 8)).
    let controls = quads.map { $0.points[0] }
    #expect(controls.first == CGPoint(x: 7, y: -6), "first control point (roughen.py reference)")
    #expect(controls.last == CGPoint(x: 2, y: 8), "last control point (roughen.py reference)")
    guard let move = elements.first, move.kind == .move else { return }
    checkSmoothContourContract(
        movePoint: move.points[0],
        controls: controls,
        onCurve: quads.map { $0.points[1] },
        bounds: CGRect(x: 0, y: 0, width: 1000, height: 1000)
            .insetBy(dx: -(amplitude + 1), dy: -(amplitude + 1)),
        context: "square"
    )
    #expect(
        move.points[0] == CGPoint(x: 4.5, y: 1.0),
        "the move sits at midpoint(unique.last, unique[0])"
    )

    // The grain actually moved the edge: the bounding box strays outside the
    // input's bounds (and stays within amplitude + 1 of them).
    let box = rough.boundingBoxOfPath
    #expect(box.minY < 0 && box.maxX > 1000, "the roughened square wanders off its bounds")
    #expect(
        box.minX >= -(amplitude + 1) && box.maxX <= 1000 + amplitude + 1
            && box.minY >= -(amplitude + 1) && box.maxY <= 1000 + amplitude + 1,
        "the bounding box stays within amplitude + 1 of the input bounds"
    )
}

// MARK: - A glyph-like path: contours, holes, and curves

/// A glyph-like path — an outer contour of lines and a quadratic, plus an
/// inner hole of a cubic and a quadratic, the shapes a letter outline really
/// has — roughened at the same cut: every contour comes back as its own
/// smooth closed quadratic subpath (305 + 117 quads per the roughen.py
/// reference), with the same whole-unit, midpoint-chain, and bounds
/// contract as the square.
@Test func testRoughGlyphPathHandlesContoursHolesAndCurves() {
    let perPx = 1000.0 / 40.0
    let amplitude = 0.5 * perPx
    let glyph = CGMutablePath()
    // Outer contour: two lines, a quadratic bulge, a line back.
    glyph.move(to: CGPoint(x: 100, y: 100))
    glyph.addLine(to: CGPoint(x: 900, y: 100))
    glyph.addQuadCurve(to: CGPoint(x: 900, y: 900), control: CGPoint(x: 950, y: 500))
    glyph.addLine(to: CGPoint(x: 100, y: 900))
    glyph.closeSubpath()
    // The hole: a cubic across, a quadratic back — the counter of an "o".
    glyph.move(to: CGPoint(x: 300, y: 300))
    glyph.addCurve(
        to: CGPoint(x: 700, y: 700),
        control1: CGPoint(x: 400, y: 300),
        control2: CGPoint(x: 300, y: 600)
    )
    glyph.addQuadCurve(to: CGPoint(x: 300, y: 300), control: CGPoint(x: 500, y: 800))
    glyph.closeSubpath()

    let rough = RoughEdge.roughGlyphPath(glyph, perPx: perPx)
    let elements = records(of: rough)

    #expect(
        elements.filter { $0.kind == .line }.isEmpty,
        "no polygon corners — curves and holes both come back smooth"
    )
    #expect(
        elements.filter { $0.kind == .curve }.isEmpty,
        "cubic input segments are flattened and re-emitted as quads"
    )
    #expect(elements.filter { $0.kind == .move }.count == 2, "outer contour + hole")
    #expect(elements.filter { $0.kind == .close }.count == 2, "each contour closes")
    let quads = elements.filter { $0.kind == .quad }
    #expect(
        quads.count == 422,
        "305 (outer) + 117 (hole) quads — the roughen.py reference counts"
    )

    // Split at the moves: contour 0 (the outer) and contour 1 (the hole).
    let contours = contoursSplitAtMoves(elements)
    #expect(contours.count == 2, "two contours in the output")
    #expect(contours[0].filter { $0.kind == .quad }.count == 305, "outer contour quads")
    #expect(contours[1].filter { $0.kind == .quad }.count == 117, "hole contour quads")

    // The input's own control points span x 100...950 (the quadratic's bulge)
    // and y 100...900; every roughened control stays within amplitude + 1 of
    // that span, on whole font units, with the midpoint chain intact.
    let inputBounds = CGRect(x: 100, y: 100, width: 850, height: 800)
        .insetBy(dx: -(amplitude + 1), dy: -(amplitude + 1))
    for (index, contour) in contours.enumerated() {
        let contourQuads = contour.filter { $0.kind == .quad }
        guard let move = contour.first, move.kind == .move else { continue }
        checkSmoothContourContract(
            movePoint: move.points[0],
            controls: contourQuads.map { $0.points[0] },
            onCurve: contourQuads.map { $0.points[1] },
            bounds: inputBounds,
            context: "contour \(index)"
        )
    }
}

// MARK: - The too-small-to-walk fallback

/// A 10×10 box at a 14 px cut (`perPx = 1000/14 ≈ 71.4`, step 30): the walk
/// finds fewer than three points (the whole contour is shorter than two
/// steps), and `roughen.py:115-116`'s fallback keeps the contour as it was —
/// start plus each segment's end point — nudged by the noise, rather than
/// dropping it the way `roughPath` drops small contours (ui.js:165). The
/// reference run: walked = 1 point → fallback → 4 unique points → 4 quads.
@Test func testRoughGlyphPathKeepsContoursTooSmallToWalk() {
    let perPx = 1000.0 / 14.0
    let amplitude = 0.5 * perPx
    let tiny = CGMutablePath()
    tiny.move(to: CGPoint(x: 0, y: 0))
    tiny.addLine(to: CGPoint(x: 10, y: 0))
    tiny.addLine(to: CGPoint(x: 10, y: 10))
    tiny.addLine(to: CGPoint(x: 0, y: 10))
    tiny.closeSubpath()

    let rough = RoughEdge.roughGlyphPath(tiny, perPx: perPx)
    let elements = records(of: rough)

    // The contour survived: not the empty path a dropped contour would give.
    #expect(!rough.isEmpty, "the too-small contour is kept, not dropped")
    #expect(elements.filter { $0.kind == .line }.isEmpty, "still no polygon corners")
    #expect(elements.filter { $0.kind == .move }.count == 1, "one contour")
    #expect(elements.filter { $0.kind == .close }.count == 1, "the contour closes")
    let quads = elements.filter { $0.kind == .quad }
    #expect(quads.count == 4, "the fallback's 4 points become 4 quads (roughen.py reference)")

    // The fallback points ([start] + segment ends) displaced, rounded, and
    // joined as a B-spline: reference unique[0] = (21, -16), unique[-1] =
    // (19, -4), so the move sits at their midpoint (20, -10).
    guard let move = elements.first, move.kind == .move else { return }
    #expect(move.points[0] == CGPoint(x: 20, y: -10), "move at midpoint of the fallback points")
    let controls = quads.map { $0.points[0] }
    #expect(controls.first == CGPoint(x: 21, y: -16), "first fallback control (reference)")
    #expect(controls.last == CGPoint(x: 19, y: -4), "last fallback control (reference)")
    for control in controls {
        #expect(
            abs(control.x) <= 10 + amplitude + 1 && control.x >= -(amplitude + 1)
                && abs(control.y) <= 10 + amplitude + 1 && control.y >= -(amplitude + 1),
            "fallback points stay within amplitude + 1 of the input bounds"
        )
    }
}

// MARK: - Test support

/// One element of a path as the tests see it: its kind and its points.
private struct PathElementRecord {
    enum Kind {
        case move
        case line
        case quad
        case curve
        case close
    }

    let kind: Kind
    let points: [CGPoint]
}

/// Decomposes a path into its element records, in order.
private func records(of path: CGPath) -> [PathElementRecord] {
    var result: [PathElementRecord] = []
    path.applyWithBlock { pointer in
        let element = pointer.pointee
        var kind: PathElementRecord.Kind
        var count: Int
        switch element.type {
        case .moveToPoint:
            kind = .move
            count = 1
        case .addLineToPoint:
            kind = .line
            count = 1
        case .addQuadCurveToPoint:
            kind = .quad
            count = 2
        case .addCurveToPoint:
            kind = .curve
            count = 3
        case .closeSubpath:
            kind = .close
            count = 0
        @unknown default:
            kind = .close
            count = 0
        }
        var points: [CGPoint] = []
        points.reserveCapacity(count)
        for index in 0..<count {
            points.append(element.points[index])
        }
        result.append(PathElementRecord(kind: kind, points: points))
    }
    return result
}

/// Splits an element stream into contours at each move.
private func contoursSplitAtMoves(_ elements: [PathElementRecord]) -> [[PathElementRecord]] {
    var contours: [[PathElementRecord]] = []
    var current: [PathElementRecord] = []
    for element in elements {
        if element.kind == .move, !current.isEmpty {
            contours.append(current)
            current = []
        }
        current.append(element)
    }
    if !current.isEmpty { contours.append(current) }
    return contours
}

/// One roughened contour's contract, checked as a unit: its control points
/// are whole font units within `bounds` (the input's span expanded by the
/// grain's amplitude + 1), the on-curve points are the midpoints of
/// consecutive controls, and the move sits at the midpoint of the last and
/// first controls — the B-spline `qCurveTo(*unique, None)` emits
/// (roughen.py:294), the curve CoreText renders from the committed
/// rough-cut fonts.
private func checkSmoothContourContract(
    movePoint: CGPoint,
    controls: [CGPoint],
    onCurve: [CGPoint],
    bounds: CGRect,
    context: String
) {
    for control in controls {
        #expect(
            control.x.rounded() == control.x && control.y.rounded() == control.y,
            "\(context): control points round to whole font units (roughen.py:304 _round)"
        )
        #expect(
            control.x >= bounds.minX && control.x <= bounds.maxX
                && control.y >= bounds.minY && control.y <= bounds.maxY,
            "\(context): control points stay within the grain's reach of the input's span"
        )
    }
    #expect(
        movePoint
            == CGPoint(
                x: (controls[controls.count - 1].x + controls[0].x) / 2,
                y: (controls[controls.count - 1].y + controls[0].y) / 2
            ),
        "\(context): the move sits at midpoint(unique.last, unique[0])"
    )
    for index in 0..<controls.count {
        let next = controls[(index + 1) % controls.count]
        let control = controls[index]
        #expect(
            onCurve[index] == CGPoint(x: (control.x + next.x) / 2, y: (control.y + next.y) / 2),
            "\(context): on-curve point \(index) is the midpoint of consecutive controls"
        )
    }
}
