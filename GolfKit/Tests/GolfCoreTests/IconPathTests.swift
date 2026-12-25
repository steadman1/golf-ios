import CoreGraphics
import Foundation
import GolfCore
import Testing

/// M0 Task 9: `IconPath` — the SVG path parser the sticker icons need.
/// SwiftUI's `Path` has no usable SVG-string initializer (the plan verified
/// `Path("M10 10 H 30 V 30 Z")` returns nil), so icons.json's path data is
/// parsed here into a `CGPath` once and cached (DESIGN §8.3).
///
/// The parser accepts exactly the absolute subset the icons use — M L H V C Z,
/// plus a lowercase z to close — which is what `gen_icons.py` validates every
/// path against at sync time (`^[MLHVCZ0-9.,\s-]+$`, GolfBot
/// tools/ios/gen_icons.py:46). Anything else returns nil: the web draws
/// unknown-command icons smooth (ui.js:146), and iOS logs and draws
/// smooth instead of failing (plan, Task 9).
///
/// `parseRelative` reads `RoughEdge.roughPath`'s own output — the
/// `"M x y l dx dy … z"` multi-contour format (ui.js:166-178) — so a roughened
/// icon can be drawn from its roughened string without a second parser.

/// Every one of the 158 icons' path data parses: each `d` and each `l` layer
/// returns a non-nil, non-empty path whose bounding box is finite and
/// non-degenerate. icons.json carries 158 symbols — 92 single-path and 66
/// layered — 259 paths in total (B §9.1).
@Test func testParseHandlesEveryIcon() throws {
    let icons = try loadIconsJSON()
    #expect(icons.count == 158, "icons.json should carry every SF Symbol the web ships")

    var parsedLayers = 0
    for (name, entry) in icons.sorted(by: { $0.key < $1.key }) {
        for (index, layer) in entry.layers.enumerated() {
            let context = "\(name) layer \(index)"
            guard let path = IconPath.parse(layer.path) else {
                Issue.record("\(context): parse returned nil")
                continue
            }
            #expect(!path.isEmpty, "\(context): parsed path is empty")
            let box = path.boundingBoxOfPath
            #expect(!box.isNull, "\(context): bounding box is null (degenerate path)")
            #expect(
                box.minX.isFinite && box.maxX.isFinite && box.minY.isFinite && box.maxY.isFinite,
                "\(context): bounding box is not finite"
            )
            #expect(
                box.width > 0 && box.height > 0,
                "\(context): bounding box has no area (\(box))"
            )
            parsedLayers += 1
        }
    }
    #expect(parsedLayers == 259, "every layer of every icon should parse")
}

// MARK: - Known outlines

/// Hand-computed and edge-case outlines: the square+hole contour count and
/// exact bounding box, `M`'s implicit `L` continuation, `C`'s curve element,
/// the lowercase close, and the nil cases (unknown command, relative command,
/// malformed number count, coordinate before `M`, empty string).
@Test func testParseKnownOutlines() {
    // A square with an inner hole: two contours, each closed, bounding box the
    // outer square exactly. This is the shape of a real icon hole (the center
    // of `gear`, the ring of `4.circle`, B §4.2).
    guard let path = IconPath.parse("M0 0 H 100 V 100 H 0 Z M 20 20 V 80 H 80 V 20 Z") else {
        Issue.record("square+hole did not parse")
        return
    }
    let squareCounts = elementCounts(of: path)
    #expect(squareCounts.moves == 2, "the square and its hole are two contours")
    #expect(squareCounts.closes == 2, "each contour closes with its Z")
    #expect(
        path.boundingBoxOfPath == CGRect(x: 0, y: 0, width: 100, height: 100),
        "the bounding box is the outer square exactly"
    )

    // Extra coordinate pairs after an M implicitly continue as L lines
    // (roughen.py's parse_path sets `command = "L"` after a move; the icons
    // rely on it — e.g. xmark.circle.fill's cut-out layer opens
    // "M58.94 90.26 90.29 58.84C…").
    guard let implicit = IconPath.parse("M10 10 20 20 30 10 Z") else {
        Issue.record("implicit-L path did not parse")
        return
    }
    #expect(
        implicit.boundingBoxOfPath == CGRect(x: 10, y: 10, width: 20, height: 10),
        "M's extra pairs draw lines to (20,20) and (30,10)"
    )
    #expect(elementCounts(of: implicit).closes == 1, "the implicit-L triangle closes once")

    // A cubic adds an addCurveToPoint element.
    guard let curved = IconPath.parse("M0 0 C10 20 30 20 40 0 Z") else {
        Issue.record("cubic path did not parse")
        return
    }
    #expect(elementCounts(of: curved).curves == 1, "C adds one curve element")
    #expect(
        curveEndPoint(of: curved) == CGPoint(x: 40, y: 0),
        "the curve ends at its last coordinate pair"
    )

    // A lowercase z closes like an uppercase Z.
    guard let closed = IconPath.parse("M0 0 L10 0 L10 10 z") else {
        Issue.record("lowercase-z path did not parse")
        return
    }
    #expect(elementCounts(of: closed).closes == 1, "lowercase z closes the contour")

    // Unknown commands, relative commands, malformed data, and the empty
    // string all return nil — the caller logs and draws smooth (ui.js:146).
    #expect(IconPath.parse("M0 0 Q 10 10 20 0 Z") == nil, "Q is not in the subset")
    #expect(IconPath.parse("m 0 0 l 10 10 z") == nil, "relative commands are not handled")
    #expect(IconPath.parse("") == nil, "an empty path is not a path")
    #expect(IconPath.parse("M0 0 L") == nil, "L with a missing coordinate is malformed")
    #expect(
        IconPath.parse("C10 20 30 20 40 0 Z") == nil,
        "a coordinate command before M is malformed"
    )
    #expect(
        IconPath.parse("M0 0 !") == nil,
        "a character that is neither command nor number is unrecognized"
    )
}

// MARK: - parseRelative: roughPath's own output

/// `parseRelative` reproduces the same point set as `RoughEdge.roughContours`
/// for the fixture's roughened strings: the vertices (in order) and the
/// bounding box agree within 0.05 — the string's own 0.1-unit rounding
/// (ui.js:149) is the only difference between the two representations.
/// Representative single- and multi-layer icons across sizes, the same spread
/// Task 5's `roughContours` test uses.
@Test func testParseRelativeRoughOutput() throws {
    let roughPaths = try Fixtures.roughPaths()
    let icons = try loadIconsJSON()
    let cases: [(name: String, size: Int)] = [
        ("gear", 44),  // single layer, five contours (the gear's teeth + hole)
        ("xmark.circle.fill", 44),  // body + cut-out layers
        ("play.fill", 30),
        ("chevron.right", 20),
        ("4.circle.fill", 12),  // smallest size, ring with a hole
        ("flag.2.crossed.fill", 64),  // three layers
    ]

    for testCase in cases {
        guard let icon = icons[testCase.name] else {
            Issue.record("icons.json is missing \(testCase.name)")
            continue
        }
        guard let bySize = roughPaths[testCase.name],
            let fixtureLayers = bySize[String(testCase.size)]
        else {
            Issue.record("rough-paths.json is missing \(testCase.name)@\(testCase.size)")
            continue
        }
        let perPx = roughPerPixel(for: testCase.size)
        #expect(
            fixtureLayers.count == icon.layers.count,
            "\(testCase.name)@\(testCase.size): layer count differs from icons.json"
        )
        for (index, fixtureLayer) in fixtureLayers.enumerated() {
            guard index < icon.layers.count else { continue }
            checkParseRelativeLayer(
                fixtureLayer,
                rawLayer: icon.layers[index],
                perPx: perPx,
                context: "\(testCase.name)@\(testCase.size) layer \(index)"
            )
        }
    }

    // Malformed relative data returns nil: empty, a contour that never closes,
    // an M without its pair, garbage, a stray close, and an absolute command.
    #expect(IconPath.parseRelative("") == nil, "an empty string is not a rough path")
    #expect(IconPath.parseRelative("M0 0") == nil, "a contour must close with z")
    #expect(IconPath.parseRelative("M0 0 l 10 10") == nil, "an unclosed contour is malformed")
    #expect(IconPath.parseRelative("M0 0 z") == nil, "the rough format always writes l after M")
    #expect(IconPath.parseRelative("garbage") == nil, "non-numeric, non-command text is malformed")
    #expect(
        IconPath.parseRelative("M0 0 l 10 10 z z") == nil,
        "a stray z without an M is malformed"
    )
    #expect(IconPath.parseRelative("M0 0 L10 10 z") == nil, "only the M/l/z format is read")
}

// MARK: - Test support

/// Compares `parseRelative` of one fixture rough string against
/// `RoughEdge.roughContours` of the same layer's raw path: the vertices (in
/// order) and the bounding box agree within 0.05 — the string's own 0.1-unit
/// rounding (ui.js:149) is the only difference between the two.
private func checkParseRelativeLayer(
    _ fixtureLayer: RoughLayer, rawLayer: RawLayer, perPx: Double, context: String
) {
    guard let parsed = IconPath.parseRelative(fixtureLayer.path) else {
        Issue.record("\(context): parseRelative returned nil")
        return
    }
    let contours = RoughEdge.roughContours(rawLayer.path, perPx: perPx)
    #expect(!contours.isEmpty, "\(context): roughContours is empty")

    let parsedVertices = vertices(of: parsed)
    let contourVertices = vertices(of: contours)
    #expect(
        parsedVertices.count == contourVertices.count,
        "\(context): vertex count \(parsedVertices.count) != \(contourVertices.count)"
    )
    for (parsedPoint, contourPoint) in zip(parsedVertices, contourVertices) {
        #expect(
            abs(parsedPoint.x - contourPoint.x) <= 0.05
                && abs(parsedPoint.y - contourPoint.y) <= 0.05,
            "\(context): vertex (\(parsedPoint.x), \(parsedPoint.y)) != (\(contourPoint.x), \(contourPoint.y))"
        )
    }

    let parsedBox = parsed.boundingBoxOfPath
    let contourBox = contours.boundingBoxOfPath
    #expect(abs(parsedBox.minX - contourBox.minX) <= 0.05, "\(context): minX")
    #expect(abs(parsedBox.maxX - contourBox.maxX) <= 0.05, "\(context): maxX")
    #expect(abs(parsedBox.minY - contourBox.minY) <= 0.05, "\(context): minY")
    #expect(abs(parsedBox.maxY - contourBox.maxY) <= 0.05, "\(context): maxY")
}

/// The path's element-kind counts — the shape assertions' workhorse.
private struct ElementCounts {
    var moves = 0
    var lines = 0
    var curves = 0
    var closes = 0
}

private func elementCounts(of path: CGPath) -> ElementCounts {
    var counts = ElementCounts()
    path.applyWithBlock { pointer in
        switch pointer.pointee.type {
        case .moveToPoint: counts.moves += 1
        case .addLineToPoint: counts.lines += 1
        case .addQuadCurveToPoint, .addCurveToPoint: counts.curves += 1
        case .closeSubpath: counts.closes += 1
        @unknown default: break
        }
    }
    return counts
}

/// The end point of the path's single curve element, or nil when it has none.
private func curveEndPoint(of path: CGPath) -> CGPoint? {
    var endPoint: CGPoint?
    path.applyWithBlock { pointer in
        let element = pointer.pointee
        if element.type == .addCurveToPoint {
            endPoint = element.points[2]
        }
    }
    return endPoint
}

/// `roughLayers`' `perPx` (ui.js:221-225), the same helper
/// `RoughEdgeTests.swift` carries: the size rounded to the half pixel and
/// 100 path units per screen pixel at that size.
private func roughPerPixel(for size: Int) -> Double {
    let roundedSize = floor(Double(size) * 2.0 + 0.5) / 2.0
    return 100.0 / roundedSize
}

/// The path's vertices in order: every move point and every line point (the
/// only drawing elements `roughContours` and `parseRelative` produce). A
/// curve's endpoint is recorded too, so a stray curve shows up as a vertex
/// mismatch rather than being silently ignored.
private func vertices(of path: CGPath) -> [CGPoint] {
    var result: [CGPoint] = []
    path.applyWithBlock { pointer in
        let element = pointer.pointee
        switch element.type {
        case .moveToPoint, .addLineToPoint:
            result.append(element.points[0])
        case .addQuadCurveToPoint:
            result.append(element.points[1])
        case .addCurveToPoint:
            result.append(element.points[2])
        case .closeSubpath:
            break
        @unknown default:
            break
        }
    }
    return result
}

/// Loads `GolfKit/Sources/GolfDesign/Resources/icons.json` — the raw icon
/// shapes (B §9.1) — from the repository root `FixtureLocator` finds, the same
/// disk pattern `RoughEdgeTests.swift` uses: reading the file from disk (rather
/// than importing `GolfDesign` for its bundle resource) keeps `GolfCoreTests`
/// on `GolfCore` alone (DESIGN §5.1).
private func loadIconsJSON() throws -> [String: IconsJSONEntry] {
    let root = try FixtureLocator.repositoryRoot()
    let url = root.appendingPathComponent("GolfKit/Sources/GolfDesign/Resources/icons.json")
    let data = try Data(contentsOf: url)
    return try JSONDecoder().decode([String: IconsJSONEntry].self, from: data)
}

/// One icons.json entry: a single body path `d`, or ordered layers `l` of
/// `[cut, path]` pairs (0 = body, 1 = cut-out — the icons.js layer flag,
/// B §9.1).
private struct IconsJSONEntry: Decodable {
    /// The raw layers, in icons.json order: `[(0, d)]` for a single-path icon,
    /// or the `l` layers as written.
    let layers: [RawLayer]

    private enum CodingKeys: String, CodingKey {
        case bodyPath = "d"
        case layers = "l"
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let layerPairs = try container.decodeIfPresent([RawLayer].self, forKey: .layers) {
            layers = layerPairs
        } else if let bodyPath = try container.decodeIfPresent(String.self, forKey: .bodyPath) {
            layers = [RawLayer(cut: 0, path: bodyPath)]
        } else {
            throw DecodingError.dataCorrupted(
                DecodingError.Context(
                    codingPath: decoder.codingPath,
                    debugDescription: #"icons.json entry has neither "d" nor "l""#
                )
            )
        }
    }
}

/// One raw `[cut, path]` layer of an icons.json entry (the icons.js shape).
private struct RawLayer: Decodable {
    /// The layer flag: 0 = body, 1 = cut-out (B §9.1).
    let cut: Int
    /// The smooth path data, exactly as icons.json carries it.
    let path: String

    init(cut: Int, path: String) {
        self.cut = cut
        self.path = path
    }

    init(from decoder: any Decoder) throws {
        var container = try decoder.unkeyedContainer()
        cut = try container.decode(Int.self)
        path = try container.decode(String.self)
    }
}
