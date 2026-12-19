import GolfCore
import SwiftUI

// M0 Task 7 — the environment seams (DESIGN §8.1–8.2). The theme is a
// preference (`@Environment(\.theme)`), the context triple is a value passed
// down (`.golfPalette(.seat(2))`), and the unit arrives at two scopes —
// pages (`min(1, W/402)`) and the table (`min(W/402, H/880, 1.5)`) — as a
// scale factor. Task 3 owns the names (`UnitKey`, `ThemeKey`); the SwiftUI
// environment values land here because `GolfCore` is Foundation-only
// (Unit.swift's header note).

/// The environment key carrying the active `Theme` (DESIGN §8.2).
public struct ThemeKey: EnvironmentKey {
    /// Original — the theme every install starts on and the one a locked
    /// saved theme draws as (ui.js:375-383; DESIGN §8.2).
    public static let defaultValue: Theme = .golf
}

/// The environment key carrying the active `Palette` — the `--c`/`--c2`/`--ct`
/// context triple a surface draws itself from (B §2.4; DESIGN §8.2).
public struct PaletteKey: EnvironmentKey {
    /// The default context triple on Original: `--c: var(--fw)`,
    /// `--c2: var(--fw3)`, `--ct: var(--fw-text)` (style.css:193-195).
    public static let defaultValue: Palette = .context(in: .golf)
}

/// The environment key carrying the scaling unit `--u` (B §1.1; DESIGN
/// §8.1). Pages inject `min(1, W/402)`; the table injects
/// `min(W/402, H/880, 1.5)` or the wide-table formula — `Unit` (GolfCore)
/// computes them, the environment carries the number.
public struct UnitKey: EnvironmentKey {
    /// Full scale — the design box at its 402 pt width, and every width
    /// above it (menus never scale up, style.css:141).
    public static let defaultValue: Double = 1.0
}

extension EnvironmentValues {
    /// The active theme — one property per CSS custom property (DESIGN §8.2).
    public var theme: Theme {
        get { self[ThemeKey.self] }
        set { self[ThemeKey.self] = newValue }
    }

    /// The active context palette — the `--c`/`--c2`/`--ct` triple of the
    /// surface the view draws inside (B §2.4; DESIGN §8.2).
    public var palette: Palette {
        get { self[PaletteKey.self] }
        set { self[PaletteKey.self] = newValue }
    }

    /// The scaling unit `--u` of the current scope (B §1.1; DESIGN §8.1).
    public var unit: Double {
        get { self[UnitKey.self] }
        set { self[UnitKey.self] = newValue }
    }
}

extension View {
    /// Sets the active theme for this subtree (DESIGN §8.2).
    ///
    /// - Parameter theme: the theme to wear.
    /// - Returns: a view wearing `theme`.
    public func golfTheme(_ theme: Theme) -> some View {
        environment(\.theme, theme)
    }

    /// Sets the active context palette for this subtree — the scoping the
    /// web does with `.c-fw`, `.c-p1`…`.c-s7`, `.c-passplay` classes
    /// (B §2.4; DESIGN §8.2).
    ///
    /// - Parameter palette: the context triple to wear.
    /// - Returns: a view wearing `palette`.
    public func golfPalette(_ palette: Palette) -> some View {
        environment(\.palette, palette)
    }

    /// Sets the scaling unit for this subtree (DESIGN §8.1).
    ///
    /// - Parameter unit: the `--u` scale factor `Unit` computed.
    /// - Returns: a view scaled by `unit`.
    public func golfUnit(_ unit: Double) -> some View {
        environment(\.unit, unit)
    }
}
