import CoreText
import Foundation
import GolfCore
import SwiftUI
import os

// The sticker-text run — view, letters, layout and the rough-glyph cache —
// is one cohesive unit (DESIGN §8.3); it runs long as a single file rather
// than be split across seams that would hide the layout.
// swiftlint:disable file_length

/// A sticker text run (B §4.3; DESIGN §8.3) — the `stickerText()`
/// equivalent (ui.js:306-316): letters drawn from Core Text outlines,
/// roughened at the rough-cut step for their on-screen size, each with the
/// hard shadow silhouette behind it, the centered outline painted under the
/// fill, and (when `split`) one sticker per character, each drifting on its
/// own seeded loop.
///
/// Paint order per letter (B §4.3): the black shadow copy (fill and outline,
/// at the theme's `--shadow-alpha`), moved by `shadowOffsetRem`; then the
/// outline — `strokeWidthRem` wide, centered, so half of it shows outside
/// the letter — painted UNDER the fill; then the fill on top. Later letters
/// paint over earlier ones, as the web's overlapping spans do.
///
/// The face is Seurat or SF Pro Rounded (`useRoundedFont`) at
/// `fontSizeRem · 10` design points (DESIGN §8.4); U+2026 is drawn from
/// SF Pro Rounded Bold wherever Seurat would draw it (web: style.css:15-28;
/// B §3.1). `CTFontCreatePathForGlyph` returns Y-up coordinates — the
/// transform flips Y into SwiftUI's Y-down space (DESIGN §8.3).
public struct StickerText: View {
    /// The text — one run, or one sticker per character when `split`.
    let text: String
    /// Whether each character is its own sticker (ui.js:307).
    let split: Bool
    /// The idle seed's base — what the text is, not where it is (B §4.7);
    /// nil takes the web's `"text::…"` shape (ui.js:309).
    let key: String?
    /// Whether the stickers drift (ui.js:313).
    let idle: Bool
    /// Reserved for source compatibility with the plan's signature — the
    /// roughened path needs a concrete Core Text face, so the face comes
    /// from `useRoundedFont`/`fontWeight`/`fontSizeRem` instead.
    let font: Font?
    /// The font size in rem (1 rem = 10 design px — style.css:142).
    let fontSizeRem: Double
    /// Whether the face is SF Pro Rounded rather than Seurat (B §3.2).
    let useRoundedFont: Bool
    /// The rounded face's weight — 700 (.bold) or 800 (.heavy), B §3.6.
    let fontWeight: Font.Weight
    /// The outline width in rem — `--sw`; half of it shows outside the
    /// letter (B §4.3; style.css:839).
    let strokeWidthRem: Double
    /// An explicit `--fill` override (B §4.10).
    let fillOverride: Color?
    /// An explicit `--stroke` override (B §4.10).
    let strokeOverride: Color?
    /// The hard shadow's offset in rem (B §4.5's hand-set variants).
    let shadowOffsetRem: CGSize
    /// Whether the letter carries the hard shadow (B §4.5).
    let hasShadow: Bool

    @Environment(\.theme) private var theme
    @Environment(\.palette) private var palette
    @Environment(\.unit) private var unit

    /// The process-wide roughened-glyph cache — immutable derived data
    /// (DESIGN §14.5).
    private static let glyphCache = RoughGlyphCache()

    /// Creates a sticker text run — the signature the plan pins, with the
    /// explicit face parameters Core Text needs.
    ///
    /// - Parameters:
    ///   - text: the text.
    ///   - split: whether each character is its own drifting sticker
    ///     (ui.js:307).
    ///   - key: the idle seed's base (B §4.7).
    ///   - idle: whether the stickers drift (ui.js:313).
    ///   - font: reserved — see the property comment.
    ///   - fontSizeRem: the font size in rem (default 2.4 — the default
    ///     `--sw` context's size, B §4.3).
    ///   - useRoundedFont: whether the face is SF Pro Rounded (B §3.2).
    ///   - fontWeight: the rounded face's weight (B §3.6).
    ///   - strokeWidthRem: the outline width in rem (B §4.3).
    ///   - fill: an explicit `--fill` override (B §4.10).
    ///   - strokeColor: an explicit `--stroke` override (B §4.10).
    ///   - shadowOffsetRem: the hard shadow's offset in rem (B §4.5).
    ///   - hasShadow: whether the letter carries the hard shadow.
    public init(
        _ text: String,
        split: Bool = false,
        key: String? = nil,
        idle: Bool = true,
        font: Font? = nil,
        fontSizeRem: Double = 2.4,
        useRoundedFont: Bool = false,
        fontWeight: Font.Weight = .bold,
        strokeWidthRem: Double = 0.6,
        fill: Color? = nil,
        strokeColor: Color? = nil,
        shadowOffsetRem: CGSize = CGSize(width: 0.3, height: 0.3),
        hasShadow: Bool = true
    ) {
        self.text = text
        self.split = split
        self.key = key
        self.idle = idle
        self.font = font
        self.fontSizeRem = fontSizeRem
        self.useRoundedFont = useRoundedFont
        self.fontWeight = fontWeight
        self.strokeWidthRem = strokeWidthRem
        self.fillOverride = fill
        self.strokeOverride = strokeColor
        self.shadowOffsetRem = shadowOffsetRem
        self.hasShadow = hasShadow
    }

    /// Creates a sticker text run — the plan's exact signature
    /// (Task 10's interface). The face parameters Core Text needs come from
    /// the defaults: Seurat at 2.4 rem, bold, with the given outline width
    /// and colors.
    ///
    /// - Parameters:
    ///   - text: the text.
    ///   - split: whether each character is its own drifting sticker.
    ///   - key: the idle seed's base (B §4.7).
    ///   - idle: whether the stickers drift (ui.js:313).
    ///   - font: reserved — see the property comment.
    ///   - strokeWidth: the outline width in rem (B §4.3's `--sw`).
    ///   - fill: the fill color.
    ///   - strokeColor: the outline color.
    public init(
        _ text: String,
        split: Bool = false,
        key: String? = nil,
        idle: Bool = true,
        font: Font,
        strokeWidth: Double,
        fill: Color,
        strokeColor: Color
    ) {
        self.init(
            text,
            split: split,
            key: key,
            idle: idle,
            font: font,
            fontSizeRem: 2.4,
            useRoundedFont: false,
            fontWeight: .bold,
            strokeWidthRem: strokeWidth,
            fill: fill,
            strokeColor: strokeColor
        )
    }

    /// The idle seed's base: the caller's key, or the web's
    /// `"text:${cls}:${split ? "" : text}"` with no class (ui.js:309).
    private var seedBase: String {
        key ?? "text::\(split ? "" : text)"
    }

    public var body: some View {
        let colors = StickerColors.resolve(
            fill: fillOverride, stroke: strokeOverride, theme: theme, palette: palette)
        let layout = StickerTextLayout(
            text: text,
            split: split,
            fontSizeRem: fontSizeRem,
            useRoundedFont: useRoundedFont,
            fontWeight: fontWeight,
            unit: unit,
            cache: Self.glyphCache
        )
        let outline = StrokeStyle(
            lineWidth: strokeWidthRem * 10 * unit, lineCap: .round, lineJoin: .round)
        let shadowOffset = CGSize(
            width: shadowOffsetRem.width * 10 * unit,
            height: shadowOffsetRem.height * 10 * unit
        )

        if split {
            // One sticker per character; later letters paint over earlier
            // ones, as the web's overlapping spans do (B §4.3), each on its
            // own seeded drift (ui.js:309-313).
            HStack(spacing: 0) {
                ForEach(Array(layout.letters.enumerated()), id: \.offset) { index, letter in
                    StickerLetterView(
                        roughPath: letter.roughPath,
                        penX: 0,
                        baselineY: layout.baselineY,
                        fontScale: layout.fontScale,
                        outline: outline,
                        fillColor: colors.fill,
                        strokeColor: colors.stroke,
                        shadowColor: hasShadow ? colors.shadow : nil,
                        shadowOffset: shadowOffset
                    )
                    .frame(
                        width: letter.advanceWidth, height: layout.height, alignment: .topLeading
                    )
                    .modifier(
                        IdleDriftModifier(
                            seed: "\(seedBase):\(index)", enabled: idle, scale: 1))
                }
            }
        } else {
            // The whole run is one sticker: one shadow per letter, one drift
            // for the run (ui.js:306-316).
            ZStack(alignment: .topLeading) {
                ForEach(Array(layout.letters.enumerated()), id: \.offset) { _, letter in
                    StickerLetterView(
                        roughPath: letter.roughPath,
                        penX: letter.penX,
                        baselineY: layout.baselineY,
                        fontScale: layout.fontScale,
                        outline: outline,
                        fillColor: colors.fill,
                        strokeColor: colors.stroke,
                        shadowColor: hasShadow ? colors.shadow : nil,
                        shadowOffset: shadowOffset
                    )
                }
            }
            .frame(width: layout.width, height: layout.height)
            .modifier(IdleDriftModifier(seed: "\(seedBase):0", enabled: idle, scale: 1))
        }
    }
}

// MARK: - The letter

/// One sticker letter: the shadow silhouette, the centered outline under the
/// fill (B §4.3). The path arrives in font units, Y-up with the pen at the
/// origin; the transform scales it to points, flips Y into SwiftUI's
/// Y-down space, and puts the pen on the baseline (DESIGN §8.3).
private struct StickerLetterView: View {
    /// The roughened outline, or nil for a glyph with no vector shape (a
    /// space) — it still advances the pen, it just draws nothing (B §4.3).
    let roughPath: CGPath?
    let penX: CGFloat
    let baselineY: CGFloat
    let fontScale: CGFloat
    let outline: StrokeStyle
    let fillColor: Color
    let strokeColor: Color
    let shadowColor: Color?
    let shadowOffset: CGSize

    @ViewBuilder
    var body: some View {
        if let roughPath {
            letterContent(roughPath)
        } else {
            // A space: advance without ink (the web's space span has no
            // outline either).
            Color.clear
        }
    }

    private func letterContent(_ roughPath: CGPath) -> some View {
        let transform = CGAffineTransform(scaleX: fontScale, y: -fontScale)
            .concatenating(CGAffineTransform(translationX: penX, y: baselineY))
        let path = Path { $0.addPath(Path(roughPath), transform: transform) }
        return ZStack(alignment: .topLeading) {
            // The shadow: the letter's silhouette — fill and outline, both
            // black at the theme's strength — moved by the offset (B §4.3).
            if let shadowColor {
                ZStack(alignment: .topLeading) {
                    path.stroke(shadowColor, style: outline)
                    path.fill(shadowColor)
                }
                .offset(shadowOffset)
            }
            // The letter: the centered outline painted UNDER the fill
            // (paint-order: stroke fill — B §4.3).
            path.stroke(strokeColor, style: outline)
            path.fill(fillColor)
        }
    }
}

// MARK: - The layout

/// One laid-out sticker letter: its roughened outline (font units, Y-up,
/// pen at the origin), its pen x and advance width in points.
///
/// `@unchecked Sendable` — DESIGN §14.3's proof obligation: `CGPath` is
/// immutable by Core Graphics' contract, and the struct adds nothing
/// mutable of its own.
private struct StickerLetter: @unchecked Sendable {
    /// Nil for a glyph with no vector shape (a space): it advances the pen
    /// but draws nothing.
    let roughPath: CGPath?
    let penX: CGFloat
    let advanceWidth: CGFloat
}

/// Lays a sticker text run out: the faces, the roughened glyph outlines,
/// and the positions — a `CTLine` for the whole run (kerning and all, the
/// web's single run), cumulative advances for `split` (the web's separate
/// spans never kern across each other).
///
/// The rough-cut step comes from `RoughEdge.cut` for the size on screen
/// (ui.js:192-195 — the computed font-size in CSS px, `--u` included), and
/// each glyph is roughened in font units at `unitsPerEm / cut`
/// (`RoughEdge.roughGlyphPath`, roughen.py:324). `CTFontCreatePathForGlyph`
/// returns Y-up coordinates scaled to the font's point size; the
/// `unitsPerEm / size` transform puts the outline in font units, which is
/// what the roughener and the cache key work in.
private struct StickerTextLayout {
    let letters: [StickerLetter]
    /// The run's width in points.
    let width: CGFloat
    /// The run's height in points — ascent plus descent.
    let height: CGFloat
    /// The baseline's y in points, from the run's top.
    let baselineY: CGFloat
    /// Font units → points at draw time.
    let fontScale: CGFloat

    // The run's whole layout — faces, kerning, per-glyph outlines and
    // advances — is computed in one pass, mirroring the web's single-pass
    // `stickerText()`; splitting it would scatter the geometry.
    // swiftlint:disable function_body_length
    init(
        text: String,
        split: Bool,
        fontSizeRem: Double,
        useRoundedFont: Bool,
        fontWeight: Font.Weight,
        unit: Double,
        cache: RoughGlyphCache
    ) {
        let fontSizePx = fontSizeRem * 10
        let fontSizePt = fontSizePx * unit
        let baseFace =
            useRoundedFont
            ? Typography.roundedCTFont(size: fontSizePx, weight: fontWeight)
            : Typography.seuratCTFont(size: fontSizePx)
        // Seurat's own U+2026 floats at mid-height (a Japanese face), so the
        // web draws that one character from SF Pro Rounded Bold
        // (style.css:15-28; B §3.1).
        let ellipsisFace = useRoundedFont ? nil : Typography.ellipsisCTFont(size: fontSizePx)
        let unitsPerEm = CGFloat(CTFontGetUnitsPerEm(baseFace))
        let cut = RoughEdge.cut(forFontSizePx: fontSizePx * unit, grainScale: 1)
        let perPx = Double(unitsPerEm) / Double(cut)
        // The path transform: CTFontCreatePathForGlyph scales to the font's
        // point size; this puts the outline back in font units.
        var toFontUnits = CGAffineTransform(
            scaleX: unitsPerEm / fontSizePx, y: unitsPerEm / fontSizePx)

        let characters = Array(text)
        var letters: [StickerLetter] = []
        var penX: CGFloat = 0

        // The whole run's positions come from a CTLine — kerning included,
        // the web's single run (ui.js:306-316). Split letters are separate
        // spans and never kern across each other (B §4.3).
        var line: CTLine?
        if !split {
            let attributed = NSMutableAttributedString()
            for character in characters {
                let face = Self.face(for: character, base: baseFace, ellipsis: ellipsisFace)
                attributed.append(
                    NSAttributedString(
                        string: String(character),
                        attributes: [
                            NSAttributedString.Key(kCTFontAttributeName as String): face
                        ]))
            }
            line = CTLineCreateWithAttributedString(attributed)
        }

        for (index, character) in characters.enumerated() {
            let face = Self.face(for: character, base: baseFace, ellipsis: ellipsisFace)
            let faceKey = Self.faceKey(
                for: character, useRoundedFont: useRoundedFont, fontWeight: fontWeight)
            guard let glyph = Self.glyph(for: character, in: face) else {
                // A character the face cannot draw: skip it, as the web's
                // notdef box would (and log — DESIGN §14.16).
                stickerLogger.debug("sticker text skipped a character the face lacks")
                continue
            }
            // A space (or any glyph with no vector outline) still advances
            // the pen: CTFontCreatePathForGlyph returns nil for it, but
            // dropping the letter would collapse "A B" to "AB" (B §4.3).
            let rough: CGPath?
            if let smooth = Self.fontUnitPath(forGlyph: glyph, in: face, transform: &toFontUnits) {
                rough = cache.roughGlyph(
                    faceKey: faceKey, scalar: character.unicodeScalars.first?.value ?? 0,
                    cut: cut, smoothPath: smooth, perPx: perPx)
            } else {
                rough = nil
            }

            var advance = CGSize.zero
            _ = CTFontGetAdvancesForGlyphs(face, .horizontal, [glyph], &advance, 1)
            let advanceWidth = advance.width / fontSizePx * fontSizePt

            // The whole run takes its positions from the CTLine (kerning
            // included); split letters accumulate advances — separate spans
            // never kern across each other (B §4.3).
            var letterPenX = penX
            if let line, !split {
                // UTF-16 index of this character within the run (BMP text:
                // the web's own indexing).
                let utf16Offset = characters.prefix(index).reduce(0) { $0 + $1.utf16.count }
                letterPenX = CGFloat(CTLineGetOffsetForStringIndex(line, utf16Offset, nil)) * unit
            }

            letters.append(
                StickerLetter(roughPath: rough, penX: letterPenX, advanceWidth: advanceWidth))
            penX += advanceWidth
        }

        let ascent = CGFloat(CTFontGetAscent(baseFace)) * unit
        let descent = CGFloat(CTFontGetDescent(baseFace)) * unit
        self.letters = letters
        baselineY = ascent
        height = ascent + descent
        if let line {
            var typographicAscent = CGFloat(0)
            var typographicDescent = CGFloat(0)
            var leading = CGFloat(0)
            width =
                CTLineGetTypographicBounds(
                    line, &typographicAscent, &typographicDescent, &leading) * unit
        } else {
            width = letters.reduce(0) { $0 + $1.advanceWidth }
        }
        fontScale = fontSizePt / unitsPerEm
    }
    // swiftlint:enable function_body_length

    /// The face for one character — the ellipsis face wherever Seurat would
    /// draw U+2026 (style.css:15-28).
    private static func face(for character: Character, base: CTFont, ellipsis: CTFont?) -> CTFont {
        if let ellipsis, character.unicodeScalars.first?.value == 0x2026 {
            return ellipsis
        }
        return base
    }

    /// The cache key's face identity — the same face shares one roughened
    /// outline (the ellipsis face IS rounded bold, B §3.1).
    private static func faceKey(
        for character: Character, useRoundedFont: Bool, fontWeight: Font.Weight
    ) -> String {
        if !useRoundedFont, character.unicodeScalars.first?.value == 0x2026 {
            return "rounded-bold"
        }
        return useRoundedFont ? "rounded-\(fontWeight)" : "seurat"
    }

    /// The character's glyph in the face, or nil when the face lacks it.
    /// Sticker text is BMP display text; a surrogate pair beyond BMP has
    /// no glyph in either face and is skipped.
    private static func glyph(for character: Character, in face: CTFont) -> CGGlyph? {
        let units = Array(character.utf16)
        guard !units.isEmpty else { return nil }
        var glyph: CGGlyph = 0
        let resolved = units.withUnsafeBufferPointer { buffer -> Bool in
            guard let baseAddress = buffer.baseAddress else { return false }
            return CTFontGetGlyphsForCharacters(face, baseAddress, &glyph, 1)
        }
        return resolved ? glyph : nil
    }

    /// The glyph's outline in font units, Y-up, pen at the origin.
    private static func fontUnitPath(
        forGlyph glyph: CGGlyph, in face: CTFont, transform: inout CGAffineTransform
    ) -> CGPath? {
        return withUnsafeMutablePointer(to: &transform) { pointer in
            CTFontCreatePathForGlyph(face, glyph, pointer)
        }
    }
}

// MARK: - The roughened-glyph cache

/// The roughened-glyph cache: a glyph's outline is roughened once per
/// (glyph, face, cut) — the web ships twelve rough-cut fonts and picks the
/// nearest step for the size; natively we roughen on demand and cache by
/// the same key (DESIGN §8.3), so repeated letters share one outline.
///
/// Thread safety — DESIGN §14.3's proof obligation for `@unchecked
/// Sendable`: the only mutable state is `storage`, and every access (read,
/// write, and the copy handed to callers) happens under `lock`. Stored
/// values are immutable `CGPath`s — Core Graphics guarantees a `CGPath` is
/// immutable — and `CGPath` is a value type copied on the way out. No
/// reader can observe a half-written entry, so the unchecked conformance is
/// sound.
final class RoughGlyphCache: @unchecked Sendable {
    private let lock = NSLock()
    private var storage: [String: CGPath] = [:]

    /// Creates an empty cache.
    init() {}

    /// The roughened outline for one glyph — roughening it on first use,
    /// at `perPx` units to a screen pixel (roughen.py:324).
    func roughGlyph(
        faceKey: String, scalar: UInt32, cut: Int, smoothPath: CGPath, perPx: Double
    ) -> CGPath {
        let key = "\(faceKey)#\(scalar)#\(cut)"
        lock.lock()
        defer { lock.unlock() }
        if let cached = storage[key] {
            return cached
        }
        let rough = RoughEdge.roughGlyphPath(smoothPath, perPx: perPx)
        storage[key] = rough
        return rough
    }
}
