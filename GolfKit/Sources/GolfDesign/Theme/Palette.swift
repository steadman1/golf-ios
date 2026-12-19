import GolfCore
import SwiftUI

// M0 Task 7 — the context triple every surface draws itself from
// (B §2.4; DESIGN §8.2): `--c` (strong: border), `--c2` (pale: fill),
// `--ct` (text on the fill). The web scopes the triple with CSS classes
// (`.c-fw`, `.c-p1`…`.c-p4`, `.c-s0`…`.c-s7`, `.c-silver`, `.c-bronze`,
// `.c-passplay`) and re-points `--c` at the viewer's seat inside the board;
// natively the scoping becomes a value passed down the environment —
// `.golfPalette(.seat(2))` (DESIGN §8.2).

/// The `--c`/`--c2`/`--ct` context triple as a value: one border color, one
/// fill color, one text color. Stickers inside a surface read the surface's
/// `--fill`/`--stroke`, which the surface sets from this triple (B §2.4,
/// §4.10).
public struct Palette: Sendable, Equatable {
    /// `--c` — the strong color: the surface's border and accent (B §2.4).
    public let c: Color
    /// `--c2` — the pale color: the surface's fill (B §2.4).
    public let c2: Color
    /// `--ct` — the text color that sits on `c2` (B §2.4).
    public let ct: Color

    /// Builds a context triple directly.
    ///
    /// - Parameters:
    ///   - c: `--c`, the strong color.
    ///   - c2: `--c2`, the pale fill.
    ///   - ct: `--ct`, the text on the fill.
    public init(c: Color, c2: Color, ct: Color) {
        self.c = c
        self.c2 = c2
        self.ct = ct
    }

    // MARK: - The context factories

    /// The default context triple: `--c: var(--fw); --c2: var(--fw3);
    /// --ct: var(--fw-text)` — what every surface inherits on `:root`
    /// (style.css:193-195; B §2.4), and the same triple the `.c-fw` class
    /// sets (style.css:203-207).
    ///
    /// - Parameter theme: the theme whose fairway colors fill the triple.
    /// - Returns: the fairway context palette.
    public static func context(in theme: Theme) -> Palette {
        Palette(c: theme.fw, c2: theme.fw3, ct: theme.fwText)
    }

    /// The fairway context: `.c-fw` — `--fw` / `--fw3` / `--fw-text`
    /// (style.css:203-207; B §2.4).
    ///
    /// - Parameter theme: the theme whose fairway colors fill the triple.
    /// - Returns: the fairway context palette.
    public static func fw(in theme: Theme) -> Palette {
        context(in: theme)
    }

    /// A seat's context: `.c-s0`…`.c-s7` — the seat colors, which alias the
    /// player palette (`--s0` is `--p1` through `--s7` is `--p8`,
    /// style.css:246-279; B §2.3). Seat colors are fixed per theme; inside
    /// the board "mine" (`--p1`) is a per-table alias of the viewer's seat,
    /// but the seat aliases themselves never move (B §2.3).
    ///
    /// - Parameters:
    ///   - seat: the seat index, 0…7.
    ///   - theme: the theme whose seat colors to read.
    /// - Returns: the seat's context palette.
    public static func seat(_ seat: Int, in theme: Theme) -> Palette {
        switch seat {
        case 0:
            return Palette(c: theme.p1, c2: theme.p1b, ct: theme.p1t)
        case 1:
            return Palette(c: theme.p2, c2: theme.p2b, ct: theme.p2t)
        case 2:
            return Palette(c: theme.p3, c2: theme.p3b, ct: theme.p3t)
        case 3:
            return Palette(c: theme.p4, c2: theme.p4b, ct: theme.p4t)
        case 4:
            return Palette(c: theme.p5, c2: theme.p5b, ct: theme.p5t)
        case 5:
            return Palette(c: theme.p6, c2: theme.p6b, ct: theme.p6t)
        case 6:
            return Palette(c: theme.p7, c2: theme.p7b, ct: theme.p7t)
        case 7:
            return Palette(c: theme.p8, c2: theme.p8b, ct: theme.p8t)
        default:
            preconditionFailure("seat must be 0...7, got \(seat)")
        }
    }

    /// A player's context: `.c-p1`…`.c-p4` — `--pN` / `--pNb` / `--pNt`
    /// (style.css:573-592; B §2.2). The home screen's tabs read these:
    /// Flags `c-p4`, You `c-p1`, Play `c-p3`, Watch `c-s4`, Aces `c-p2`
    /// (tabs.js:7-13; B §2.4).
    ///
    /// - Parameters:
    ///   - player: the player index, 1…4.
    ///   - theme: the theme whose player colors to read.
    /// - Returns: the player's context palette.
    public static func player(_ player: Int, in theme: Theme) -> Palette {
        switch player {
        case 1:
            return Palette(c: theme.p1, c2: theme.p1b, ct: theme.p1t)
        case 2:
            return Palette(c: theme.p2, c2: theme.p2b, ct: theme.p2t)
        case 3:
            return Palette(c: theme.p3, c2: theme.p3b, ct: theme.p3t)
        case 4:
            return Palette(c: theme.p4, c2: theme.p4b, ct: theme.p4t)
        default:
            preconditionFailure("player must be 1...4, got \(player)")
        }
    }

    /// Silver — second on the split recap's podium. Not themed: the same on
    /// every theme (style.css:594-597; B §2.4).
    public static let silver = Palette(
        c: Color(srgbHex: "#a7b1bb"), c2: Color(srgbHex: "#eef1f4"), ct: Color(srgbHex: "#4a545e")
    )

    /// Bronze — third on the split recap's podium. Not themed: the same on
    /// every theme (style.css:598-602; B §2.4).
    public static let bronze = Palette(
        c: Color(srgbHex: "#d2812f"), c2: Color(srgbHex: "#f9e4cc"), ct: Color(srgbHex: "#6e421a")
    )

    /// Pass & play's context. The web rule `.c-passplay` is written under
    /// `:root:not([data-theme])` — Original only — and sets the fairway
    /// triple; on Pool and the dark themes the rule does not apply and the
    /// `.c-s7` it is always written together with shows: the 8th seat's dark
    /// green (style.css:568-572; B §2.4).
    ///
    /// - Parameters:
    ///   - theme: the theme whose colors fill the palette.
    ///   - id: the theme the web rule keys on — `.golf` wears the fairway,
    ///     every other theme the 8th seat.
    /// - Returns: the fairway palette on Original, seat 7 everywhere else.
    public static func passPlay(in theme: Theme, id: ThemeID) -> Palette {
        id == .golf ? fw(in: theme) : seat(7, in: theme)
    }
}
