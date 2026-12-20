import CoreGraphics
import Foundation
import GolfCore
import GolfDesign
import SwiftUI
import Testing

// M0 Task 10 contract: the `Sticker` family (DESIGN §8.3, B §4) and its
// geometry. Four things are pinned here, each against the web's own numbers:
//
// - `StickerIconGeometry` — B §4.2's formula table, checked against the
//   spec's four worked-example rows (xmark.circle.fill@44, tilted
//   play.fill@30, gear@44, glyph chevron.right@20). The rounded values are
//   the web's `toFixed` outputs (viewBox and stroke-width at 1 decimal, rem
//   sizes and margins at 3) — what a browser actually renders.
// - `StickerShadow` — `shadowVars` (ui.js:290-296) against B §4.5's six-row
//   table, within the table's own 3-decimal rounding.
// - `RoughPathCache` — the roughened-icon cache (ui.js:218-230
//   `roughLayers`): repeated requests at a size return the same layers, the
//   half-pixel size rounding shares entries, distinct sizes/icons separate,
//   and all 158 icons load from `icons.json`.
// - `StickerIcon` / `StickerText` — render through `ImageRenderer` on the
//   Golf and Poker themes with Reduce Motion both ways, producing real ink:
//   the gear's holes stay open, xmark.circle.fill's X paints in the stroke
//   color (not the fill), and sticker letters are upright.
//
// The visual parity itself (rough edges, shadow direction, ellipsis
// placement) is checked by eye against the web renders in the gallery review
// (DESIGN §15.3); these tests pin the numbers and the render pipeline.

// MARK: - B §4.2 worked examples

/// One row of B §4.2's worked-example table, as the spec states it.
private struct GeometryRow {
    let name: String
    let size: Double
    let sw: Double?
    let tight: Bool
    let scale: Double
    let stroke: Double
    let pad: Double
    let viewBox: CGRect
    let svgSizeRem: CGSize
    let marginVerticalRem: Double
    let marginHorizontalRem: Double
    let pathStrokeWidth: Double
    let glyphSizePx: CGSize
    let layoutBoxRem: CGSize
}

/// The four worked examples, transcribed from B §4.2 (ui.js:231-249's
/// `icon()`/`glyph()` geometry at the sizes the spec picks).
///
/// `tilted("play.fill", 30)` draws the same geometry as
/// `icon("play.fill", 30)` — the tilt lives on the wrapper span (B §4.6), so
/// the geometry row is the plain icon's.
private let geometryRows: [GeometryRow] = [
    GeometryRow(
        name: "xmark.circle.fill", size: 44, sw: nil, tight: false,
        scale: 0.44,
        stroke: 4,
        pad: 4 / 0.44 + 1,
        viewBox: CGRect(x: 8.9, y: 8.9, width: 123.3, height: 123.3),
        svgSizeRem: CGSize(width: 5.424, height: 5.424),
        marginVerticalRem: -0.444,
        marginHorizontalRem: -0.044,
        pathStrokeWidth: 18.2,
        glyphSizePx: CGSize(width: 45.364, height: 45.364),
        layoutBoxRem: CGSize(width: 5.3364, height: 4.5364)
    ),
    GeometryRow(
        name: "play.fill", size: 30, sw: nil, tight: false,
        scale: 0.30,
        stroke: 3,
        pad: 11,
        viewBox: CGRect(x: 11.0, y: 8.0, width: 102.2, height: 111.8),
        svgSizeRem: CGSize(width: 3.066, height: 3.354),
        marginVerticalRem: -0.330,
        marginHorizontalRem: -0.030,
        pathStrokeWidth: 20.0,
        glyphSizePx: CGSize(width: 24.06, height: 26.94),
        layoutBoxRem: CGSize(width: 3.006, height: 2.694)
    ),
    GeometryRow(
        name: "gear", size: 44, sw: nil, tight: false,
        scale: 0.44,
        stroke: 4,
        pad: 4 / 0.44 + 1,
        viewBox: CGRect(x: 8.9, y: 8.9, width: 136.7, height: 136.7),
        svgSizeRem: CGSize(width: 6.014, height: 6.014),
        marginVerticalRem: -0.444,
        marginHorizontalRem: -0.044,
        pathStrokeWidth: 18.2,
        glyphSizePx: CGSize(width: 51.26, height: 51.26),
        layoutBoxRem: CGSize(width: 5.926, height: 5.126)
    ),
    GeometryRow(
        name: "chevron.right", size: 20, sw: 0, tight: true,
        scale: 0.20,
        stroke: 0,
        pad: 1,
        viewBox: CGRect(x: 28.0, y: 18.0, width: 55.0, height: 91.4),
        svgSizeRem: CGSize(width: 1.100, height: 1.828),
        marginVerticalRem: -0.020,
        marginHorizontalRem: -0.020,
        pathStrokeWidth: 0.0,
        glyphSizePx: CGSize(width: 10.6, height: 17.88),
        layoutBoxRem: CGSize(width: 1.06, height: 1.788)
    ),
]

/// B §4.2's formula table against the spec's four worked-example rows:
/// scale, stroke, pad, viewBox (1 decimal), SVG size in rem (3 decimals),
/// margins (3 decimals), path stroke-width (1 decimal), glyph size, and the
/// layout box after the negative margins.
@Test func testIconGeometryMatchesWorkedExamples() throws {
    for row in geometryRows {
        let geometry = try #require(
            StickerIconGeometry(name: row.name, size: row.size, sw: row.sw, tight: row.tight),
            "\(row.name)@\(row.size) should resolve from icons.json"
        )

        #expect(abs(geometry.scale - row.scale) < 1e-9, "\(row.name): scale")
        #expect(abs(geometry.stroke - row.stroke) < 1e-9, "\(row.name): stroke")
        #expect(abs(geometry.pad - row.pad) < 1e-9, "\(row.name): pad")

        // The web renders these at fixed decimals (ui.js:238-243's toFixed).
        #expect(abs(geometry.viewBox.minX - row.viewBox.minX) < 1e-6, "\(row.name): viewBox x")
        #expect(abs(geometry.viewBox.minY - row.viewBox.minY) < 1e-6, "\(row.name): viewBox y")
        #expect(abs(geometry.viewBox.width - row.viewBox.width) < 1e-6, "\(row.name): viewBox w")
        #expect(abs(geometry.viewBox.height - row.viewBox.height) < 1e-6, "\(row.name): viewBox h")
        #expect(abs(geometry.svgSizeRem.width - row.svgSizeRem.width) < 1e-6, "\(row.name): svg w")
        #expect(
            abs(geometry.svgSizeRem.height - row.svgSizeRem.height) < 1e-6, "\(row.name): svg h")
        #expect(
            abs(geometry.marginVerticalRem - row.marginVerticalRem) < 1e-6,
            "\(row.name): margin vertical")
        #expect(
            abs(geometry.marginHorizontalRem - row.marginHorizontalRem) < 1e-6,
            "\(row.name): margin horizontal")
        #expect(
            abs(geometry.pathStrokeWidth - row.pathStrokeWidth) < 1e-6,
            "\(row.name): path stroke-width")

        // Glyph size and layout box are raw values; the spec's table shows
        // their 1-decimal renderings (45.4, 24.1 x 26.9, 51.3, 10.6 x 17.9).
        #expect(
            abs(geometry.glyphSizePx.width - row.glyphSizePx.width) < 1e-6, "\(row.name): glyph w")
        #expect(
            abs(geometry.glyphSizePx.height - row.glyphSizePx.height) < 1e-6,
            "\(row.name): glyph h")
        #expect(
            abs(geometry.layoutBoxRem.width - row.layoutBoxRem.width) < 1e-6,
            "\(row.name): layout box w")
        #expect(
            abs(geometry.layoutBoxRem.height - row.layoutBoxRem.height) < 1e-6,
            "\(row.name): layout box h")

        // The rem values are what the view draws through Unit: at unit 1 a
        // rem is ten design points (style.css:142), so the 5.424 rem box is
        // 54.24 pt — the seam StickerIcon and Unit share.
        if row.name == "xmark.circle.fill" {
            #expect(abs(Unit.rem(geometry.svgSizeRem.width, unit: 1) - 54.24) < 1e-9)
        }
    }

    // An unknown name has no bounds to compute from.
    #expect(StickerIconGeometry(name: "no.such.symbol", size: 24) == nil)
}

// MARK: - B §4.5 shadowVars

/// One row of B §4.5's shadowVars table.
private struct ShadowRow {
    let degrees: Double
    let mirrored: Bool
    let shx: Double
    let shy: Double
}

/// `shadowVars` (ui.js:290-296) against B §4.5's six-row table — the default
/// tilt, the mirrored twin, a plain tilt, and the three logo angles. The
/// table carries 3-decimal renderings, so 1e-3 is the table's own rounding.
@Test func testShadowVarsMatchesTable() {
    let rows: [ShadowRow] = [
        ShadowRow(degrees: -6, mirrored: false, shx: 0.267, shy: 0.330),  // tilted()'s default
        ShadowRow(degrees: 6, mirrored: true, shx: -0.330, shy: 0.267),  // the mirrored twin
        ShadowRow(degrees: 6, mirrored: false, shx: 0.330, shy: 0.267),  // { tilt: 6 }
        ShadowRow(degrees: -4, mirrored: false, shx: 0.278, shy: 0.320),  // logo "G"
        ShadowRow(degrees: 0, mirrored: false, shx: 0.300, shy: 0.300),  // logo "o"
        ShadowRow(degrees: 8, mirrored: false, shx: 0.339, shy: 0.255),  // logo "f"
    ]
    for row in rows {
        let offset = StickerShadow.offset(degrees: row.degrees, mirrored: row.mirrored)
        #expect(
            abs(offset.width - row.shx) < 1e-3,
            "\(row.degrees)° mirrored=\(row.mirrored): shx \(offset.width) vs \(row.shx)")
        #expect(
            abs(offset.height - row.shy) < 1e-3,
            "\(row.degrees)° mirrored=\(row.mirrored): shy \(offset.height) vs \(row.shy)")
    }

    // The defaults are the no-tilt case, and the reach is 0.3 rem.
    let zero = StickerShadow.offset()
    #expect(abs(zero.width - 0.3) < 1e-9)
    #expect(abs(zero.height - 0.3) < 1e-9)
}

// MARK: - The roughened-icon cache

/// CGPath equality — `CGPathEqual` is not exposed to Swift; `CFEqual` on the
/// bridged CF type compares the two paths' geometry exactly.
private func pathsEqual(_ lhs: CGPath, _ rhs: CGPath) -> Bool {
    CFEqual(lhs as CFTypeRef, rhs as CFTypeRef)
}

/// `roughLayers` (ui.js:218-230): the cache keys each icon by
/// `name@round(size*2)/2`, roughens every layer once for that size, and hands
/// the same layers back on repeat — so a hundred stickers of one icon share
/// one roughened path set.
@Test func testRoughPathCacheReusesRoughenedIcon() throws {
    let cache = RoughPathCache()

    // Repeated requests at one size return identical layers.
    let first = try #require(cache.layers(name: "gear", size: 44))
    let second = try #require(cache.layers(name: "gear", size: 44))
    #expect(first.count == second.count)
    #expect(first.count == 1, "gear is a single-path symbol")
    for (left, right) in zip(first, second) {
        #expect(left.isCut == right.isCut)
        #expect(pathsEqual(left.path, right.path), "the cache must hand back the same path")
    }

    // The size is rounded to the half pixel before keying (ui.js:219):
    // 44.0 and 44.2 land on the same entry; 44.6 lands on 44.5's, roughened
    // for a different perPx, so its path differs.
    let atFortyFour = try #require(cache.layers(name: "gear", size: 44.2))
    #expect(pathsEqual(first[0].path, atFortyFour[0].path), "44.0 and 44.2 share gear@44")
    let atFortyFive = try #require(cache.layers(name: "gear", size: 44.6))
    #expect(!pathsEqual(first[0].path, atFortyFive[0].path), "gear@44 and gear@44.5 differ")

    // Distinct icons are distinct entries — xmark.circle.fill carries two
    // layers (body + the X cut-out), gear one.
    let xmark = try #require(cache.layers(name: "xmark.circle.fill", size: 44))
    #expect(xmark.count == 2, "xmark.circle.fill is layered: body + cut X")
    #expect(xmark.contains { $0.isCut }, "the X must be a cut layer")
    #expect(!pathsEqual(first[0].path, xmark[0].path))

    // All 158 icons load from icons.json and roughen at a standard size.
    #expect(IconRegistry.allNames.count == 158, "icons.json carries 158 symbols (B §9.1)")
    for name in IconRegistry.allNames {
        let layers = try #require(
            cache.layers(name: name, size: 24), "\(name) should roughen at 24")
        #expect(!layers.isEmpty, "\(name) should carry at least one layer")
        #expect(
            IconRegistry.data(for: name)?.bounds.width ?? 0 > 0, "\(name) should carry bounds")
    }
}

/// The sticker views render on both themes with Reduce Motion both ways:
/// real images, real ink — the gear's holes stay open, the X paints in the
/// stroke color, and sticker letters stand upright.
@Test @MainActor func testStickerViewsRenderAcrossThemes() throws {
    for theme in [Theme.golf, .poker] {
        for reduceMotion in [false, true] {
            try checkIconStickers(theme: theme, reduceMotion: reduceMotion)
            try checkTextStickers(theme: theme, reduceMotion: reduceMotion)
        }
    }
    try checkUprightLetters()
}

/// The icon variants: the gear's real holes, the xmark's cut X, the tilted
/// and mirrored play.fill, and the flat chevron glyph.
@MainActor
private func checkIconStickers(theme: Theme, reduceMotion: Bool) throws {
    let gear = try #require(
        renderImage(
            stickerStage(StickerIcon("gear", size: 44), theme: theme, reduceMotion: reduceMotion)
                .frame(width: 160, height: 160)),
        "gear should render on \(theme.id.rawValue)")
    let gearPixels = Pixels(gear)
    #expect(gearPixels.inkBounds != nil, "gear should draw ink on \(theme.id.rawValue)")
    // The gear's holes are real (B §4.2): the outline is drawn along their
    // inner edges and the wide wedge gaps stay transparent inside the
    // silhouette — hundreds of pixels the border cannot reach. (The narrow
    // centre hub is thinner than the outline, so the outline covers it and it
    // reads as the stroke colour — exactly the web's `paint-order: stroke
    // fill`, style.css:787.)
    #expect(
        gearPixels.interiorTransparentCount() > 100,
        "the gear's holes must stay open on \(theme.id.rawValue)")

    let xmark = try #require(
        renderImage(
            stickerStage(
                ZStack {
                    Color.white
                    StickerIcon("xmark.circle.fill", size: 44)
                },
                theme: theme, reduceMotion: reduceMotion
            )
            .frame(width: 160, height: 160)),
        "xmark should render on \(theme.id.rawValue)")
    let xmarkPixels = Pixels(xmark)
    // The X's crossing sits at the icon's center and paints in the stroke
    // color; 15 pt above center is inside the circle but between the X's arms
    // — the body's fill. The two must differ: if the cut layer were missing,
    // both would be the fill.
    let centerX = xmarkPixels.pixel(atX: xmarkPixels.width / 2, atY: xmarkPixels.height / 2)
    let aboveCenter = xmarkPixels.pixel(
        atX: xmarkPixels.width / 2, atY: xmarkPixels.height / 2 - 30)
    #expect(centerX.alpha > 200, "the sticker body must be opaque at its center")
    #expect(
        centerX != aboveCenter,
        "the X cut-out must paint in the stroke color, not the fill, on \(theme.id.rawValue)")

    let play = try #require(
        renderImage(
            stickerStage(
                StickerIcon("play.fill", size: 33, tilt: -6, mirrored: true),
                theme: theme, reduceMotion: reduceMotion
            )
            .frame(width: 160, height: 160)),
        "the tilted+mirrored play.fill should render")
    #expect(Pixels(play).inkBounds != nil, "play.fill should draw ink")

    let chevron = try #require(
        renderImage(
            stickerStage(
                StickerIcon(
                    "chevron.right", size: 20, sw: 0, flat: true, ink: true, tight: true,
                    idle: false),
                theme: theme, reduceMotion: reduceMotion
            )
            .frame(width: 160, height: 160)),
        "the flat chevron glyph should render")
    #expect(Pixels(chevron).inkBounds != nil, "chevron.right should draw ink")
}

/// The text variants: whole, split per letter, the ellipsis, and the rounded
/// numeral face.
@MainActor
private func checkTextStickers(theme: Theme, reduceMotion: Bool) throws {
    let whole = try #require(
        renderImage(
            stickerStage(StickerText("Play"), theme: theme, reduceMotion: reduceMotion)
                .frame(width: 200, height: 120)),
        "StickerText should render on \(theme.id.rawValue)")
    #expect(Pixels(whole).inkBounds != nil, "\"Play\" should draw ink")

    let split = try #require(
        renderImage(
            stickerStage(
                StickerText("42", split: true, useRoundedFont: true),
                theme: theme, reduceMotion: reduceMotion
            )
            .frame(width: 200, height: 120)),
        "split StickerText should render")
    #expect(Pixels(split).inkBounds != nil, "\"42\" split should draw ink")

    let ellipsis = try #require(
        renderImage(
            stickerStage(StickerText("Hi…"), theme: theme, reduceMotion: reduceMotion)
                .frame(width: 200, height: 120)),
        "the ellipsis sticker should render")
    #expect(Pixels(ellipsis).inkBounds != nil, "\"Hi…\" should draw ink")

    let rounded = try #require(
        renderImage(
            stickerStage(
                StickerText("Golf", useRoundedFont: true),
                theme: theme, reduceMotion: reduceMotion
            )
            .frame(width: 200, height: 120)),
        "the rounded StickerText should render")
    #expect(Pixels(rounded).inkBounds != nil, "\"Golf\" rounded should draw ink")
}

/// Upright letters: "b" is bottom heavy (the bowl sits at the baseline, the
/// stem reaches the ascender); a vertically flipped glyph would be top heavy.
/// CTFontCreatePathForGlyph is Y-up — the flip is exactly the trap this
/// catches (DESIGN §8.3).
@MainActor
private func checkUprightLetters() throws {
    let upright = try #require(
        renderImage(StickerText("b", hasShadow: false)), "the upright check should render")
    let split = try #require(Pixels(upright).inkSplitTopBottom(), "the check needs ink bounds")
    #expect(
        split.bottom > split.top,
        "\"b\" must be bottom heavy — upright, not flipped (top \(split.top), bottom \(split.bottom))"
    )
}
