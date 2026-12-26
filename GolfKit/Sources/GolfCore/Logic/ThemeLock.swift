/// The five themes and their flag lock — the port of `THEMES`,
/// `FLAG_LOCKED.theme` and `flagUnlocked` (ui.js:375-399; B §8.1).
///
/// Since 1.5.0 every theme but Original is locked until its flag is earned;
/// Focus included — it is no longer a debug server's theme. A saved theme
/// whose flag is not earned draws as Original while Settings still names it
/// (DESIGN §8.2; the saved preference is left as it is, ui.js:436-439).
///
/// `ThemeID` is the key half of the theme system; the token half — `Theme`
/// with one property per CSS custom property — lands in `GolfDesign` in M0
/// Task 7 and resolves from a `ThemeID` via `Theme.resolve`.
public enum ThemeID: String, Codable, Sendable, CaseIterable {
    /// The original sticker look; the default, never locked. `data-theme` is
    /// removed for it (B §8.1).
    case golf
    /// The dark room around the table. Earned by `Let's go gambling!`.
    case poker
    /// Night golf. Earned by `Just one more game`.
    case night
    /// The course moved into a swimming pool. Earned by `Adult swim`.
    case pool
    /// One dark gray on black; fewer icons. Earned by `Black out!`.
    case focus
}

/// The theme list's display metadata and its flag lock (ui.js:375-399).
public enum ThemeLock: Sendable {
    /// `FLAG_LOCKED.theme` — the themes a flag holds back until it is earned
    /// (the flags themselves live in the server's flags.py; the device keeps
    /// what it last heard unlocked). // web: ui.js:392
    private static let lockedThemes: Set<ThemeID> = [.poker, .pool, .focus, .night]

    /// The theme's label in the theme sheet and Settings — the web's
    /// `THEMES[i][1]`, in display order.
    ///
    /// - Parameter id: the theme.
    /// - Returns: the label ("Original", "Poker", "Night Golf", "Pool",
    ///   "Focus").
    ///
    /// web: ui.js:375-380 (THEMES)
    public static func displayName(_ id: ThemeID) -> String {
        switch id {
        case .golf: "Original"
        case .poker: "Poker"
        case .night: "Night Golf"
        case .pool: "Pool"
        case .focus: "Focus"
        }
    }

    /// The theme's `theme-color` meta value — the web's `THEMES[i][2]`.
    ///
    /// - Parameter id: the theme.
    /// - Returns: the hex color string, exactly as the web declares it
    ///   ("#c4efab", "#021b14", "#0f2018", "#a8ecea", "#000000").
    ///
    /// web: ui.js:375-380 (THEMES)
    public static func themeColorHex(_ id: ThemeID) -> String {
        switch id {
        case .golf: "#c4efab"
        case .poker: "#021b14"
        case .night: "#0f2018"
        case .pool: "#a8ecea"
        case .focus: "#000000"
        }
    }

    /// Whether a flag holds the theme back until it is earned.
    ///
    /// - Parameter id: the theme.
    /// - Returns: `true` for every theme but Original.
    ///
    /// web: ui.js:392 (FLAG_LOCKED.theme)
    public static func isLocked(_ id: ThemeID) -> Bool {
        lockedThemes.contains(id)
    }

    /// The web's `flagUnlocked("theme", id)`: unlocked when nothing holds the
    /// theme back, or the device has earned the flag that does. `earnedThemes`
    /// is what the device last heard unlocked — the web's `myFlags.themes`,
    /// kept in `localStorage["golf-flags"]` so an earned theme shows from the
    /// first page on (B §8.1).
    ///
    /// - Parameters:
    ///   - id: the theme.
    ///   - earnedThemes: the theme ids the device has earned flags for.
    /// - Returns: whether the theme may be used.
    ///
    /// web: ui.js:398 (flagUnlocked)
    public static func isUnlocked(_ id: ThemeID, earnedThemes: [String]) -> Bool {
        !isLocked(id) || earnedThemes.contains(id.rawValue)
    }

    /// The theme to draw for a saved choice. A saved theme whose flag is not
    /// earned draws as Original while Settings still names it (DESIGN §8.2;
    /// ui.js:436-439 leaves the saved preference itself alone). A debug
    /// server counts every flag as earned (A §25), so its saved choice always
    /// draws.
    ///
    /// - Parameters:
    ///   - id: the saved theme choice.
    ///   - earnedThemes: the theme ids the device has earned flags for.
    ///   - isDebugServer: whether the client is talking to a debug server.
    /// - Returns: the theme id to render.
    ///
    /// web: ui.js:436-439 (applyPrefs: a locked saved theme falls back to
    ///   THEMES[0], the saved preference untouched); DESIGN §8.2
    public static func effectiveTheme(
        _ id: ThemeID,
        earnedThemes: [String],
        isDebugServer: Bool
    ) -> ThemeID {
        if isDebugServer {
            return id
        }
        return isUnlocked(id, earnedThemes: earnedThemes) ? id : .golf
    }
}
