import GolfCore
import Testing

/// M0 Task 3: `ThemeID` and `ThemeLock` — the theme list and its flag lock,
/// ported from `THEMES`, `FLAG_LOCKED.theme` and `flagUnlocked` (ui.js:375-399;
/// B §8.1). A saved theme whose flag is not earned draws as Original while
/// Settings still names it (DESIGN §8.2); a debug server counts every flag
/// as earned (A §25).

/// The five themes, in the web's display order (ui.js:375-380), with their
/// labels and `theme-color` values.
@Test func testThemeMetadata() {
    #expect(ThemeID.allCases == [.golf, .poker, .night, .pool, .focus])

    #expect(ThemeLock.displayName(.golf) == "Original")
    #expect(ThemeLock.displayName(.poker) == "Poker")
    #expect(ThemeLock.displayName(.night) == "Night Golf")
    #expect(ThemeLock.displayName(.pool) == "Pool")
    #expect(ThemeLock.displayName(.focus) == "Focus")

    #expect(ThemeLock.themeColorHex(.golf) == "#c4efab")
    #expect(ThemeLock.themeColorHex(.poker) == "#021b14")
    #expect(ThemeLock.themeColorHex(.night) == "#0f2018")
    #expect(ThemeLock.themeColorHex(.pool) == "#a8ecea")
    #expect(ThemeLock.themeColorHex(.focus) == "#000000")
}

/// The lock itself: since 1.5.0 every theme but Original is locked until its
/// flag is earned — `FLAG_LOCKED.theme` is `["poker", "pool", "focus",
/// "night"]` (ui.js:392). Focus included: it is no longer a debug server's
/// theme (B §8.1).
@Test func testLocks() {
    #expect(ThemeLock.isLocked(.golf) == false)
    #expect(ThemeLock.isLocked(.poker) == true)
    #expect(ThemeLock.isLocked(.night) == true)
    #expect(ThemeLock.isLocked(.pool) == true)
    #expect(ThemeLock.isLocked(.focus) == true)

    // flagUnlocked("theme", id): unlocked when nothing holds it back, or the
    // device has earned it (ui.js:398).
    #expect(ThemeLock.isUnlocked(.golf, earnedThemes: []) == true)
    #expect(ThemeLock.isUnlocked(.poker, earnedThemes: []) == false)
    #expect(ThemeLock.isUnlocked(.poker, earnedThemes: ["poker"]) == true)

    // A locked saved theme draws as Original; a debug server earns everything.
    #expect(ThemeLock.effectiveTheme(.poker, earnedThemes: [], isDebugServer: false) == .golf)
    #expect(
        ThemeLock.effectiveTheme(.poker, earnedThemes: ["poker"], isDebugServer: false) == .poker
    )
    #expect(ThemeLock.effectiveTheme(.poker, earnedThemes: [], isDebugServer: true) == .poker)
}
