import CoreGraphics
import GolfCore
import GolfDesign
import SwiftUI
import Testing

// M0 Task 11 contract: `ArchedTitle` (B §4.3's arched-title rows, §4.8, §5.2;
// DESIGN §8.3–8.4) — the four styles render real ink on the Golf and Poker
// themes, the arch's droop is real (the ends sit lower than the middle, the
// middle rides high — B §5.2 "the middle rides high, and the letters toward
// each end drop and lean outward"), and the subtitle paints under the arc.
//
// The renders run with Reduce Motion forced on: the drift's rest pose is the
// deterministic one (the drift machinery itself is pinned by Task 6's fixtures
// and Task 10's render tests), so what these images show is the arch.
//
// The droop check renders a repeated-letter title: every column is the same
// glyph, so each column's ink centroid differs from its neighbours' only by
// the arch's translateY (plus the rotation's negligible second-order effect)
// — no glyph-shape confound. The fixture titles' own droop is pinned against
// the web's arcText output in GolfCoreTests' ArcTextLayoutTests.

// MARK: - The four styles render

/// The four title styles draw real ink on both themes: tab ("Flags"), tab with
/// spaces ("Start a Game"), section ("Puzzle Rush"), and seat ("Seat 2" in
/// seat 2's context triple — B §5.2: the seat title takes that seat's colors).
@Test @MainActor func testArchedTitlesRenderAcrossThemes() throws {
    for theme in [Theme.golf, .poker] {
        let at = theme.id.rawValue
        try checkRendered(
            ArchedTitle("Flags"), theme: theme, size: CGSize(width: 340, height: 130), at: at)
        try checkRendered(
            ArchedTitle("Start a Game"), theme: theme,
            size: CGSize(width: 340, height: 130), at: at)
        try checkRendered(
            ArchedTitle("Puzzle Rush", style: .section), theme: theme,
            size: CGSize(width: 340, height: 110), at: at)
        try checkRendered(
            ArchedTitle("Seat 2", style: .seat).golfPalette(.seat(2, in: theme)), theme: theme,
            size: CGSize(width: 340, height: 130), at: at)
    }
}

/// Renders `view` in `theme` with Reduce Motion on and checks it drew ink.
@MainActor
private func checkRendered(
    _ view: some View, theme: Theme, size: CGSize, at themeName: String
) throws {
    let image = try #require(
        renderImage(
            stickerStage(view, theme: theme, reduceMotion: true)
                .frame(width: size.width, height: size.height)
        ),
        "ArchedTitle should render on \(themeName)")
    let pixels = Pixels(image)
    #expect(pixels.inkBounds != nil, "ArchedTitle should draw ink on \(themeName)")
}

// MARK: - The arch droops outward

/// The middle rides high and the ends drop: with every column the same glyph
/// ("aaaaaaaa" — eight identical letters on one radius-30 em arch), each
/// column's ink centroid y grows from the middle outward (B §5.2). The outer
/// columns sit a full 0.068 em — 2.5 pt at 3.6 rem — below the middle; the
/// adjacent step is a tenth of that, so the assertion pins the outer-vs-middle
/// relation, which is the arch's whole point.
@Test @MainActor func testArchedTitleDroopsOutward() throws {
    let image = try #require(
        renderImage(
            stickerStage(
                ArchedTitle(String(repeating: "a", count: 8), idle: false),
                theme: .golf, reduceMotion: true
            )
            .padding(Unit.rem(2)),
            scale: 4
        ),
        "the droop check should render")
    let pixels = Pixels(image)
    let inkBounds = try #require(pixels.inkBounds, "the droop check needs ink")
    let columns = 8
    // The ink bounding box spans the eight columns plus the outline bleed and
    // the shadow's rightward offset; splitting it equally lands each column's
    // centroid well inside its own letter (the bleed is symmetric per column
    // — every column carries the same glyph and the same neighbour overlap).
    var centroidY: [Double] = []
    let columnWidth = inkBounds.width / Double(columns)
    for column in 0..<columns {
        let left = Int(inkBounds.minX) + Int(columnWidth * Double(column))
        let right = Int(inkBounds.minX) + Int(columnWidth * Double(column + 1))
        var sum = 0.0
        var count = 0
        for y in Int(inkBounds.minY)...Int(inkBounds.maxY) {
            for x in max(0, left)...min(pixels.width - 1, right)
            where pixels.isInk(atX: x, atY: y) {
                sum += Double(y)
                count += 1
            }
        }
        #expect(count > 50, "column \(column) should carry ink")
        centroidY.append(sum / Double(count))
    }
    let middle = columns / 2
    // The ends drop lower than the middle — the arch's droop (B §5.2). The
    // outer columns sit 0.0687 em ≈ 2.5 pt below the middle (10 px at this
    // scale); the margin is half the signal, so neighbour-overlap noise (a
    // tenth of it at most) cannot flip the comparison.
    #expect(
        centroidY[0] > centroidY[middle] + 2,
        "the left end must sit lower than the middle (\(centroidY[0]) vs \(centroidY[middle]))")
    #expect(
        centroidY[columns - 1] > centroidY[middle] + 2,
        "right end must drop below middle (\(centroidY[columns - 1]) vs \(centroidY[middle]))")
    // The arch is centred: both ends drop by nearly the same amount. They are
    // not identical: each letter's hard shadow (0.3, 0.35 rem — style.css:
    // 7304-7305) sits inside the letter's rotated frame, so the mirrored
    // rotations swing the shadow's vertical component oppositely — exactly as
    // the web does (the shadow rides the rotated .arc-ch span, ui.js:331-335;
    // tabTitle never calls shadowVars, so nothing counter-rotates it). The
    // asymmetry must stay small next to the droop itself.
    #expect(
        abs(centroidY[0] - centroidY[columns - 1]) <= 6,
        "both ends should drop nearly equally (\(centroidY[0]) vs \(centroidY[columns - 1]))")
}

// MARK: - The subtitle

/// The optional subtitle paints under the arc (`.tab-sub`, style.css:7321-7325;
/// B §5.2): the title with a subtitle is taller, and the extra ink sits below
/// the arc's own box.
@Test @MainActor func testArchedTitleRendersSubtitle() throws {
    let size = CGSize(width: 340, height: 170)
    let bare = try #require(
        renderImage(
            stickerStage(ArchedTitle("Flags"), theme: .golf, reduceMotion: true)
                .frame(width: size.width, height: size.height)),
        "the bare title should render")
    let subtitled = try #require(
        renderImage(
            stickerStage(
                ArchedTitle("Flags", subtitle: "Earn them all"), theme: .golf, reduceMotion: true
            )
            .frame(width: size.width, height: size.height)),
        "the subtitled title should render")
    let barePixels = Pixels(bare)
    let subtitledPixels = Pixels(subtitled)
    let bareBounds = try #require(barePixels.inkBounds, "the bare title needs ink")
    let subtitledBounds = try #require(
        subtitledPixels.inkBounds, "the subtitled title needs ink")
    // The subtitle adds its line under the arc: the ink box grows downward.
    #expect(
        subtitledBounds.height > bareBounds.height + 8,
        "subtitle must add ink under the arc (\(subtitledBounds.height) vs \(bareBounds.height))")
    #expect(
        subtitledBounds.maxY > bareBounds.maxY + 8,
        "the extra ink must sit below the arc's box")
}
