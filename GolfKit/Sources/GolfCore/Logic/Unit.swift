import Foundation

#if canImport(CoreGraphics)
    import CoreGraphics
#endif

/// The scaling unit `--u`, ported from the web's three CSS definitions
/// (B §1.1, DESIGN §8.1): "CSS px per Figma px". One rem is ten units
/// (style.css:142, `font-size: calc(var(--u) * 10)`), so `Unit.rem(1.6)`
/// reads like the CSS it replaces.
///
/// **This is the one place the scaling constants live** (DESIGN §14.9: one
/// source for every number — no raw point literals for sizes or spacing
/// outside `Unit`). Every later module asks `Unit` for metrics instead of
/// restating them.
///
/// `GolfCore` is Foundation + CoreGraphics only (DESIGN §5.1, §6.1), so the
/// SwiftUI environment value that carries a `Unit` through the view tree —
/// `UnitKey`, an `EnvironmentKey` over this type — cannot live here; it lands
/// in `GolfDesign` beside `ThemeKey` (M0 Task 7).
public enum Unit: Sendable {
    // MARK: - Scaling constants

    /// The menu design box width in px: `100vw / 402`. // web: style.css:141
    public static let pageDesignWidth: Double = 402

    /// Menus never scale up — `min(1px, ...)`. // web: style.css:141
    public static let pageCap: Double = 1

    /// The table design box width in px: `100vw / 402`. // web: style.css:201
    public static let tableDesignWidth: Double = 402

    /// The table design box height in px: `100dvh / 880`. // web: style.css:201
    public static let tableDesignHeight: Double = 880

    /// The table may grow at most this far: the third term of the `min`.
    /// // web: style.css:201
    public static let tableCap: Double = 1.5

    /// The wide-table layout is chosen by the screen's width alone, at this
    /// width and above — `@media (min-width: 760px)`. // web: style.css:6274
    public static let wideTableWidthThreshold: Double = 760

    /// The wide table's design box width: `100vw / 620`. // web: style.css:6282
    public static let wideTableDesignWidth: Double = 620

    /// The wide table's design box height: `100dvh / 860` (the action bar
    /// stands at the table's side, so the table fills more height).
    /// // web: style.css:6282
    public static let wideTableDesignHeight: Double = 860

    /// The wide table's growth cap. // web: style.css:6282
    public static let wideTableCap: Double = 1.6

    /// Points per rem: `calc(var(--u) * 10)`. // web: style.css:142
    public static let remFactor: Double = 10

    // MARK: - The three `--u` definitions

    /// The menu (non-table) unit: `min(1, W / 402)` — menus never scale up;
    /// below 402 pt wide everything shrinks in proportion to the width.
    /// Menus do not look at the height; a tall page scrolls.
    ///
    /// - Parameter width: the screen width in points (safe areas included;
    ///   B §1.2 — the web page uses `viewport-fit=cover`).
    /// - Returns: CSS px per Figma px.
    ///
    /// web: style.css:141 (--u)
    public static func page(width: CGFloat) -> Double {
        min(pageCap, Double(width) / pageDesignWidth)
    }

    /// The table unit, phone layout: `min(W / 402, H / 880, 1.5)`. The table
    /// fits its 402 × 880 design box inside the viewport in both dimensions
    /// and may grow to 1.5×; it never scrolls.
    ///
    /// - Parameters:
    ///   - width: the screen width in points.
    ///   - height: the screen height in points (native: the full screen
    ///     height — no browser bars; B §1.2).
    /// - Returns: CSS px per Figma px.
    ///
    /// web: style.css:201 (--u)
    public static func table(width: CGFloat, height: CGFloat) -> Double {
        min(Double(width) / tableDesignWidth, Double(height) / tableDesignHeight, tableCap)
    }

    /// The table unit, wide layout: `min(W / 620, H / 860, 1.6)` when the
    /// screen is at least 760 pt wide — a tablet or a phone on its side gets
    /// it by width alone, whatever the pointer (B §1.1). Below the threshold
    /// the phone-table formula applies instead.
    ///
    /// - Parameters:
    ///   - width: the screen width in points.
    ///   - height: the screen height in points.
    /// - Returns: CSS px per Figma px.
    ///
    /// web: style.css:6282 (--u)
    public static func wideTable(width: CGFloat, height: CGFloat) -> Double {
        guard Double(width) >= wideTableWidthThreshold else {
            return table(width: width, height: height)
        }
        return min(
            Double(width) / wideTableDesignWidth,
            Double(height) / wideTableDesignHeight,
            wideTableCap
        )
    }

    // MARK: - Conversions

    /// A value in rem, in points: `10 · value · unit` (B §1.2:
    /// `points(x rem) = x * 10 * unit`). With the default `unit: 1` this is
    /// the un-scaled web value — `Unit.rem(1.5) == 15`.
    ///
    /// - Parameters:
    ///   - value: the value in rem, as written in the CSS.
    ///   - unit: the current `--u` for the context (`page`, `table` or
    ///     `wideTable`).
    /// - Returns: the size in points.
    ///
    /// web: style.css:142 (font-size: calc(var(--u) * 10))
    public static func rem(_ value: Double, unit: Double = 1) -> CGFloat {
        CGFloat(remFactor * value * unit)
    }

    /// A value in Figma design px, in points: `value · unit` (B §1.2:
    /// `points(p Figma px) = p * unit`).
    ///
    /// - Parameters:
    ///   - value: the value in Figma px.
    ///   - unit: the current `--u` for the context.
    /// - Returns: the size in points.
    public static func px(_ value: Double, unit: Double) -> CGFloat {
        CGFloat(value * unit)
    }
}
