import CoreGraphics
import GolfCore
import GolfDesign
import SwiftUI
import Testing

// M0 Task 13 contract — the core controls' scaffold half (B §5.2; DESIGN
// §8.5, §8.7; plan Task 13). Two things are pinned here (the button half lives
// in `StickerButtonTests.swift`):
//
// - `PageScaffold` — the top bar's Back at the left, the Settings gear at the
//   right, the arched title centered under it (B §5.2), over the backdrop, at
//   phone and iPad widths on every theme; the 48 rem `.page` column.
// - The scaffold's title IS `ArchedTitle(title)` — the VoiceOver surface
//   (one-word label + header trait, tabs.js:41) — pinned by composition: with
//   the bar's controls off, every pixel the scaffold draws over the bare
//   backdrop is the arched title's ink, identical to the standalone render's.
//   (Swift Testing cannot introspect SwiftUI accessibility labels offscreen —
//   probed: an NSHostingView's `accessibilityChildren()` is empty outside a
//   window — so the exposure is pinned structurally, and `ArchedTitle`'s label
//   is the T11 contract.)
//
// Renders run with Reduce Motion forced on where drift would move ink (the
// established seam — `stickerStage`).

// MARK: - PageScaffold

/// The scaffold renders on every theme at phone and iPad widths: the top
/// bar's Back at the left, the Settings gear at the right, the arched title
/// centered under the bar (B §5.2), all over the theme's backdrop. The
/// scaffold's own ink is measured as the pixels that differ from the bare
/// backdrop at the same size (the backdrop is the only other painter; in the
/// test host its raster art does not resolve, so both renders share the flat
/// page color and the diff isolates the scaffold).
@Test @MainActor func testPageScaffoldRendersAcrossThemesAndSizes() throws {
    let phone = CGSize(width: 402, height: 874)
    let pad = CGSize(width: 820, height: 1180)
    for id in ThemeID.allCases {
        let theme = Theme.resolve(id)
        let at = id.rawValue
        // Phone: Back left, gear right, title centered under the bar, and the
        // bar's middle empty (the web's `.queue-slot` keeps it empty —
        // style.css:5962-5974; B §5.2).
        let (scaffold, backdrop) = try scaffoldAndBackdrop(
            theme: theme, size: phone,
            scaffold: PageScaffold(title: "Flags") { Color.clear })
        #expect(
            anyDifference(in: CGRect(x: 20, y: 20, width: 150, height: 180), scaffold, backdrop),
            "Back should sit at the top bar's left on \(at)")
        #expect(
            anyDifference(in: CGRect(x: 630, y: 20, width: 160, height: 180), scaffold, backdrop),
            "the gear should sit at the top bar's right on \(at)")
        #expect(
            !anyDifference(in: CGRect(x: 220, y: 20, width: 360, height: 170), scaffold, backdrop),
            "the bar's middle should stay empty on \(at)")
        #expect(
            anyDifference(in: CGRect(x: 170, y: 190, width: 460, height: 240), scaffold, backdrop),
            "the arched title should sit centered under the bar on \(at)")
        // iPad: the same head, in the wider room — the 48 rem column centers
        // at x 170…650 pt (340…1300 px at scale 2), so the bar's controls sit
        // there, not at the screen's edges.
        let (padScaffold, padBackdrop) = try scaffoldAndBackdrop(
            theme: theme, size: pad,
            scaffold: PageScaffold(title: "Flags") { Color.clear })
        #expect(
            anyDifference(
                in: CGRect(x: 350, y: 20, width: 160, height: 180), padScaffold, padBackdrop),
            "Back should sit at the top bar's left on \(at) iPad")
        #expect(
            anyDifference(
                in: CGRect(x: 1120, y: 20, width: 180, height: 180), padScaffold, padBackdrop),
            "the gear should sit at the top bar's right on \(at) iPad")
        #expect(
            !anyDifference(
                in: CGRect(x: 540, y: 20, width: 560, height: 170), padScaffold, padBackdrop),
            "the bar's middle should stay empty on \(at) iPad")
    }
}

/// The page column takes the web's `.page` width: 48 rem (style.css:920-922).
/// At the iPad width the cap binds (the column is narrower than the screen),
/// so the scaffold's ink spans exactly the capped column. The scrolling
/// `.page.scroll` variant (76 rem, style.css:958-960) is verified in the
/// simulator, not here: ImageRenderer renders no ink for a ScrollView (probed
/// — a bare ScrollView comes back empty offscreen), so the gallery's
/// `-gallery-page` shot is the scrolling column's proof.
@Test @MainActor func testPageScaffoldColumnWidthMatchesDesignSystem() throws {
    let pad = CGSize(width: 820, height: 1180)
    let marker = Color.clear
        .frame(width: Unit.rem(20))
        .frame(maxWidth: .infinity)
        .background(Color.white)
    // A full-width marker inside the column: its ink spans exactly the column.
    let (plain, plainBackdrop) = try scaffoldAndBackdrop(
        theme: .golf, size: pad,
        scaffold: PageScaffold(title: "Flags") { marker })
    let plainBounds = try #require(differenceBounds(plain, plainBackdrop), "the marker should ink")
    // The web's `* { box-sizing: border-box }` (style.css:604-606) puts the
    // 1.6 rem padding inside the 48 rem cap: the column's ink (the marker and
    // the bar both live in the content area) spans 480 − 32 = 448 pt = 896 px
    // at scale 2.
    #expect(
        abs(plainBounds.width - 896) < 24,
        "the .page column should cap at 48 rem: \(plainBounds.width)")
}

/// The scaffold's title IS `ArchedTitle(title)` — the VoiceOver surface (one
/// word, a header — tabs.js:41; DESIGN §12). With the bar's controls off and
/// no content ink, every pixel the scaffold draws over the bare backdrop is
/// the arched title's, identical to the standalone render's: bounds, extent
/// and ink count all match.
@Test @MainActor func testPageScaffoldExposesTitleForVoiceOver() throws {
    let phone = CGSize(width: 402, height: 874)
    let (scaffold, backdrop) = try scaffoldAndBackdrop(
        theme: .golf, size: phone,
        scaffold: PageScaffold(title: "Flags", showsBack: false, showsSettings: false) {
            Color.clear
        })
    let scaffoldBounds = try #require(differenceBounds(scaffold, backdrop))
    let titleImage = try #require(
        renderImage(
            stickerStage(ArchedTitle("Flags"), theme: .golf, reduceMotion: true)
                .frame(width: phone.width, height: phone.height)),
        "the standalone title should render")
    let titlePixels = Pixels(titleImage)
    let titleBounds = try #require(titlePixels.inkBounds)
    // Same width, same height, same center — the same letters in the same
    // place (both centered in the 402 pt width).
    #expect(abs(scaffoldBounds.width - titleBounds.width) < 4, "the title's width")
    #expect(abs(scaffoldBounds.height - titleBounds.height) < 4, "the title's height")
    #expect(
        abs(scaffoldBounds.midX - titleBounds.midX) < 4,
        "the title should stay centered: \(scaffoldBounds.midX) vs \(titleBounds.midX)")
    // And the same ink: the glyph coverage matches within antialiasing slack.
    let scaffoldInk = countDifference(scaffold, backdrop)
    let titleInk = countInk(titlePixels)
    #expect(
        abs(scaffoldInk - titleInk) < titleInk / 20 + 8,
        "the scaffold's title ink should match the standalone title's: \(scaffoldInk) vs \(titleInk)"
    )
}

// MARK: - The scaffold's diff helpers

/// Renders the scaffold and the bare backdrop at one size and returns both
/// pixel buffers.
@MainActor
private func scaffoldAndBackdrop(
    theme: Theme, size: CGSize, scaffold: some View
) throws -> (scaffold: Pixels, backdrop: Pixels) {
    let scaffoldImage = try #require(
        renderImage(
            stickerStage(scaffold, theme: theme, reduceMotion: true)
                .frame(width: size.width, height: size.height)),
        "the scaffold should render on \(theme.id.rawValue)")
    let backdropImage = try #require(
        renderImage(
            Backdrop(theme: theme).frame(width: size.width, height: size.height)),
        "the backdrop should render on \(theme.id.rawValue)")
    return (Pixels(scaffoldImage), Pixels(backdropImage))
}

/// Whether any pixel in `rect` differs between two same-sized renders beyond
/// `tolerance` per channel — the scaffold's ink over the bare backdrop.
private func anyDifference(
    in rect: CGRect, _ lhs: Pixels, _ rhs: Pixels, tolerance: Int = 16
) -> Bool {
    let startX = max(0, Int(rect.minX))
    let endX = min(lhs.width - 1, Int(rect.maxX))
    let startY = max(0, Int(rect.minY))
    let endY = min(lhs.height - 1, Int(rect.maxY))
    guard startX <= endX, startY <= endY else { return false }
    for y in startY...endY {
        for x in startX...endX
        where differs(lhs.pixel(atX: x, atY: y), rhs.pixel(atX: x, atY: y), tolerance) {
            return true
        }
    }
    return false
}

/// The bounding box of all differing pixels — the scaffold's ink extent.
private func differenceBounds(_ lhs: Pixels, _ rhs: Pixels, tolerance: Int = 16) -> CGRect? {
    var minX = lhs.width
    var minY = lhs.height
    var maxX = -1
    var maxY = -1
    for y in 0..<lhs.height {
        for x in 0..<lhs.width
        where differs(lhs.pixel(atX: x, atY: y), rhs.pixel(atX: x, atY: y), tolerance) {
            minX = min(minX, x)
            minY = min(minY, y)
            maxX = max(maxX, x)
            maxY = max(maxY, y)
        }
    }
    guard maxX >= minX, maxY >= minY else { return nil }
    return CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
}

/// The count of differing pixels.
private func countDifference(_ lhs: Pixels, _ rhs: Pixels, tolerance: Int = 16) -> Int {
    var count = 0
    for y in 0..<lhs.height {
        for x in 0..<lhs.width
        where differs(lhs.pixel(atX: x, atY: y), rhs.pixel(atX: x, atY: y), tolerance) {
            count += 1
        }
    }
    return count
}

/// The count of inked pixels (alpha > 8).
private func countInk(_ pixels: Pixels) -> Int {
    var count = 0
    for y in 0..<pixels.height {
        for x in 0..<pixels.width where pixels.isInk(atX: x, atY: y) {
            count += 1
        }
    }
    return count
}

/// Whether two pixels differ beyond `tolerance` on any channel.
private func differs(_ lhs: Pixel, _ rhs: Pixel, _ tolerance: Int) -> Bool {
    abs(lhs.red - rhs.red) > tolerance || abs(lhs.green - rhs.green) > tolerance
        || abs(lhs.blue - rhs.blue) > tolerance || abs(lhs.alpha - rhs.alpha) > tolerance
}
