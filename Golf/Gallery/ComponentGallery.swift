import GolfCore
import GolfDesign
import SwiftUI

/// M0 Task 10 — the component gallery (plan step 4): every sticker variant —
/// icon sizes across §4.11's range, compound holes and cut layers, flat
/// glyphs, tilt and mirror, text stickers and split numerals, and the §4.10
/// fill/stroke contexts — in the active theme, at phone and iPad widths.
///
/// This is the visual-verification surface (DESIGN §14.15): run it in the
/// simulator with `-theme <golf|poker|night|pool|focus>` (and optionally
/// `-reduce-motion`) and eyeball it against the web pages that use these
/// components. The stickers wear their real paint — rough edge, outline
/// under fill, hard shadow, idle drift — so what you see is what ships.
struct ComponentGallery: View {
    @Environment(\.theme) private var theme

    /// §4.11's icon sizes in use, a representative span of the 12–64 range.
    private static let iconSizes: [Double] = [12, 16, 20, 24, 30, 40, 44, 64]
    /// The bottom anchor the `-gallery-bottom` launch arg scrolls to — a
    /// verification affordance so a second screenshot can show the text and
    /// §4.10 sections together (DESIGN §14.15).
    private static let bottomAnchorID = "gallery-bottom"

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
                        contextsSection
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
                }
            }
        }
        .background(theme.bg)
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
