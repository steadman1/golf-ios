import GolfDesign
import SwiftUI
import Testing

// M0 Task 14 contract — the render half (plan Task 14; B §5.15, §5.17;
// DESIGN §14.15): `SheetHost` and `ToastHost` paint the web's scrim, the
// bottom sheet's frame and the toast pill, across themes and layouts. The
// presenter/timing logic lives in `SheetToastTests.swift`; Task 15 holds the
// full side-by-side visual review — pinned here: the scrim color, the 48 rem
// card with its 0.4 rem `--c` border and `--c2` fill, rounded top corners,
// the sticky Close sticker's outline, the wide (≥ 760) centered card with its
// restored bottom border (style.css:6432-6450), and the toast pill's paper
// fill, ink border, bottom placement and corner ✕ (style.css:5873-5926).

/// The tolerance for rasterized color assertions: the ImageRenderer pipeline
/// and `Color.resolve` can differ by a step or two of 8-bit sRGB.
private let renderTolerance = 3.0 / 255.0

/// Fails unless the pixel at (x, y) matches `color`'s premultiplied sRGB
/// components within `renderTolerance`.
private func expectPixelMatches(
    _ pixels: Pixels, x: Int, y: Int, _ color: Color, _ label: String
) {
    #expect(matches(pixels, x: x, y: y, color), "\(label): (x, y) = (\(x), \(y))")
}

/// Whether the pixel at (x, y) matches `color`'s premultiplied sRGB
/// components within `renderTolerance` — every channel, so two distinct
/// theme colors never cross-match.
private func matches(_ pixels: Pixels, x: Int, y: Int, _ color: Color) -> Bool {
    let resolved = color.resolve(in: EnvironmentValues())
    let pixel = pixels.pixel(atX: x, atY: y)
    func close(_ actual: Int, _ expected: Double) -> Bool {
        abs(Double(actual) / 255.0 - expected) <= renderTolerance
    }
    return close(pixel.red, Double(resolved.red) * Double(resolved.opacity))
        && close(pixel.green, Double(resolved.green) * Double(resolved.opacity))
        && close(pixel.blue, Double(resolved.blue) * Double(resolved.opacity))
        && close(pixel.alpha, Double(resolved.opacity))
}

/// Whether a pixel carries the sheet head's ink — the title's `--ct` or the
/// Close sticker's `--c` outline — so the content scan can start below the
/// head (the head is the only ct/c ink above the route's content).
private func carriesHeadInk(_ pixels: Pixels, x: Int, y: Int) -> Bool {
    matches(pixels, x: x, y: y, Theme.golf.ct) || matches(pixels, x: x, y: y, Theme.golf.c)
}

/// Counts the image's near-white pixels — the signature of content that fell
/// back to the dark appearance's `Color.primary` instead of wearing `--ct`.
private func countWhiteInk(_ pixels: Pixels) -> Int {
    var white = 0
    for y in 0..<pixels.height {
        for x in 0..<pixels.width {
            let sample = pixels.pixel(atX: x, atY: y)
            if sample.red > 250 && sample.green > 250 && sample.blue > 250 {
                white += 1
            }
        }
    }
    return white
}

// MARK: - The freeze gate

/// Stickers hold still while a sheet is entering: the `sheetEntering`
/// environment key renders a sticker exactly as Reduce Motion does — at rest,
/// no pose (the web's `.sheet.entering .idle { animation: none }`,
/// style.css:5529-5535; B §5.15).
@Test @MainActor func testStickersFreezeWhileSheetEntering() throws {
    FontRegistration.registerFonts()
    let resting = renderImage(
        stickerStage(StickerIcon("gear", size: 44), theme: .golf, reduceMotion: true), scale: 2)
    let frozen = renderImage(
        stickerStage(StickerIcon("gear", size: 44), theme: .golf, reduceMotion: false)
            .environment(\.sheetEntering, true),
        scale: 2)
    let restingPixels = Pixels(try #require(resting))
    let frozenPixels = Pixels(try #require(frozen))
    #expect(restingPixels.inkBounds == frozenPixels.inkBounds, "frozen == at rest")
    #expect(
        restingPixels.inkBounds != nil,
        "the stage renders the sticker (the comparison is not vacuous)")
}

// MARK: - SheetHost

/// The phone sheet: the scrim dims the whole screen, the 48 rem card rides the
/// screen's bottom with its 0.4 rem `--c` border and `--c2` fill, its top
/// corners are rounded, and the Close sticker's outline sits at the top right
/// (B §5.15).
@Test @MainActor func testSheetHostRendersPhoneAcrossThemes() throws {
    FontRegistration.registerFonts()
    for theme in [Theme.golf, Theme.poker, Theme.focus] {
        let presenter = SheetPresenter()
        presenter.present(RenderSheetRoute())
        let image = try #require(
            renderImage(
                SheetHost()
                    .golfTheme(theme)
                    .golfPalette(.context(in: theme))
                    .golfSheetPresenter(presenter)
                    .frame(width: 500, height: 900),
                scale: 1))
        let pixels = Pixels(image)
        let width = pixels.width
        let height = pixels.height
        let name = theme.id.rawValue

        // The scrim covers the screen: the top-left corner is the theme's dim.
        expectPixelMatches(pixels, x: 3, y: 3, theme.scrim, "\(name) scrim")

        // The card: 48 rem = 480 pt at u = 1, centered → 10 pt of scrim a side.
        let cardLeft = 10
        let scanY = height - 200  // inside the card, below the head
        // The border runs down the card's left edge…
        expectPixelMatches(
            pixels, x: cardLeft + 1, y: scanY, theme.c, "\(name) border")
        // …the fill inside it…
        expectPixelMatches(
            pixels, x: cardLeft + 10, y: scanY, theme.c2, "\(name) fill")
        // …and the scrim left of the card.
        expectPixelMatches(pixels, x: 3, y: scanY, theme.scrim, "\(name) scrim beside card")

        // The card's top edge: the first fill pixel scanning down the center.
        var cardTop: Int?
        for y in 0..<height where cardTop == nil && matches(pixels, x: width / 2, y: y, theme.c2) {
            cardTop = y
        }
        let top = try #require(cardTop, "\(name): the card renders")
        // Rounded top corners: 2 pt in from the corner is still scrim
        // (3.2 rem radius — style.css:5559).
        expectPixelMatches(
            pixels, x: cardLeft + 2, y: top + 2, theme.scrim, "\(name) corner")

        // The Close sticker's outline (the sheet's `--stroke: var(--c)`,
        // style.css:5560) at the top right of the card — the scan stops short
        // of the card's right border so only the sticker's ink counts.
        var closeInk = 0
        for y in top + 10..<min(top + 90, height) {
            for x in width - 100..<width - 20 where matches(pixels, x: x, y: y, theme.c) {
                closeInk += 1
            }
        }
        #expect(closeInk > 40, "\(name): the Close sticker's outline renders")
    }
}

/// The wide layout (≥ 760): the sheet becomes a centered card — full 3.2 rem
/// radius, the bottom border restored, no tail (style.css:6432-6450).
@Test @MainActor func testSheetHostRendersWideCenteredCard() throws {
    FontRegistration.registerFonts()
    let presenter = SheetPresenter()
    presenter.present(RenderSheetRoute())
    let image = try #require(
        renderImage(
            SheetHost()
                .golfTheme(.golf)
                .golfPalette(.context(in: .golf))
                .golfSheetPresenter(presenter)
                .frame(width: 900, height: 700),
            scale: 1))
    let pixels = Pixels(image)
    let width = pixels.width
    let height = pixels.height
    let cardLeft = (width - 480) / 2

    // Centered: the card's top and bottom gaps match.
    var top: Int?
    var bottom: Int?
    for y in 0..<height where top == nil && matches(pixels, x: width / 2, y: y, Theme.golf.c2) {
        top = y
    }
    for y in stride(from: height - 1, through: 0, by: -1)
    where bottom == nil && matches(pixels, x: width / 2, y: y, Theme.golf.c2) {
        bottom = y
    }
    let cardTop = try #require(top)
    let cardBottom = try #require(bottom)
    #expect(abs(cardTop - (height - 1 - cardBottom)) <= 4, "the card is centered")

    // The bottom border is restored (style.css:6441): `--c` below the fill.
    expectPixelMatches(pixels, x: width / 2, y: cardBottom + 2, Theme.golf.c, "wide bottom border")

    // Full radius: the bottom-left corner is rounded — scrim 2 pt in.
    expectPixelMatches(
        pixels, x: cardLeft + 2, y: cardBottom - 2, Theme.golf.scrim, "wide corner")
}

/// The sheet's body text wears `--ct`, never the system primary: the web's
/// `.sheet` sets `color: var(--ct)` (style.css:5559), so a plain `Text` in the
/// sheet's content paints in the theme's `--ct` even under a dark system
/// appearance. SwiftUI's `Text` with no foreground style falls back to
/// `Color.primary` — white under `.dark` — so without the host setting the
/// body's foreground style, the content would render white on Golf's pale
/// `--c2`. The scan splits the card at the head's last inked row: above it is
/// the title (already `--ct` by its own style) and the Close sticker; below it,
/// left of the Close sticker, only the route's content renders — so dark ink
/// there is the content's `--ct`, and white ink anywhere is the fallback.
@Test @MainActor func testSheetBodyTextWearsCtUnderDarkAppearance() throws {
    FontRegistration.registerFonts()
    let presenter = SheetPresenter()
    presenter.present(
        AnySheetRoute(id: "body-ink", title: "Settings") { Text("Settings item") })
    let image = try #require(
        renderImage(
            SheetHost()
                .golfTheme(.golf)
                .golfPalette(.context(in: .golf))
                .golfSheetPresenter(presenter)
                .environment(\.colorScheme, .dark)
                .frame(width: 500, height: 900),
            scale: 2))
    let pixels = Pixels(image)
    let width = pixels.width
    let height = pixels.height

    // The card's top and bottom: the first/last --c2 pixel down the center.
    var cardTop: Int?
    var cardBottom: Int?
    for y in 0..<height where cardTop == nil && matches(pixels, x: width / 2, y: y, Theme.golf.c2) {
        cardTop = y
    }
    for y in stride(from: height - 1, through: 0, by: -1)
    where cardBottom == nil && matches(pixels, x: width / 2, y: y, Theme.golf.c2) {
        cardBottom = y
    }
    let top = try #require(cardTop)
    let bottom = try #require(cardBottom)

    // The head's last inked row in the card's upper band (title + Close);
    // the content starts below it.
    var headInkLast = top
    for y in top..<min(top + 120, bottom) {
        for x in (width - 200)..<(width - 20) where carriesHeadInk(pixels, x: x, y: y) {
            headInkLast = max(headInkLast, y)
        }
    }

    // No white ink anywhere: the dark-appearance primary must never surface.
    let whiteInk = countWhiteInk(pixels)
    #expect(whiteInk == 0, "the sheet body wears --ct, not the dark-mode primary (white)")

    // The content (below the head, left of the Close sticker) renders --ct's
    // dark ink — not white, and not absent.
    var contentCtInk = 0
    for y in (headInkLast + 6)..<(bottom - 4) {
        for x in 20..<(width / 2) where matches(pixels, x: x, y: y, Theme.golf.ct) {
            contentCtInk += 1
        }
    }
    #expect(contentCtInk > 0, "the sheet content's --ct ink renders under dark appearance")
}

// MARK: - ToastHost

/// The toast pill: paper fill in an ink border, centered, hugging the screen's
/// bottom (max(2.4rem, safe area) = 24 pt in the renderer), with the corner ✕
/// sticker's ink overhanging its top-right (B §5.17; D1 §4.2). The pill's
/// bounds come from icon-free signals — the center column's paper (the ✕ sits
/// at the right corner, never the center) and the bottom border's ink row — so
/// the ✕'s paper ring can't pollute them; the ✕ itself is counted strictly
/// above the pill's top border, where nothing else renders.
@Test @MainActor func testToastHostRendersAcrossThemes() throws {
    FontRegistration.registerFonts()
    for theme in [Theme.golf, Theme.poker, Theme.focus] {
        let center = ToastCenter()
        center.show("Someone joined the queue.")
        let image = try #require(
            renderImage(
                ToastHost()
                    .golfTheme(theme)
                    .golfToastCenter(center)
                    .frame(width: 500, height: 900),
                scale: 1))
        let pixels = Pixels(image)
        let width = pixels.width
        let height = pixels.height
        let name = theme.id.rawValue

        // The pill's vertical extent: the first/last paper pixel down the
        // center column (top and bottom padding rows — above/below the text;
        // the ✕ is at the right corner, so it never appears here).
        var minY = height
        var maxY = -1
        for y in 0..<height where matches(pixels, x: width / 2, y: y, theme.paper) {
            minY = min(minY, y)
            maxY = max(maxY, y)
        }
        #expect(maxY > minY, "\(name): the pill renders")

        // Near the bottom: 2.4 rem = 24 pt of room below the pill's border
        // (the paper sits one 0.4 rem border-width inside it → +4).
        #expect(
            abs((height - 1 - maxY) - 28) <= 4,
            "\(name): bottom max(2.4rem, safe area) + the 0.4 rem border")

        // The top border: the first ink pixel down the center column (the
        // border-box's top edge — the ✕ overhangs the right corner, not the
        // center, so this is the border, not the sticker).
        var borderTop = height
        for y in 0..<height where matches(pixels, x: width / 2, y: y, theme.ink) {
            borderTop = y
            break
        }
        #expect(borderTop < minY, "\(name): the ink border sits above the paper")

        // Centered + the border's color: the bottom border's ink row spans the
        // pill's full width (the ✕ is at the top, so this row is icon-free).
        let borderRow = maxY + 2
        var leftInk = width
        var rightInk = -1
        for x in 0..<width where matches(pixels, x: x, y: borderRow, theme.ink) {
            leftInk = min(leftInk, x)
            rightInk = max(rightInk, x)
        }
        #expect(rightInk > leftInk, "\(name): the bottom border renders")
        #expect(abs((leftInk + rightInk) / 2 - width / 2) <= 4, "\(name): centered")

        // The ✕ sticker's ink (fill --ink) overhangs the top-right corner
        // (top −1.2 rem, right −1.2 rem — style.css:5911-5912): counted
        // strictly above the top border, right of center, where nothing else
        // renders.
        var closeInk = 0
        for y in max(0, borderTop - 16)..<borderTop {
            for x in width / 2..<width where matches(pixels, x: x, y: y, theme.ink) {
                closeInk += 1
            }
        }
        #expect(closeInk > 20, "\(name): the ✕ sticker renders over the corner")
    }
}
