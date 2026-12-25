import GolfCore
import SwiftUI

/// The five themes — one property per CSS custom property, named after it
/// (DESIGN §8.2; B §2). The values are the web's own token tables: the `:root`
/// blocks at style.css:123-281 for Original and the theme blocks at 292-345
/// (Poker), 346-363 (Pool), 365-415 (Night) and 417-476 (Focus), plus the
/// shared dark-theme overrides at 130-132, 210-219 and 478-490 — all captured
/// in `Fixtures/logic/tokens.json` (Task 4), which `ThemeTests` pins
/// token-for-token. `color-mix()` expressions are resolved at construction by
/// `Color.mix` (DESIGN §8.2); no color literal lives outside `GolfDesign`
/// (§8.2; SwiftLint enforces). The five static instances live in
/// `Theme+Instances.swift`.
///
/// Card and suit colors (B §2.7) are deliberately not here: they are
/// component-scoped literals outside the token set, and the card work adds
/// them beside the card renderer with their own tests — `cssTokenNames`
/// below covers exactly a theme's CSS custom properties, nothing more.
public struct Theme: Sendable, Equatable {
    /// Which theme this is. // web: ui.js:375-383 (THEMES)
    public let id: ThemeID

    // MARK: - Surface, text and effect tokens (B §2.1)

    /// The dim behind results, sheets and dialogs. // web: style.css:123-126
    public let scrim: Color

    /// The blur radius in px behind the scrim. // web: style.css:127; B §2.8
    public let scrimBlur: Int

    /// The room kept for an iPhone's home bar, verbatim. // web: style.css:136-138; B §1.4
    public let homeBar: String

    /// The unit scale, verbatim — `Unit` (GolfCore) is its meaning. // web: style.css:141; B §1.1
    public let u: String

    /// The page color — "the rough"; Pool: the water. // web: style.css:143
    public let bg: Color

    /// The course's color at the screen's top and bottom on phones. // web: style.css:144
    public let edge: Color

    /// Fairway green: the neutral accent — borders, the default sticker fill. // web: style.css:145
    public let fw: Color

    /// Fairway mid tone — dead on the web (no `var(--fw2)` use). // web: style.css:146; B §2.1
    public let fw2: Color

    /// Fairway pale: the neutral panel fill. // web: style.css:147
    public let fw3: Color

    /// Text on a fairway panel. // web: style.css:148
    public let fwText: Color

    /// Secondary text on the bare table — hints, pile labels, the credit. // web: style.css:149
    public let accent: Color

    /// The dark neutral: paper-sticker outlines, the toast border. // web: style.css:150
    public let ink: Color

    /// Primary text on paper — the graph, the results line, the lock on a card. // web: style.css:151
    public let black: Color

    /// Secondary text; the unlit streak flame. // web: style.css:152
    public let gray: Color

    /// The lit win-streak flame. // web: style.css:153
    public let flame: Color

    /// The lit flame's outline — its own orange on the dark themes. // web: style.css:154, 478-485
    public let flameEdge: Color

    /// "Paper": the default sticker outline, the toast and emote fill. // web: style.css:155
    public let paper: Color

    /// Red suits' headings and named cards on the light themes. // web: style.css:156
    public let red: Color

    /// Pale red — dead on the web (no `var(--red2)` use), kept for completeness. // web: style.css:157; B §2.1
    public let red2: Color

    // MARK: - The player palette (B §2.2)

    /// Player 1 — blue; "mine" outside the table. // web: style.css:158; B §2.2
    public let p1: Color

    /// Player 1's pale fill (`--p1b`). // web: style.css:159; B §2.2
    public let p1b: Color

    /// Player 1's text on the pale fill (`--p1t`). // web: style.css:160; B §2.2
    public let p1t: Color

    /// Player 2 — red; the Aces tab. // web: style.css:161; B §2.2
    public let p2: Color

    /// Player 2's pale fill (`--p2b`). // web: style.css:162; B §2.2
    public let p2b: Color

    /// Player 2's text on the pale fill (`--p2t`). // web: style.css:163; B §2.2
    public let p2t: Color

    /// Player 3 — yellow; the Ranked queue. // web: style.css:164; B §2.2
    public let p3: Color

    /// Player 3's pale fill (`--p3b`). // web: style.css:165; B §2.2
    public let p3b: Color

    /// Player 3's text on the pale fill (`--p3t`). // web: style.css:166; B §2.2
    public let p3t: Color

    /// Player 4 — purple; the Flags tab. // web: style.css:167; B §2.2
    public let p4: Color

    /// Player 4's pale fill (`--p4b`). // web: style.css:168; B §2.2
    public let p4b: Color

    /// Player 4's text on the pale fill (`--p4t`). // web: style.css:169; B §2.2
    public let p4t: Color

    /// Player 5 — orange. // web: style.css:170; B §2.2
    public let p5: Color

    /// Player 5's pale fill (`--p5b`). // web: style.css:171; B §2.2
    public let p5b: Color

    /// Player 5's text on the pale fill (`--p5t`). // web: style.css:172; B §2.2
    public let p5t: Color

    /// Player 6 — dark blue; the limited-time modes. // web: style.css:173; B §2.2
    public let p6: Color

    /// Player 6's pale fill (`--p6b`). // web: style.css:174; B §2.2
    public let p6b: Color

    /// Player 6's text on the pale fill (`--p6t`). // web: style.css:175; B §2.2
    public let p6t: Color

    /// Player 7 — lavender. // web: style.css:176; B §2.2
    public let p7: Color

    /// Player 7's pale fill (`--p7b`). // web: style.css:177; B §2.2
    public let p7b: Color

    /// Player 7's text on the pale fill (`--p7t`). // web: style.css:178; B §2.2
    public let p7t: Color

    /// Player 8 — dark green; Pass & Play's seat away from Original. // web: style.css:179; B §2.2
    public let p8: Color

    /// Player 8's pale fill (`--p8b`). // web: style.css:180; B §2.2
    public let p8b: Color

    /// Player 8's text on the pale fill (`--p8t`). // web: style.css:181; B §2.2
    public let p8t: Color

    // MARK: - Shadows, faces and the context triple (B §2.1, §2.4, §2.8)

    /// Every hard shadow on boxes and icon stickers. // web: style.css:183
    public let shadow: Color

    /// The same shadow strength as a number — the sticker letters' shadow opacity. // web: style.css:184; B §4.5
    public let shadowAlpha: Double

    /// The display and body face stack, verbatim. // web: style.css:185-186; B §2.8
    public let text: String

    /// The sticker-numeral face stack, verbatim. // web: style.css:187-189; B §2.8
    public let round: String

    /// The overshooting ease, verbatim. // web: style.css:190; B §2.8
    public let spring: String

    /// The soft-landing ease, verbatim. // web: style.css:191-192; B §2.8
    public let glide: String

    /// The context triple's strong color — `--c: var(--fw)` by default. // web: style.css:193
    public let c: Color

    /// The context triple's pale fill — `--c2: var(--fw3)` by default. // web: style.css:194
    public let c2: Color

    /// The context triple's text on the fill — `--ct: var(--fw-text)` by default. // web: style.css:195
    public let ct: Color

    /// Text that sits straight on the table, not on a panel. // web: style.css:197
    public let onBg: Color

    /// Secondary text straight on the table. // web: style.css:198
    public let onBg2: Color

    // MARK: - Scrollbar and derived edges (B §2.1, §5.13)

    /// The scrollbar pill: halfway between the theme color and its surface. // web: style.css:1123-1130; B §5.13
    public let scrollThumb: Color

    /// The yellow Ranked-queue stickers' outline. // web: style.css:210-219
    public let p3Edge: Color

    /// The blue invitation stickers' outline. // web: style.css:210-219
    public let p1Edge: Color

    /// The orange Quick Play stickers' outline. // web: style.css:210-219
    public let s4Edge: Color

    // MARK: - Seat colors (B §2.3)

    /// Seat 0 — blue (player 1); the same for everyone at a table. // web: style.css:246; B §2.3
    public let s0: Color

    /// Seat 0's pale fill (`--s0b`), aliasing `--p1b`. // web: style.css:247; B §2.3
    public let s0b: Color

    /// Seat 0's text on the pale fill (`--s0t`), aliasing `--p1t`. // web: style.css:248; B §2.3
    public let s0t: Color

    /// Seat 1 — red (player 2); the same for everyone at a table. // web: style.css:249; B §2.3
    public let s1: Color

    /// Seat 1's pale fill (`--s1b`), aliasing `--p2b`. // web: style.css:250; B §2.3
    public let s1b: Color

    /// Seat 1's text on the pale fill (`--s1t`), aliasing `--p2t`. // web: style.css:251; B §2.3
    public let s1t: Color

    /// Seat 2 — yellow (player 3); the same for everyone at a table. // web: style.css:252; B §2.3
    public let s2: Color

    /// Seat 2's pale fill (`--s2b`), aliasing `--p3b`. // web: style.css:253; B §2.3
    public let s2b: Color

    /// Seat 2's text on the pale fill (`--s2t`), aliasing `--p3t`. // web: style.css:254; B §2.3
    public let s2t: Color

    /// Seat 3 — purple (player 4); the same for everyone at a table. // web: style.css:255; B §2.3
    public let s3: Color

    /// Seat 3's pale fill (`--s3b`), aliasing `--p4b`. // web: style.css:256; B §2.3
    public let s3b: Color

    /// Seat 3's text on the pale fill (`--s3t`), aliasing `--p4t`. // web: style.css:257; B §2.3
    public let s3t: Color

    /// Seat 4 — orange (player 5); the same for everyone at a table. // web: style.css:258; B §2.3
    public let s4: Color

    /// Seat 4's pale fill (`--s4b`), aliasing `--p5b`. // web: style.css:259; B §2.3
    public let s4b: Color

    /// Seat 4's text on the pale fill (`--s4t`), aliasing `--p5t`. // web: style.css:260; B §2.3
    public let s4t: Color

    /// Seat 5 — dark blue (player 6); the same for everyone at a table. // web: style.css:261; B §2.3
    public let s5: Color

    /// Seat 5's pale fill (`--s5b`), aliasing `--p6b`. // web: style.css:262; B §2.3
    public let s5b: Color

    /// Seat 5's text on the pale fill (`--s5t`), aliasing `--p6t`. // web: style.css:263; B §2.3
    public let s5t: Color

    /// Seat 6 — lavender (player 7); the same for everyone at a table. // web: style.css:264; B §2.3
    public let s6: Color

    /// Seat 6's pale fill (`--s6b`), aliasing `--p7b`. // web: style.css:265; B §2.3
    public let s6b: Color

    /// Seat 6's text on the pale fill (`--s6t`), aliasing `--p7t`. // web: style.css:266; B §2.3
    public let s6t: Color

    /// Seat 7 — dark green (player 8); the same for everyone at a table. // web: style.css:267; B §2.3
    public let s7: Color

    /// Seat 7's pale fill (`--s7b`), aliasing `--p8b`. // web: style.css:268; B §2.3
    public let s7b: Color

    /// Seat 7's text on the pale fill (`--s7t`), aliasing `--p8t`. // web: style.css:269; B §2.3
    public let s7t: Color

    /// Text on seat 0's solid strong color — white, but dark on yellow. // web: style.css:271; B §2.3
    public let s0on: Color

    /// Text on seat 1's solid strong color — white, but dark on yellow. // web: style.css:272; B §2.3
    public let s1on: Color

    /// Text on seat 2's solid strong color — white, but dark on yellow. // web: style.css:273; B §2.3
    public let s2on: Color

    /// Text on seat 3's solid strong color — white, but dark on yellow. // web: style.css:274; B §2.3
    public let s3on: Color

    /// Text on seat 4's solid strong color — white, but dark on yellow. // web: style.css:275; B §2.3
    public let s4on: Color

    /// Text on seat 5's solid strong color — white, but dark on yellow. // web: style.css:276; B §2.3
    public let s5on: Color

    /// Text on seat 6's solid strong color — white, but dark on yellow. // web: style.css:277; B §2.3
    public let s6on: Color

    /// Text on seat 7's solid strong color — white, but dark on yellow. // web: style.css:278; B §2.3
    public let s7on: Color

    // MARK: - Losing (B §2.1)

    /// "You Lose" letters: a soft, sad purple. // web: style.css:281
    public let sad: Color

    // MARK: - Theme-scoped tokens (B §2.1)

    /// Poker only: the lit middle of the table; no `var(--felt)` use found. // web: style.css:295
    public let felt: Color?

    /// Poker only: antique gold — it feeds `--on-bg2`. // web: style.css:296
    public let gold: Color?

    /// Focus only: every border and sticker outline. // web: style.css:418
    public let fEdge: Color?

    /// Focus only: every panel and button. // web: style.css:419
    public let fFill: Color?

    /// Focus only: every label. // web: style.css:420
    public let fText: Color?

    // MARK: - Theme family

    /// Whether this is one of the web's dark themes — Poker, Night Golf and
    /// Focus: the three the shared dark-theme override blocks key on
    /// (style.css:130-132, 215-219, 478-490; B §8.1's theme list). Original
    /// and Pool are the light themes. The core controls read it for their
    /// quiet dark-theme outlines: `.btn`/`.chip` borders mix toward the fill
    /// (style.css:488-490) and the gear's outline mixes toward the paper
    /// (style.css:986-988).
    ///
    /// web: style.css:488, 986 (the two component rules keyed on the dark set)
    public var isDarkTheme: Bool {
        switch id {
        case .poker, .night, .focus:
            return true
        case .golf, .pool:
            return false
        }
    }

}
