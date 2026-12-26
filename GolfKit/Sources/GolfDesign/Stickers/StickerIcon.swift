import CoreGraphics
import GolfCore
import SwiftUI
import os

/// An icon sticker (B §4.2; DESIGN §8.3) — the `icon()`/`tilted()`/
/// `glyph()` equivalents (ui.js:231-254, 298-303): the symbol's paths drawn
/// from `icons.json`, roughened for their size, with the fill, the centered
/// outline painted under it, the cut-out layers on top, the hard shadow
/// silhouette, the static tilt and mirror, and the idle drift.
///
/// Draw order (B §4.2): shadow, body stroke under body fill (nonzero
/// winding — the web SVG's default — so compound holes like the gear's
/// center stay hollow), then the cut layers in the stroke color. The
/// geometry — box, margins, stroke width — is `StickerIconGeometry`,
/// B §4.2's formula table.
public struct StickerIcon: View {
    /// The symbol's name — an icons.json key.
    let name: String
    /// The SF Symbol's font size in Figma px (ui.js:231).
    let size: Double
    /// An explicit outline thickness, design px; nil takes the size-based
    /// default (4 at ≥ 40, else 3 — ui.js:235).
    let sw: Double?
    /// Whether the path stays smooth — `glyph()` passes it (ui.js:253).
    let flat: Bool
    /// Whether the sticker takes the surrounding text color (`.ico.ink`,
    /// B §4.8) — `glyph()` passes it.
    let ink: Bool
    /// Whether the horizontal margin hugs the glyph (ui.js:239).
    let tight: Bool
    /// Whether the sticker drifts (ui.js:240).
    let idle: Bool
    /// The idle seed override — what the sticker is, not where it is
    /// (B §4.7); nil takes `"name@size"`.
    let idleSeed: String?
    /// How many stickers with the same seed came before this one
    /// (ui.js:34-39).
    let idleNth: Int
    /// The static tilt, degrees (B §4.6); nil until set.
    let tilt: Double?
    /// Whether this is a mirrored twin (B §4.6).
    let mirrored: Bool
    /// An explicit `--fill` override (B §4.10).
    let fillOverride: Color?
    /// An explicit `--stroke` override (B §4.10).
    let strokeOverride: Color?

    @Environment(\.theme) private var theme
    @Environment(\.palette) private var palette
    @Environment(\.unit) private var unit

    /// Creates an icon sticker.
    ///
    /// - Parameters:
    ///   - name: the symbol's name — an icons.json key; an unknown name logs
    ///     and draws nothing (ui.js:233).
    ///   - size: the SF Symbol's font size in Figma px (ui.js:231).
    ///   - sw: an explicit outline thickness, design px; nil takes the
    ///     size-based default (4 at ≥ 40, else 3 — ui.js:235).
    ///   - flat: whether the path stays smooth — `glyph()` passes it
    ///     (ui.js:253); flat stickers also drop the shadow (style.css:806).
    ///   - ink: whether the sticker takes the surrounding text color
    ///     (`.ico.ink`, B §4.8).
    ///   - tight: whether the horizontal margin hugs the glyph (ui.js:239).
    ///   - idle: whether the sticker drifts (ui.js:240).
    ///   - idleSeed: the idle seed override (B §4.7).
    ///   - idleNth: the duplicate-seed counter (ui.js:34-39).
    ///   - tilt: the static tilt, degrees — `tilted()`'s default is −6
    ///     (ui.js:299; B §4.6).
    ///   - mirrored: whether this is a mirrored twin (B §4.6).
    ///   - fill: an explicit `--fill` override (B §4.10).
    ///   - stroke: an explicit `--stroke` override (B §4.10).
    public init(
        _ name: String,
        size: Double = 24,
        sw: Double? = nil,
        flat: Bool = false,
        ink: Bool = false,
        tight: Bool = false,
        idle: Bool = true,
        idleSeed: String? = nil,
        idleNth: Int = 0,
        tilt: Double? = nil,
        mirrored: Bool = false,
        fill: Color? = nil,
        stroke: Color? = nil
    ) {
        self.name = name
        self.size = size
        self.sw = sw
        self.flat = flat
        self.ink = ink
        self.tight = tight
        self.idle = idle
        self.idleSeed = idleSeed
        self.idleNth = idleNth
        self.tilt = tilt
        self.mirrored = mirrored
        self.fillOverride = fill
        self.strokeOverride = stroke
        if IconRegistry.data(for: name) == nil {
            // The web returns "" for an unknown name (ui.js:233); this logs
            // and draws nothing instead of failing.
            stickerLogger.error("unknown icon \"\(name, privacy: .private)\"")
        }
    }

    /// The idle seed: the caller's key, or `"name@size"` (ui.js:245).
    private var driftSeed: String {
        idleSeed ?? "\(name)@\(size)"
    }

    public var body: some View {
        let geometry = StickerIconGeometry(name: name, size: size, sw: sw, tight: tight)
        let iconData = IconRegistry.data(for: name)
        if let geometry, let iconData {
            StickerIconBody(
                geometry: geometry,
                iconData: iconData,
                name: name,
                size: size,
                flat: flat,
                ink: ink,
                tight: tight,
                fillOverride: fillOverride,
                colors: StickerColors.resolve(
                    fill: fillOverride, stroke: strokeOverride, theme: theme, palette: palette),
                unit: unit,
                sticker: Sticker(
                    tilt: tilt, mirrored: mirrored, seed: driftSeed, nth: idleNth, idle: idle))
        } else {
            // Unknown name: nothing to draw (ui.js:233). The init logged it.
            EmptyView()
        }
    }
}

// MARK: - The body

/// The icon's drawn body — separated from `StickerIcon` so the view stays
/// within the lint budgets (DESIGN §14.6): the layer resolution and the
/// Canvas that paints shadow, body and cuts in B §4.2's order.
private struct StickerIconBody: View {
    let geometry: StickerIconGeometry
    let iconData: IconData
    let name: String
    let size: Double
    let flat: Bool
    let ink: Bool
    let tight: Bool
    let fillOverride: Color?
    let colors: StickerColors
    let unit: Double
    let sticker: Sticker

    /// The process-wide roughened-path cache — immutable derived data, like
    /// `IconRegistry` (DESIGN §14.5).
    private static let roughCache = RoughPathCache()

    var body: some View {
        let layers = resolvedLayers()
        let glyphScale = CGFloat(geometry.scale * unit)
        let bounds = iconData.bounds
        // The glyph sits at the frame's left edge plus the stroke's left
        // overhang (tight hugs the glyph — B §4.2), and fills the frame's
        // height exactly.
        let glyphOffsetX = tight ? 0 : geometry.stroke * unit
        // The Canvas clips to its own frame, but the web's <svg> overflows
        // (overflow: visible) and its negative margins shrink the layout box
        // without clipping (B §4.2): the centered outline shows `stroke` px
        // outside the glyph and the hard shadow reaches down-right. Give the
        // Canvas a bleed that covers both, draw inside it, then pin the layout
        // back to the intended box — without clipping the overflow.
        let shadowReach = Unit.rem(
            max(sticker.shadowOffsetRem.width, sticker.shadowOffsetRem.height), unit: unit)
        let bleed = geometry.stroke * unit + shadowReach + Unit.rem(0.2, unit: unit)
        let layoutWidth = Unit.rem(geometry.layoutBoxRem.width, unit: unit)
        let layoutHeight = Unit.rem(geometry.layoutBoxRem.height, unit: unit)
        // Symbol space → frame points: scale, then shift the bounds' origin
        // onto the glyph's spot (CGAffineTransform is row-vector: the
        // receiver applies first). The bleed shifts everything right/down so
        // the stroke overhang and shadow stay inside the Canvas.
        let transform = CGAffineTransform(scaleX: glyphScale, y: glyphScale)
            .concatenating(
                CGAffineTransform(
                    translationX: bleed + glyphOffsetX - bounds.minX * glyphScale,
                    y: bleed - bounds.minY * glyphScale
                ))
        // The shadow's transform carries the hard offset on top of the
        // glyph transform — zero blur, down-right on screen (B §4.5).
        let shadowTransform = transform.concatenating(
            CGAffineTransform(
                translationX: Unit.rem(sticker.shadowOffsetRem.width, unit: unit),
                y: Unit.rem(sticker.shadowOffsetRem.height, unit: unit)
            ))
        // The outline: a centered stroke of the path's width, round joins
        // and caps (B §4.2; style.css:787-805).
        let outline = StrokeStyle(
            lineWidth: geometry.pathStrokeWidth * glyphScale, lineCap: .round, lineJoin: .round)
        // The shadow: fill+outline silhouette, zero blur (B §4.2 step 1).
        // Flat stickers drop it (style.css:806), and so does a zero stroke.
        let hasShadow = !flat && geometry.stroke != 0
        // Ink stickers take the surrounding text color and drop the stroke
        // (B §4.8); the caller's fill override wins when it sets one.
        let inkColor = fillOverride ?? Color.primary

        return Canvas { context, _ in
            // The shadow is the whole <svg> silhouette (the CSS drop-shadow
            // lands on the element), so every layer contributes: cut layers
            // fill only (their web path carries no stroke), body layers
            // stroke+fill.
            if hasShadow {
                for layer in layers {
                    context.transform = shadowTransform
                    if layer.isCut {
                        if !ink {
                            context.fill(Path(layer.path), with: .color(colors.shadow))
                        }
                    } else {
                        context.stroke(
                            Path(layer.path), with: .color(colors.shadow), style: outline)
                        context.fill(Path(layer.path), with: .color(colors.shadow))
                    }
                }
            }
            // The body, in array order exactly as ui.js:248 emits it (B §4.2:
            // the layers draw in `data.l` order). A cut layer — the crossed
            // flag's knockout separator — paints BETWEEN the body layers it
            // separates, so the front flag lands on top of the separator
            // instead of being buried under it. Centered stroke under the fill
            // (paint-order: stroke fill); the fill uses the default nonzero
            // winding so compound holes stay hollow while overlapping cut bars
            // stay solid.
            for layer in layers {
                context.transform = transform
                if layer.isCut {
                    context.fill(Path(layer.path), with: .color(ink ? inkColor : colors.stroke))
                } else {
                    if !ink {
                        context.stroke(
                            Path(layer.path), with: .color(colors.stroke), style: outline)
                    }
                    context.fill(Path(layer.path), with: .color(ink ? inkColor : colors.fill))
                }
            }
        }
        .frame(width: layoutWidth + bleed * 2, height: layoutHeight + bleed * 2)
        .frame(width: layoutWidth, height: layoutHeight)
        .modifier(sticker)
    }

    /// The layers to draw: roughened for the size (the cache, ui.js:220-230)
    /// or smooth (`flat` — ui.js:247). A path `IconPath` cannot parse is
    /// logged and dropped — the web draws unknown-command icons smooth
    /// (ui.js:146), but gen_icons.py validates every path at sync time, so
    /// this never fires for shipped icons.
    private func resolvedLayers() -> [RoughIconLayer] {
        if flat {
            return iconData.layers.compactMap { layer in
                guard let path = IconPath.parse(layer.pathData) else {
                    stickerLogger.error("icon \"\(name, privacy: .private)\" path failed to parse")
                    return nil
                }
                return RoughIconLayer(isCut: layer.isCut, path: path)
            }
        }
        return Self.roughCache.layers(name: name, size: size) ?? []
    }
}
