import CoreGraphics
import GolfCore
import GolfDesign
import SwiftUI
import Testing

// M0 Task 13 contract — the core controls' button half (DESIGN §8.6, B §4.12,
// §5.3; plan Task 13). Two things are pinned here (the scaffold half lives in
// `PageScaffoldTests.swift`):
//
// - `Haptics` — the protocol is fakeable (§14.8) and the no-op implementation
//   is safe to call anywhere (the macOS test host, the Simulator's graceful
//   fallback target); the iOS Core Haptics player is compiled by xcodebuild
//   and exercised (as a graceful no-op — the Simulator has no engine) by the
//   gallery run.
// - `StickerButton` — the three variants (.btn, .close-btn, .icon-btn) paint
//   per B §5.3 on the light and dark themes: the .btn's 0.4 rem border in
//   `--c` on light themes and the dark themes' quiet
//   `color-mix(in srgb, c 30%, c2)` outline (style.css:488-490), the fill in
//   `--c2`, the disabled mute (saturate 0.35, opacity 0.65 — style.css:1225),
//   the badge riding above the button's top edge (style.css:1274-1276), the
//   subtitle line, and the icon's tilt/mirror/placement.
//
// Renders run with Reduce Motion forced on where drift would move ink (the
// established seam — `stickerStage`); the press visuals are checked at rest
// (the pressed pose is the gallery's verification shot).

// MARK: - Haptics

/// The no-op haptics: safe to call on any platform — the macOS test host and
/// the graceful fallback both land here (DESIGN §11.5; O8). Reaching the end
/// without trapping is the assertion; the print/NSLog ban is lint-enforced
/// (§14.17).
@Test func testNoopHapticsIsSafeToCall() {
    let haptics = NoopHaptics()
    haptics.tap()
    haptics.selection()
    haptics.tap()
}

/// The `Haptics` protocol is fakeable (§14.8) — a test double records what
/// the control played, which is how a button's activation haptic is pinned.
@Test func testHapticsProtocolIsFakeable() {
    let recorder = HapticsRecorder()
    let haptics: any Haptics = recorder
    haptics.tap()
    haptics.selection()
    haptics.tap()
    #expect(recorder.tapCount == 2)
    #expect(recorder.selectionCount == 1)
}

/// A recording double — the fake §14.8's protocol seam exists for.
///
/// `@unchecked Sendable` — DESIGN §14.3's proof obligation: the only mutable
/// state is the two counters, and every access (read and write) happens under
/// `lock`; no reader can observe a half-updated count.
private final class HapticsRecorder: Haptics, @unchecked Sendable {
    private let lock = NSLock()
    private var taps = 0
    private var selections = 0

    func tap() {
        lock.lock()
        taps += 1
        lock.unlock()
    }

    func selection() {
        lock.lock()
        selections += 1
        lock.unlock()
    }

    var tapCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return taps
    }

    var selectionCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return selections
    }
}

// MARK: - StickerButton: the three variants paint

/// Every variant draws real ink on the light (Golf) and dark (Poker) themes:
/// the boxed `.btn` (plain and with an icon), the stacked `.close-btn`, and
/// the `.icon-btn`.
@Test @MainActor func testStickerButtonVariantsRenderAcrossThemes() throws {
    for theme in [Theme.golf, .poker] {
        let at = theme.id.rawValue
        try checkInk(
            StickerButton("Accept") {}, theme: theme, size: CGSize(width: 240, height: 120),
            at: at, what: ".btn")
        try checkInk(
            StickerButton("Accept", systemImage: "bolt.fill") {}, theme: theme,
            size: CGSize(width: 240, height: 120), at: at, what: ".btn with icon")
        try checkInk(
            StickerButton(btn: "Accept", systemImage: "bolt.fill", subtitle: "Ranked", badge: "3") {
            },
            theme: theme, size: CGSize(width: 280, height: 160), at: at,
            what: ".btn with subtitle and badge")
        try checkInk(
            StickerButton(closeBtn: "Back", icon: "arrowshape.backward.fill") {}, theme: theme,
            size: CGSize(width: 160, height: 140), at: at, what: ".close-btn")
        try checkInk(
            StickerButton(iconBtn: "gear", label: "Settings") {}, theme: theme,
            size: CGSize(width: 160, height: 140), at: at, what: ".icon-btn")
    }
}

/// Renders `view` staged in `theme` and checks it drew ink.
@MainActor
private func checkInk(
    _ view: some View, theme: Theme, size: CGSize, at themeName: String, what: String
) throws {
    let image = try #require(
        renderImage(
            stickerStage(view, theme: theme, reduceMotion: true).frame(
                width: size.width, height: size.height)
        ),
        "\(what) should render on \(themeName)")
    #expect(Pixels(image).inkBounds != nil, "\(what) should draw ink on \(themeName)")
}

// MARK: - StickerButton: the .btn frame

/// The `.btn`'s frame pins to B §5.3's table on both a light and a dark
/// theme: the 0.4 rem border (8 px at scale 2) in `--c` — on Poker the dark
/// themes' quiet `color-mix(in srgb, var(--c) 30%, var(--c2))` outline
/// (style.css:488-490), hand-computed from the poker tokens — and the fill in
/// `--c2`. The probe button carries no title, so the samples land on bare
/// frame, never on a glyph.
@Test @MainActor func testStickerButtonFrameMatchesDesignSystemSection53() throws {
    // Golf (light): border `--c` = --fw #73d542, fill `--c2` = --fw3 #c3f3a4
    // (style.css:145, 147, 1197-1198).
    try checkButtonFrame(
        theme: .golf,
        borderColor: Color(srgbRed: 115, green: 213, blue: 66),
        fillColor: Color(srgbRed: 195, green: 243, blue: 164))
    // Poker (dark): the border is the 30/70 mix of --fw #3f8a64 and --fw3
    // #183d2c (style.css:297, 299, 488-490): r 63·0.3+24·0.7 = 35.7 → 36,
    // g 138·0.3+61·0.7 = 84.1 → 84, b 100·0.3+44·0.7 = 60.8 → 61.
    try checkButtonFrame(
        theme: .poker,
        borderColor: Color(srgbRed: 36, green: 84, blue: 61),
        fillColor: Color(srgbRed: 24, green: 61, blue: 44))
}

/// Samples one theme's bare `.btn`: the border band and the fill band.
@MainActor
private func checkButtonFrame(theme: Theme, borderColor: Color, fillColor: Color) throws {
    let image = try #require(
        renderImage(
            stickerStage(StickerButton("") {}, theme: theme, reduceMotion: true)
                .frame(width: 240, height: 140)
        ),
        "the frame probe should render on \(theme.id.rawValue)")
    let pixels = Pixels(image)
    let bounds = try #require(pixels.inkBounds, "the probe should draw ink")
    let centerY = Int(bounds.midY)
    // The border is 0.4 rem = 4 pt = 8 px at scale 2: two pixels into the
    // edge is border, eight pixels in is past it (the 1 rem padding is fill).
    let border = pixels.pixel(atX: Int(bounds.minX) + 4, atY: centerY)
    let fill = pixels.pixel(atX: Int(bounds.minX) + 20, atY: centerY)
    #expect(matches(border, borderColor), "border at \(theme.id.rawValue): \(border)")
    #expect(matches(fill, fillColor), "fill at \(theme.id.rawValue): \(fill)")
}

/// Whether a rendered pixel carries the expected color within the 8-bit
/// rounding, the sRGB → DeviceRGB render path, and compositing slack.
private func matches(_ pixel: Pixel, _ color: Color, tolerance: Int = 16) -> Bool {
    let environment = EnvironmentValues()
    let resolved = color.resolve(in: environment)
    let red = Int((Double(resolved.red) * 255).rounded())
    let green = Int((Double(resolved.green) * 255).rounded())
    let blue = Int((Double(resolved.blue) * 255).rounded())
    return abs(pixel.red - red) <= tolerance && abs(pixel.green - green) <= tolerance
        && abs(pixel.blue - blue) <= tolerance && pixel.alpha > 200
}

// MARK: - StickerButton: disabled, badge, subtitle

/// The disabled mute is the web's `filter: saturate(0.35) opacity(0.65)`
/// (style.css:1225-1227). The opacity half is pinned exactly: at an opaque
/// fill pixel the disabled render's alpha is the enabled render's, times 0.65.
/// (The saturate half desaturates the color rather than the alpha, and the
/// gallery review checks it by eye; the alpha is the measurable half.)
@Test @MainActor func testStickerButtonDisabledMutesByTheWebFactor() throws {
    let enabled = try #require(
        renderImage(
            stickerStage(StickerButton("Accept") {}, theme: .golf, reduceMotion: true)
                .frame(width: 240, height: 120)),
        "the enabled button should render")
    let disabled = try #require(
        renderImage(
            stickerStage(
                StickerButton(btn: "Accept", disabled: true) {}, theme: .golf, reduceMotion: true
            )
            .frame(width: 240, height: 120)),
        "the disabled button should render")
    let enabledPixels = Pixels(enabled)
    let disabledPixels = Pixels(disabled)
    let bounds = try #require(enabledPixels.inkBounds, "the enabled button should draw ink")
    // A fill-only point: 10 pt inside the left edge (past the 0.4 rem border,
    // left of the centered label), vertically centered.
    let sampleX = Int(bounds.minX) + 20
    let sampleY = Int(bounds.midY)
    let enabledAlpha = enabledPixels.pixel(atX: sampleX, atY: sampleY).alpha
    let disabledAlpha = disabledPixels.pixel(atX: sampleX, atY: sampleY).alpha
    #expect(enabledAlpha > 240, "the enabled fill should be opaque: \(enabledAlpha)")
    #expect(
        abs(Double(disabledAlpha) - 0.65 * Double(enabledAlpha)) < 4,
        "the disabled mute should be opacity 0.65: \(enabledAlpha) -> \(disabledAlpha)")
}

/// The badge rides above the button's top edge — `top: -1rem; right: -0.6rem`
/// (style.css:1274-1276) — so the badged render's ink reaches higher than the
/// plain one's; and the subtitle adds a line under the label (style.css:
/// 1268-1273), which the 7.2 rem min-height absorbs — the extra line shows up
/// as changed ink, not changed bounds (both renders share one frame so the
/// pixel diff is meaningful).
@Test @MainActor func testStickerButtonBadgeAndSubtitleChangeTheShape() throws {
    let plain = try #require(
        renderImage(
            stickerStage(StickerButton("Accept") {}, theme: .golf, reduceMotion: true)
                .frame(width: 240, height: 180)),
        "the plain button should render")
    let badged = try #require(
        renderImage(
            stickerStage(
                StickerButton(btn: "Accept", badge: "3") {}, theme: .golf, reduceMotion: true
            )
            .frame(width: 240, height: 180)),
        "the badged button should render")
    let plainBounds = try #require(Pixels(plain).inkBounds)
    let badgedBounds = try #require(Pixels(badged).inkBounds)
    // The badge's top sits 1 rem (10 pt = 20 px) above the button's edge.
    #expect(
        badgedBounds.minY < plainBounds.minY - 10,
        "the badge must ride above the button's top edge: \(plainBounds.minY) vs \(badgedBounds.minY)"
    )

    let subtitled = try #require(
        renderImage(
            stickerStage(
                StickerButton(btn: "Accept", subtitle: "Ranked") {}, theme: .golf,
                reduceMotion: true
            )
            .frame(width: 240, height: 180)),
        "the subtitled button should render")
    #expect(
        differingPixelCount(plain, subtitled) > 100,
        "the subtitle line must add ink under the label")
}

/// The icon's mirror flips an asymmetric glyph (the render changes), and the
/// icon's placement — leading or trailing the label — moves its ink (B §5.3's
/// `[tilted icon] Label [mirrored twin icon]`).
@Test @MainActor func testStickerButtonIconMirrorAndPlacement() throws {
    let plain = try #require(
        renderImage(
            stickerStage(
                StickerButton(btn: "Accept", systemImage: "arrowshape.backward.fill") {},
                theme: .golf, reduceMotion: true
            ).frame(width: 280, height: 120)),
        "the leading-icon button should render")
    let mirrored = try #require(
        renderImage(
            stickerStage(
                StickerButton(
                    btn: "Accept", systemImage: "arrowshape.backward.fill",
                    systemImageMirrored: true
                ) {},
                theme: .golf, reduceMotion: true
            ).frame(width: 280, height: 120)),
        "the mirrored-icon button should render")
    #expect(
        differingPixelCount(plain, mirrored) > 50,
        "the mirrored twin must flip the glyph's ink")

    let trailing = try #require(
        renderImage(
            stickerStage(
                StickerButton(btn: "Accept", trailingIcon: "arrowshape.backward.fill") {},
                theme: .golf, reduceMotion: true
            ).frame(width: 280, height: 120)),
        "the trailing-icon button should render")
    #expect(
        differingPixelCount(plain, trailing) > 50,
        "the icon's placement must move its ink")
}

/// Focus keeps only the icons that do something (style.css:6952-6957):
/// "every .btn already says what it is in words, so the picture beside them
/// goes" — a `.btn`'s tilted (decorative) icon is dropped on Focus, so the
/// button renders exactly as the plain one. Back and the table's own actions
/// keep theirs because they are `.close-btn`/`.icon-btn`, not `.btn`.
@Test @MainActor func testStickerButtonFocusHidesTiltedIcon() throws {
    let tilted = try #require(
        renderImage(
            stickerStage(
                StickerButton(btn: "Accept", systemImage: "bolt.fill", systemImageTilt: -6) {},
                theme: .focus, reduceMotion: true
            )
            .frame(width: 280, height: 120)),
        "the tilted-icon button should render on focus")
    let plain = try #require(
        renderImage(
            stickerStage(StickerButton("Accept") {}, theme: .focus, reduceMotion: true)
                .frame(width: 280, height: 120)),
        "the plain button should render on focus")
    #expect(
        differingPixelCount(tilted, plain) == 0,
        "focus hides the .btn's tilted icon: \(differingPixelCount(tilted, plain)) px differ"
    )
}

/// The count of pixels that differ between two same-sized renders — the
/// mirror flip, the icon's placement and the subtitle line all move ink this
/// way. Self-contained so this file needs no helper from its sibling.
private func differingPixelCount(_ lhs: CGImage, _ rhs: CGImage) -> Int {
    let left = Pixels(lhs)
    let right = Pixels(rhs)
    guard left.width == right.width, left.height == right.height else { return 0 }
    var count = 0
    for y in 0..<left.height {
        for x in 0..<left.width where left.pixel(atX: x, atY: y) != right.pixel(atX: x, atY: y) {
            count += 1
        }
    }
    return count
}
