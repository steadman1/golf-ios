import GolfCore
import SwiftUI

// The token access surface (M0 Task 7): `cssTokenNames` and
// `color(forCSSToken:)` read the very properties `Theme` declares, so
// the name set and the color map cannot drift from the declarations —
// `ThemeTests` compares both against `Fixtures/logic/tokens.json`. The
// maps live in extensions of `Theme`, keeping the struct declaration
// itself a pure token table.
extension Theme {
    /// Every CSS custom property this theme declares — the exact name set
    /// `tokens.json` captures for it (Task 4; B §2). The theme-scoped
    /// tokens (`--felt`, `--gold`, `--f-edge`, `--f-fill`, `--f-text`)
    /// appear only on the themes that declare them.
    public var cssTokenNames: Set<String> {
        Self.baseTokenNames.union(themeScopedTokenNames)
    }

    /// The color a CSS custom property names on this theme — nil for the
    /// non-color tokens (`--u`, `--text`, `--round`, `--spring`, `--glide`,
    /// `--home-bar`, `--shadow-alpha`, `--scrim-blur`) and for the
    /// theme-scoped tokens this theme does not declare.
    ///
    /// - Parameter name: the custom property name, `--` prefix included.
    /// - Returns: the resolved color, or nil.
    public func color(forCSSToken name: String) -> Color? {
        colorTokenMap[name]
    }

    /// The theme a `ThemeID` names — one of the five static instances,
    /// nothing else (ui.js:375-383; B §8.1).
    ///
    /// - Parameter id: the theme identifier.
    /// - Returns: the theme.
    public static func resolve(_ id: ThemeID) -> Theme {
        switch id {
        case .golf:
            return .golf
        case .poker:
            return .poker
        case .night:
            return .night
        case .pool:
            return .pool
        case .focus:
            return .focus
        }
    }
}

extension Theme {
    /// The 91 properties every theme declares, in the web's
    /// declaration order (style.css:123-281).
    fileprivate static let baseTokenNames: Set<String> = [
        "--scrim",
        "--scrim-blur",
        "--home-bar",
        "--u",
        "--bg",
        "--edge",
        "--fw",
        "--fw2",
        "--fw3",
        "--fw-text",
        "--accent",
        "--ink",
        "--black",
        "--gray",
        "--flame",
        "--flame-edge",
        "--paper",
        "--red",
        "--red2",
        "--p1",
        "--p1b",
        "--p1t",
        "--p2",
        "--p2b",
        "--p2t",
        "--p3",
        "--p3b",
        "--p3t",
        "--p4",
        "--p4b",
        "--p4t",
        "--p5",
        "--p5b",
        "--p5t",
        "--p6",
        "--p6b",
        "--p6t",
        "--p7",
        "--p7b",
        "--p7t",
        "--p8",
        "--p8b",
        "--p8t",
        "--shadow",
        "--shadow-alpha",
        "--text",
        "--round",
        "--spring",
        "--glide",
        "--c",
        "--c2",
        "--ct",
        "--on-bg",
        "--on-bg2",
        "--scroll-thumb",
        "--p3-edge",
        "--p1-edge",
        "--s4-edge",
        "--s0",
        "--s0b",
        "--s0t",
        "--s1",
        "--s1b",
        "--s1t",
        "--s2",
        "--s2b",
        "--s2t",
        "--s3",
        "--s3b",
        "--s3t",
        "--s4",
        "--s4b",
        "--s4t",
        "--s5",
        "--s5b",
        "--s5t",
        "--s6",
        "--s6b",
        "--s6t",
        "--s7",
        "--s7b",
        "--s7t",
        "--s0on",
        "--s1on",
        "--s2on",
        "--s3on",
        "--s4on",
        "--s5on",
        "--s6on",
        "--s7on",
        "--sad",
    ]

    /// The theme-scoped properties, present only where the theme declares
    /// them (style.css:295-296, 418-420).
    fileprivate var themeScopedTokenNames: Set<String> {
        var names: Set<String> = []
        if felt != nil { names.insert("--felt") }
        if gold != nil { names.insert("--gold") }
        if fEdge != nil { names.insert("--f-edge") }
        if fFill != nil { names.insert("--f-fill") }
        if fText != nil { names.insert("--f-text") }
        return names
    }

    /// The theme's colors by CSS custom-property name — backed by the very
    /// properties `cssTokenNames` lists, so the two cannot drift apart
    /// silently: `ThemeTests` compares both against `tokens.json`.
    fileprivate var colorTokenMap: [String: Color] {
        var map: [String: Color] = [
            "--scrim": scrim,
            "--bg": bg,
            "--edge": edge,
            "--fw": fw,
            "--fw2": fw2,
            "--fw3": fw3,
            "--fw-text": fwText,
            "--accent": accent,
            "--ink": ink,
            "--black": black,
            "--gray": gray,
            "--flame": flame,
            "--flame-edge": flameEdge,
            "--paper": paper,
            "--red": red,
            "--red2": red2,
            "--p1": p1,
            "--p1b": p1b,
            "--p1t": p1t,
            "--p2": p2,
            "--p2b": p2b,
            "--p2t": p2t,
            "--p3": p3,
            "--p3b": p3b,
            "--p3t": p3t,
            "--p4": p4,
            "--p4b": p4b,
            "--p4t": p4t,
            "--p5": p5,
            "--p5b": p5b,
            "--p5t": p5t,
            "--p6": p6,
            "--p6b": p6b,
            "--p6t": p6t,
            "--p7": p7,
            "--p7b": p7b,
            "--p7t": p7t,
            "--p8": p8,
            "--p8b": p8b,
            "--p8t": p8t,
            "--shadow": shadow,
            "--c": c,
            "--c2": c2,
            "--ct": ct,
            "--on-bg": onBg,
            "--on-bg2": onBg2,
            "--scroll-thumb": scrollThumb,
            "--p3-edge": p3Edge,
            "--p1-edge": p1Edge,
            "--s4-edge": s4Edge,
            "--s0": s0,
            "--s0b": s0b,
            "--s0t": s0t,
            "--s1": s1,
            "--s1b": s1b,
            "--s1t": s1t,
            "--s2": s2,
            "--s2b": s2b,
            "--s2t": s2t,
            "--s3": s3,
            "--s3b": s3b,
            "--s3t": s3t,
            "--s4": s4,
            "--s4b": s4b,
            "--s4t": s4t,
            "--s5": s5,
            "--s5b": s5b,
            "--s5t": s5t,
            "--s6": s6,
            "--s6b": s6b,
            "--s6t": s6t,
            "--s7": s7,
            "--s7b": s7b,
            "--s7t": s7t,
            "--s0on": s0on,
            "--s1on": s1on,
            "--s2on": s2on,
            "--s3on": s3on,
            "--s4on": s4on,
            "--s5on": s5on,
            "--s6on": s6on,
            "--s7on": s7on,
            "--sad": sad,
        ]
        if let felt { map["--felt"] = felt }
        if let gold { map["--gold"] = gold }
        if let fEdge { map["--f-edge"] = fEdge }
        if let fFill { map["--f-fill"] = fFill }
        if let fText { map["--f-text"] = fText }
        return map
    }
}
