import Foundation

// M0 Task 11 — the arched title's letter layout: `arcText()` (ui.js:323-338)
// and the long-title font-size rule (tabs.js:40-41). Pure logic in `GolfCore`
// (DESIGN §5.1, §6.1): no SwiftUI, no view — `ArchedTitle` in `GolfDesign`
// (Task 11) consumes these numbers to set the letters on the arch.
//
// The arch (B §4.8, §5.2): every title sits on the same big circle of radius
// 30 em, letters counted at 0.58 em each — "every title sits on the same big
// circle, so a long one bends more than a short one" (ui.js:326). Letter i of
// n is at x = (i - (n-1)/2) · 0.58 em, lowered by x² / (2·30) em and rotated
// by (x / 30) · 57.2958 degrees about the middle of its foot; a space is
// 0.3 em wide and takes a position but carries no transform.

/// One letter of an arched title — its place on the arch (B §4.8; ui.js:323-338).
///
/// `translateYEm` is the letter's drop below the arch's crown, in em of the
/// title's font size; `rotationDegrees` is the outward lean about the middle
/// of the letter's foot (CSS `transform-origin: 50% 100%`, style.css:7314-7317).
/// A space carries neither (style.css:7318-7320; B §4.8) — it only takes its
/// `spaceWidthEm` of room.
public struct ArcGlyph: Sendable, Equatable {
    /// The character itself.
    public var character: Character
    /// Whether this glyph is a space — no transform, `spaceWidthEm` wide
    /// (style.css:7318-7320; B §4.8).
    public var isSpace: Bool
    /// The letter's drop below the crown, in em: x² / (2 · radius), where x is
    /// the letter's offset from the middle in em (ui.js:331; B §5.2).
    public var translateYEm: Double
    /// The letter's lean in degrees: (x / radius) · 57.2958, about the middle
    /// of its foot (ui.js:331; style.css:7314-7317).
    public var rotationDegrees: Double

    /// Creates one glyph of an arched title.
    ///
    /// - Parameters:
    ///   - character: the character itself.
    ///   - isSpace: whether the glyph is a space (no transform).
    ///   - translateYEm: the drop below the crown, in em.
    ///   - rotationDegrees: the lean about the foot's middle, in degrees.
    public init(
        character: Character, isSpace: Bool, translateYEm: Double, rotationDegrees: Double
    ) {
        self.character = character
        self.isSpace = isSpace
        self.translateYEm = translateYEm
        self.rotationDegrees = rotationDegrees
    }
}

/// The arched title's layout — the `arcText()` equivalent (ui.js:323-338) and
/// the long-title font-size rule (tabs.js:40-41), as pure functions.
///
/// Parity is pinned by `ArcTextLayoutTests` against
/// `Fixtures/logic/arc-text.json` — the web's own `arcText` output captured at
/// `WEB_COMMIT` (DESIGN §15.2).
public enum ArcTextLayout: Sendable {
    // MARK: - The arch's constants

    /// The circle every title sits on, in em — "every title sits on the same
    /// big circle, so a long one bends more than a short one".
    /// // web: ui.js:327 (radius)
    public static let radiusEm: Double = 30

    /// A letter's rough width along the arch, in em — the step between two
    /// neighbouring letters' offsets from the middle. // web: ui.js:328 (step)
    public static let stepEm: Double = 0.58

    /// A space's width, in em — it takes a position but carries no transform.
    /// // web: style.css:7318-7320 (.arc-ch.space)
    public static let spaceWidthEm: Double = 0.3

    /// The web's degrees-per-radian factor in the rotate term — the literal
    /// 57.2958 the web multiplies by, not `180/π` (ui.js:331).
    public static let degreesPerRadianWeb: Double = 57.2958

    /// The base tab-title font size, in rem — `.tab-title`'s `font: 700
    /// 3.6rem/1.1 var(--round)`. // web: style.css:7297-7298
    public static let baseTitleFontSizeRem: Double = 3.6

    /// The length at which a title starts to shrink, in characters — "more
    /// than 15 characters" (tabs.js:40; B §5.2).
    public static let longTitleLength: Int = 15

    /// The shrink numerator: `34 / (length · 0.6)` rem. // web: tabs.js:41
    public static let longTitleNumerator: Double = 34

    /// The shrink denominator's per-character factor: `length · 0.6`.
    /// // web: tabs.js:41
    public static let longTitleDenominatorFactor: Double = 0.6

    /// The shrink floor, in rem — `Math.max(1.8, …)` (tabs.js:41).
    public static let longTitleFloorRem: Double = 1.8

    // MARK: - The layout

    /// The title's letters set on the arch — `arcText(text)`'s layout
    /// (ui.js:323-338): letter i of n at x = (i - (n-1)/2) · step em, lowered
    /// by x² / (2 · radius) em, rotated by (x / radius) · 57.2958 degrees.
    /// Spaces take a position but carry no transform (B §4.8).
    ///
    /// - Parameter text: the title.
    /// - Returns: one glyph per character, in order.
    public static func glyphs(for text: String) -> [ArcGlyph] {
        let characters = Array(text)
        let middle = (Double(characters.count) - 1) / 2
        return characters.enumerated().map { index, character in
            let x = (Double(index) - middle) * stepEm
            guard character != " " else {
                // A space takes its position but carries no transform
                // (ui.js:332-333; style.css:7318-7320).
                return ArcGlyph(
                    character: character, isSpace: true, translateYEm: 0, rotationDegrees: 0)
            }
            let translateY = (x * x) / (2 * radiusEm)
            let rotation = (x / radiusEm) * degreesPerRadianWeb
            return ArcGlyph(
                character: character, isSpace: false, translateYEm: translateY,
                rotationDegrees: rotation)
        }
    }

    // MARK: - The long-title font size

    /// The title's font size in rem — the `.tab-title` base of 3.6 rem, or,
    /// for a title longer than 15 characters, `max(1.8, 34 / (length · 0.6))`
    /// rounded to 2 decimals so its arch still fits the screen (tabs.js:40-41;
    /// B §5.2: "16 characters 3.54rem, 24 characters 2.36rem").
    ///
    /// - Parameter text: the title.
    /// - Returns: the font size in rem.
    public static func titleFontSizeRem(for text: String) -> Double {
        let length = text.count
        guard length > longTitleLength else { return baseTitleFontSizeRem }
        let scaled = longTitleNumerator / (Double(length) * longTitleDenominatorFactor)
        let floored = max(longTitleFloorRem, scaled)
        // The web writes the size with `toFixed(2)` (tabs.js:41) — the same
        // two decimals, rounded half away from zero like the other display
        // roundings in the port (Sticker.swift's rem helper).
        return (floored * 100).rounded() / 100
    }
}
