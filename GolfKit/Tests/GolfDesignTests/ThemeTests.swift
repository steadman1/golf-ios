import GolfCore
import GolfDesign
import SwiftUI
import Testing

/// M0 Task 7 contract: `Theme` is one property per CSS custom property, the
/// five static themes transcribe the web's token tables exactly, and
/// `Color.mix` reproduces CSS `color-mix(in srgb, …)` (B §2, DESIGN §8.2).
///
/// Every expectation here is computed independently from
/// `Fixtures/logic/tokens.json` — the capture of the real `:root` blocks at
/// `WEB_COMMIT` (Task 4) — so a dropped token, a mistyped hex or a drifting
/// `color-mix` fails a test instead of surfacing in a gallery review. The
/// test-side CSS resolver (`TokenFixtureSupport`) is a second implementation
/// of the same grammar; the two agreeing is the parity proof.
///
/// Tolerance: sRGB display rounding — one 8-bit step plus a hair
/// (`1/255 + 1e-4`), the room B §2.1 grants ("a browser may differ by 1 in
/// a channel").

/// One 8-bit sRGB step plus a hair — the comparison tolerance for every
/// color assertion (B §2.1's rounding note).
private let colorTolerance = 1.0 / 255.0 + 1e-4

/// Resolves a SwiftUI `Color` to its sRGB components the same way every
/// theme test does: `Color.resolve(in:)`'s `.red`/`.green`/`.blue` are sRGB
/// (non-linear) — the space CSS `color-mix(in srgb, …)` works in — while
/// `.linearRed` & co. are linear.
private func resolve(_ color: Color) -> Color.Resolved {
    color.resolve(in: EnvironmentValues())
}

/// Fails unless `color` resolves within `colorTolerance` of `expected` on
/// every channel.
private func expectColorMatches(
    _ color: Color,
    _ expected: ResolvedRGBA,
    message: String
) {
    let actual = resolve(color)
    #expect(abs(Double(actual.red) - expected.red) <= colorTolerance, "\(message): red")
    #expect(abs(Double(actual.green) - expected.green) <= colorTolerance, "\(message): green")
    #expect(abs(Double(actual.blue) - expected.blue) <= colorTolerance, "\(message): blue")
    #expect(abs(Double(actual.opacity) - expected.alpha) <= colorTolerance, "\(message): alpha")
}

/// Fails unless `color` resolves within `colorTolerance` of the `#hex`
/// literal `hex` on every channel.
private func expectColorMatchesHex(
    _ color: Color,
    _ hex: String,
    message: String
) {
    let expected = resolve(Color(srgbHex: hex))
    let actual = resolve(color)
    #expect(
        abs(Double(actual.red) - Double(expected.red)) <= colorTolerance
            && abs(Double(actual.green) - Double(expected.green)) <= colorTolerance
            && abs(Double(actual.blue) - Double(expected.blue)) <= colorTolerance
            && abs(Double(actual.opacity) - Double(expected.opacity)) <= colorTolerance,
        "\(message): \(hex)"
    )
}

/// The `blur(3px)` radius as whole pixels (B §2.8), or nil when the value
/// is not a `blur(<n>px)`.
private func blurRadiusPx(_ value: String) -> Int? {
    guard value.hasPrefix("blur("), value.hasSuffix("px)") else { return nil }
    return Int(value.dropFirst(5).dropLast(3))
}

// MARK: - Token names

/// The declared CSS token set of every `Theme` equals the exact unique set
/// of token names in `tokens.json` for that theme — no token dropped in
/// transcription, none invented (DESIGN §14.10–11; the plan's Review Focus
/// item 2). The five theme-scoped tokens (`--felt`, `--gold` on Poker;
/// `--f-edge`, `--f-fill`, `--f-text` on Focus) appear only where the web
/// declares them.
@Test func testThemeExposesExactlyTheCssTokenNames() throws {
    let tokens = try TokenFixtureLocator.loadTokens()
    for id in ThemeID.allCases {
        let theme = Theme.resolve(id)
        let captured = Set(try #require(tokens[id.rawValue]).map(\.name))
        let declared = theme.cssTokenNames
        #expect(
            declared == captured,
            """
            \(id.rawValue): missing \(captured.subtracting(declared).sorted()), \
            invented \(declared.subtracting(captured).sorted())
            """
        )
    }
}

// MARK: - Token values

/// Every literal effective value in `tokens.json` — `#hex`, `rgb()`,
/// `var()` aliases and `color-mix(in srgb, …)` — equals the corresponding
/// `Theme` property on all five themes, resolved through
/// `Color.resolve(in:)`; `shadowAlpha` and `scrimBlur` carry the same
/// numbers, and the non-color descriptors match the capture verbatim.
@Test func testLiteralTokenValuesMatchStyleCss() throws {
    let tokens = try TokenFixtureLocator.loadTokens()
    for id in ThemeID.allCases {
        let theme = Theme.resolve(id)
        let effective = TokenFixtureLocator.effectiveValues(try #require(tokens[id.rawValue]))

        for (name, value) in effective {
            if CSSTokenResolver.isColor(value) {
                let expected = try CSSTokenResolver.resolve(value, in: effective)
                let actual = try #require(
                    theme.color(forCSSToken: name),
                    "\(id.rawValue) \(name): a color token exposes no color"
                )
                expectColorMatches(actual, expected, message: "\(id.rawValue) \(name)")
            } else {
                #expect(
                    theme.color(forCSSToken: name) == nil,
                    "\(id.rawValue) \(name): a non-color token must not expose a color"
                )
            }
        }

        // The numeric and descriptor tokens (B §2.8).
        let shadowAlpha = try #require(Double(effective["--shadow-alpha"] ?? ""))
        #expect(theme.shadowAlpha == shadowAlpha, "\(id.rawValue) --shadow-alpha")
        let scrimBlur = try #require(effective["--scrim-blur"])
        let scrimBlurPx = try #require(blurRadiusPx(scrimBlur))
        #expect(theme.scrimBlur == scrimBlurPx, "\(id.rawValue) --scrim-blur")
        for (token, property) in [
            ("--u", theme.u),
            ("--text", theme.text),
            ("--round", theme.round),
            ("--spring", theme.spring),
            ("--glide", theme.glide),
            ("--home-bar", theme.homeBar),
        ] {
            let expectedValue = try #require(effective[token])
            #expect(property == expectedValue, "\(id.rawValue) \(token)")
        }
    }

    // The three shadow strengths the sticker shadow reads (B §4.5): Golf and
    // Pool 25%, Poker and Night 45%, Focus 60%.
    #expect(Theme.golf.shadowAlpha == 0.25)
    #expect(Theme.pool.shadowAlpha == 0.25)
    #expect(Theme.poker.shadowAlpha == 0.45)
    #expect(Theme.night.shadowAlpha == 0.45)
    #expect(Theme.focus.shadowAlpha == 0.6)
    for theme in [Theme.golf, Theme.poker, Theme.night, Theme.pool, Theme.focus] {
        #expect(theme.scrimBlur == 3)
    }
}

// MARK: - color-mix

/// `Color.mix` reproduces CSS `color-mix(in srgb, A p%, B)`: per-channel
/// sRGB interpolation with CSS Color 5 premultiplied alpha (B §2.5), and
/// the derived colors B §2.5's table pins come out exactly.
@Test func testColorMixMatchesCss() {
    // A 50/50 mix of pure red and white is (1.0, 0.5, 0.5, 1.0) in sRGB.
    // (SwiftUI's `.red` is the system red, not pure red — the mix is pinned
    // against a true `#ff0000`.)
    let pureRed = Color(srgbHex: "#ff0000")
    let halfRedWhite = resolve(Color.mix(pureRed, .white, 0.5))
    #expect(abs(Double(halfRedWhite.red) - 1.0) <= colorTolerance)
    #expect(abs(Double(halfRedWhite.green) - 0.5) <= colorTolerance)
    #expect(abs(Double(halfRedWhite.blue) - 0.5) <= colorTolerance)
    #expect(abs(Double(halfRedWhite.opacity) - 1.0) <= colorTolerance)

    // Endpoints: `color-mix(in srgb, A 0%, B)` is B; `A 100%` is A.
    let first = Color(srgbHex: "#53aaef")
    let second = Color(srgbHex: "#c8f8f8")
    expectColorMatches(
        Color.mix(first, second, 0),
        ResolvedRGBA(red: 0xc8 / 255.0, green: 0xf8 / 255.0, blue: 0xf8 / 255.0, alpha: 1),
        message: "mix(a, b, 0) == b"
    )
    expectColorMatches(
        Color.mix(first, second, 1),
        ResolvedRGBA(red: 0x53 / 255.0, green: 0xaa / 255.0, blue: 0xef / 255.0, alpha: 1),
        message: "mix(a, b, 1) == a"
    )

    // Premultiplied alpha (B §2.5, style.css:3348): mixing a color 14% into
    // `transparent` is that color at 14% alpha — the drop-target wash.
    let transparent = Color(srgbRed: 0, green: 0, blue: 0, alpha: 0)
    let wash = resolve(Color.mix(first, transparent, 0.14))
    let firstResolved = resolve(first)
    #expect(
        abs(Double(wash.red) - Double(firstResolved.red)) <= colorTolerance, "wash red keeps --p1")
    #expect(
        abs(Double(wash.green) - Double(firstResolved.green)) <= colorTolerance,
        "wash green keeps --p1")
    #expect(
        abs(Double(wash.blue) - Double(firstResolved.blue)) <= colorTolerance,
        "wash blue keeps --p1")
    #expect(abs(Double(wash.opacity) - 0.14) <= colorTolerance, "wash is --p1 at 14% alpha")

    // Derived colors from B §2.5's table, computed by hand:
    // Poker `--p3-edge`: color-mix(in srgb, #c9a043 62%, #000) = #7d632a.
    expectColorMatchesHex(
        Color.mix(Color(srgbHex: "#c9a043"), .black, 0.62), "#7d632a",
        message: "poker p3-edge"
    )
    // Night `--flame-edge`: color-mix(in srgb, #ff8a24 38%, #13221a) = #6d4a1e.
    expectColorMatchesHex(
        Color.mix(Color(srgbHex: "#ff8a24"), Color(srgbHex: "#13221a"), 0.38), "#6d4a1e",
        message: "night flame-edge"
    )
    // Golf `--scroll-thumb`: color-mix(in srgb, #73d542 50%, #c3f3a4) = #9be473;
    // the 55% `.rule-check` outline variant = #97e36e.
    expectColorMatchesHex(
        Color.mix(Color(srgbHex: "#73d542"), Color(srgbHex: "#c3f3a4"), 0.5), "#9be473",
        message: "golf scroll-thumb"
    )
    expectColorMatchesHex(
        Color.mix(Color(srgbHex: "#73d542"), Color(srgbHex: "#c3f3a4"), 0.55), "#97e36e",
        message: "golf rule-check 55%"
    )

    // The theme properties carrying those derivations agree with the table.
    expectColorMatchesHex(Theme.poker.p3Edge, "#7d632a", message: "Theme.poker.p3Edge")
    expectColorMatchesHex(Theme.night.flameEdge, "#6d4a1e", message: "Theme.night.flameEdge")
    expectColorMatchesHex(Theme.golf.scrollThumb, "#9be473", message: "Theme.golf.scrollThumb")
}

// MARK: - Hex forms

/// `Color(srgbHex:)` accepts the web's three literal widths — `#rgb` (each
/// digit doubled, `#333` = `#333333`), `#rrggbb` and `#rrggbbaa` — the
/// notation style.css:143-182, 292-474 writes in. The fixtures only carry
/// the 3- and 6-digit forms (pinned in
/// `testLiteralTokenValuesMatchStyleCss`); the 8-digit alpha path is pinned
/// here.
@Test func testSrgbHexParsesThreeSixAndEightDigitForms() {
    let three = resolve(Color(srgbHex: "#333"))
    #expect(abs(Double(three.red) - 0x33 / 255.0) <= colorTolerance)
    #expect(abs(Double(three.green) - 0x33 / 255.0) <= colorTolerance)
    #expect(abs(Double(three.blue) - 0x33 / 255.0) <= colorTolerance)
    #expect(abs(Double(three.opacity) - 1.0) <= colorTolerance)

    let six = resolve(Color(srgbHex: "#53aaef"))
    #expect(abs(Double(six.red) - 0x53 / 255.0) <= colorTolerance)
    #expect(abs(Double(six.green) - 0xaa / 255.0) <= colorTolerance)
    #expect(abs(Double(six.blue) - 0xef / 255.0) <= colorTolerance)
    #expect(abs(Double(six.opacity) - 1.0) <= colorTolerance)

    let eight = resolve(Color(srgbHex: "#53aaef80"))
    #expect(abs(Double(eight.red) - 0x53 / 255.0) <= colorTolerance)
    #expect(abs(Double(eight.green) - 0xaa / 255.0) <= colorTolerance)
    #expect(abs(Double(eight.blue) - 0xef / 255.0) <= colorTolerance)
    #expect(abs(Double(eight.opacity) - 0x80 / 255.0) <= colorTolerance)
}

// MARK: - Theme resolution, Palette, environment

/// `Theme.resolve` maps every id to its instance; `Palette` carries the
/// `--c`/`--c2`/`--ct` context triples of B §2.4 (default `--fw`/`--fw3`/
/// `--fw-text`, seats aliasing players 1–8, pass & play on the fairway only
/// for Original); the environment defaults to Original, its context palette
/// and unit 1.0.
@Test @MainActor func testThemeEnvironmentAndPalette() {
    // resolve(id) == the static instance, and each instance carries its id.
    #expect(Theme.resolve(.golf) == .golf)
    #expect(Theme.resolve(.poker) == .poker)
    #expect(Theme.resolve(.night) == .night)
    #expect(Theme.resolve(.pool) == .pool)
    #expect(Theme.resolve(.focus) == .focus)
    for id in ThemeID.allCases {
        #expect(Theme.resolve(id).id == id)
        expectContextAndSeatPalettes(for: id)
    }

    // Silver and bronze are not themed — the same on every theme
    // (style.css:594-603; B §2.4).
    #expect(
        Palette.silver
            == Palette(
                c: Color(srgbHex: "#a7b1bb"), c2: Color(srgbHex: "#eef1f4"),
                ct: Color(srgbHex: "#4a545e")
            )
    )
    #expect(
        Palette.bronze
            == Palette(
                c: Color(srgbHex: "#d2812f"), c2: Color(srgbHex: "#f9e4cc"),
                ct: Color(srgbHex: "#6e421a")
            )
    )

    // The environment: Original, its context palette, unit 1.0 — and the
    // view modifiers feed the same keys (DESIGN §8.1–8.2).
    let values = EnvironmentValues()
    #expect(values.theme == .golf)
    #expect(values.palette == Palette.context(in: .golf))
    #expect(values.unit == 1.0)
    #expect(ThemeKey.defaultValue == .golf)
    #expect(PaletteKey.defaultValue == Palette.context(in: .golf))
    #expect(UnitKey.defaultValue == 1.0)

    let probe = EnvironmentProbe { theme, palette, unit in
        #expect(theme == .poker)
        #expect(palette == Palette.bronze)
        #expect(unit == 1.5)
    }
    let renderer = ImageRenderer(
        content: probe.golfTheme(.poker).golfPalette(.bronze).golfUnit(1.5)
    )
    renderer.render { _, _ in }
}

/// The per-theme palette checks: the default context triple
/// (`--c`/`--c2`/`--ct` = `--fw`/`--fw3`/`--fw-text`), the seats aliasing
/// players 1–8, players 1–4, and pass & play (B §2.2–2.4).
private func expectContextAndSeatPalettes(for id: ThemeID) {
    let theme = Theme.resolve(id)

    let context = Palette.context(in: theme)
    #expect(context.c == theme.fw, "\(id.rawValue): context c == fw")
    #expect(context.c2 == theme.fw3, "\(id.rawValue): context c2 == fw3")
    #expect(context.ct == theme.fwText, "\(id.rawValue): context ct == fw-text")
    #expect(context == Palette.fw(in: theme), "\(id.rawValue): context == .fw")

    // Seats alias the player palette (style.css:246-279): seat n wears
    // player n+1's colors — `--s0` is `--p1` through `--s7` is `--p8`.
    let playerColors = [
        (theme.p1, theme.p1b, theme.p1t),
        (theme.p2, theme.p2b, theme.p2t),
        (theme.p3, theme.p3b, theme.p3t),
        (theme.p4, theme.p4b, theme.p4t),
        (theme.p5, theme.p5b, theme.p5t),
        (theme.p6, theme.p6b, theme.p6t),
        (theme.p7, theme.p7b, theme.p7t),
        (theme.p8, theme.p8b, theme.p8t),
    ]
    for seat in 0...7 {
        let (strong, pale, textOn) = playerColors[seat]
        #expect(
            Palette.seat(seat, in: theme) == Palette(c: strong, c2: pale, ct: textOn),
            "\(id.rawValue): seat \(seat) wears player \(seat + 1)"
        )
    }
    // Players 1–4 read `--p1`…`--p4` — the `.c-p1`…`.c-p4` classes
    // (style.css:573-592); players 5–8 have no class of their own and
    // are reached through the seats.
    for player in 1...4 {
        let (strong, pale, textOn) = playerColors[player - 1]
        #expect(
            Palette.player(player, in: theme) == Palette(c: strong, c2: pale, ct: textOn),
            "\(id.rawValue): player \(player)"
        )
    }

    // Pass & play (style.css:568-572; B §2.4): the fairway on Original,
    // the 8th seat's dark green everywhere else.
    let passPlay = Palette.passPlay(in: theme, id: id)
    #expect(
        passPlay == (id == .golf ? Palette.fw(in: theme) : Palette.seat(7, in: theme)),
        "\(id.rawValue): pass & play"
    )
}

/// A view that records the environment its modifiers fed it, read from its
/// `body` when `ImageRenderer` renders it.
private struct EnvironmentProbe: View {
    @Environment(\.theme) private var theme
    @Environment(\.palette) private var palette
    @Environment(\.unit) private var unit

    let record: (Theme, Palette, Double) -> Void

    var body: some View {
        record(theme, palette, unit)
        return Color.clear
    }
}
