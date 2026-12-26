import Foundation
import GolfCore
import Testing

#if canImport(CoreGraphics)
    import CoreGraphics
#endif

/// M0 Task 5: `RoughEdge` — the stickers' rough paper edge (B §4.4), an exact
/// port of the web's `roughPath` (ui.js:97-181), its noise (ui.js:76-95) and
/// the rough-cut ladder for text (ui.js:187-198).
///
/// `Fixtures/logic/rough-paths.json` is the web's own output —
/// `roughLayers(name, ICONS[name], size)` for every icon at every size in use
/// (ui.js:218-230) — so every assertion below is an exact string equality
/// against code a browser actually ran: no tolerance, no approximation
/// (DESIGN §15.2: "The Swift tests assert equality").
///
/// `GolfCoreTests` depends on `GolfCore` only (DESIGN §5.1), so the raw icon
/// shapes are loaded straight from `GolfKit/Sources/GolfDesign/Resources/
/// icons.json` on disk (via `FixtureLocator.repositoryRoot()`) rather than
/// through a `GolfDesign` dependency.

/// Every one of the 158 icons at every one of the 20 sizes (3,160 icon-size
/// pairs, 5,180 layers with cut-outs included): each raw layer from
/// icons.json, roughened at `perPx = 100 / at` exactly as `roughLayers` does
/// (ui.js:221-225), must equal the fixture's roughened string byte-for-byte.
@Test func testRoughPathMatchesFixturesForEveryIconAtEverySize() throws {
    let roughPaths = try Fixtures.roughPaths()
    let icons = try loadIconsJSON()

    #expect(roughPaths.count == 158, "rough-paths.json should carry every icon")
    #expect(
        Set(roughPaths.keys) == Set(icons.keys),
        "rough-paths.json and icons.json should list the same icons"
    )

    var iconSizePairs = 0
    var layerComparisons = 0

    for (iconName, bySize) in roughPaths.sorted(by: { $0.key < $1.key }) {
        guard let icon = icons[iconName] else {
            Issue.record("icons.json is missing \(iconName)")
            continue
        }
        #expect(
            Set(bySize.keys) == Set(Fixtures.iconSizes.map(String.init)),
            "\(iconName) should be captured at every size in use"
        )
        let sortedSizes = bySize.sorted { (Int($0.key) ?? 0) < (Int($1.key) ?? 0) }
        for (sizeKey, fixtureLayers) in sortedSizes {
            guard let size = Int(sizeKey) else {
                Issue.record("\(iconName): size key \(sizeKey) is not a number")
                continue
            }
            let perPx = roughPerPixel(for: size)
            iconSizePairs += 1
            guard fixtureLayers.count == icon.layers.count else {
                Issue.record("\(iconName)@\(size): layer count differs from icons.json")
                continue
            }
            for (index, fixtureLayer) in fixtureLayers.enumerated() {
                let rawLayer = icon.layers[index]
                #expect(
                    fixtureLayer.cut == rawLayer.cut,
                    "\(iconName)@\(size) layer \(index): cut flag drifted from icons.json"
                )
                let roughened = RoughEdge.roughPath(rawLayer.path, perPx: perPx)
                #expect(
                    roughened == fixtureLayer.path,
                    "\(iconName)@\(size) layer \(index): output does not match the fixture"
                )
                layerComparisons += 1
            }
        }
    }

    #expect(iconSizePairs == 3160, "158 icons × 20 sizes")
    #expect(layerComparisons == 5180, "every layer of every icon-size pair, cut-outs included")
}

// MARK: - roughContours: the same numbers, rendering-ready

#if canImport(CoreGraphics)
    /// `roughContours` is `roughPath` without the string round-trip: its bounding
    /// box matches the min/max extent of the points parsed from the roughPath
    /// string within 0.05 — the string's own rounding to 0.1 (ui.js:149, 172-174) is
    /// the only difference between the two.
    @Test func testRoughContoursAgreeWithRoughPath() throws {
        let icons = try loadIconsJSON()
        // A representative spread: single- and multi-layer icons, small and large
        // sizes, circles and glyphs (the plan's Task 5 list).
        let cases: [(name: String, size: Int)] = [
            ("gear", 44),
            ("xmark.circle.fill", 44),
            ("play.fill", 30),
            ("chevron.right", 20),
            ("4.circle.fill", 12),
            ("flag.2.crossed.fill", 64),
        ]

        for testCase in cases {
            guard let icon = icons[testCase.name] else {
                Issue.record("icons.json is missing \(testCase.name)")
                continue
            }
            let perPx = roughPerPixel(for: testCase.size)
            for (index, rawLayer) in icon.layers.enumerated() {
                let pathString = RoughEdge.roughPath(rawLayer.path, perPx: perPx)
                let contours = RoughEdge.roughContours(rawLayer.path, perPx: perPx)
                #expect(
                    !contours.isEmpty,
                    "\(testCase.name)@\(testCase.size) layer \(index): roughContours is empty"
                )
                guard let extents = pointExtents(of: pathString) else {
                    Issue.record("\(testCase.name)@\(testCase.size): roughPath did not parse")
                    continue
                }
                let box = contours.boundingBoxOfPath
                #expect(
                    abs(box.minX - extents.minimum.x) <= 0.05,
                    "\(testCase.name)@\(testCase.size) layer \(index): minX"
                )
                #expect(
                    abs(box.maxX - extents.maximum.x) <= 0.05,
                    "\(testCase.name)@\(testCase.size) layer \(index): maxX"
                )
                #expect(
                    abs(box.minY - extents.minimum.y) <= 0.05,
                    "\(testCase.name)@\(testCase.size) layer \(index): minY"
                )
                #expect(
                    abs(box.maxY - extents.maximum.y) <= 0.05,
                    "\(testCase.name)@\(testCase.size) layer \(index): maxY"
                )
            }
        }
    }
#endif

// MARK: - Unknown commands

/// A command `roughPath` does not know: the path is returned unchanged and
/// drawn smooth (ui.js:146). The reachable case is a lowercase command: the
/// tokenizer accepts m l h v c z (the regex's `i` flag, ui.js:101), but the
/// command switch handles only the uppercase forms (and z closes), so
/// lowercase m l h v c fall through to ui.js:146.
@Test func testRoughPathReturnsUnchangedOnUnknownCommand() {
    #expect(RoughEdge.roughPath("M0 0 l 10 10 Z", perPx: 1.0) == "M0 0 l 10 10 Z")
    #expect(RoughEdge.roughPath("m0 0 l 10 10", perPx: 1.0) == "m0 0 l 10 10")
    // A letter the tokenizer does not recognize at all (Q sits outside
    // [MLHVCZ]) never reaches the command switch: the regex skips it
    // (ui.js:101), and the rest of the path roughens as if it were not there
    // — verified against the web's own roughPath (the task brief's example
    // assumed otherwise; the web source is the authority, DESIGN §14.21).
    #expect(
        RoughEdge.roughPath("M0 0 Q 10 10 20 0 Z", perPx: 1.0)
            == RoughEdge.roughPath("M0 0 L10 10 20 0 Z", perPx: 1.0)
    )
    // A path with no tokens at all roughens to the empty string
    // (ui.js:101: `d.match(...) || []` — no contours, nothing joined).
    #expect(RoughEdge.roughPath("!!!", perPx: 1.0) == "")
}

// MARK: - The rough-cut ladder

/// The rough-cut ladder for sticker text (ui.js:187-198): the cut made for
/// the size nearest the given one on screen, **by ratio** — the changes come
/// at the geometric midpoints of the ladder (16.73, 23.66, 33.47, 47.33,
/// 66.93 px; B §4.4 rounds them to 16.7, 23.7, 33.5, 47.3, 66.9). The
/// rounded values in B §4.4 are not the thresholds themselves: 16.7, 47.3
/// and 66.9 all fall just *below* their midpoints, so they still take the
/// smaller step.
@Test func testRoughCutPicksNearestByRatio() {
    let ladder = [14, 20, 28, 40, 56, 80]

    // The sizes the plan pins (M0 Task 5, Step 1).
    #expect(RoughEdge.cut(forFontSizePx: 34) == 40)
    #expect(RoughEdge.cut(forFontSizePx: 28) == 28)
    #expect(RoughEdge.cut(forFontSizePx: 17) == 20)

    // Both sides of every change point, pinned to the web's reduce: below
    // sqrt(a·b) the smaller step wins, above it the larger one.
    #expect(RoughEdge.cut(forFontSizePx: 16.6) == 14)
    #expect(RoughEdge.cut(forFontSizePx: 16.7) == 14)  // below sqrt(14·20) ≈ 16.7332
    #expect(RoughEdge.cut(forFontSizePx: 16.8) == 20)
    #expect(RoughEdge.cut(forFontSizePx: 23.6) == 20)
    #expect(RoughEdge.cut(forFontSizePx: 23.7) == 28)  // above sqrt(20·28) ≈ 23.6643
    #expect(RoughEdge.cut(forFontSizePx: 33.4) == 28)
    #expect(RoughEdge.cut(forFontSizePx: 33.5) == 40)  // above sqrt(28·40) ≈ 33.4664
    #expect(RoughEdge.cut(forFontSizePx: 47.2) == 40)
    #expect(RoughEdge.cut(forFontSizePx: 47.3) == 40)  // below sqrt(40·56) ≈ 47.3286
    #expect(RoughEdge.cut(forFontSizePx: 47.4) == 56)
    #expect(RoughEdge.cut(forFontSizePx: 66.8) == 56)
    #expect(RoughEdge.cut(forFontSizePx: 66.9) == 56)  // below sqrt(56·80) ≈ 66.9328
    #expect(RoughEdge.cut(forFontSizePx: 67) == 80)

    // grainScale shrinks the effective size (the logo case, style.css:9674-9676):
    // 40 · 0.6 = 24 sits between 20 and 28 — ln(24/20) ≈ 0.182 vs
    // ln(28/24) ≈ 0.154, so 28 is nearer by ratio.
    #expect(RoughEdge.cut(forFontSizePx: 40, grainScale: 0.6) == 28)
    #expect(RoughEdge.cut(forFontSizePx: 30, grainScale: 0.6) == 20)
    #expect(RoughEdge.cut(forFontSizePx: 30) == 28)

    // Every result is one of the six steps, across the whole realistic size
    // range (and beyond).
    var size = 8.0
    while size <= 120.0 {
        #expect(ladder.contains(RoughEdge.cut(forFontSizePx: size)), "cut(\(size)) left the ladder")
        size += 0.5
    }
}

// MARK: - Test support

/// `roughLayers`' `perPx` (ui.js:221-225): the size rounded to the half
/// pixel (`Math.round(size * 2) / 2`, ui.js:221 — JS rounds halves toward
/// +∞, so `floor(size * 2 + 0.5) / 2`), and 100 path units per screen pixel
/// at that size.
private func roughPerPixel(for size: Int) -> Double {
    let roundedSize = floor(Double(size) * 2.0 + 0.5) / 2.0
    return 100.0 / roundedSize
}

/// Loads `GolfKit/Sources/GolfDesign/Resources/icons.json` — the raw icon
/// shapes (B §9.1) — from the repository root `FixtureLocator` finds. Reading
/// the file from disk (rather than importing `GolfDesign` for its bundle
/// resource) keeps `GolfCoreTests` on `GolfCore` alone (DESIGN §5.1).
private func loadIconsJSON() throws -> [String: IconsJSONEntry] {
    let root = try FixtureLocator.repositoryRoot()
    let url = root.appendingPathComponent("GolfKit/Sources/GolfDesign/Resources/icons.json")
    let data = try Data(contentsOf: url)
    return try JSONDecoder().decode([String: IconsJSONEntry].self, from: data)
}

/// One icons.json entry: a single body path `d`, or ordered layers `l` of
/// `[cut, path]` pairs (0 = body, 1 = cut-out — the icons.js layer flag,
/// B §9.1). The bounds `b` are not needed here.
private struct IconsJSONEntry: Decodable {
    /// The raw layers to roughen, in icons.json order: `[(0, d)]` for a
    /// single-path icon, or the `l` layers as written.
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

/// The min/max of every point of a roughPath output string ("M x y l dx dy … z"
/// — an absolute start, then relative deltas, per ui.js:174-177). Returns nil
/// when the string does not parse, so the test records an issue instead of
/// comparing against garbage.
private func pointExtents(of roughPathString: String) -> (minimum: CGPoint, maximum: CGPoint)? {
    let tokens = roughPathTokens(roughPathString)
    var minimum = CGPoint(x: Double.greatestFiniteMagnitude, y: Double.greatestFiniteMagnitude)
    var maximum = CGPoint(x: -Double.greatestFiniteMagnitude, y: -Double.greatestFiniteMagnitude)
    var cursor = CGPoint.zero
    var sawPoint = false
    var index = 0

    func record(_ point: CGPoint) {
        minimum.x = Swift.min(minimum.x, point.x)
        maximum.x = Swift.max(maximum.x, point.x)
        minimum.y = Swift.min(minimum.y, point.y)
        maximum.y = Swift.max(maximum.y, point.y)
        sawPoint = true
    }

    func numberPair(at offset: Int) -> (horizontal: Double, vertical: Double)? {
        guard offset + 1 < tokens.count else { return nil }
        guard let horizontal = Double(tokens[offset]) else { return nil }
        guard let vertical = Double(tokens[offset + 1]) else { return nil }
        return (horizontal, vertical)
    }

    while index < tokens.count {
        guard tokens[index] == "M" else { return nil }
        index += 1
        guard let startPoint = numberPair(at: index) else { return nil }
        cursor = CGPoint(x: startPoint.horizontal, y: startPoint.vertical)
        record(cursor)
        index += 2
        guard index < tokens.count, tokens[index] == "l" else { return nil }
        index += 1
        while index < tokens.count, tokens[index] != "z" {
            guard let delta = numberPair(at: index) else { return nil }
            cursor.x += delta.horizontal
            cursor.y += delta.vertical
            record(cursor)
            index += 2
        }
        guard index < tokens.count, tokens[index] == "z" else { return nil }
        index += 1
    }
    guard sawPoint else { return nil }
    return (minimum, maximum)
}

/// Splits a roughPath output string into its tokens — single letters ("M",
/// "l", "z") and numbers — the only things the output contains (ui.js:174-177).
private func roughPathTokens(_ roughPathString: String) -> [String] {
    var tokens: [String] = []
    var currentNumber = ""
    for character in roughPathString {
        switch character {
        case "M", "l", "z":
            if !currentNumber.isEmpty {
                tokens.append(currentNumber)
                currentNumber = ""
            }
            tokens.append(String(character))
        case "0"..."9", ".", "-":
            currentNumber.append(character)
        default:
            if !currentNumber.isEmpty {
                tokens.append(currentNumber)
                currentNumber = ""
            }
        }
    }
    if !currentNumber.isEmpty {
        tokens.append(currentNumber)
    }
    return tokens
}
