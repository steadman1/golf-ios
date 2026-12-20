import GolfCore
import GolfDesign
import SwiftUI
import Testing

// Regression tests for the M0 Task 10 visual audit: the two defects the
// screenshot review caught — sticker text dropping spaces, and the icon
// Canvas slicing the outline/shadow at the layout box. Each pins the fixed
// behaviour against the web's own rendering (B §4.2, §4.3).

/// A space must advance the pen, not vanish. The audit found the layout's
/// `continue` dropping a space's advance (a space has a glyph but no vector
/// outline, so `CTFontCreatePathForGlyph` returns nil), collapsing "A B" to
/// "AB" under `split`. The run's ink must be wider with the space.
@Test @MainActor func testStickerTextPreservesSpaces() throws {
    for split in [false, true] {
        let spaced = try #require(
            renderImage(
                StickerText("A B", split: split, idle: false).frame(width: 300, height: 120)),
            "\"A B\" should render")
        let tight = try #require(
            renderImage(
                StickerText("AB", split: split, idle: false).frame(width: 300, height: 120)),
            "\"AB\" should render")
        guard let spacedBounds = Pixels(spaced).inkBounds,
            let tightBounds = Pixels(tight).inkBounds
        else {
            Issue.record("both runs should draw ink")
            return
        }
        #expect(
            spacedBounds.width > tightBounds.width + 2,
            "the space must advance the pen (split=\(split)): \(spacedBounds.width) vs \(tightBounds.width)"
        )
    }
}

/// The Canvas must not slice the outline or the shadow at the layout box.
/// The web's `<svg>` is `overflow: visible` and its negative margins shrink
/// the layout box without clipping, so the centered outline overhangs the
/// box on every side and the circle's top is a rounded apex — not a flat
/// horizontal cut at the box edge.
@Test @MainActor func testStickerIconOutlineIsNotClipped() throws {
    let image = try #require(
        renderImage(
            StickerIcon("xmark.circle.fill", size: 44, idle: false)
                .frame(width: 200, height: 200)),
        "the xmark should render")
    let pixels = Pixels(image)
    guard let geo = StickerIconGeometry(name: "xmark.circle.fill", size: 44) else {
        Issue.record("the xmark should carry geometry")
        return
    }
    // The layout box is centred in the 200 pt frame; at scale 2 its top
    // edge in image pixels is here. The outline overhangs above it.
    let layoutTop =
        (Double(pixels.height) - Double(Unit.rem(geo.layoutBoxRem.height, unit: 1)) * 2) / 2
    func topInk(_ x: Int) -> Int? {
        for y in 0..<pixels.height where pixels.isInk(atX: x, atY: y) { return y }
        return nil
    }
    let centerColumn = pixels.width / 2
    guard
        let apex = topInk(centerColumn),
        let left = topInk(centerColumn - 20),
        let right = topInk(centerColumn + 20)
    else {
        Issue.record("the circle's top should carry ink")
        return
    }
    #expect(Double(apex) < layoutTop - 2, "the outline must overhang above the layout box")
    #expect(apex < left, "the top must be a rounded apex, not a flat slice")
    #expect(apex < right, "the top must be a rounded apex, not a flat slice")
    // The hard shadow reaches below the box (offset + its own outline).
    func bottomInk(_ x: Int) -> Int? {
        for y in stride(from: pixels.height - 1, through: 0, by: -1)
        where pixels.isInk(atX: x, atY: y) {
            return y
        }
        return nil
    }
    let layoutBottom = layoutTop + Double(Unit.rem(geo.layoutBoxRem.height, unit: 1)) * 2
    if let lowest = bottomInk(centerColumn) {
        #expect(
            Double(lowest) > layoutBottom + 2,
            "the shadow must extend below the layout box, not be sliced at it")
    }
}
