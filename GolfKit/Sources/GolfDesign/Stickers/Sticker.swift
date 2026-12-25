import CoreGraphics
import Foundation
import GolfCore
import SwiftUI
import os

/// M0 Task 10 — the sticker family's shared machinery (DESIGN §8.3, B §4):
/// the icon registry, the roughened-icon cache (`roughLayers`, ui.js:218-230),
/// the §4.2 geometry table, §4.10 color resolution, and the `Sticker` paint
/// frame. Colors live only in `GolfDesign` (§8.2); metrics via `Unit` (§14.9).

/// The sticker family's logger — one category for every sticker file (§14.17).
let stickerLogger = Logger(subsystem: "dev.sleptsov.golf", category: "Stickers")

// MARK: - The icon registry

/// One layer of an icon's path data — icons.json's `l` entries, or a
/// single-path symbol's `d` (B §4.2).
public struct IconLayer: Sendable {
    /// Whether this layer is a cut-out: painted in the stroke color on top
    /// of the body, so the detail reads as the outline showing through
    /// (B §4.2).
    public let isCut: Bool
    /// The smooth path data — the absolute M L H V C Z subset
    /// `IconPath` parses (gen_icons.py validates it at sync time).
    public let pathData: String
}

/// One icon's data — an icons.json entry (B §9.1).
public struct IconData: Sendable {
    /// The symbol's bounds, `b: [x, y, w, h]`, in glyph units.
    public let bounds: CGRect
    /// The layers in draw order: a single-path symbol carries one body
    /// layer, a layered symbol its body and cut layers (B §4.2).
    public let layers: [IconLayer]
}

/// The icon registry: the 158 SF Symbols `tools/ios/gen_icons.py` generates
/// from the web's `web/icons.js` (B §9.1), loaded once from `icons.json` in
/// this module's bundle.
///
/// This is an immutable resource table, not a service (DESIGN §14.5): the
/// static `let` loads it exactly once, thread-safely, and every reader sees
/// the same immutable value — the pattern `FontRegistration` uses.
public enum IconRegistry: Sendable {
    private static let icons: [String: IconData] = load()

    /// Every icon name, sorted.
    public static var allNames: [String] {
        icons.keys.sorted()
    }

    /// One icon's data, or nil for an unknown name — the web draws nothing
    /// for those (ui.js:233).
    public static func data(for name: String) -> IconData? {
        icons[name]
    }

    private static func load() -> [String: IconData] {
        guard let url = Bundle.module.url(forResource: "icons", withExtension: "json") else {
            stickerLogger.error("icons.json missing from the GolfDesign bundle")
            return [:]
        }
        do {
            let data = try Data(contentsOf: url)
            let raw = try JSONDecoder().decode([String: RawIcon].self, from: data)
            return raw.reduce(into: [:]) { result, entry in
                if let iconData = entry.value.iconData {
                    result[entry.key] = iconData
                } else {
                    stickerLogger.error("icon \"\(entry.key, privacy: .private)\" failed to decode")
                }
            }
        } catch {
            stickerLogger.error("icons.json could not be loaded: \(error.localizedDescription)")
            return [:]
        }
    }
}

/// icons.json's raw entry shape: `b` bounds, a single `d`, or layered `l`
/// (`[[cut, "d"], …]`).
private struct RawIcon: Decodable {
    let b: [Double]
    let d: String?
    let l: [RawLayer]?

    /// The decoded icon data, or nil when the entry is malformed.
    var iconData: IconData? {
        guard b.count == 4 else { return nil }
        let bounds = CGRect(x: b[0], y: b[1], width: b[2], height: b[3])
        if let d {
            return IconData(bounds: bounds, layers: [IconLayer(isCut: false, pathData: d)])
        }
        guard let l else { return nil }
        let layers = l.map { IconLayer(isCut: $0.cut != 0, pathData: $0.d) }
        guard !layers.isEmpty else { return nil }
        return IconData(bounds: bounds, layers: layers)
    }

    /// One `l` entry: `[cut, "d"]` — cut 0 is a body layer, non-zero a
    /// cut-out (B §4.2). Internal inside the private `RawIcon`, so it
    /// never leaves this file.
    struct RawLayer: Decodable {
        let cut: Double
        let d: String

        init(from decoder: Decoder) throws {
            var container = try decoder.unkeyedContainer()
            cut = try container.decode(Double.self)
            d = try container.decode(String.self)
        }
    }
}

// MARK: - The roughened-icon cache

/// One roughened layer of an icon — `roughLayers`' output (ui.js:220-229):
/// the layer's cut flag and its roughened path, in glyph units.
///
/// `@unchecked Sendable` — DESIGN §14.3's proof obligation: `CGPath` is
/// immutable by Core Graphics' contract (every mutation goes through
/// `CGMutablePath`), and an immutable value is safe to share across
/// isolation boundaries; the struct adds nothing mutable of its own.
public struct RoughIconLayer: @unchecked Sendable {
    /// Whether this layer is a cut-out (B §4.2).
    public let isCut: Bool
    /// The roughened path, in glyph units — the icon's own coordinate space.
    public let path: CGPath
}

/// The roughened-icon cache (ui.js:218-230): "An icon's layers, roughened
/// for drawing at `size` (the size rounded to the half pixel: near
/// enough)." An icon is roughened once per name and size, when first drawn,
/// and every sticker of that name at that size shares the result — the
/// noise is deterministic, so two identical stickers are identical (B §4.4).
///
/// Thread safety — DESIGN §14.3's proof obligation for `@unchecked
/// Sendable`: the only mutable state is `storage`, and every access (read,
/// write, and the copy handed to callers) happens under `lock`. Stored
/// values are immutable once inserted: `RoughIconLayer` wraps a `CGPath`,
/// which Core Graphics guarantees immutable, and arrays are value types
/// copied on the way out. No reader can observe a half-written entry, so
/// the unchecked conformance is sound.
public final class RoughPathCache: @unchecked Sendable {
    private let lock = NSLock()
    private var storage: [String: [RoughIconLayer]] = [:]

    /// Creates an empty cache. The sticker family keeps one process-wide
    /// (immutable derived data, like `IconRegistry`); tests create their own.
    public init() {}

    /// The roughened layers for `name` at `size`, roughened for the size
    /// rounded to the half pixel (`at = floor(size · 2 + 0.5) / 2`,
    /// ui.js:219), or nil for an unknown icon.
    ///
    /// Every layer is roughened, cut-outs included (ui.js:224; B §4.4). A
    /// path the roughener cannot walk — an unknown command, which
    /// gen_icons.py excludes at sync time — falls back to the smooth path,
    /// the web's own fallback (ui.js:146), logged.
    public func layers(name: String, size: Double) -> [RoughIconLayer]? {
        let at = (size * 2 + 0.5).rounded(.down) / 2
        let key = "\(name)@\(at)"
        lock.lock()
        defer { lock.unlock() }
        if let cached = storage[key] {
            return cached
        }
        guard let iconData = IconRegistry.data(for: name) else { return nil }
        let perPx = 100 / at
        let roughened = iconData.layers.map { layer in
            RoughIconLayer(isCut: layer.isCut, path: roughenedPath(layer.pathData, perPx: perPx))
        }
        storage[key] = roughened
        return roughened
    }

    /// One layer roughened at `perPx` units to a screen pixel (ui.js:222),
    /// falling back to the smooth path when the roughener cannot walk it
    /// (ui.js:146 — the web draws unknown-command icons smooth).
    private func roughenedPath(_ pathData: String, perPx: Double) -> CGPath {
        let rough = RoughEdge.roughContours(pathData, perPx: perPx)
        if !Self.pathIsEmpty(rough) {
            return rough
        }
        stickerLogger.debug("icon path needs the smooth fallback (ui.js:146)")
        return IconPath.parse(pathData) ?? CGMutablePath()
    }

    /// Whether a path carries no elements at all.
    private static func pathIsEmpty(_ path: CGPath) -> Bool {
        var empty = true
        path.applyWithBlock { _ in empty = false }
        return empty
    }
}

// MARK: - The §4.2 geometry

/// An icon sticker's geometry — B §4.2's formula table, exactly as
/// `icon()`/`glyph()` compute it (ui.js:231-249), with the web's own
/// rounding: viewBox and path stroke-width at 1 decimal, rem sizes and
/// margins at 3 — the values a browser renders (ui.js:238-243's `toFixed`).
public struct StickerIconGeometry: Sendable, Equatable {
    /// Design px per glyph unit — `size / 100` (ui.js:234).
    public let scale: Double
    /// The visible outline thickness in design px — `sw ?? (size >= 40 ? 4
    /// : 3)` (ui.js:235).
    public let stroke: Double
    /// Glyph units of room around the bounds — `stroke / scale + 1`
    /// (ui.js:236).
    public let pad: Double
    /// The SVG viewBox, glyph units, 1 decimal — `(x−pad) (y−pad) (w+2·pad)
    /// (h+2·pad)` (ui.js:243).
    public let viewBox: CGRect
    /// The SVG's rendered size, rem, 3 decimals (ui.js:238-239).
    public let svgSizeRem: CGSize
    /// The negative vertical margin, rem, 3 decimals (ui.js:239).
    public let marginVerticalRem: Double
    /// The negative horizontal margin, rem, 3 decimals — `tight` hugs the
    /// glyph, otherwise one glyph unit of pad stays outside it (ui.js:239).
    public let marginHorizontalRem: Double
    /// The path's stroke-width in glyph units, 1 decimal — `(stroke · 2) /
    /// scale`: a centered stroke that shows `stroke` px outside the glyph
    /// on every side (ui.js:237; B §4.2).
    public let pathStrokeWidth: Double
    /// The glyph's own size in design px — `w · scale` × `h · scale`.
    public let glyphSizePx: CGSize
    /// The layout box after the negative margins, rem: exactly the glyph
    /// height, and the glyph width plus `2 · stroke` — or exactly the glyph
    /// width when `tight` (B §4.2).
    public let layoutBoxRem: CGSize

    /// Computes the geometry for `name` at `size` design px.
    ///
    /// - Parameters:
    ///   - name: the icon's name.
    ///   - size: the SF Symbol's font size in Figma px (ui.js:231).
    ///   - sw: an explicit outline thickness, design px; nil takes the
    ///     size-based default (4 at ≥ 40, else 3 — ui.js:235).
    ///   - tight: whether the horizontal margin hugs the glyph (`glyph()`
    ///     passes it — ui.js:253).
    /// - Returns: nil for an unknown icon name — there are no bounds to
    ///   compute from (ui.js:233).
    public init?(name: String, size: Double, sw: Double? = nil, tight: Bool = false) {
        guard let bounds = IconRegistry.data(for: name)?.bounds else { return nil }
        let scale = size / 100
        let stroke = sw ?? (size >= 40 ? 4 : 3)
        let pad = stroke / scale + 1
        let width = bounds.width
        let height = bounds.height
        self.scale = scale
        self.stroke = stroke
        self.pad = pad
        viewBox = CGRect(
            x: roundedToTenths(bounds.minX - pad),
            y: roundedToTenths(bounds.minY - pad),
            width: roundedToTenths(width + pad * 2),
            height: roundedToTenths(height + pad * 2)
        )
        svgSizeRem = CGSize(
            width: roundedToThousandths((width + pad * 2) * scale / 10),
            height: roundedToThousandths((height + pad * 2) * scale / 10)
        )
        marginVerticalRem = roundedToThousandths(-(pad * scale / 10))
        marginHorizontalRem = roundedToThousandths(-((tight ? pad : 1) * scale / 10))
        pathStrokeWidth = roundedToTenths((stroke * 2) / scale)
        glyphSizePx = CGSize(width: width * scale, height: height * scale)
        layoutBoxRem = CGSize(
            width: (width * scale + (tight ? 0 : stroke * 2)) / 10,
            height: height * scale / 10
        )
    }
}

/// JS `toFixed(1)` (ui.js:238, 243) — one decimal.
private func roundedToTenths(_ value: Double) -> Double {
    (value * 10).rounded() / 10
}

/// JS `toFixed(3)` — the `rem` helper's three decimals (ui.js:238).
private func roundedToThousandths(_ value: Double) -> Double {
    (value * 1000).rounded() / 1000
}

// MARK: - Colors

/// The sticker's colors (B §4.10): `--fill` falls back to the context's
/// `--c`, `--stroke` to the theme's paper. Surfaces that set their own
/// `--fill`/`--stroke` — a pale fill in a strong outline, B §4.10's table —
/// pass them as overrides. The hard shadow is black at the theme's strength
/// (`--shadow-alpha`: 25% Golf/Pool, 45% Poker/Night, 60% Focus — B §4.5).
public struct StickerColors: Sendable {
    /// The body fill — `--fill` ?? `--c` (B §4.10).
    public let fill: Color
    /// The outline and the cut-outs — `--stroke` ?? `--paper` (B §4.10).
    public let stroke: Color
    /// The hard shadow silhouette: black at the theme's alpha (B §4.5).
    public let shadow: Color

    /// Resolves the sticker's colors from the environment's theme and
    /// palette, with optional explicit overrides.
    ///
    /// - Parameters:
    ///   - fill: an explicit `--fill` override, if the caller sets one.
    ///   - stroke: an explicit `--stroke` override, if the caller sets one.
    ///   - theme: the active theme (shadow strength, paper).
    ///   - palette: the active context triple (`--c`).
    /// - Returns: the resolved sticker colors.
    public static func resolve(
        fill: Color?,
        stroke: Color?,
        theme: Theme,
        palette: Palette
    ) -> StickerColors {
        StickerColors(
            fill: fill ?? palette.c,
            stroke: stroke ?? theme.paper,
            shadow: Color.black.opacity(theme.shadowAlpha)
        )
    }
}

// MARK: - The shared paint frame

/// The sticker's shared paint frame (B §4.2, §4.6, §4.7; DESIGN §8.3): the
/// idle drift on the inside, the static tilt and mirror on the outside —
/// the two "never fight" because the tilt lives on the transform and the
/// drift on the independent offset/rotation (style.css:864-865). Each
/// sticker draws its own hard-shadow silhouette and body inside this frame;
/// the shadow offset the tilt calls for is `shadowOffsetRem` (B §4.5).
public struct Sticker: ViewModifier {
    /// The static tilt, degrees — nil until the caller sets one (B §4.6).
    let tilt: Double?
    /// Whether the sticker is horizontally flipped — a mirrored twin
    /// (B §4.6).
    let mirrored: Bool
    /// The idle drift's seed — what the sticker is, not where it is
    /// (B §4.7).
    let seed: String
    /// How many stickers with the same seed came before this one
    /// (ui.js:34-39).
    let nth: Int
    /// Whether this sticker drifts at all (`idle: false` — ui.js:240).
    let idle: Bool

    /// Creates the paint frame.
    ///
    /// - Parameters:
    ///   - tilt: the static tilt, degrees (B §4.6's default is −6).
    ///   - mirrored: whether this is a mirrored twin (B §4.6).
    ///   - seed: the idle seed (B §4.7).
    ///   - nth: the duplicate-seed counter (ui.js:34-39).
    ///   - idle: whether the sticker drifts.
    public init(
        tilt: Double? = nil, mirrored: Bool = false, seed: String, nth: Int = 0, idle: Bool = true
    ) {
        self.tilt = tilt
        self.mirrored = mirrored
        self.seed = seed
        self.nth = nth
        self.idle = idle
    }

    /// The tilt the wrapper applies — a mirrored twin tilts the other way
    /// (style.css:886-888) — and the same compensated angle feeds the
    /// shadow (ui.js:301).
    public var effectiveTilt: Double {
        mirrored ? -(tilt ?? 0) : (tilt ?? 0)
    }

    /// The hard-shadow offset in rem for this sticker's tilt and mirror
    /// (B §4.5) — the silhouette is painted at it, counter-rotated so the
    /// shadow still falls down-right on screen.
    public var shadowOffsetRem: CGSize {
        StickerShadow.offset(degrees: effectiveTilt, mirrored: mirrored)
    }

    public func body(content: Content) -> some View {
        content
            .modifier(IdleDriftModifier(seed: seed, nth: nth, enabled: idle, scale: 1))
            .modifier(StaticTiltFrame(degrees: effectiveTilt, mirrored: mirrored))
    }
}

/// The static tilt frame (B §4.6): `.tilt` rotates, `.tilt.mirror` rotates
/// the other way and flips horizontally (style.css:882-888). Without a tilt
/// and without a mirror this is the identity — the transforms cost nothing
/// at render time and keep one code path for every sticker.
private struct StaticTiltFrame: ViewModifier {
    let degrees: Double
    let mirrored: Bool

    func body(content: Content) -> some View {
        content
            .scaleEffect(x: mirrored ? -1 : 1, y: 1)
            .rotationEffect(.degrees(degrees))
    }
}
