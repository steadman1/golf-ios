import GolfCore
import GolfDesign
import SwiftUI

/// M0 Task 10 — the component gallery (plan step 4): every sticker variant —
/// icon sizes across §4.11's range, compound holes and cut layers, flat
/// glyphs, tilt and mirror, text stickers and split numerals, the §4.10
/// fill/stroke contexts, M0 Task 11's arched titles, and M0 Task 13's sticker
/// buttons — in the active theme, at phone and iPad widths.
///
/// This is the visual-verification surface (DESIGN §14.15): run it in the
/// simulator with `-theme <golf|poker|night|pool|focus>` (and optionally
/// `-reduce-motion`) and eyeball it against the web pages that use these
/// components. The stickers wear their real paint — rough edge, outline
/// under fill, hard shadow, idle drift — so what you see is what ships.
struct ComponentGallery: View {
    @Environment(\.theme) private var theme
    /// M0 Task 14: the app-root overlay owners the triggers raise (DESIGN
    /// §5.3) — optional because the hosts draw nothing until a presenter or
    /// center is injected at the composition root.
    @Environment(\.sheetPresenter) private var sheetPresenter
    @Environment(\.toastCenter) private var toastCenter

    /// M0 Task 14's demo sheet — what the gallery's trigger and the
    /// `-gallery-sheet` launch arg present (DESIGN §14.15): a title in the
    /// head and a few rows, enough to verify the sheet's chrome (scrim, card,
    /// border, sticky Close, tail) against the web.
    static let demoSheet = AnySheetRoute(id: "gallery-demo", title: "Settings") {
        VStack(alignment: .leading, spacing: 14) {
            Text("Sound effects")
            Text("Haptics")
            Text("Notifications")
            StickerIcon("star.fill", size: 30)
        }
    }

    /// M0 Task 14's demo toast — what the gallery's trigger and the
    /// `-gallery-toast` launch arg raise.
    static let demoToastMessage = "Someone joined the Ranked queue. Tap Ranked to play them."

    /// §4.11's icon sizes in use, a representative span of the 12–64 range.
    private static let iconSizes: [Double] = [12, 16, 20, 24, 30, 40, 44, 64]
    /// The bottom anchor the `-gallery-bottom` launch arg scrolls to — a
    /// verification affordance so a second screenshot can show the text and
    /// §4.10 sections together (DESIGN §14.15).
    private static let bottomAnchorID = "gallery-bottom"
    /// The arched-titles anchor the `-gallery-arch` launch arg scrolls to —
    /// the M0 Task 11 verification shot frames this section (DESIGN §14.15).
    private static let archAnchorID = "gallery-arch"
    /// The sticker-buttons anchor the `-gallery-controls` launch arg scrolls
    /// to — the M0 Task 13 verification shot frames this section
    /// (DESIGN §14.15).
    private static let controlsAnchorID = "gallery-controls"

    var body: some View {
        GeometryReader { proxy in
            ScrollViewReader { scrollProxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 28) {
                        header
                        iconSizesSection
                        holesSection
                        glyphsSection
                        tiltSection
                        textSection
                        archedTitlesSection
                        contextsSection
                        controlsSection
                        overlaysSection
                        Color.clear.frame(height: 1).id(Self.bottomAnchorID)
                    }
                    .padding(Unit.rem(1.6))
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                // The page unit the web would compute for this width (B §1.1),
                // and the fairway context triple so a default sticker's `--fill`
                // is this theme's `--c`, not Original's (B §2.4, §4.10).
                .golfUnit(Unit.page(width: proxy.size.width))
                .golfPalette(.context(in: theme))
                .onAppear {
                    if ProcessInfo.processInfo.arguments.contains("-gallery-bottom") {
                        scrollProxy.scrollTo(Self.bottomAnchorID, anchor: .bottom)
                    }
                    if ProcessInfo.processInfo.arguments.contains("-gallery-arch") {
                        scrollProxy.scrollTo(Self.archAnchorID, anchor: .top)
                    }
                    if ProcessInfo.processInfo.arguments.contains("-gallery-controls") {
                        scrollProxy.scrollTo(Self.controlsAnchorID, anchor: .top)
                    }
                }
            }
        }
        // M0 Task 12: the backdrop behind the stickers (the web's fixed
        // `#backdrop`, index.html:46; B §6.1) and — Pool only, over
        // everything like the web's `#caustics` at z-index 1000
        // (index.html:48; style.css:692-699) — the caustics sheet. The
        // ScrollView stays transparent so the backdrop shows behind it.
        .background(Backdrop(theme: theme))
        .overlay {
            if theme.id == .pool {
                Caustics()
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Component gallery")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(theme.onBg)
            Text("\(theme.id.rawValue) · M0 stickers")
                .font(.system(size: 13))
                .foregroundStyle(theme.onBg2)
        }
    }

    // MARK: - Sections

    /// §4.11's sizes: the same symbol from 12 to 64 px.
    private var iconSizesSection: some View {
        section("Icon sizes") {
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 84), spacing: 12)], spacing: 14
            ) {
                ForEach(Self.iconSizes, id: \.self) { size in
                    VStack(spacing: 6) {
                        StickerIcon("star.fill", size: size)
                        Text("\(Int(size))")
                            .font(.system(size: 10))
                            .foregroundStyle(theme.onBg2)
                    }
                }
            }
        }
    }

    /// Single-path holes (the gear's center, the 4.circle ring) and the
    /// cut-out layers painted in the outline color (B §4.2).
    private var holesSection: some View {
        section("Holes & cut-outs") {
            row {
                labeled("gear") { StickerIcon("gear", size: 44) }
                labeled("4.circle") { StickerIcon("4.circle.fill", size: 44) }
                labeled("xmark.circle") { StickerIcon("xmark.circle.fill", size: 44) }
                labeled("checkmark.circle") { StickerIcon("checkmark.circle.fill", size: 44) }
            }
        }
    }

    /// `glyph()` — flat, tight, no outline, taking the text color (B §4.8).
    private var glyphsSection: some View {
        section("Flat glyphs") {
            row {
                labeled("chevron.right") { glyph("chevron.right", 20) }
                labeled("xmark") { glyph("xmark", 16) }
                labeled("checkmark") { glyph("checkmark", 20) }
                labeled("plus") { glyph("plus", 20) }
            }
        }
    }

    /// The static tilt and its mirrored twin (B §4.6).
    private var tiltSection: some View {
        section("Tilt & mirror") {
            row {
                labeled("play −6°") { StickerIcon("play.fill", size: 33, tilt: -6) }
                labeled("play −6° mirrored") {
                    StickerIcon("play.fill", size: 33, tilt: -6, mirrored: true)
                }
                labeled("flag −6°") { StickerIcon("flag.2.crossed.fill", size: 40, tilt: -6) }
                labeled("bolt +6°") { StickerIcon("bolt.fill", size: 30, tilt: 6) }
            }
        }
    }

    /// `stickerText()` — whole, split per letter, the rounded numeral face,
    /// and the Seurat ellipsis substitution (B §4.3, §3.1).
    private var textSection: some View {
        section("Text stickers") {
            VStack(alignment: .leading, spacing: 16) {
                labeled("Play") { StickerText("Play") }
                labeled("Flags (split)") { StickerText("Flags", split: true) }
                labeled("42 (rounded)") { StickerText("42", useRoundedFont: true) }
                labeled("Hi… (ellipsis)") { StickerText("Hi…") }
                labeled("Hi there (space)") { StickerText("Hi there") }
            }
        }
    }

    /// The arched title family (M0 Task 11; B §5.2): a tab title, the same
    /// with spaces, a section title a size down, a seat title in seat 2's
    /// colors, the >15-character shrink, and the subtitle line. The tab and
    /// section titles are blue on every theme (`--p1b`/`--p1`) whatever the
    /// tab's color; only the seat title takes its seat's context triple.
    private var archedTitlesSection: some View {
        section("Arched titles") {
            VStack(alignment: .center, spacing: 18) {
                labeled("Flags — tab") {
                    ArchedTitle("Flags").frame(maxWidth: .infinity)
                }
                labeled("Start a Game — tab with spaces") {
                    ArchedTitle("Start a Game").frame(maxWidth: .infinity)
                }
                labeled("Puzzle Rush — section") {
                    ArchedTitle("Puzzle Rush", style: .section).frame(maxWidth: .infinity)
                }
                labeled("Seat 2 — seat 2 colors") {
                    ArchedTitle("Seat 2", style: .seat)
                        .golfPalette(.seat(2, in: theme))
                        .frame(maxWidth: .infinity)
                }
                labeled("A Very Long Table Name Here — over 15 chars") {
                    ArchedTitle("A Very Long Table Name Here").frame(maxWidth: .infinity)
                }
                labeled("Aces — with subtitle") {
                    ArchedTitle("Aces", subtitle: "Earn them all").frame(maxWidth: .infinity)
                }
            }
        }
        .id(Self.archAnchorID)
    }

    /// §4.10's table: where a sticker gets its `--fill` / `--stroke`.
    private var contextsSection: some View {
        section("§4.10 contexts") {
            row {
                labeled("default") { StickerIcon("star.fill", size: 30) }
                labeled("pale in strong") {
                    StickerIcon("star.fill", size: 30, fill: theme.c2, stroke: theme.c)
                }
                labeled("settings gear") {
                    StickerIcon("gear", size: 44, fill: theme.paper, stroke: theme.ink)
                }
                labeled("trophy") {
                    StickerIcon("star.fill", size: 30, fill: theme.p3, stroke: theme.paper)
                }
            }
        }
    }

    /// M0 Task 13's sticker buttons (B §5.3; DESIGN §8.6): the three variants
    /// and the `.btn` content table — plain, with a tilted icon, with a
    /// subtitle and badge, disabled — plus the stacked `.close-btn` and the
    /// `.icon-btn` gear. Every activation plays the `tap` haptic (DESIGN
    /// §11.5); the press scales are this gallery's interactive verification
    /// (B §4.12).
    private var controlsSection: some View {
        section("Sticker buttons") {
            row {
                labeled(".btn") { StickerButton("Accept") {} }
                labeled(".btn + tilted icon") {
                    StickerButton(btn: "Accept", systemImage: "bolt.fill", systemImageTilt: -6) {}
                }
            }
            row {
                labeled(".btn + subtitle + badge") {
                    StickerButton(btn: "Accept", subtitle: "Ranked", badge: "3") {}
                }
                labeled(".btn disabled") {
                    StickerButton(btn: "Accept", disabled: true) {}
                }
            }
            row {
                labeled(".close-btn Back") {
                    StickerButton(closeBtn: "Back", icon: "arrowshape.backward.fill") {}
                }
                labeled(".close-btn Refresh") {
                    StickerButton(closeBtn: "Refresh", icon: "arrow.clockwise", iconSize: 30) {}
                }
                labeled(".icon-btn gear") {
                    StickerButton(iconBtn: "gear", label: "Settings") {}
                }
            }
        }
        .id(Self.controlsAnchorID)
    }

    /// M0 Task 14's overlay triggers (DESIGN §14.15): the sheet and the toast,
    /// raised on demand so `SheetHost` and `ToastHost` — which draw above the
    /// gallery at the app root (DESIGN §5.3, §8.6) — can be verified against
    /// the web. The `-gallery-sheet` and `-gallery-toast` launch args raise the
    /// same two on launch (GolfApp wires them).
    private var overlaysSection: some View {
        section("Sheet & toast") {
            row {
                labeled("Present sheet") {
                    StickerButton("Present sheet") {
                        sheetPresenter?.present(ComponentGallery.demoSheet)
                    }
                }
                labeled("Raise toast") {
                    StickerButton("Raise toast") {
                        toastCenter?.show(ComponentGallery.demoToastMessage)
                    }
                }
            }
        }
    }

    // MARK: - Helpers

    /// A glyph: flat, tight, no outline, in the theme's text color — the
    /// `ink` look (B §4.8) with a theme-aware color rather than the system
    /// primary, so it reads on every theme.
    private func glyph(_ name: String, _ size: Double) -> some View {
        StickerIcon(name, size: size, sw: 0, flat: true, tight: true, fill: theme.onBg)
    }

    private func section<Content: View>(
        _ title: String, @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(theme.onBg)
            content()
        }
    }

    private func row<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .center, spacing: 20) { content() }
    }

    private func labeled<Content: View>(
        _ caption: String, @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(spacing: 6) {
            content()
            Text(caption)
                .font(.system(size: 10))
                .foregroundStyle(theme.onBg2)
        }
    }
}

// MARK: - Previews

#Preview("iPhone · golf") {
    ComponentGallery()
        .golfTheme(.golf)
        .frame(width: 393, height: 852)
}

#Preview("iPad · poker") {
    ComponentGallery()
        .golfTheme(.poker)
        .frame(width: 820, height: 1180)
}

#Preview("iPhone · reduce motion") {
    // This SDK exposes `accessibilityReduceMotion` as get-only; the
    // underscored key is the settable environment backing the public getter
    // reads (the same seam `IdleDriftModifier` gates on).
    ComponentGallery()
        .golfTheme(.golf)
        .environment(\._accessibilityReduceMotion, true)
        .frame(width: 393, height: 852)
}

// M0 Task 11 — the arched titles verified on every theme (DESIGN §14.15):
// the tab titles stay blue (`--p1b`/`--p1`) on each, only the seat title
// takes its seat's colors.

#Preview("iPhone · night") {
    ComponentGallery()
        .golfTheme(.night)
        .frame(width: 393, height: 852)
}

#Preview("iPhone · pool") {
    ComponentGallery()
        .golfTheme(.pool)
        .frame(width: 393, height: 852)
}

#Preview("iPhone · focus") {
    ComponentGallery()
        .golfTheme(.focus)
        .frame(width: 393, height: 852)
}
