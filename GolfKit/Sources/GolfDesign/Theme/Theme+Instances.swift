import GolfCore
import SwiftUI

// The five instances are token tables (DESIGN §8.2: one property per CSS
// custom property) — five × ~100 lines of exactly that data. file_length's
// 400-line warning is sized for hand-written logic; splitting the table
// across files would only hide it, so the rule is lifted for this file
// alone.
// swiftlint:disable file_length

// The five static themes (M0 Task 7) — one instance per `ThemeID`, transcribed
// from the web's token tables captured in `Fixtures/logic/tokens.json`
// (Task 4). `ThemeTests` pins every value and name against that fixture;
// the derivations (`var()` aliases, `color-mix()` expressions) are resolved
// here at construction — `Color.mix` for the mixes, the resolved literal for
// the aliases, each carrying its CSS name in a trailing comment.
extension Theme {
    /// Original — the sticker look the web ships: light fairway, white paper,
    /// 25% shadows. // web: style.css:123-281 (:root)
    public static let golf = Theme(
        id: .golf,
        scrim: Color(srgbRed: 20, green: 44, blue: 12, alpha: 0.58),  // --scrim
        scrimBlur: 3,  // --scrim-blur
        homeBar: "max(0px, env(safe-area-inset-bottom) - 2rem)",  // --home-bar
        u: "min(1px, 100vw / 402)",  // --u
        bg: Color(srgbHex: "#c4efab"),  // --bg
        edge: Color(srgbHex: "#cff5bc"),  // --edge
        fw: Color(srgbHex: "#73d542"),  // --fw
        fw2: Color(srgbHex: "#a0e970"),  // --fw2
        fw3: Color(srgbHex: "#c3f3a4"),  // --fw3
        fwText: Color(srgbHex: "#224715"),  // --fw-text
        accent: Color(srgbHex: "#b5e59e"),  // --accent
        ink: Color(srgbHex: "#333"),  // --ink
        black: Color(srgbHex: "#000"),  // --black
        gray: Color(srgbHex: "#8e8e93"),  // --gray
        flame: Color(srgbHex: "#ff8a3d"),  // --flame
        flameEdge: Color(srgbHex: "#ffffff"),  // --flame-edge = var(--paper)
        paper: Color(srgbHex: "#fff"),  // --paper
        red: Color(srgbHex: "#f47979"),  // --red
        red2: Color(srgbHex: "#fde6e6"),  // --red2
        p1: Color(srgbHex: "#53aaef"),  // --p1
        p1b: Color(srgbHex: "#c8f8f8"),  // --p1b
        p1t: Color(srgbHex: "#0f3c51"),  // --p1t
        p2: Color(srgbHex: "#f55753"),  // --p2
        p2b: Color(srgbHex: "#f6cbc5"),  // --p2b
        p2t: Color(srgbHex: "#63201a"),  // --p2t
        p3: Color(srgbHex: "#ffcb20"),  // --p3
        p3b: Color(srgbHex: "#f6e7c5"),  // --p3b
        p3t: Color(srgbHex: "#634c1a"),  // --p3t
        p4: Color(srgbHex: "#c945f1"),  // --p4
        p4b: Color(srgbHex: "#eac5f6"),  // --p4b
        p4t: Color(srgbHex: "#3b1547"),  // --p4t
        p5: Color(srgbHex: "#ff8a2b"),  // --p5
        p5b: Color(srgbHex: "#f9dcc4"),  // --p5b
        p5t: Color(srgbHex: "#5e2d0c"),  // --p5t
        p6: Color(srgbHex: "#2f55c2"),  // --p6
        p6b: Color(srgbHex: "#c9d3f3"),  // --p6b
        p6t: Color(srgbHex: "#121f4a"),  // --p6t
        p7: Color(srgbHex: "#a99af0"),  // --p7
        p7b: Color(srgbHex: "#e6e1fb"),  // --p7b
        p7t: Color(srgbHex: "#2e2654"),  // --p7t
        p8: Color(srgbHex: "#2e8a4a"),  // --p8
        p8b: Color(srgbHex: "#c6ebd1"),  // --p8b
        p8t: Color(srgbHex: "#0f3a1d"),  // --p8t
        shadow: Color(srgbRed: 0, green: 0, blue: 0, alpha: 0.25),  // --shadow
        shadowAlpha: 0.25,  // --shadow-alpha
        text: "\"FOT-Seurat Pro\", \"Hiragino Maru Gothic ProN\", \"Arial Rounded MT Bold\",\n"
            + "    system-ui, sans-serif",  // --text
        round: "\"SF Pro Rounded\", ui-rounded, \"FOT-Seurat Pro\",\n"
            + "    \"Arial Rounded MT Bold\", system-ui, sans-serif",  // --round
        spring: "cubic-bezier(0.34, 1.56, 0.64, 1)",  // --spring
        glide: "cubic-bezier(0.22, 1, 0.36, 1)",  // --glide
        c: Color(srgbHex: "#73d542"),  // --c = var(--fw)
        c2: Color(srgbHex: "#c3f3a4"),  // --c2 = var(--fw3)
        ct: Color(srgbHex: "#224715"),  // --ct = var(--fw-text)
        onBg: Color(srgbHex: "#224715"),  // --on-bg = var(--fw-text)
        onBg2: Color(srgbHex: "#73d542"),  // --on-bg2 = var(--fw)
        // --scroll-thumb
        scrollThumb: Color.mix(Color(srgbHex: "#73d542"), Color(srgbHex: "#c3f3a4"), 0.5),
        p3Edge: Color(srgbHex: "#ffffff"),  // --p3-edge = var(--paper)
        p1Edge: Color(srgbHex: "#ffffff"),  // --p1-edge = var(--paper)
        s4Edge: Color(srgbHex: "#ffffff"),  // --s4-edge = var(--paper)
        s0: Color(srgbHex: "#53aaef"),  // --s0 = var(--p1)
        s0b: Color(srgbHex: "#c8f8f8"),  // --s0b = var(--p1b)
        s0t: Color(srgbHex: "#0f3c51"),  // --s0t = var(--p1t)
        s1: Color(srgbHex: "#f55753"),  // --s1 = var(--p2)
        s1b: Color(srgbHex: "#f6cbc5"),  // --s1b = var(--p2b)
        s1t: Color(srgbHex: "#63201a"),  // --s1t = var(--p2t)
        s2: Color(srgbHex: "#ffcb20"),  // --s2 = var(--p3)
        s2b: Color(srgbHex: "#f6e7c5"),  // --s2b = var(--p3b)
        s2t: Color(srgbHex: "#634c1a"),  // --s2t = var(--p3t)
        s3: Color(srgbHex: "#c945f1"),  // --s3 = var(--p4)
        s3b: Color(srgbHex: "#eac5f6"),  // --s3b = var(--p4b)
        s3t: Color(srgbHex: "#3b1547"),  // --s3t = var(--p4t)
        s4: Color(srgbHex: "#ff8a2b"),  // --s4 = var(--p5)
        s4b: Color(srgbHex: "#f9dcc4"),  // --s4b = var(--p5b)
        s4t: Color(srgbHex: "#5e2d0c"),  // --s4t = var(--p5t)
        s5: Color(srgbHex: "#2f55c2"),  // --s5 = var(--p6)
        s5b: Color(srgbHex: "#c9d3f3"),  // --s5b = var(--p6b)
        s5t: Color(srgbHex: "#121f4a"),  // --s5t = var(--p6t)
        s6: Color(srgbHex: "#a99af0"),  // --s6 = var(--p7)
        s6b: Color(srgbHex: "#e6e1fb"),  // --s6b = var(--p7b)
        s6t: Color(srgbHex: "#2e2654"),  // --s6t = var(--p7t)
        s7: Color(srgbHex: "#2e8a4a"),  // --s7 = var(--p8)
        s7b: Color(srgbHex: "#c6ebd1"),  // --s7b = var(--p8b)
        s7t: Color(srgbHex: "#0f3a1d"),  // --s7t = var(--p8t)
        s0on: Color(srgbHex: "#fff"),  // --s0on
        s1on: Color(srgbHex: "#fff"),  // --s1on
        s2on: Color(srgbHex: "#634c1a"),  // --s2on = var(--p3t)
        s3on: Color(srgbHex: "#fff"),  // --s3on
        s4on: Color(srgbHex: "#fff"),  // --s4on
        s5on: Color(srgbHex: "#fff"),  // --s5on
        s6on: Color(srgbHex: "#2e2654"),  // --s6on = var(--p7t)
        s7on: Color(srgbHex: "#fff"),  // --s7on
        sad: Color(srgbHex: "#8b80c4"),  // --sad
        felt: nil,  // --felt
        gold: nil,  // --gold
        fEdge: nil,  // --f-edge
        fFill: nil,  // --f-fill
        fText: nil  // --f-text
    )

    /// Poker — a felt table: deep greens, ivory instead of white, quieter seat
    /// colors, antique gold, 45% shadows. // web: style.css:292-345
    public static let poker = Theme(
        id: .poker,
        scrim: Color(srgbRed: 0, green: 0, blue: 0, alpha: 0.6),  // --scrim
        scrimBlur: 3,  // --scrim-blur
        homeBar: "max(0px, env(safe-area-inset-bottom) - 2rem)",  // --home-bar
        u: "min(1px, 100vw / 402)",  // --u
        bg: Color(srgbHex: "#021b14"),  // --bg
        edge: Color(srgbHex: "#032017"),  // --edge
        fw: Color(srgbHex: "#3f8a64"),  // --fw
        fw2: Color(srgbHex: "#4f9674"),  // --fw2
        fw3: Color(srgbHex: "#183d2c"),  // --fw3
        fwText: Color(srgbHex: "#e2ecdc"),  // --fw-text
        accent: Color(srgbHex: "#b89b5e"),  // --accent
        ink: Color(srgbHex: "#ece4cf"),  // --ink
        black: Color(srgbHex: "#ece4cf"),  // --black
        gray: Color(srgbHex: "#9a9682"),  // --gray
        flame: Color(srgbHex: "#ff8a24"),  // --flame
        // --flame-edge
        flameEdge: Color.mix(Color(srgbHex: "#ff8a24"), Color(srgbHex: "#18241d"), 0.38),
        paper: Color(srgbHex: "#18241d"),  // --paper
        red: Color(srgbHex: "#c4544f"),  // --red
        red2: Color(srgbHex: "#3a1f1d"),  // --red2
        p1: Color(srgbHex: "#4f82b0"),  // --p1
        p1b: Color(srgbHex: "#1c2c3a"),  // --p1b
        p1t: Color(srgbHex: "#cfe1f2"),  // --p1t
        p2: Color(srgbHex: "#b8524c"),  // --p2
        p2b: Color(srgbHex: "#3a1f1d"),  // --p2b
        p2t: Color(srgbHex: "#f3d2cc"),  // --p2t
        p3: Color(srgbHex: "#c9a043"),  // --p3
        p3b: Color(srgbHex: "#362b17"),  // --p3b
        p3t: Color(srgbHex: "#f2e1b4"),  // --p3t
        p4: Color(srgbHex: "#8a63a3"),  // --p4
        p4b: Color(srgbHex: "#2d2238"),  // --p4b
        p4t: Color(srgbHex: "#e6d5f0"),  // --p4t
        p5: Color(srgbHex: "#c27236"),  // --p5
        p5b: Color(srgbHex: "#3a2416"),  // --p5b
        p5t: Color(srgbHex: "#f5dcc6"),  // --p5t
        p6: Color(srgbHex: "#3d5a9e"),  // --p6
        p6b: Color(srgbHex: "#1a2238"),  // --p6b
        p6t: Color(srgbHex: "#d3dcf3"),  // --p6t
        p7: Color(srgbHex: "#8f86c2"),  // --p7
        p7b: Color(srgbHex: "#26233a"),  // --p7b
        p7t: Color(srgbHex: "#e2ddf5"),  // --p7t
        p8: Color(srgbHex: "#4f9a62"),  // --p8
        p8b: Color(srgbHex: "#16301e"),  // --p8b
        p8t: Color(srgbHex: "#d4ecd9"),  // --p8t
        shadow: Color(srgbRed: 0, green: 0, blue: 0, alpha: 0.45),  // --shadow
        shadowAlpha: 0.45,  // --shadow-alpha
        text: "\"FOT-Seurat Pro\", \"Hiragino Maru Gothic ProN\", \"Arial Rounded MT Bold\",\n"
            + "    system-ui, sans-serif",  // --text
        round: "\"SF Pro Rounded\", ui-rounded, \"FOT-Seurat Pro\",\n"
            + "    \"Arial Rounded MT Bold\", system-ui, sans-serif",  // --round
        spring: "cubic-bezier(0.34, 1.56, 0.64, 1)",  // --spring
        glide: "cubic-bezier(0.22, 1, 0.36, 1)",  // --glide
        c: Color(srgbHex: "#3f8a64"),  // --c = var(--fw)
        c2: Color(srgbHex: "#183d2c"),  // --c2 = var(--fw3)
        ct: Color(srgbHex: "#e2ecdc"),  // --ct = var(--fw-text)
        onBg: Color(srgbHex: "#efe7cf"),  // --on-bg
        onBg2: Color(srgbHex: "#c9a961"),  // --on-bg2 = var(--gold)
        // --scroll-thumb
        scrollThumb: Color.mix(Color(srgbHex: "#3f8a64"), Color(srgbHex: "#183d2c"), 0.5),
        p3Edge: Color.mix(Color(srgbHex: "#c9a043"), Color(srgbHex: "#000000"), 0.62),  // --p3-edge
        p1Edge: Color.mix(Color(srgbHex: "#4f82b0"), Color(srgbHex: "#000000"), 0.62),  // --p1-edge
        s4Edge: Color.mix(Color(srgbHex: "#c27236"), Color(srgbHex: "#000000"), 0.62),  // --s4-edge
        s0: Color(srgbHex: "#4f82b0"),  // --s0 = var(--p1)
        s0b: Color(srgbHex: "#1c2c3a"),  // --s0b = var(--p1b)
        s0t: Color(srgbHex: "#cfe1f2"),  // --s0t = var(--p1t)
        s1: Color(srgbHex: "#b8524c"),  // --s1 = var(--p2)
        s1b: Color(srgbHex: "#3a1f1d"),  // --s1b = var(--p2b)
        s1t: Color(srgbHex: "#f3d2cc"),  // --s1t = var(--p2t)
        s2: Color(srgbHex: "#c9a043"),  // --s2 = var(--p3)
        s2b: Color(srgbHex: "#362b17"),  // --s2b = var(--p3b)
        s2t: Color(srgbHex: "#f2e1b4"),  // --s2t = var(--p3t)
        s3: Color(srgbHex: "#8a63a3"),  // --s3 = var(--p4)
        s3b: Color(srgbHex: "#2d2238"),  // --s3b = var(--p4b)
        s3t: Color(srgbHex: "#e6d5f0"),  // --s3t = var(--p4t)
        s4: Color(srgbHex: "#c27236"),  // --s4 = var(--p5)
        s4b: Color(srgbHex: "#3a2416"),  // --s4b = var(--p5b)
        s4t: Color(srgbHex: "#f5dcc6"),  // --s4t = var(--p5t)
        s5: Color(srgbHex: "#3d5a9e"),  // --s5 = var(--p6)
        s5b: Color(srgbHex: "#1a2238"),  // --s5b = var(--p6b)
        s5t: Color(srgbHex: "#d3dcf3"),  // --s5t = var(--p6t)
        s6: Color(srgbHex: "#8f86c2"),  // --s6 = var(--p7)
        s6b: Color(srgbHex: "#26233a"),  // --s6b = var(--p7b)
        s6t: Color(srgbHex: "#e2ddf5"),  // --s6t = var(--p7t)
        s7: Color(srgbHex: "#4f9a62"),  // --s7 = var(--p8)
        s7b: Color(srgbHex: "#16301e"),  // --s7b = var(--p8b)
        s7t: Color(srgbHex: "#d4ecd9"),  // --s7t = var(--p8t)
        s0on: Color(srgbHex: "#fff"),  // --s0on
        s1on: Color(srgbHex: "#fff"),  // --s1on
        s2on: Color(srgbHex: "#fff"),  // --s2on
        s3on: Color(srgbHex: "#fff"),  // --s3on
        s4on: Color(srgbHex: "#fff"),  // --s4on
        s5on: Color(srgbHex: "#fff"),  // --s5on
        s6on: Color(srgbHex: "#fff"),  // --s6on
        s7on: Color(srgbHex: "#fff"),  // --s7on
        sad: Color(srgbHex: "#7d78a8"),  // --sad
        felt: Color(srgbHex: "#17573b"),  // --felt
        gold: Color(srgbHex: "#c9a961"),  // --gold
        fEdge: nil,  // --f-edge
        fFill: nil,  // --f-fill
        fText: nil  // --f-text
    )

    /// Night Golf — the same course after dark: moonlit greens on deep surfaces,
    /// 45% shadows. // web: style.css:365-415
    public static let night = Theme(
        id: .night,
        scrim: Color(srgbRed: 0, green: 0, blue: 0, alpha: 0.6),  // --scrim
        scrimBlur: 3,  // --scrim-blur
        homeBar: "max(0px, env(safe-area-inset-bottom) - 2rem)",  // --home-bar
        u: "min(1px, 100vw / 402)",  // --u
        bg: Color(srgbHex: "#0f2018"),  // --bg
        edge: Color(srgbHex: "#193422"),  // --edge
        fw: Color(srgbHex: "#3f8f5a"),  // --fw
        fw2: Color(srgbHex: "#57a86f"),  // --fw2
        fw3: Color(srgbHex: "#17301f"),  // --fw3
        fwText: Color(srgbHex: "#dcefd2"),  // --fw-text
        accent: Color(srgbHex: "#5b8a66"),  // --accent
        ink: Color(srgbHex: "#e4eee0"),  // --ink
        black: Color(srgbHex: "#e4eee0"),  // --black
        gray: Color(srgbHex: "#8e9a90"),  // --gray
        flame: Color(srgbHex: "#ff8a24"),  // --flame
        // --flame-edge
        flameEdge: Color.mix(Color(srgbHex: "#ff8a24"), Color(srgbHex: "#13221a"), 0.38),
        paper: Color(srgbHex: "#13221a"),  // --paper
        red: Color(srgbHex: "#e06c6c"),  // --red
        red2: Color(srgbHex: "#3a1b1a"),  // --red2
        p1: Color(srgbHex: "#4a9ee0"),  // --p1
        p1b: Color(srgbHex: "#142a3b"),  // --p1b
        p1t: Color(srgbHex: "#cfeaff"),  // --p1t
        p2: Color(srgbHex: "#e0605b"),  // --p2
        p2b: Color(srgbHex: "#3a1b1a"),  // --p2b
        p2t: Color(srgbHex: "#ffd6d2"),  // --p2t
        p3: Color(srgbHex: "#e8b923"),  // --p3
        p3b: Color(srgbHex: "#352b0f"),  // --p3b
        p3t: Color(srgbHex: "#fde9b0"),  // --p3t
        p4: Color(srgbHex: "#b65ad8"),  // --p4
        p4b: Color(srgbHex: "#2c1938"),  // --p4b
        p4t: Color(srgbHex: "#f0d6fb"),  // --p4t
        p5: Color(srgbHex: "#f08a3c"),  // --p5
        p5b: Color(srgbHex: "#3a2312"),  // --p5b
        p5t: Color(srgbHex: "#ffe0c7"),  // --p5t
        p6: Color(srgbHex: "#4a6fd6"),  // --p6
        p6b: Color(srgbHex: "#151f3d"),  // --p6b
        p6t: Color(srgbHex: "#d6e0ff"),  // --p6t
        p7: Color(srgbHex: "#a99af0"),  // --p7
        p7b: Color(srgbHex: "#25203f"),  // --p7b
        p7t: Color(srgbHex: "#e9e4ff"),  // --p7t
        p8: Color(srgbHex: "#3fae62"),  // --p8
        p8b: Color(srgbHex: "#12301c"),  // --p8b
        p8t: Color(srgbHex: "#d2f3dc"),  // --p8t
        shadow: Color(srgbRed: 0, green: 0, blue: 0, alpha: 0.45),  // --shadow
        shadowAlpha: 0.45,  // --shadow-alpha
        text: "\"FOT-Seurat Pro\", \"Hiragino Maru Gothic ProN\", \"Arial Rounded MT Bold\",\n"
            + "    system-ui, sans-serif",  // --text
        round: "\"SF Pro Rounded\", ui-rounded, \"FOT-Seurat Pro\",\n"
            + "    \"Arial Rounded MT Bold\", system-ui, sans-serif",  // --round
        spring: "cubic-bezier(0.34, 1.56, 0.64, 1)",  // --spring
        glide: "cubic-bezier(0.22, 1, 0.36, 1)",  // --glide
        c: Color(srgbHex: "#3f8f5a"),  // --c = var(--fw)
        c2: Color(srgbHex: "#17301f"),  // --c2 = var(--fw3)
        ct: Color(srgbHex: "#dcefd2"),  // --ct = var(--fw-text)
        onBg: Color(srgbHex: "#dcefd2"),  // --on-bg
        onBg2: Color(srgbHex: "#7fd18f"),  // --on-bg2
        // --scroll-thumb
        scrollThumb: Color.mix(Color(srgbHex: "#3f8f5a"), Color(srgbHex: "#17301f"), 0.5),
        p3Edge: Color.mix(Color(srgbHex: "#e8b923"), Color(srgbHex: "#000000"), 0.62),  // --p3-edge
        p1Edge: Color.mix(Color(srgbHex: "#4a9ee0"), Color(srgbHex: "#000000"), 0.62),  // --p1-edge
        s4Edge: Color.mix(Color(srgbHex: "#f08a3c"), Color(srgbHex: "#000000"), 0.62),  // --s4-edge
        s0: Color(srgbHex: "#4a9ee0"),  // --s0 = var(--p1)
        s0b: Color(srgbHex: "#142a3b"),  // --s0b = var(--p1b)
        s0t: Color(srgbHex: "#cfeaff"),  // --s0t = var(--p1t)
        s1: Color(srgbHex: "#e0605b"),  // --s1 = var(--p2)
        s1b: Color(srgbHex: "#3a1b1a"),  // --s1b = var(--p2b)
        s1t: Color(srgbHex: "#ffd6d2"),  // --s1t = var(--p2t)
        s2: Color(srgbHex: "#e8b923"),  // --s2 = var(--p3)
        s2b: Color(srgbHex: "#352b0f"),  // --s2b = var(--p3b)
        s2t: Color(srgbHex: "#fde9b0"),  // --s2t = var(--p3t)
        s3: Color(srgbHex: "#b65ad8"),  // --s3 = var(--p4)
        s3b: Color(srgbHex: "#2c1938"),  // --s3b = var(--p4b)
        s3t: Color(srgbHex: "#f0d6fb"),  // --s3t = var(--p4t)
        s4: Color(srgbHex: "#f08a3c"),  // --s4 = var(--p5)
        s4b: Color(srgbHex: "#3a2312"),  // --s4b = var(--p5b)
        s4t: Color(srgbHex: "#ffe0c7"),  // --s4t = var(--p5t)
        s5: Color(srgbHex: "#4a6fd6"),  // --s5 = var(--p6)
        s5b: Color(srgbHex: "#151f3d"),  // --s5b = var(--p6b)
        s5t: Color(srgbHex: "#d6e0ff"),  // --s5t = var(--p6t)
        s6: Color(srgbHex: "#a99af0"),  // --s6 = var(--p7)
        s6b: Color(srgbHex: "#25203f"),  // --s6b = var(--p7b)
        s6t: Color(srgbHex: "#e9e4ff"),  // --s6t = var(--p7t)
        s7: Color(srgbHex: "#3fae62"),  // --s7 = var(--p8)
        s7b: Color(srgbHex: "#12301c"),  // --s7b = var(--p8b)
        s7t: Color(srgbHex: "#d2f3dc"),  // --s7t = var(--p8t)
        s0on: Color(srgbHex: "#fff"),  // --s0on
        s1on: Color(srgbHex: "#fff"),  // --s1on
        s2on: Color(srgbHex: "#352b0f"),  // --s2on = var(--p3b)
        s3on: Color(srgbHex: "#fff"),  // --s3on
        s4on: Color(srgbHex: "#fff"),  // --s4on
        s5on: Color(srgbHex: "#fff"),  // --s5on
        s6on: Color(srgbHex: "#25203f"),  // --s6on = var(--p7b)
        s7on: Color(srgbHex: "#fff"),  // --s7on
        sad: Color(srgbHex: "#8b80c4"),  // --sad
        felt: nil,  // --felt
        gold: nil,  // --gold
        fEdge: nil,  // --f-edge
        fFill: nil,  // --f-fill
        fText: nil  // --f-text
    )

    /// Pool — the same light look as Original with the course moved into water:
    /// turquoise, 25% shadows. // web: style.css:346-363
    public static let pool = Theme(
        id: .pool,
        scrim: Color(srgbRed: 6, green: 48, blue: 50, alpha: 0.55),  // --scrim
        scrimBlur: 3,  // --scrim-blur
        homeBar: "max(0px, env(safe-area-inset-bottom) - 2rem)",  // --home-bar
        u: "min(1px, 100vw / 402)",  // --u
        bg: Color(srgbHex: "#a8ecea"),  // --bg
        edge: Color(srgbHex: "#a8ecea"),  // --edge
        fw: Color(srgbHex: "#22bdb4"),  // --fw
        fw2: Color(srgbHex: "#6fd9d2"),  // --fw2
        fw3: Color(srgbHex: "#c6f4f1"),  // --fw3
        fwText: Color(srgbHex: "#08403c"),  // --fw-text
        accent: Color(srgbHex: "#2a958e"),  // --accent
        ink: Color(srgbHex: "#333"),  // --ink
        black: Color(srgbHex: "#000"),  // --black
        gray: Color(srgbHex: "#8e8e93"),  // --gray
        flame: Color(srgbHex: "#ff8a3d"),  // --flame
        flameEdge: Color(srgbHex: "#ffffff"),  // --flame-edge = var(--paper)
        paper: Color(srgbHex: "#fff"),  // --paper
        red: Color(srgbHex: "#f47979"),  // --red
        red2: Color(srgbHex: "#fde6e6"),  // --red2
        p1: Color(srgbHex: "#53aaef"),  // --p1
        p1b: Color(srgbHex: "#c8f8f8"),  // --p1b
        p1t: Color(srgbHex: "#0f3c51"),  // --p1t
        p2: Color(srgbHex: "#f55753"),  // --p2
        p2b: Color(srgbHex: "#f6cbc5"),  // --p2b
        p2t: Color(srgbHex: "#63201a"),  // --p2t
        p3: Color(srgbHex: "#ffcb20"),  // --p3
        p3b: Color(srgbHex: "#f6e7c5"),  // --p3b
        p3t: Color(srgbHex: "#634c1a"),  // --p3t
        p4: Color(srgbHex: "#c945f1"),  // --p4
        p4b: Color(srgbHex: "#eac5f6"),  // --p4b
        p4t: Color(srgbHex: "#3b1547"),  // --p4t
        p5: Color(srgbHex: "#ff8a2b"),  // --p5
        p5b: Color(srgbHex: "#f9dcc4"),  // --p5b
        p5t: Color(srgbHex: "#5e2d0c"),  // --p5t
        p6: Color(srgbHex: "#2f55c2"),  // --p6
        p6b: Color(srgbHex: "#c9d3f3"),  // --p6b
        p6t: Color(srgbHex: "#121f4a"),  // --p6t
        p7: Color(srgbHex: "#a99af0"),  // --p7
        p7b: Color(srgbHex: "#e6e1fb"),  // --p7b
        p7t: Color(srgbHex: "#2e2654"),  // --p7t
        p8: Color(srgbHex: "#2e8a4a"),  // --p8
        p8b: Color(srgbHex: "#c6ebd1"),  // --p8b
        p8t: Color(srgbHex: "#0f3a1d"),  // --p8t
        shadow: Color(srgbRed: 0, green: 0, blue: 0, alpha: 0.25),  // --shadow
        shadowAlpha: 0.25,  // --shadow-alpha
        text: "\"FOT-Seurat Pro\", \"Hiragino Maru Gothic ProN\", \"Arial Rounded MT Bold\",\n"
            + "    system-ui, sans-serif",  // --text
        round: "\"SF Pro Rounded\", ui-rounded, \"FOT-Seurat Pro\",\n"
            + "    \"Arial Rounded MT Bold\", system-ui, sans-serif",  // --round
        spring: "cubic-bezier(0.34, 1.56, 0.64, 1)",  // --spring
        glide: "cubic-bezier(0.22, 1, 0.36, 1)",  // --glide
        c: Color(srgbHex: "#22bdb4"),  // --c = var(--fw)
        c2: Color(srgbHex: "#c6f4f1"),  // --c2 = var(--fw3)
        ct: Color(srgbHex: "#08403c"),  // --ct = var(--fw-text)
        onBg: Color(srgbHex: "#08403c"),  // --on-bg = var(--fw-text)
        onBg2: Color(srgbHex: "#14756f"),  // --on-bg2
        // --scroll-thumb
        scrollThumb: Color.mix(Color(srgbHex: "#22bdb4"), Color(srgbHex: "#c6f4f1"), 0.5),
        p3Edge: Color(srgbHex: "#ffffff"),  // --p3-edge = var(--paper)
        p1Edge: Color(srgbHex: "#ffffff"),  // --p1-edge = var(--paper)
        s4Edge: Color(srgbHex: "#ffffff"),  // --s4-edge = var(--paper)
        s0: Color(srgbHex: "#53aaef"),  // --s0 = var(--p1)
        s0b: Color(srgbHex: "#c8f8f8"),  // --s0b = var(--p1b)
        s0t: Color(srgbHex: "#0f3c51"),  // --s0t = var(--p1t)
        s1: Color(srgbHex: "#f55753"),  // --s1 = var(--p2)
        s1b: Color(srgbHex: "#f6cbc5"),  // --s1b = var(--p2b)
        s1t: Color(srgbHex: "#63201a"),  // --s1t = var(--p2t)
        s2: Color(srgbHex: "#ffcb20"),  // --s2 = var(--p3)
        s2b: Color(srgbHex: "#f6e7c5"),  // --s2b = var(--p3b)
        s2t: Color(srgbHex: "#634c1a"),  // --s2t = var(--p3t)
        s3: Color(srgbHex: "#c945f1"),  // --s3 = var(--p4)
        s3b: Color(srgbHex: "#eac5f6"),  // --s3b = var(--p4b)
        s3t: Color(srgbHex: "#3b1547"),  // --s3t = var(--p4t)
        s4: Color(srgbHex: "#ff8a2b"),  // --s4 = var(--p5)
        s4b: Color(srgbHex: "#f9dcc4"),  // --s4b = var(--p5b)
        s4t: Color(srgbHex: "#5e2d0c"),  // --s4t = var(--p5t)
        s5: Color(srgbHex: "#2f55c2"),  // --s5 = var(--p6)
        s5b: Color(srgbHex: "#c9d3f3"),  // --s5b = var(--p6b)
        s5t: Color(srgbHex: "#121f4a"),  // --s5t = var(--p6t)
        s6: Color(srgbHex: "#a99af0"),  // --s6 = var(--p7)
        s6b: Color(srgbHex: "#e6e1fb"),  // --s6b = var(--p7b)
        s6t: Color(srgbHex: "#2e2654"),  // --s6t = var(--p7t)
        s7: Color(srgbHex: "#2e8a4a"),  // --s7 = var(--p8)
        s7b: Color(srgbHex: "#c6ebd1"),  // --s7b = var(--p8b)
        s7t: Color(srgbHex: "#0f3a1d"),  // --s7t = var(--p8t)
        s0on: Color(srgbHex: "#fff"),  // --s0on
        s1on: Color(srgbHex: "#fff"),  // --s1on
        s2on: Color(srgbHex: "#634c1a"),  // --s2on = var(--p3t)
        s3on: Color(srgbHex: "#fff"),  // --s3on
        s4on: Color(srgbHex: "#fff"),  // --s4on
        s5on: Color(srgbHex: "#fff"),  // --s5on
        s6on: Color(srgbHex: "#2e2654"),  // --s6on = var(--p7t)
        s7on: Color(srgbHex: "#fff"),  // --s7on
        sad: Color(srgbHex: "#8b80c4"),  // --sad
        felt: nil,  // --felt
        gold: nil,  // --gold
        fEdge: nil,  // --f-edge
        fFill: nil,  // --f-fill
        fText: nil  // --f-text
    )

    /// Focus — the color taken out: one dark gray on black, 60% shadows.
    /// // web: style.css:417-476
    public static let focus = Theme(
        id: .focus,
        scrim: Color(srgbRed: 0, green: 0, blue: 0, alpha: 0.72),  // --scrim
        scrimBlur: 3,  // --scrim-blur
        homeBar: "max(0px, env(safe-area-inset-bottom) - 2rem)",  // --home-bar
        u: "min(1px, 100vw / 402)",  // --u
        bg: Color(srgbHex: "#000"),  // --bg
        edge: Color(srgbHex: "#000"),  // --edge
        fw: Color(srgbHex: "#4a4a4a"),  // --fw = var(--f-edge)
        fw2: Color(srgbHex: "#4a4a4a"),  // --fw2 = var(--f-edge)
        fw3: Color(srgbHex: "#161616"),  // --fw3 = var(--f-fill)
        fwText: Color(srgbHex: "#cfcfcf"),  // --fw-text = var(--f-text)
        accent: Color(srgbHex: "#6a6a6a"),  // --accent
        ink: Color(srgbHex: "#dcdcdc"),  // --ink
        black: Color(srgbHex: "#dcdcdc"),  // --black
        gray: Color(srgbHex: "#858585"),  // --gray
        flame: Color(srgbHex: "#9a9a9a"),  // --flame
        // --flame-edge
        flameEdge: Color.mix(Color(srgbHex: "#9a9a9a"), Color(srgbHex: "#0e0e0e"), 0.55),
        paper: Color(srgbHex: "#0e0e0e"),  // --paper
        red: Color(srgbHex: "#b04a46"),  // --red
        red2: Color(srgbHex: "#161616"),  // --red2 = var(--f-fill)
        p1: Color(srgbHex: "#4a4a4a"),  // --p1 = var(--f-edge)
        p1b: Color(srgbHex: "#161616"),  // --p1b = var(--f-fill)
        p1t: Color(srgbHex: "#cfcfcf"),  // --p1t = var(--f-text)
        p2: Color(srgbHex: "#4a4a4a"),  // --p2 = var(--f-edge)
        p2b: Color(srgbHex: "#161616"),  // --p2b = var(--f-fill)
        p2t: Color(srgbHex: "#cfcfcf"),  // --p2t = var(--f-text)
        p3: Color(srgbHex: "#4a4a4a"),  // --p3 = var(--f-edge)
        p3b: Color(srgbHex: "#161616"),  // --p3b = var(--f-fill)
        p3t: Color(srgbHex: "#cfcfcf"),  // --p3t = var(--f-text)
        p4: Color(srgbHex: "#4a4a4a"),  // --p4 = var(--f-edge)
        p4b: Color(srgbHex: "#161616"),  // --p4b = var(--f-fill)
        p4t: Color(srgbHex: "#cfcfcf"),  // --p4t = var(--f-text)
        p5: Color(srgbHex: "#4a4a4a"),  // --p5 = var(--f-edge)
        p5b: Color(srgbHex: "#161616"),  // --p5b = var(--f-fill)
        p5t: Color(srgbHex: "#cfcfcf"),  // --p5t = var(--f-text)
        p6: Color(srgbHex: "#4a4a4a"),  // --p6 = var(--f-edge)
        p6b: Color(srgbHex: "#161616"),  // --p6b = var(--f-fill)
        p6t: Color(srgbHex: "#cfcfcf"),  // --p6t = var(--f-text)
        p7: Color(srgbHex: "#4a4a4a"),  // --p7 = var(--f-edge)
        p7b: Color(srgbHex: "#161616"),  // --p7b = var(--f-fill)
        p7t: Color(srgbHex: "#cfcfcf"),  // --p7t = var(--f-text)
        p8: Color(srgbHex: "#4a4a4a"),  // --p8 = var(--f-edge)
        p8b: Color(srgbHex: "#161616"),  // --p8b = var(--f-fill)
        p8t: Color(srgbHex: "#cfcfcf"),  // --p8t = var(--f-text)
        shadow: Color(srgbRed: 0, green: 0, blue: 0, alpha: 0.6),  // --shadow
        shadowAlpha: 0.6,  // --shadow-alpha
        text: "\"FOT-Seurat Pro\", \"Hiragino Maru Gothic ProN\", \"Arial Rounded MT Bold\",\n"
            + "    system-ui, sans-serif",  // --text
        round: "\"SF Pro Rounded\", ui-rounded, \"FOT-Seurat Pro\",\n"
            + "    \"Arial Rounded MT Bold\", system-ui, sans-serif",  // --round
        spring: "cubic-bezier(0.34, 1.56, 0.64, 1)",  // --spring
        glide: "cubic-bezier(0.22, 1, 0.36, 1)",  // --glide
        c: Color(srgbHex: "#4a4a4a"),  // --c = var(--fw)
        c2: Color(srgbHex: "#161616"),  // --c2 = var(--fw3)
        ct: Color(srgbHex: "#cfcfcf"),  // --ct = var(--fw-text)
        onBg: Color(srgbHex: "#cfcfcf"),  // --on-bg = var(--f-text)
        onBg2: Color(srgbHex: "#6a6a6a"),  // --on-bg2
        // --scroll-thumb
        scrollThumb: Color.mix(Color(srgbHex: "#4a4a4a"), Color(srgbHex: "#161616"), 0.5),
        p3Edge: Color(srgbHex: "#4a4a4a"),  // --p3-edge = var(--f-edge)
        p1Edge: Color(srgbHex: "#4a4a4a"),  // --p1-edge = var(--f-edge)
        s4Edge: Color.mix(Color(srgbHex: "#4a4a4a"), Color(srgbHex: "#000000"), 0.62),  // --s4-edge
        s0: Color(srgbHex: "#4a4a4a"),  // --s0 = var(--p1)
        s0b: Color(srgbHex: "#161616"),  // --s0b = var(--p1b)
        s0t: Color(srgbHex: "#cfcfcf"),  // --s0t = var(--p1t)
        s1: Color(srgbHex: "#4a4a4a"),  // --s1 = var(--p2)
        s1b: Color(srgbHex: "#161616"),  // --s1b = var(--p2b)
        s1t: Color(srgbHex: "#cfcfcf"),  // --s1t = var(--p2t)
        s2: Color(srgbHex: "#4a4a4a"),  // --s2 = var(--p3)
        s2b: Color(srgbHex: "#161616"),  // --s2b = var(--p3b)
        s2t: Color(srgbHex: "#cfcfcf"),  // --s2t = var(--p3t)
        s3: Color(srgbHex: "#4a4a4a"),  // --s3 = var(--p4)
        s3b: Color(srgbHex: "#161616"),  // --s3b = var(--p4b)
        s3t: Color(srgbHex: "#cfcfcf"),  // --s3t = var(--p4t)
        s4: Color(srgbHex: "#4a4a4a"),  // --s4 = var(--p5)
        s4b: Color(srgbHex: "#161616"),  // --s4b = var(--p5b)
        s4t: Color(srgbHex: "#cfcfcf"),  // --s4t = var(--p5t)
        s5: Color(srgbHex: "#4a4a4a"),  // --s5 = var(--p6)
        s5b: Color(srgbHex: "#161616"),  // --s5b = var(--p6b)
        s5t: Color(srgbHex: "#cfcfcf"),  // --s5t = var(--p6t)
        s6: Color(srgbHex: "#4a4a4a"),  // --s6 = var(--p7)
        s6b: Color(srgbHex: "#161616"),  // --s6b = var(--p7b)
        s6t: Color(srgbHex: "#cfcfcf"),  // --s6t = var(--p7t)
        s7: Color(srgbHex: "#4a4a4a"),  // --s7 = var(--p8)
        s7b: Color(srgbHex: "#161616"),  // --s7b = var(--p8b)
        s7t: Color(srgbHex: "#cfcfcf"),  // --s7t = var(--p8t)
        s0on: Color(srgbHex: "#cfcfcf"),  // --s0on = var(--f-text)
        s1on: Color(srgbHex: "#cfcfcf"),  // --s1on = var(--f-text)
        s2on: Color(srgbHex: "#cfcfcf"),  // --s2on = var(--f-text)
        s3on: Color(srgbHex: "#cfcfcf"),  // --s3on = var(--f-text)
        s4on: Color(srgbHex: "#cfcfcf"),  // --s4on = var(--f-text)
        s5on: Color(srgbHex: "#cfcfcf"),  // --s5on = var(--f-text)
        s6on: Color(srgbHex: "#cfcfcf"),  // --s6on = var(--f-text)
        s7on: Color(srgbHex: "#cfcfcf"),  // --s7on = var(--f-text)
        sad: Color(srgbHex: "#4a4a4a"),  // --sad = var(--f-edge)
        felt: nil,  // --felt
        gold: nil,  // --gold
        fEdge: Color(srgbHex: "#4a4a4a"),  // --f-edge
        fFill: Color(srgbHex: "#161616"),  // --f-fill
        fText: Color(srgbHex: "#cfcfcf")  // --f-text
    )

}
