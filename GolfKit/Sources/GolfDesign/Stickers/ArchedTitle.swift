import GolfCore
import SwiftUI

// M0 Task 11 — the arched title (B §4.3's arched-title rows, §4.8, §5.2;
// DESIGN §8.3–8.4): a page or section's name set on a gentle arch in sticker
// letters — "the middle rides high, and the letters toward each end drop and
// lean outward" (ui.js:320-322). The layout is `ArcTextLayout` (GolfCore,
// pinned against the web's own `arcText` output); the letters are
// `StickerText` runs, one per character, so each drifts on its own seeded loop
// at half amplitude (`--idle-scale: 0.5`, style.css:7307-7313).
//
// Paint order: the letters overlap their neighbours — each is its own sticker,
// so a later letter's outline and shadow paint over the previous letter's
// (B §4.3); the HStack's drawing order gives exactly that.

/// The arched title's style — the web's three title contexts (B §5.2).
public enum ArchedTitleStyle: Sendable, Equatable {
    /// A tab's big title: `.tab-title` — Rounded 700, the 3.6 rem base (shrunk
    /// for titles over 15 characters), `--sw: 0.8rem`, pale blue fill in a blue
    /// edge — blue on every page, whatever the tab's color (style.css:7297-7306;
    /// B §5.2).
    case tab
    /// A section's heading: `.tab-title.section` — the same letters a size down,
    /// 2.6 rem, `--sw: 0.6rem` (style.css:9080-9085; B §5.2).
    case section
    /// A seat's own page title (Pass & Play): `.tab-title.seat` — that seat's
    /// colors, `--c2` fill in a `--c` edge (style.css:9087-9090; B §5.2).
    case seat
}

/// An arched sticker-letter title — `arcText()` set under `tabTitle()` /
/// `sectionTitle()` (ui.js:323-338; tabs.js:38-51; B §5.2).
///
/// Every letter is its own `StickerText` on the radius-30 em arch
/// (`ArcTextLayout`), drifting at half amplitude (`--idle-scale: 0.5`,
/// style.css:7307-7313). The letters are hidden from VoiceOver and the whole
/// title reads as one header — the web's `aria-hidden` arc plus the heading's
/// `aria-label` (ui.js:329; tabs.js:41; DESIGN §12).
public struct ArchedTitle: View {
    /// The title text.
    let text: String
    /// The line under the title — `.tab-sub` (style.css:7321-7325), or nil.
    let subtitle: String?
    /// The title's style — its size, outline and colors.
    let style: ArchedTitleStyle
    /// The idle seed's base — nil takes the style's default (B §4.7).
    let idleKey: String?
    /// Whether the letters drift (ui.js:313).
    let idle: Bool

    @Environment(\.theme) private var theme
    @Environment(\.palette) private var palette
    @Environment(\.unit) private var unit

    /// Creates an arched title.
    ///
    /// - Parameters:
    ///   - text: the title text.
    ///   - subtitle: the line under the title (`.tab-sub`, style.css:7321-7325),
    ///     or nil for none.
    ///   - style: the title's style (B §5.2).
    ///   - idleKey: the idle seed's base; nil takes the style's default —
    ///     `"tab-title:<text>"` (tabTitle, tabs.js:42) or `"section:<text>"`
    ///     (sectionTitle, tabs.js:49), per letter `:<index>` (ui.js:333).
    ///   - idle: whether the letters drift.
    public init(
        _ text: String,
        subtitle: String? = nil,
        style: ArchedTitleStyle = .tab,
        idleKey: String? = nil,
        idle: Bool = true
    ) {
        self.text = text
        self.subtitle = subtitle
        self.style = style
        self.idleKey = idleKey
        self.idle = idle
    }

    /// The font size in rem — the 3.6 rem base shrunk for long titles
    /// (tabs.js:40-41), or the section's flat 2.6 rem (style.css:9080-9085).
    private var fontSizeRem: Double {
        switch style {
        case .section: return 2.6
        case .tab, .seat: return ArcTextLayout.titleFontSizeRem(for: text)
        }
    }

    /// The outline width in rem — `--sw`: 0.8 rem for the tab/seat titles,
    /// 0.6 rem for sections (style.css:7303, 9084; B §4.3).
    private var strokeWidthRem: Double {
        style == .section ? 0.6 : 0.8
    }

    /// The idle seed's base — the web's `tab-title:<key>` / `section:<key>`
    /// (tabs.js:42, 49), each letter's seed suffixed `:<index>` (ui.js:333).
    private var seedKey: String {
        idleKey ?? (style == .section ? "section:\(text)" : "tab-title:\(text)")
    }

    public var body: some View {
        let glyphs = ArcTextLayout.glyphs(for: text)
        // The tab/section titles are blue on every page — `--p1b` fill, `--p1`
        // edge, whatever the tab's color (style.css:7300-7302; B §5.2); a
        // seat's title takes that seat's context triple (style.css:9087-9090).
        let fill = style == .seat ? palette.c2 : theme.p1b
        let stroke = style == .seat ? palette.c : theme.p1

        VStack(spacing: 0) {
            // The arch: letters bottom-aligned like the web's inline-flex row
            // (style.css:7307-7313), each rotated about the middle of its foot
            // (transform-origin: 50% 100%, style.css:7314-7317) and lowered by
            // its em drop (ui.js:331). Later letters paint over earlier ones
            // (B §4.3) — the HStack draws in order.
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(Array(glyphs.enumerated()), id: \.offset) { index, glyph in
                    if glyph.isSpace {
                        // A space takes a position but carries no transform,
                        // 0.3 em wide (style.css:7318-7320; B §4.8).
                        Color.clear
                            .frame(
                                width: Unit.rem(
                                    fontSizeRem * ArcTextLayout.spaceWidthEm, unit: unit),
                                height: 1
                            )
                    } else {
                        StickerText(
                            String(glyph.character),
                            key: "\(seedKey):\(index)",
                            idle: idle,
                            fontSizeRem: fontSizeRem,
                            useRoundedFont: true,
                            fontWeight: .bold,
                            strokeWidthRem: strokeWidthRem,
                            fill: fill,
                            strokeColor: stroke,
                            shadowOffsetRem: CGSize(width: 0.3, height: 0.35)
                        )
                        .rotationEffect(.degrees(glyph.rotationDegrees), anchor: .bottom)
                        .offset(y: Unit.rem(glyph.translateYEm * fontSizeRem, unit: unit))
                    }
                }
            }
            // The letters are hidden from VoiceOver — the title reads as one
            // word from the container's label (ui.js:329; DESIGN §12).
            .accessibilityHidden(true)
            // Arched titles drift at half amplitude (style.css:7307-7313;
            // B §4.7).
            .idleScale(0.5)
            // The title's own bottom padding — `.tab-title { padding-bottom:
            // 0.6rem }` (style.css:7299).
            .padding(.bottom, Unit.rem(0.6, unit: unit))

            if let subtitle {
                // `.tab-sub` — Seurat 700 1.45rem, the context's text color,
                // 0.4 rem under the title (style.css:7321-7325; B §5.2).
                Text(subtitle)
                    .font(Typography.seurat(size: Unit.rem(1.45, unit: unit)))
                    .foregroundStyle(palette.ct)
                    .padding(.top, Unit.rem(0.4, unit: unit))
            }
        }
        // Read aloud as one header: the web's heading carries the aria-label
        // and the arc is aria-hidden (tabs.js:41; ui.js:329; DESIGN §12).
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
        .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Previews

#Preview("ArchedTitle · tab · golf") {
    ArchedTitle("Flags", subtitle: "Earn them all")
        .golfTheme(.golf)
        .padding(Unit.rem(2))
        .background(Theme.golf.bg)
}

#Preview("ArchedTitle · tab with spaces · poker") {
    ArchedTitle("Start a Game")
        .golfTheme(.poker)
        .padding(Unit.rem(2))
        .background(Theme.poker.bg)
}

#Preview("ArchedTitle · section · night") {
    ArchedTitle("Puzzle Rush", style: .section)
        .golfTheme(.night)
        .padding(Unit.rem(2))
        .background(Theme.night.bg)
}

#Preview("ArchedTitle · seat · pool") {
    ArchedTitle("Seat 2", style: .seat)
        .golfTheme(.pool)
        .golfPalette(.seat(2, in: .pool))
        .padding(Unit.rem(2))
        .background(Theme.pool.bg)
}

#Preview("ArchedTitle · long title · focus") {
    ArchedTitle("A Very Long Table Name Here")
        .golfTheme(.focus)
        .padding(Unit.rem(2))
        .background(Theme.focus.bg)
}
