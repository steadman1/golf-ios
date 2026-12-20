import Foundation
import GolfCore
import Testing

// M0 Task 11 contract: `ArcTextLayout` — the `arcText()` layout (ui.js:323-338;
// B §4.8, §5.2) and the long-title font-size rule (tabs.js:40-41; B §5.2).
//
// The layout is pinned against `Fixtures/logic/arc-text.json` — the web's own
// `arcText` output captured by capture_logic.mjs at WEB_COMMIT (DESIGN §15.2):
// every letter of every captured title carries the fixture's translateY (em)
// and rotate (deg); spaces carry no transform. The fixture rounds translateY
// to 3 decimals and rotate to 2 (`toFixed`), so the tolerances are half a
// unit of the last written digit: 5e-4 and 5e-3.
//
// The font-size rule is pinned at the spec's worked values (B §5.2: "16
// characters 3.54rem, 24 characters 2.36rem") plus the clamp (tabs.js:41:
// `Math.max(1.8, …)`).

/// The fixture's rounding: `translateY` carries 3 decimals (`.toFixed(3)`,
/// ui.js:331), `rotate` carries 2 (`.toFixed(2)`, ui.js:331) — half a unit of
/// the last written digit is the tightest comparison the fixture allows.
private let translateYTolerance = 5e-4
private let rotateTolerance = 5e-3

/// `arcText(text)` letter-for-letter against the web's own capture
/// (ui.js:323-338): same characters in the same order, spaces untransformed,
/// every letter on the fixture's position of the radius-30 em arch.
@Test func testArcTextMatchesFixtures() throws {
    let fixture = try Fixtures.arcText()
    let titles = ["Flags", "Play", "Watch", "Aces", "Start a Game", "Puzzle Rush"]
    #expect(fixture.count == titles.count, "the fixture carries exactly the six titles")

    for title in titles {
        let expected = try #require(fixture[title], "\(title) should be captured")
        let glyphs = ArcTextLayout.glyphs(for: title)
        #expect(glyphs.count == expected.count, "\(title): one glyph per character")
        let characters = Array(title)
        for (index, glyph) in glyphs.enumerated() {
            let at = "\(title)[\(index)]"
            #expect(glyph.character == characters[index], "\(at): the character itself")
            #expect(glyph.isSpace == expected[index].space, "\(at): the space flag")
            if expected[index].space {
                // A space takes a position but carries no transform
                // (style.css:7318-7320; B §4.8).
                #expect(glyph.translateYEm == 0, "\(at): a space carries no translateY")
                #expect(glyph.rotationDegrees == 0, "\(at): a space carries no rotate")
            } else {
                let fixtureTranslateY = try #require(expected[index].translateY)
                let fixtureRotate = try #require(expected[index].rotate)
                #expect(
                    abs(glyph.translateYEm - fixtureTranslateY) <= translateYTolerance,
                    "\(at): translateY \(glyph.translateYEm) vs fixture \(fixtureTranslateY)")
                #expect(
                    abs(glyph.rotationDegrees - fixtureRotate) <= rotateTolerance,
                    "\(at): rotate \(glyph.rotationDegrees) vs fixture \(fixtureRotate)")
            }
        }
    }
}

/// The arch's constants — the web's own numbers (ui.js:327-328, 331).
@Test func testArcConstantsMatchTheWeb() {
    #expect(ArcTextLayout.radiusEm == 30)
    #expect(ArcTextLayout.stepEm == 0.58)
    #expect(ArcTextLayout.spaceWidthEm == 0.3)
    #expect(ArcTextLayout.degreesPerRadianWeb == 57.2958)
}

/// The long-title rule (tabs.js:40-41; B §5.2): a title of 15 characters or
/// fewer keeps the 3.6 rem base; longer titles shrink by
/// `max(1.8, 34 / (length · 0.6))`, rounded to 2 decimals like the web's
/// `toFixed(2)` — the spec's worked values are 3.54 rem at 16 characters and
/// 2.36 rem at 24, and the 1.8 rem clamp bites at 32.
@Test func testLongTitleFontSizeScalesDown() {
    #expect(ArcTextLayout.titleFontSizeRem(for: "Flags") == 3.6)
    // Exactly at the boundary: 15 characters keeps the base, 16 shrinks.
    let fifteen = String(repeating: "a", count: 15)
    let sixteen = String(repeating: "a", count: 16)
    #expect(ArcTextLayout.titleFontSizeRem(for: fifteen) == 3.6)
    #expect(ArcTextLayout.titleFontSizeRem(for: sixteen) == 3.54)
    let twentyFour = String(repeating: "a", count: 24)
    #expect(ArcTextLayout.titleFontSizeRem(for: twentyFour) == 2.36)
    // The clamp: 34 / (32 · 0.6) = 1.77… < 1.8, so very long titles hold at
    // the floor instead of shrinking forever.
    let thirtyTwo = String(repeating: "a", count: 32)
    #expect(ArcTextLayout.titleFontSizeRem(for: thirtyTwo) == 1.8)
    let forty = String(repeating: "a", count: 40)
    #expect(ArcTextLayout.titleFontSizeRem(for: forty) == 1.8)
}
