# Appendix C1 — Game table: layout, rendering, animation

Verified against commit **`4b87c8f` (patch 1.7.0)**.

Scope: everything the table *shows* and how it *moves*: the rendering half of `web/board.js` (lines 1-3727, plus `paintSelection`'s visuals at 3873-3921 and the first-puzzle tooltip at 4748-4778), `web/motion.js` (all), and the table parts of `web/style.css` (2014-3759, 3906-5499, 6272-6494, 6962-6973, 9289-9388, 10143-10214, 10666-10689, 11595-11927). Input handling (drag, tap, staging, swipe detection, the new rules' interactions, the rules sheet) is Appendix C2; C2-owned functions are referenced here only where they trigger a visual this appendix specifies.

Inside those line ranges but owned elsewhere: the results of the Daily Puzzle, Rule Puzzles and Puzzle Rush (`renderPuzzle`, `renderRulePuzzle`, `playPuzzleLevel`, `renderRaceResult`) are Appendix F; the Rule Draft overlay (`renderDraft` and friends) and the Tutorial's coach are Appendix G; choosing card designs (Your Deck) is Appendix H. This appendix owns how their *table* looks (§15) and how every card face is drawn (§2).

Citations are `file:line`. `style.css` is `web/style.css`, `board.js` is `web/board.js`, `motion.js` is `web/motion.js`.

Section numbers are permanent. New sections (15-17) stand between §13 and §14 so that the open items stay last under their old number.

---

## 0. Conventions, units, scaling

### 0.1 The unit `--u` and `rem`

| Item | Value | Source |
|---|---|---|
| Design frame | 402 × 874 design px; `1rem = 10 design px` | style.css:1-5 |
| Root font size | `font-size: calc(var(--u) * 10)` → `1rem = 10u` | style.css:142 |
| `--u` outside the table | `min(1px, 100vw / 402)` | style.css:141 |
| `--u` at the table, phone layout (`:root.in-game`) | `min(100vw / 402, 100dvh / 880, 1.5px)` | style.css:200-202 |
| `--u` at the table, wide layout | `min(100vw / 620, 100dvh / 860, 1.6px)` | style.css:6280-6283 |
| Wide layout applies when | `@media (min-width: 760px)` — **by width alone**; a touch-only tablet, or a phone on its side, gets it too | style.css:6272-6274 |
| `in-game` class set | on every `renderBoard()`; removed when leaving the table | board.js:1057, app.js:606 |
| Page while in-game | `overflow: hidden; height: 100%; position: fixed; inset: 0; user-select: none` (no scrolling, no text selection) | style.css:633-641 |
| Viewport | `width=device-width, initial-scale=1, viewport-fit=cover` — `100vw`/`100dvh` are the full screen, safe areas included | index.html:6-9 |

**This is the whole "fit the screen without scrolling" mechanism**: every table dimension is in `rem`, and `rem` is derived from the smaller of (screen width ÷ 402) and (screen height ÷ 880), capped at 1.5 px per unit. There is no other scaling, no media-query resizing of the phone layout, and no scroll container.

iOS computation (points = CSS px):

```
phone:  u = min(W / 402, H / 880, 1.5)        rem = 10 * u
wide:   u = min(W / 620, H / 860, 1.6)        rem = 10 * u      (W ≥ 760)
```

`W`,`H` = full screen size including safe areas. Worked example, 402 × 874 pt: `u = min(1, 0.9932, 1.5) = 0.9932`, `rem = 9.932 pt`, table width `40.2rem = 399.3 pt`, centered (1.4 pt margin each side).

Porting note: since 1.5.0 the breakpoint no longer asks for a hover-capable pointer. **Every screen at least 760 px wide shows the wide layout**: every iPad but the mini in portrait (744 pt), and a large iPhone in landscape. (At 1.4.0 no touch device ever saw it.) Two consequences to preserve or decide on (§14): an iPad in portrait has no room for the action bar beside the table and **cuts part of it off at the screen's left edge** (§1.11), and an iPhone in landscape gets a very small table (`u` = height ÷ 860).

Quantities that are **not** in rem (raw CSS px, do not scale with `u`): the flyer arc/duration formula (§4.5), `SLIDE_BLUR` (§11), the cycle-name SVG (it is in SVG units inside a `12rem` box, so it *does* scale), callout clamps of 6/10/20 px (§8.2), chart tooltip offset 8 px (§10.6), the burn's fixed 84 × 118 field (§4.11), drag constants (C2).

### 0.2 Color roles and themes

A colored element takes three custom properties from its color class: `--c` (primary), `--c2` (pale/secondary), `--ct` (text on `--c2`) (style.css:193-195, 491-592). Stickers read `--fill` / `--stroke` (icons: style.css:795-801; letters: style.css:836-845). Token values per theme are in Appendix B; the table-specific mappings are:

| Class | `--c` / `--c2` / `--ct` | Source |
|---|---|---|
| `c-s0` … `c-s7` | `--sN` / `--sNb` / `--sNt` (seat N) | style.css:491-530 |
| `c-p1` | `--p1` / `--p1b` / `--p1t` | style.css:573-577 |
| `c-p2`,`c-p3`,`c-p4` | `--p2…`, `--p3…`, `--p4…` | style.css:578-592 |
| `c-fw` | `--fw` / `--fw3` / `--fw-text` | style.css:203-207 |

Seat tokens: `--s0..--s7` = `--p1..--p8` (blue, red, yellow, purple, orange, dark blue, lavender, dark green) (style.css:246-270). Text on a solid seat color `--sNon`: `#fff` except seat 2 → `var(--p3t)` and seat 6 → `var(--p7t)` on Original (style.css:272-279); Poker: `--s2on`,`--s6on` = `#fff` (style.css:333-334); Night: `--s2on: var(--p3b)`, `--s6on: var(--p7b)` (style.css:403-404); Focus: all `var(--f-text)` (style.css:460-467).

**"Mine" is re-pointed inside the table**: the board element carries `data-seat = viewer % 8` (board.js:706) and `.board[data-seat="N"]` (N = 1..7) redefines `--p1`,`--p1b`,`--p1t` to seat N's tokens (style.css:531-565). Therefore, anywhere inside the table, `--p1` / `c-p1` = the viewer's own seat color (selection outline, drop targets, move labels, side-action stickers, the desktop action bar, "Ready"/"Rematch" button, the mini "Results" button, the callout on your side).

`--spring` = `cubic-bezier(0.34, 1.56, 0.64, 1)` (style.css:190). `--shadow` = `rgb(0 0 0 / 0.25)` Original, `/0.45` Poker & Night, `/0.6` Focus (style.css:183, 338, 409, 473).

"Dark themes" below means `data-theme` ∈ {`poker`, `night`, `focus`}; "Original" means no `data-theme`.

**Pool** (`data-theme="pool"`, new in 1.5.0; unlocked by a flag, H) is a *light* theme: wherever this appendix gives an Original value and no Pool value, **Pool uses Original's** — card faces and backs, seat colors, `--shadow`, `--paper`, `--ink`, flame. What differs at the table (style.css:345-360): `--scrim: rgb(6 48 50 / 0.55)`; `--bg` and `--edge` `#a8ecea`; `--fw #22bdb4`, `--fw2 #6fd9d2`, `--fw3 #c6f4f1`, `--fw-text #08403c` (the results panel, draw letters, friends list); `--accent #2a958e` (the pile labels); `--on-bg2 #14756f` (a burned place's outline). Over the whole screen, **above every layer of the table** (`z-index: 1000`, never takes a tap), drift two layers of caustics: `assets/caustics.svg` tiled at 480 px, opacity 0.19, sliding one tile down-right in 38 s; and tiled at 640 px, opacity 0.13, sliding one tile up-left in 52 s; both linear, forever, still under reduced motion (style.css:676-734). The backdrop is Appendix B's.

### 0.3 Reduced motion

`reducedMotion.matches` is true when the device asks for it **or** when Settings > Reduce motion is on (`prefs.reduceMotion`; motion.js:5-11). Everything below that says "reduced motion" means either. The stylesheet covers the setting with `:root.reduce-motion` rules beside its media queries (style.css:6475-6494); the few that are missing are listed in §4.10.

---

## 1. Table anatomy & layout

### 1.1 Element tree (as mounted, board.js:627-701)

```
.board[data-board][data-seat]                      fixed, full height, column, space-between
├─ section.b-top                                   OPPONENT SIDE (row)
│  ├─ .race-panel[data-race] (hidden)              Puzzle Rush standings (§15.4)
│  ├─ .b-main                                      (left)  column
│  │  ├─ .tag.race-bar.c-s5[data-race-bar] (hidden) Puzzle Rush title bar (§15.4)
│  │  ├─ button.tag.tag-rules[data-rules-for=opp]  rules bar: .tag-in > .txt + .icons
│  │  └─ .hand[data-hand=opp]                      6 × button.slot  (tilts HAND_TILT[1])
│  └─ .b-side                                      (right) column, centered
│     ├─ .tag.tag-score.race-time.c-s5[data-race-time] (hidden)  Puzzle Rush clock (§15.4)
│     ├─ button.tag.tag-score[data-score-for=opp]  .tag-in (name/odds/score) + .watch-badge + .turn-label("Up next")
│     ├─ span.tag-avatar[data-avatar-for=opp]
│     ├─ .turn-slot[data-turn-slot]                3rem gap reserved for the turn tooltip
│     └─ .side-row
│        ├─ .streak[data-practice-streak] (hidden by default)
│        └─ .cycle-wrap
│           ├─ button.cycle[data-cycle-next] (hidden by default): .cycle-ico + .cycle-name
│           └─ .cycle-emotes[data-emote-others]
├─ section.b-mid                                   PILES (row)
│  ├─ .pile                                        go-fish pile
│  │  ├─ .pile-label[data-draw-label]
│  │  └─ .pile-area
│  │     ├─ button.slot.under    ref ["under",null]   --rot 97deg
│  │     ├─ button.slot          ref ["draw",null]    --rot 84deg
│  │     ├─ button.slot.is-face.held ref ["held",null] --rot 88deg
│  │     └─ .pile-side.left[data-side-actions]: Undo(hidden) · Flip · Draw
│  └─ .pile                                        discard pile
│     ├─ .pile-label  "discards"
│     └─ .pile-area
│        ├─ button.slot.is-face  ref ["discard",null] --rot 90.6deg
│        └─ .pile-side[data-side-actions]: Confirm(hidden) · Swap · Discard · End Turn
├─ .bottom-wrap
│  ├─ section.b-bottom                             YOUR SIDE (row)
│  │  ├─ .b-side                                   (left) column, centered
│  │  │  ├─ .board-extra                           (absolute) queue badge
│  │  │  ├─ .board-btns: gear button, emote button
│  │  │  ├─ span.tag-avatar[data-avatar-for=me]
│  │  │  └─ button.tag.tag-score.c-p1[data-score-for=me]  … .turn-label("Your turn")
│  │  └─ .b-main                                   (right) column
│  │     ├─ .hand[data-hand=me]                    6 × button.slot (tilts HAND_TILT[0])
│  │     └─ button.tag.tag-rules.c-p1[data-rules-for=me]
│  └─ .actionbar[data-actionbar]                   wide layout only (absolute, left of the table)
├─ aside.board-friends[data-board-friends] (hidden) your friends, large screens only (§16.1)
├─ .callout (hidden)                               turn/prompt tooltip
├─ .layer[data-emote-pop]                          emote tray
├─ .layer[data-emote-layer]                        emote bubbles
├─ .layer[data-summary]                            results
├─ .layer[data-modal]                              Beggars / Fantastic 4 dialogs
├─ .draft-overlay[data-draft] (hidden)             Rule Draft (Appendix G)
└─ .tutor[data-tutor] (hidden)                     the Tutorial's coach (Appendix G)
```

`.board > .layer { display: contents }` (style.css:2025-2027): the four layers add no box; their children are absolutely/fixed positioned against the board/screen.

Note the mirrored arrangement: the opponent's hand is on the **left** with their score column on the **right**; your score column is on the **left** with your hand on the **right**. The opponent's hand is *not* rotated or mirrored: slot index 0 is top-left in both hands.

### 1.2 Board frame

| Property | Phone | Wide | Source |
|---|---|---|---|
| `.board` | `position: fixed; inset: 0; margin: 0 auto; width: 40.2rem; display: flex; flex-direction: column; justify-content: space-between; touch-action: none` | `width: 62rem` | style.css:2015-2024, 6284-6286 |
| In-flow children | `.b-top` (top edge), `.b-mid`, `.bottom-wrap` (bottom edge); all `flex: none` | same | style.css:2028-2034, 2627 |
| Vertical distribution | free height = screen height − (`b-top` + `b-mid` + `bottom-wrap` heights); **half above `b-mid`, half below**. If negative, items stack from the top without shrinking and `bottom-wrap` overflows the bottom (clipped by the page's `overflow: hidden`) | same | CSS `space-between` semantics |

The board is horizontally centered; height is the full screen (top tags extend under the status bar, bottom tags under the home indicator, each padding itself by the safe-area inset, §1.4).

### 1.3 Rows and columns

| Element | Phone | Wide | Source |
|---|---|---|---|
| `.b-top`, `.b-bottom` | `display: flex; gap: 0.8rem; padding: 0 0.8rem` | `justify-content: center; gap: 1.6rem; padding: 0` | style.css:2028-2034, 6287-6292 |
| `.b-top` cross-axis | `align-items: flex-start` | same | style.css:2035-2037 |
| `.b-bottom` cross-axis | `align-items: flex-end` | same | style.css:2038-2040 |
| `.b-main` | `width: 28.066rem; flex: none; column; gap: 0.8rem` | same | style.css:2041-2047 |
| `.b-side` | `flex: 1; min-width: 0; column; align-items: center; gap: 0.8rem` → width `40.2 − 1.6 − 0.8 − 28.066 = 9.734rem` | `flex: 0 0 11.4rem` | style.css:2048-2055, 6297-6300 |
| Row content width | 38.6rem (fills the board minus padding) | `11.4 + 1.6 + 28.066 = 41.066rem`, centered in 62rem | derived |
| `.b-bottom .b-side` | `position: relative` (anchor for `.board-extra`) | same | style.css:3737-3739 |

Horizontal positions, measured from the board's left edge:

| | Phone | Wide |
|---|---|---|
| Opponent `.b-main` | 0.8 → 28.866rem | 10.467 → 38.533rem |
| Opponent `.b-side` | 29.666 → 39.4rem | 40.133 → 51.533rem |
| Your `.b-side` | 0.8 → 10.534rem | 10.467 → 21.867rem |
| Your `.b-main` | 11.334 → 39.4rem | 23.467 → 51.533rem |

### 1.4 Tags (score tag and rules bar)

Shared `.tag` (style.css:2056-2068): `display: block; width: 100%; background: var(--c); color: var(--ct); --fill: var(--c); --stroke: var(--paper); transition: background 0.3s; text-align: left`. Inner panel `.tag > .tag-in` (style.css:2149-2159): `display: flex; align-items: center; justify-content: space-between; background: var(--c2); padding: 1.2rem; min-height: 6.018rem; overflow: hidden; transition: background 0.3s`. Children of `.tag-in` never take the pointer; the whole tag is the button (style.css:2168-2170).

| Tag | Padding (frame thickness) | Tag radius | `.tag-in` radius | Source |
|---|---|---|---|---|
| Opponent rules bar (`.b-top .tag-rules`) | top `env(safe-area-inset-top)`, sides `0.8rem`, bottom `0.8rem` | `0 0 2.4rem 2.4rem` | `0 0 1.6rem 1.6rem` | style.css:2062-2063, 2099-2101, 2154, 2171-2173 |
| Opponent score tag (`.b-top .tag-score`) | top `env(safe-area-inset-top)`, sides `0.8rem`, bottom `2.6rem` (the "chin", holds the turn label) | `0 0 2.4rem 2.4rem` | `0 0 1.6rem 1.6rem` | style.css:2096-2098, 2171-2173 |
| Your rules bar (`.b-bottom .tag-rules`) | top `0.8rem`, sides `0.8rem`, bottom `0` | `2.4rem 2.4rem 0 0` | `1.6rem 1.6rem 0 0` | style.css:2174-2177, 2181-2190 |
| Your score tag (`.b-bottom .tag-score`) | top `2.6rem` (band for the turn label), sides `0.8rem`, bottom `0` | `2.4rem 2.4rem 0 0` | `1.6rem 1.6rem 0 0` | style.css:2174-2180, 2184-2190 |

**The inner panel of your tags runs off the bottom of the screen.** Its own bottom padding is `calc(1.2rem + var(--home-bar))` (both tags; style.css:2184-2190), with `--home-bar = max(0px, env(safe-area-inset-bottom) − 2rem)` (style.css:133-139). So the home-indicator area is filled with the panel's pale `--c2` between two 0.8rem side borders, not with a band of the frame's color, and the tag content sits 2rem lower than a full safe-area inset would put it.

The opponent's tags hang flush from the top edge of the screen and yours stand flush on the bottom edge, in **both** layouts (the wide layout no longer rounds the foot of yours; style.css:6301).

**Rules bar content** (style.css:2191-2205): `.txt` — `font-size: 1.6rem; line-height: 1.4; white-space: nowrap` (always two lines, so 4.48rem tall; with the 1.2rem padding the panel is 6.88rem, taller than its 6.018rem minimum); `.icons` — `display: flex; align-items: center`, each sticker after the first `margin-left: -0.6rem`. Text left, icons right (`justify-content: space-between`). Pressed: `.tag-in { filter: brightness(0.96) }`. Font is the body font `700 1.6rem/1.4 var(--text)` (style.css:626).

**Score tag content** `.tag-score > .tag-in` (style.css:2163-2166, 2206-2212): `flex-direction: column; justify-content: center; gap: 1rem; padding: 1.2rem 0.6rem; min-height: 10.71rem; overflow-x: visible; overflow-y: clip` (the rolling digits are clipped at the panel's top and bottom only). Inner width: phone `9.734 − 1.6 = 8.134rem`; wide `9.8rem`.

| Part | Style | Source |
|---|---|---|
| `.who` (name) | `font-size: 1.6rem; line-height: 1.4; text-align: center; max-width: 100%; margin: -0.52rem 0;` two-line clamp (`-webkit-line-clamp: 2`), `overflow-wrap: anywhere; overflow: hidden`. A name too long for one line takes a second and **the tag grows by one line (2.24rem)**. A break opportunity is put between a lower-case and an upper-case letter, so `PuzzleBot` breaks as `Puzzle` / `Bot` (board.js:1856-1857) | style.css:2214-2226 |
| `.score` | `display: flex; flex-direction: column; align-items: center; gap: 0.4rem; padding: 0.4rem 0.3rem; font-family: var(--round); position: relative; z-index: 1` | style.css:2227-2234, 2272-2275 |
| `.score .digits` | `display: flex; justify-content: center; align-items: center; height: 3.5rem` | style.css:2235-2240 |
| each digit `.stk` | `font: 700 4.8rem/1 var(--round); letter-spacing: -0.144rem; --sw: 0.8rem; padding-inline: 0.6rem; margin-inline: -0.6rem calc(-0.6rem - 0.12rem); transform: rotate(2deg)`; even children `rotate(-2deg)`; last child `margin-right: -0.6rem` | style.css:2244-2257 |
| `.digits.long` (3+ characters) | digit `font-size: 3.6rem` | style.css:2258-2260 |
| `.pts` | `font: 700 2rem/1 var(--round); letter-spacing: -0.06rem; --sw: 0.6rem; height: 1.4rem; display: flex; align-items: center` | style.css:2261-2268 |
| Sticker colors | Original: `--fill: var(--c)` (seat color), `--stroke: var(--paper)`. Dark themes, for `.tag-avatar`, `.tag-score .score`, `.watch-badge`: `--fill: var(--c2); --stroke: var(--c)` | style.css:2064-2065, 2427-2430 |

With a one-line name the content is exactly `1.2 (name) + 1 + 6.1 (score block) + 2.4 (padding) = 10.7rem` ≈ the 10.71rem minimum, so the score tag is `10.71 + 2.6 = 13.31rem` tall plus its safe-area padding.

**Turn label** (`.turn-label`, style.css:2074-2123): `position: absolute; height: 2.6rem; display: grid; place-items: center; font: 800 1.2rem/1 var(--round); letter-spacing: 0.03em; text-transform: uppercase; white-space: nowrap; pointer-events: none`.

| | Yours | Opponent's |
|---|---|---|
| Position | top band of the tag: `inset: 0 0 auto` (inside the 2.6rem top padding) | bottom band (chin): `inset: auto 0 0` |
| Hidden state | `opacity: 0; transform: translateY(0.5rem) scale(0.7)` | `opacity: 0; transform: translateY(-0.5rem) scale(0.7)` |
| Shown state (tag has `my-turn`, `their-turn` or `up-next`) | `opacity: 1; transform: none` | same |
| Transition | `opacity 0.2s, transform 0.4s var(--spring)` | same |
| Color, `my-turn` / `their-turn` | `#fff`, `mix-blend-mode: normal` | same |
| Color, `up-next` | `#000` with `mix-blend-mode: multiply` at `opacity: 0.45` (a darker shade of the frame) | same |
| `clock-low` (the last 15 s of a move, §5.9) | shown, `#fff`, `mix-blend-mode: normal`, flashing (style.css:2124-2140) | same |

**Your-turn pulse** (style.css:2141-2148): `.tag.my-turn { animation: turn-pulse 0.9s ease-in-out infinite alternate }`, to `background-color: color-mix(in srgb, var(--c) 93%, black)`. Applies to both of your tags. Off under reduced motion (style.css:6461).

**Offline marker** (style.css:2512-2522): `.tag-score.offline > .tag-in::after { content: "⌁"; position: absolute; top: 0.1rem; right: 0.6rem; font-size: 1.4rem; line-height: 1 }` (U+2301, top-right corner of the inner panel).

**Watcher badge** (`.watch-badge`, style.css:5104-5132): `position: absolute; right: -0.4rem; z-index: 3; display: flex; align-items: center; gap: 0; --fill: var(--c); --stroke: var(--paper)`. Yours: `top: -1rem`. Opponent's: `top: auto; bottom: -0.2rem`. Eye icon forced to `2.1rem × 2.1rem`, `margin: 0 -0.1rem 0 0`; count `.stk { font: 700 1.6rem/1 var(--round); --sw: 0.45rem }`.

### 1.5 Avatars (style.css:2412-2438)

`.tag-avatar`: `position: relative; z-index: -1` (behind the score tag it peeks out from); `display: grid; place-items: center; --fill: var(--c); --stroke: var(--paper); pointer-events: none; rotate: -6deg`. Content: the avatar's icon as a sticker at size 54 (board.js:1838-1840).

| | Yours (`.b-bottom`) | Opponent's (`.b-top`) |
|---|---|---|
| Margin | `0.4rem 0 -1.6rem` (dips 1.6rem − 0.8rem gap = 0.8rem behind the top of your tag) | `-1rem 0 0` (rises 1rem − 0.8rem gap = 0.2rem behind the bottom of their tag) |
| Rotation | `-6deg` | `174deg` (hangs upside down) |
| Sticker shadow offset | default `0.3rem 0.3rem` | `--shx: -0.3rem; --shy: -0.3rem` (so it still falls down-right on screen) |

### 1.6 Opponent column: turn slot, streak, cycle button

| Element | Geometry | Source |
|---|---|---|
| `.turn-slot` | `flex: none; width: 100%; height: 3rem` — empty; the turn tooltip is centered on it (§8.2) | style.css:2441-2445 |
| `.side-row` | `display: flex; align-items: center; justify-content: center; gap: 0.4rem; max-width: 100%` | style.css:2448-2454 |
| Both streak and cycle visible | each gets `zoom: 0.72`; alone, either is full size | style.css:2456-2459 |
| `.streak` | `display: flex; flex-direction: column; align-items: center; gap: 0.2rem; margin-top: 0` (in the row); details §7 | style.css:2460-2510 |
| `.cycle-wrap` | `position: relative; display: grid; justify-items: center; max-width: 100%` | style.css:2534-2539 |
| `.cycle` | `position: relative; display: flex; flex-direction: column; align-items: center; color: var(--ct); --fill: var(--c2); --stroke: var(--c); touch-action: none`. Icon `arrow.trianglehead.2.clockwise.rotate.90` at size 44 | style.css:2523-2533, board.js:1928-1930 |
| `.cycle-name` | `position: absolute; left: 50%; top: 50%; width: 12rem; height: 12rem; translate: -50% -50%; pointer-events: none` — a 12rem square centered on the button holding the arc text (§11.4) | style.css:2541-2549 |
| Pressed | `.cycle:active .ico { transform: scale(0.86) }`, `transition: transform 0.45s var(--spring)` | style.css:2577-2588 |
| Color change | icon paths and the name's `fill`/`stroke` transition over `0.4s` | style.css:2569-2571, 2581-2585 |

### 1.7 Hands and card slots

| Item | Value | Source |
|---|---|---|
| `.hand` | `display: grid; grid-template-columns: repeat(3, 1fr); gap: 0.8rem` | style.css:2614-2618 |
| Hand slot | `width: 100%; height: auto; aspect-ratio: 88.22 / 123` → `8.822rem × 12.3rem` | style.css:2660-2664 |
| Hand size | `28.066rem × 25.4rem` (2 rows) | derived |
| Slot index → cell | column `i % 3`, row `floor(i / 3)`; slot origin = hand origin + (`col × 9.622rem`, `row × 13.1rem`) | board.js:630-631, 856 |
| Base `.slot` | `position: relative; display: block; width: 8.822rem; height: 12.3rem; border-radius: 1.6rem; outline-offset: 0.1rem; touch-action: none` | style.css:2650-2659 |
| Card aspect ratio | 88.22 : 123 (≈ 0.7172). Art PNGs are 180 × 249 px, stretched `100% 100%` | style.css:2663, 2781 |
| Card face box | `.face { inset: -0.1rem }` → drawn `9.022rem × 12.5rem` (0.1rem larger than the slot on every side), `border-radius: 1.6rem` | style.css:2776-2783 |

**Static tilts** `HAND_TILT` (degrees, set as `--rot` on each slot; board.js:99-102, 538-539, 639, 687):

| Slot index | 0 | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|---|
| Your hand (`HAND_TILT[0]`) | −0.6 | 0.6 | −0.4 | −0.8 | −0.4 | 0.5 |
| Opponent's hand (`HAND_TILT[1]`) | −0.4 | 0.6 | −0.4 | −0.8 | −0.4 | 0.5 |

Positive = clockwise (CSS `rotate`). Rotation is about the card's center.

### 1.8 Piles (style.css:2619-2647, 2665-2677)

| Item | Phone | Wide | Source |
|---|---|---|---|
| `.b-mid` | `display: flex; justify-content: center; align-items: flex-start; gap: 1.6rem; padding: 0 2rem 0 0.8rem; position: relative` (the pair sits 0.6rem left of center) | `gap: 5.6rem; padding: 0 0.8rem` | style.css:2619-2629, 6293-6296 |
| `.pile` | `display: flex; flex-direction: column; align-items: center; gap: 0.8rem` | same | style.css:2630-2635 |
| `.pile-label` | `font-size: 1.6rem; line-height: 1.2rem; height: 1.2rem; color: var(--accent); white-space: nowrap` | same | style.css:2636-2642 |
| `.pile-area` | `position: relative; width: 12.39rem; height: 8.95rem` | same | style.css:2643-2647 |
| `.b-mid` height | `1.2 + 0.8 + 8.95 = 10.95rem` | same | derived |
| Pile slot | `position: absolute; left: 50%; top: 50%; margin: -6.15rem 0 0 -4.411rem` (an upright 8.822 × 12.3rem slot centered on the area) | same | style.css:2665-2670 |
| Held slot | `margin: -6.6rem 0 0 -4.8rem; z-index: 2` → its center is offset `(−0.389rem, −0.45rem)` from the go-fish pile's center, drawn above the pile | same | style.css:2674-2677 |
| `.slot.under` | `pointer-events: none`; `aria-hidden`, not focusable | same | style.css:2671-2673, board.js:837-841 |

Pile rotations (`--rot`, board.js:656-658, 667) — the cards **lie sideways**:

| Slot | `--rot` | Initial classes | Meaning |
|---|---|---|---|
| `["under", null]` | `97deg` | `under` | second card of the go-fish pile, fanned under the top one |
| `["draw", null]` | `84deg` | — | top of the go-fish pile (face down) |
| `["held", null]` | `88deg` | `is-face held` | the drawn card, face up on top of the go-fish pile |
| `["discard", null]` | `90.6deg` | `is-face` | top of the discard pile (face up) |

Pile slots have a resting shadow (`--rest: 0.8; --base: 0.3rem`, §2.6); hand slots do not.

Labels: go-fish pile label text `go-fish pile (${g.draw_count})` (board.js:1945-1946); discard label `discards` (board.js:666).

Each `.pile` is as wide as the wider of its label and its 12.39rem area, so the go-fish pile's width follows the number of digits in its count. Measured in the running client (Chromium and WebKit agree to 0.01rem):

| Count | Label width | Go-fish `.pile-area` (phone) | Discard `.pile-area` (phone) | Discard `.pile-area` (wide) |
|---|---|---|---|---|
| 0-9 | 12.33rem | 6.31 → 18.70rem | 20.30 → 32.69rem | 33.80 → 46.19rem |
| 10-99 | 13.37rem | 6.31 → 18.70rem | 20.79 → 33.18rem | 34.29 → 46.68rem |
| 100+ | 14.41rem | 6.31 → 18.70rem | 21.31 → 33.70rem | 34.81 → 47.20rem |

(From the board's left edge.) The go-fish area never moves (wide: 15.81 → 28.2rem); **the discard pile steps about 0.5rem left when the count drops below 100, and again below 10**, with no animation.

### 1.9 Side actions beside the piles (style.css:3654-3727)

`.pile-side`: `position: absolute; top: 50%; z-index: 5; display: grid; justify-items: center; gap: 0.3rem; --out: 3.2rem` (wide: `--out: 5.4rem`, style.css:6417-6419).

| Column | Position | Center line |
|---|---|---|
| Right of the discard pile | `left: calc(100% + var(--out)); transform: translate(-50%, -50%)` | `--out` to the right of the discard `.pile-area`'s right edge, vertically centered on it |
| Left of the go-fish pile (`.left`) | `right: calc(100% + var(--out) + 0.45rem); transform: translate(50%, -50%)` | `--out + 0.45rem` to the left of the go-fish `.pile-area`'s left edge |

Center lines from the board's left, with a two-digit go-fish count: phone 2.66rem and 36.38rem; wide 9.96rem and 52.08rem (the right one moves with the discard pile, §1.8).

`.side-act` (every button in these columns): `display: flex; flex-direction: column; align-items: center; gap: 0.2rem; color: var(--p1t); font-size: 1.4rem; line-height: 1.3; white-space: nowrap; --fill: var(--p1); --stroke: var(--paper); transition: transform 0.28s var(--spring); animation: pop 0.4s var(--spring)`. Dark themes: `color: var(--on-bg)`. Wide: `font-size: 1.6rem` (style.css:6414-6416).

| Button | Icon | Icon size / stroke | `.act-ico` height | Label font | Appear animation | Source |
|---|---|---|---|---|---|---|
| Undo | `delete.left.fill` | 30 / `sw: 4` | `4.6rem` | 1.4rem (wide 1.6rem) | `pop` over `0.16s` | board.js:660, style.css:3692-3700 |
| Confirm | `checkmark.circle.fill` | 30 / `sw: 4` | `4.6rem` | 1.4rem (wide 1.6rem) | `pop` over `0.16s` | board.js:669 |
| Flip / Draw / Swap / Discard / End Turn (`.bar-act`) | see §8.3 | 24 / `sw: 3.4` | `3.5rem` | `1.3rem` | `pop` over `0.4s` | board.js:559-562, style.css:3706-3711 |

`pop` keyframes: `from { scale: 0.6; opacity: 0 }` (style.css:3628-3633); it replays each time a button goes from hidden to shown. Disabled: `opacity: 0.35`. Pressed: `transform: scale(0.9)`, `transition-duration: 0.08s`. `.side-label`: `display: flex; align-items: center; gap: 0.4rem` (controller glyph, then the word); pad glyph height `2rem`.

Wide layout: `.pile-side .bar-act { display: none }` — only Undo and Confirm appear beside the piles; the five actions live in the action bar (style.css:6411-6413).

### 1.10 Your column: gear, emote button, queue badge

| Element | Geometry | Source |
|---|---|---|
| `.board-btns` | `display: flex; flex-direction: column; align-items: center; gap: 0.8rem` | style.css:3728-3733 |
| Gear button | `.icon-btn[data-game-menu]`, `aria-label="Table menu"`, icon `gear` size 44, controller tag `start` hung `under` | board.js:680 |
| Emote button | `.icon-btn[data-emotes]`, `aria-label="Quick emotes"`, icon `text.bubble.fill` size 44 | board.js:681 |
| `.icon-btn` | `display: grid; place-items: center; width: 5.9rem; height: 6.5rem; --fill: var(--paper); --stroke: var(--ink); transition: transform 0.25s var(--spring); position: relative`; hover `scale(1.1)`, pressed `scale(0.9)`. Dark themes: `--stroke: color-mix(in srgb, var(--ink) 50%, var(--paper))` | style.css:975-993, 3831-3833 |
| `.board-extra` | `position: absolute; top: -0.8rem; left: calc(50% + 0.9rem); z-index: 21` relative to your `.b-side` | style.css:3740-3745 |
| Queue badge | when `presenceState.queue.status` is `waiting` or `offer`: a `button.icon-btn.queue`, `width: 3.2rem; height: 3.2rem; animation: pop 0.4s var(--spring)`, icon at size 22, `aria-label` `` `Show the ${queue name} queue` `` (`Ranked`, or the name in `QUEUE_NAMES`; D1). By `queue.mode`: Ranked `sparkles`, `--fill: var(--p3); --stroke: var(--p3-edge)`; `quick` (class `quick`) `bolt.fill`, `--fill: var(--s4); --stroke: var(--s4-edge)`; `draft` (class `race`) `rectangle.stack.fill`, `--fill: var(--s5); --stroke: var(--paper)`. Attribute `data-queue-view` when `offer`, else `data-queue-peek` (behavior: D1) | board.js:2163-2173, style.css:3746-3756, 11831-11834 |

Your column's stacking order top→bottom: gear, emote button, avatar, score tag; the column is bottom-aligned with your hand column (`align-items: flex-end`).

### 1.11 Action bar (wide layout only)

Phone: `.actionbar { display: none }` (style.css:3757-3759). Wide (style.css:6302-6409): since 1.5.0 it is **a column standing to the left of the table, level with its middle**, no longer a row under your hand. It takes no room in the board's vertical layout.

| Property | Value |
|---|---|
| Box | `position: absolute; right: calc(100% - (62rem - 42.4rem) / 2 + 3.6rem); top: 50%; translate: 0 -50%` of the board → its right edge is 6.2rem from the board's left edge (3.6rem clear of the 42.4rem the hands and tags span) |
| Inside | `display: flex; flex-direction: column; align-items: center; gap: 0.6rem; padding: 1.4rem 0.6rem 1.2rem; border: 0.8rem solid var(--p1); border-radius: 2.4rem; background: var(--p1b); color: var(--p1t); --fill: var(--p1); --stroke: var(--paper)` |
| Size (measured, five actions, no clock) | 10.3rem wide (`End Turn` is the widest), 43.4rem tall |
| While `ownTurn()` (`.my-turn`) | `animation: bar-pulse 0.9s ease-in-out infinite alternate` to `border-color: color-mix(in srgb, var(--p1) 93%, black)` (board.js:2197) |
| Order, top to bottom | [move clock, rule line — timed tables only, §5.9], Flip, Swap, Draw, Discard, End Turn |
| Each `.act` | `flex: none; column; align-items: center; gap: 0.3rem; font-size: 1.6rem; line-height: 1.3; white-space: nowrap; transition: transform 0.28s var(--spring), opacity 0.2s` |
| `.act-ico` | `display: grid; place-items: center; height: 5rem; position: relative`; icon size 30, `sw: 4` (board.js:2185) |
| Hover (enabled) | `transform: translateY(-0.3rem) scale(1.08)` |
| Pressed (enabled) | `transform: scale(0.92)`, `transition-duration: 0.08s` |
| Disabled | `opacity: 0.35` |
| Controller glyph | `.act-ico .pad-key { position: absolute; left: 50%; bottom: -0.6rem; height: 2.6rem; translate: -50% 0; z-index: 1 }` |

**Quirk:** the bar needs the screen to be at least about 8.3rem wider than the board. In portrait on an iPad the board is the full width of the screen, so the bar's left 4.1rem (measured at 820 × 1180: its box runs from −4.12rem to 6.2rem) is off the screen: labels read `Flip` with its edge cut, `wap`, `raw`, `scard`, `d Turn`. Nothing in the code makes up for it.

### 1.12 Vertical budget (reference)

Measured in the running client (Golfbot table, one-line names, no safe-area insets); add the insets where shown.

| Block | Height |
|---|---|
| Rules bar panel (`.tag-in`) | 6.88rem (Chromium); 6.62-6.83rem (WebKit, which rounds the two text lines to whole pixels) |
| Opponent `.b-main` = `.b-top` | `safeTop + 33.87rem` (rules bar 7.68 + gap 0.8 + hand 25.4) |
| `.b-mid` | `10.95rem` |
| Your `.b-main` | `33.87rem + homeBar` (same three, mirrored), `homeBar = max(0, safeBottom − 2rem)` |
| Your `.b-side` | `34.93rem + homeBar` with the default avatar (gear 6.5, gap 0.8, emote 6.5, gap 0.8, avatar ≈ 6.2 net of its margins, gap 0.8, score tag 13.31). **It is the taller column, so it sets the row's height**: your hand starts 1.06rem below the gear's top. It varies with the avatar's shape and with a two-line name (+2.24rem) |
| Sum | `79.75rem + safeTop + homeBar`, against a screen of `88rem` (phone) or `86rem` (wide) when the height is what limits `u` |
| Free space above and below the piles, no insets | 4.12rem each at 402 × 874 |

On a 402 × 874 pt iPhone with insets of 62 and 34 pt: `safeTop` = 6.24rem, `homeBar` = 1.42rem, so the three blocks take 87.4 of 88rem and only ≈ 0.3rem is left on each side of the piles (derived). A two-line name on your tag takes it past the screen; then the overflow rule of §1.2 applies.

### 1.13 Z-order (highest on top)

| z-index | Element | Source |
|---|---|---|
| 1000 | Pool's caustics (over everything, takes no taps) | style.css:689-698 |
| 400 | controller cursor | style.css:3767 |
| 200 | toast | style.css:5881 |
| 120 | pass-and-play shade | style.css:5135 |
| 100 | `.modal-shade`, `.sheet-shade` (fixed, whole screen) | style.css:5397 |
| 96 / 95 | Puzzle Rush: the flying points layer / the "+3" card | style.css:11878, 11841 |
| 90 | `.drag-note` (fixed) | style.css:3408 |
| 87 | `.player-emote`, `.spectator-emote` (over the results too) | style.css:4337, 4393 |
| 86 | `.summary` | style.css:4606 |
| 85 | `.summary-scrim` (fixed) | style.css:4938 |
| 80 | `.flyer` (flying card, fixed), and a burning card (§4.11) | style.css:3402 |
| 70 | `.emote-pop` (over a lifted card) | style.css:3911 |
| 60 | `.slot.dragging`; the Rule Draft overlay; the Tutorial's coach; the first-puzzle tooltip (later in the document, so over a lifted card) | style.css:3310, 11956, 11332, 10927 |
| 59 | `.flyer` while the Tutorial's coach or a Rule Draft shades the table (it then flies *inside* the board, under the shade) | style.css:11337-11344, motion.js:273-276 |
| 55 | `.slot.returning` | style.css:3316 |
| 21 | `.board-extra` | style.css:3744 |
| 20 | `.callout` | style.css:3425 |
| 5 | `.pile-side` (within its pile area) | style.css:3661 |
| 4 / 3 | within a slot: `.move-label` / `.slot.target::before` and the lock and eye stickers | style.css:3375, 3353, 2685 |
| 3 | `.watch-badge` (within its tag) | style.css:5108 |
| 2 | `.slot.held` (within the go-fish pile area) | style.css:2676 |
| 0 | everything else in DOM order (under → draw → held; within a slot: shadow, card, move label) | — |
| −1 | `.tag-avatar` (behind its score tag) | style.css:2414 |

The opponent-slide ghost (`.board-ghost`) is inserted **before** the board in the document, so it paints under the whole live table (§11).

---

## 2. Card rendering

### 2.1 Slot markup (`slotHtml`, board.js:538-540)

```
button.slot[.extra][data-ref='<JSON ref>'][style="--rot:<tilt>deg"]
├─ span.shadow
├─ span.card
│  └─ span.card-flip          ← faceHtml(card, design) goes here
├─ span.move-label
├─ span.slot-badge.slot-lock   lock sticker, while the card is locked (§2.10)
└─ span.slot-badge.slot-peek   eye sticker, on a face-down card you have peeked at (§2.10)
```

A ref is `[owner, index]`: `[seat, 0..5]` for a hand card, or `["draw"|"under"|"held"|"discard", null]`. `refKey(ref)` = `` `${ref[0]}:${ref[1] ?? ""}` `` → `"3:4"`, `"draw:"`, `"held:"`, `"discard:"`, `"under:"` (board.js:135).

### 2.2 Face markup (`faceHtml(card, skin = null)`, board.js:500-524)

The card design changed completely in 1.6.0 (`31e4301`, `4e9c651`): the rank and suit are drawn twice as two layers, the border is laid back over them, and a paper grain covers the whole face.

No card (face-down, empty or burned slot): `<span class="face front"></span><span class="face back"></span>` — a blank front (the black-suit face art: no rank, suit, rim or grain) and the back.

With a card `{rank, label, suit, points}` (server.py:1347-1348), bottom layer first:

```
span.face.front[.red].suit-{S|H|D|C}[.ripped|.puzzle|.pictured|.skin[.inked]]
├─ span.rip-half.top, span.rip-half.bottom     (Ripped design only)
├─ span.art.{picture}                          (picture designs only)
├─ span.marks.edge  → .corner .corner          the EDGES of rank and suit, one layer, blended
├─ span.marks       → .corner .corner          the INSIDES of rank and suit, drawn as they are
├─ span.rim                                    the card's border again, over the marks and the art
└─ span.grain                                  paper noise over everything
span.face.back
```

Each `.corner` is `<b>{label}</b>` over the suit icon; the second is the first turned upside down.

| Rule | Value | Source |
|---|---|---|
| `red` | suit is `H` or `D` | board.js:503 |
| Suit icons (`SUIT_ICON`) | `S: suit.spade.fill`, `H: suit.heart.fill`, `D: suit.diamond.fill`, `C: suit.club.fill` | board.js:6-11 |
| Suit icon rendering | `icon(SUIT_ICON[suit], 15.5, { idle: false, sw: 4 })`: size 15.5, no idle drift, **with** the stickers' rough paper edge; the stylesheet takes its shadow away | board.js:509, style.css:3126-3141 |
| Rank text | `card.label` verbatim, in the rough cut of SF Pro Rounded nearest its size (B) | board.js:509 |
| **`6` and `9` are underlined** | `<b class="lined">` with a bar under the numeral, so it can be told which way up it is | board.js:508-509, 525-537 |
| `skin` argument | `null`: the design you wear on that card in Your Deck; `false`: the ordinary face; a design: that one. Every table slot passes the slot's own design or `false` (§2.9), never `null` | board.js:498-511, 824 |

### 2.3 Face geometry (style.css:2776-2814, 3043-3141, 3216-3262)

Two colors draw a face: `--card-1` (border, insides of rank and suit) and `--card-2` (paper, edges of rank and suit); §2.4 gives them per theme and suit.

| Element | Style |
|---|---|
| `.face` | `position: absolute; inset: -0.1rem; backface-visibility: hidden; background: center / 100% 100% no-repeat; border-radius: 1.6rem` |
| `.face.back` | `transform: rotateY(180deg)` + back art |
| `.face.front` | the face art; `isolation: isolate` (blends below stay inside the card) |
| `.marks` (both layers) | `position: absolute; inset: 0; display: flex; flex-direction: column; justify-content: space-between; padding: 1.31rem 0.82rem` |
| `.marks.edge` | the whole layer is composited once with `mix-blend-mode: overlay`, so overlapping edges are not blended twice |
| `.corner` | `display: flex; flex-direction: column; align-items: center; gap: 1rem; width: 2.2rem; transform: rotate(1.4deg)` |
| second `.corner` | `align-self: flex-end; transform: rotate(181.4deg)` |
| `.corner b` (rank) | `font: 700 1.94rem/0.72 var(--round); letter-spacing: -0.06rem; margin-left: -0.1rem; color: var(--card-1)` |
| rank in the edge layer | `color: var(--card-2); -webkit-text-stroke: 0.8rem var(--card-2)`, stroke behind fill, bevel joins (so 0.4rem shows outside the letter) |
| suit in the inside layer | `fill: var(--card-1)`, no stroke, no shadow, nudged `translate: 0.04rem 0`; cut-outs in the symbol `--card-2` |
| suit in the edge layer | fill and stroke both `--card-2` (stroke from `sw: 4`) |
| 6 / 9 bar (`.rank-line`) | `position: absolute; left: 0.2rem; top: calc(100% + 0.1rem); width: calc(100% - 0.36rem); height: 0.18rem`, a 7.6 × 1.8 rectangle roughened like a sticker's edge; inside layer `--card-1`; edge layer `--card-2` with a 0.8rem round-joined `--card-2` stroke that runs into the numeral's own edge. The `b.lined` has `margin-bottom: 0.28rem`, moving the suit down by that much |
| `.rim` | `inset: 0`; the border alone, from its own image (§2.4) |
| `.grain` | two full-face images: `card-grain-dark.png`, `mix-blend-mode: color-burn`, opacity `0.65` (dark themes and inked designs `0.2`); then `card-grain-light.png`, `mix-blend-mode: overlay`, opacity `0.65` (dark `0.33`) |

The ranks and suits cast no shadow. Nothing else is in the middle of an ordinary card.

**Focus theme** (style.css:6962-6973): `.marks { justify-content: center; align-items: center }`, the second corner is hidden, the first is `width: auto; transform: scale(1.6)` — rank and suit shown once, centered, upright.

Porting note: the edge layer must be flattened (all four shapes in solid `--card-2`) and then composited with overlay; compositing shape by shape gives visible seams where an edge crosses another. The grain's two blends apply to the composited card beneath them, not to the table.

### 2.4 Face and back art per theme

Backs (style.css:2784-2799):

| Theme | Back image |
|---|---|
| Original, Pool | `assets/card-back.png` |
| Night | `assets/card-back-night.png` |
| Poker | `assets/card-back-poker.png` |
| Focus | `assets/card-back-focus.png` |

Fronts (style.css:2800-2845). `face` = `assets/card-face-{name}.png`, `rim` = `assets/card-rim-{name}.png`:

| Suits | Original, Pool | Poker, Focus | Night |
|---|---|---|---|
| ♠ ♣ (and the blank front) | `black`; `#333333` / `#e8e8e8` | `black-dark`; `#70726c` / `#1e211f` | `black-night`; `#a2aca0` / `#1e211f` |
| ♥ ♦ (`.red`) | `red`; `#f47979` / `#fde6e6` | `red-dark`; `#9c504c` / `#2f1c1c` | `red-night`; `#d46c64` / `#2f1c1c` |

(`--card-1` / `--card-2`.) Dark themes use the "inside out" faces: a dark card with a light border.

**High-contrast cards** — `:root.contrast-cards`, set from `prefs.contrastCards` (ui.js:358, 434; style.css:2846-2881). Four suits, four colors: spades and hearts as above, and:

| Suit | Original, Pool | Poker, Focus | Night |
|---|---|---|---|
| ♦ (`.suit-D`) | `orange`; `#f4a467` / `#fdeee3` | `orange-dark`; `#9c6840` / `#2f2319` | `orange-night`; `#d48b53` / `#2f2319` |
| ♣ (`.suit-C`) | `blue`; `#79b2f4` / `#e6f1fd` | `blue-dark`; `#4c719c` / `#1c252f` | `blue-night`; `#6498d4` / `#1c252f` |

### 2.5 The Ripped design (style.css:2882-2907, 2970-3042; motion.js:228-240)

**Changed in 1.6.0 (`4e9c651`): the Ripped 5 rule no longer tears the card.** The 5 of diamonds is drawn torn only when it wears the custom design `ripped-5d` (§2.9), whether or not the rule is on; with the rule on and no design it is an ordinary 5 of diamonds. The face is drawn as two halves so they can pull apart.

| Item | Value |
|---|---|
| `.face.front.ripped` | no face image of its own (the halves draw the face) |
| `--rip-face` (`assets/…`) | Original, Pool `card-face-red-ripped.png`; Poker, Focus `card-face-red-dark-ripped.png`; Night `card-face-red-night-ripped.png`; high contrast: `card-face-orange-ripped.png` / `card-face-orange-dark-ripped.png` / `card-face-orange-night-ripped.png` |
| `.rip-half` | `position: absolute; inset: 0; background: var(--rip-face) center / 100% 100% no-repeat` |
| `.rip-half.top` | masked by `assets/ripped-five-top.svg` (`center / 100% 100%`), `transform-origin: 0% 55%` |
| `.rip-half.bottom` | masked by `assets/ripped-five-bottom.svg`, `transform-origin: 100% 45%` |
| Masks | SVG, `viewBox="0 0 88 123"`, `preserveAspectRatio="none"` (generated by `tools/design/make_ripped_five.py`) |
| Order | halves, then marks and rim (`z-index: 1`), then the grain (`z-index: 2`); **rim and grain are masked by the torn face's alpha**, so neither shows in the gap |

The halves are inset `0` inside a face box that is itself inset `-0.1rem`, so they cover the same 9.022 × 12.5rem box.

**Tear animation** — played by `tearOpen(slot)` each time a slot is flipped **face up** by `flipSlot` (motion.js:221, 232-240): removes and re-adds class `tearing` on `.face.front.ripped` (restarting it), and removes it after `900 ms`. Skipped under reduced motion. It does **not** play on a card that arrives by flying (the flyer's own copy never gets `tearing`).

| Part | Animation |
|---|---|
| top half + first corner of each marks layer | `tear-top 0.75s cubic-bezier(0.25, 0.9, 0.3, 1.25) 0.12s backwards` |
| bottom half + second corner of each marks layer | `tear-bottom 0.75s cubic-bezier(0.25, 0.9, 0.3, 1.25) 0.12s backwards` |

```
@keyframes tear-top    { from { translate: 0.3% 2.6%;   rotate: 1.2deg }  45% { translate: -0.5% -0.9%; rotate: -1.6deg } }
@keyframes tear-bottom { from { translate: -0.3% -2.6%; rotate: 1.2deg }  45% { translate: 0.5% 0.9%;   rotate: -1.4deg } }
```

The implicit `to` keyframe is the resting pose (`translate: 0 0; rotate: 0deg`). `backwards` fill: the `from` pose is held during the 0.12 s delay. The easing applies to each keyframe segment. Percentages are of the animated element's own box (the full face for a half; the 2.2rem-wide corner for a corner, so corners travel far less). These use the independent `translate`/`rotate` properties, composed with (not replacing) the corner's static `transform: rotate(1.4deg / 181.4deg)`.

### 2.6 Card transform, shadow, sheen

All per-card motion is driven by eight variables on the **slot** (§4.1); the stylesheet composes them:

| Layer | Transform | Source |
|---|---|---|
| `.card` | `translate(--dx, --dy) rotate(--rot + --lean) scale(--scale)`; `position: absolute; inset: 0; transform-style: preserve-3d` | style.css:2746-2753 |
| `.card-flip` | `perspective(60rem) rotateX(--rx) rotateY(--ry + F)` where `F = --face` if set, else `--rest-face` (`0deg` when the slot has `is-face`, else `180deg`); `pointer-events: none; transform-style: preserve-3d` | style.css:2754-2775 |
| `.face.back` | additional `rotateY(180deg)`; both faces `backface-visibility: hidden` | style.css:2779-2787 |

**Flip model**: face angle `0°` = face up, `180°` = face down. The front is visible for angles within (−90°, 90°), the back otherwise; at exactly 90° the card is edge-on. The perspective distance is `60rem`, applied in the card's own transform (so every card has its own vanishing point at its center). Defaults when a variable is unset: `--dx/--dy: 0px`, `--rot/--lean/--rx/--ry: 0deg`, `--scale: 1`.

**Shadow** (`.shadow`, style.css:3265-3290) — a flat layer behind the card, never rotated in 3D:

| Property | Value |
|---|---|
| Box | `position: absolute; inset: 0.3rem; border-radius: 1.4rem; background: rgb(20 60 10 / 0.26)` (same in every theme) |
| Opacity | `max(--lift, --rest)`; `--rest` = `0.8` for pile slots, `0` for hand slots → **a hand card lying on the table has no shadow** |
| Transform | `translate(--dx + --base + --lift × 0.5rem, --dy + --base + --lift × 1.4rem) rotate(--rot + --lean) scale(--scale × 0.97)`; `--base` = `0.3rem` for pile slots, `0` for hand slots |
| Blur | `blur(0.12rem + --lift × 0.4rem)` |
| Hidden | when the slot is `empty` or `incoming` |
| Flyer | `.flyer > .shadow { --lift: 0.7 }` → opacity 0.7, offset `(0.35rem, 0.98rem)`, blur `0.4rem`, moving with the flyer |

**Sheen** (`.face::after`, style.css:3292-3308; motion.js:110-122) — on both faces:

| Property | Value |
|---|---|
| Box | `inset: 0.5rem; border-radius: 1.1rem` |
| Paint | `linear-gradient(112deg, transparent 32%, rgb(255 255 255 / 0.45) 50%, transparent 68%)`, `background-size: 240% 100%`, `background-position: calc(50% + var(--sheen-x, 0) * 38%) 0`, no repeat |
| Opacity | `var(--sheen, 0)` |
| Formula (each frame a card's springs are written) | `tilt = abs(rx) + abs(ry) + abs(lean)` (degrees, current spring values, 0 if absent). If `tilt > 0.05`: `--sheen = min(0.24, tilt / 80)` and `--sheen-x = clamp((ry + lean) / 16, −1, 1)`; otherwise both are removed (opacity 0) |

### 2.7 Slot state classes (visuals)

| Class | Visual | Source |
|---|---|---|
| `is-face` | resting face angle 0° (face up) | style.css:2772-2775 |
| `empty` | card hidden (`visibility: hidden`), shadow hidden, no pointer events | style.css:2678-2680, 2743-2745, 3284-3287 |
| `locked` | no style of its own; the slot carries a lock sticker (§2.10) | board.js:832-835 |
| `burned` | card and shadow hidden; a dashed outline in their place (§2.10). Not `empty`: it still takes taps and drops | style.css:2702-2738 |
| `burning` | the dashed outline is hidden (`opacity: 0`) until the card has burned away (§4.11) | style.css:2721-2726 |
| `peeked` | the card at `opacity: 0.72`, with an eye sticker (§2.10) | style.css:2739-2742 |
| `incoming` | card and shadow hidden until a flyer lands on the slot (§4.5) | style.css:3284-3287, 3338-3340 |
| `dragging` | `z-index: 60` | style.css:3309-3314 |
| `returning` | `z-index: 55` | style.css:3315-3317 |
| `can-act` | `cursor: grab` only | style.css:3318-3320 |
| `selected` | stylesheet pose `--scale: 1.07; --lift: 0.8; --dy: -0.6rem` (also driven through the springs, C2 `restPose`), plus outline `::after`: `inset: -0.5rem; border-radius: 2rem; border: 0.4rem dashed var(--p1)`, following the card's own transform; `animation: march 1.6s ease-in-out infinite alternate` → `to { filter: hue-rotate(12deg); opacity: 0.82 }` | style.css:3321-3337, 3394-3399 |
| `target` | `::before`: `inset: -0.6rem; border-radius: 2.2rem; border: 0.4rem dashed var(--p1); background: color-mix(in srgb, var(--p1) 14%, transparent); z-index: 3`, following the card's transform; `animation: target-pulse 1.6s ease-in-out infinite alternate` → `to { opacity: 0.8 }`. Move label scales `0 → 1` | style.css:3342-3354, 3380-3382 |
| `target hot` | `::before`: `border-style: solid; border-color: var(--p3); background: rgb(255 203 32 / 0.3); animation: none`, scaled `× 1.06`. Move label: scale `1.15`, **in the same color as before** (your own, `--p1`, white text; it was yellow at 1.4.0) | style.css:3355-3362, 3383-3387 |
| `.move-label` | centered on the slot; `padding: 0.3rem 0.9rem; border-radius: 1.4rem; background: var(--p1); color: #fff; font-size: 1.3rem; line-height: 1.4; text-align: center; z-index: 4; box-shadow: 0.2rem 0.2rem 0 var(--shadow); transform: translate(-50%, -50%) scale(0); transition: transform 0.25s var(--spring)` | style.css:3363-3379 |
| `.drag-note` (floating label over a dragged card) | `position: fixed; z-index: 90; transform: translate(-50%, -100%); padding: 0.3rem 1rem; border-radius: 1.4rem; background:` **your own seat color** (`--p1` as it is inside the table); `color: #fff; font-size: 1.3rem; white-space: nowrap; box-shadow: 0.2rem 0.2rem 0 var(--shadow)`; centered 6 px above the card (board.js:4282-4299) | style.css:3406-3419 |

With "Show tooltips" off (`:root.no-tips`), `.move-label` and `.drag-note` are `display: none`; the outlines stay. **Except during a bonus move** (`:root.bonus-move`, §8.1), when they always show (style.css:5828-5833, board.js:1957-1963). Which slots get these classes and when is C2.

### 2.8 Accessibility names (`cardName`, `applySlot`; board.js:541-543, 837-857)

`cardName(card)` = `` `${rank word} of ${suit word}` `` where the rank word is `Ace`, `Jack`, `Queen`, `King` for labels `A`, `J`, `Q`, `K`, otherwise the label itself; suit words `spades`, `hearts`, `diamonds`, `clubs`.

| Slot | Label |
|---|---|
| `draw` | `Go-fish pile` |
| `discard` | `` `Discard pile, ${cardName}` `` or `Discard pile, empty` (a locked discard is not said) |
| `held` | `` `Drawn card, ${cardName}` `` or `Drawn card, none` |
| hand | `` `${owner} ${what}, row ${floor(i / 3) + 1}, column ${(i % 3) + 1}` `` + `, locked` if locked; owner `Your` when the slot's seat is `state.viewer`, else `` `${state.names[seat]}'s` ``; `what` = `empty place (a card was burned)` if burned, else `` `face-down card you peeked at, ${cardName}` `` if peeked, else the card's name if face up, else `face-down card` |
| `under` | none (`aria-hidden="true"`, `tabIndex = -1`) |

### 2.9 Custom card faces (`CARD_SKINS`, board.js:364-473; added 1.5.0)

A custom design belongs to one exact card (`"QS"`) and replaces that card's face only; the back never changes. Choosing, unlocking and syncing designs are Appendix H; this is how they are drawn and which one a slot wears.

| Design id(s) | Card | Name | Drawn as |
|---|---|---|---|
| `ripped-5d` | 5D | `Ripped` | §2.5 |
| `goose-qs`, `goose-qc` | QS, QC | `Canada Goose` | picture `canada-goose` |
| `goose-qh`, `goose-qd` | QH, QD | `Goose` | picture `goose` |
| `raccoon-js`, `raccoon-jc` | JS, JC | `Raccoon` | picture `raccoon` |
| `raccoon-jh`, `raccoon-jd` | JH, JD | `Cinnamon Raccoon` | picture `cinnamon-raccoon` |
| `buck-ks`, `buck-kc` | KS, KC | `Melanistic Buck` | picture `melanistic-buck` |
| `buck-kh`, `buck-kd` | KH, KD | `Whitetail Buck` | picture `whitetail-buck` |
| `club-ac` | AC | `Golf Club` | picture `golf-club` |
| `puzzle-{card}` (39 of them) | every A-10 but 5D (`PUZZLE_CARDS`, ui.js:390) | `Puzzle` | puzzle-piece face |
| `gold-as`, `midnight-7s`, `rose-ah`, `gold-kh`, `lavender-qd`, `sky-10d`, `mint-jc`, `coral-3c`, `sky-3c` | as named | `Gold`, `Midnight`, `Rose`, `Gold`, `Lavender`, `Sky`, `Mint`, `Coral`, `Sky` | tinted face; **debug servers only** |

**Picture designs** (`.pictured` + `.art`, style.css:3142-3215): the ordinary face of that card in every theme (so its border, paper, rank and suit colors follow the theme and high-contrast setting) with `assets/card-art-{picture}.png` stretched over the whole face box, *under* the marks and the rim. The picture casts the card's only drawn shadow: a hard `drop-shadow` of `0.33rem 0.33rem 0 var(--shadow)` in **screen** directions. Because the card may lie on its side, the offset is turned back by the card's whole turn `θ = --rot + --lean + --fly` (static tilt, in-plane spring, and the flight's turn, §4.5): `x = 0.33 (cos θ + sin θ)`, `y = 0.33 (cos θ − sin θ)` rem (style.css:3160-3177). The rim, laid over it, hides whatever picture or shadow reaches the border. The golf club is drawn in the card's own colors, one image per color: `golf-club-black`, `-black-dark` (Poker, Focus), `-black-night`, and with high contrast `-blue`, `-blue-dark`, `-blue-night`.

**Puzzle** (`.puzzle`, style.css:2908-2969): the same face with the cuts of four puzzle pieces across it. `assets/card-face-{name}-puzzle.png` and `assets/card-rim-{name}-puzzle.png`, `{name}` exactly as in §2.4 (black, red, orange, blue × plain, dark, night); the grain is masked to the face. No tear, no other motion.

**Tinted** (`.skin`, style.css:10666-10689): a flat `--skin-tint` rectangle `inset: 0.7rem; border-radius: 1.1rem` over the paper, inside the drawn border, and `--card-2` becomes the tint; with an `ink` (Midnight) `--card-1` becomes it and the grain uses the dark themes' opacities. Tints: `#f6d77a`, `#2c3a66` (ink `#f6e7a3`), `#ffc7d1`, `#f6d77a`, `#dccbff`, `#bfe6ff`, `#c6f0d2`, `#ffc9b0`, `#bfe6ff` in the table's order.

**Which design a slot wears** (`tableSkin(card, owner)`, board.js:457-473; `boardView`, 788-812):

| Where the card is | Design |
|---|---|
| Face up in a hand | the hand's **owner's** design for that card, on every screen |
| Held (drawn, not yet placed) | the design of the player whose turn it is (`g.current`) |
| Top of the discard pile | the design of **whoever is looking**: your own, or the ordinary face. Two screens may show the same discard differently; this is meant |
| A face-down card you peeked at | the ordinary face |
| Face down, burned, empty | none |

Your own come from Your Deck as it stands on this device (only designs you have unlocked; a spectator's own apply only to the discard pile); everyone else's from `state.skins[seat]`, `{card: design id}` (server.py:1544). An unknown id, or one for another card, draws the ordinary face. A card keeps or changes its look as it moves: a flight shows the design of the place it is going to (§4.7). If only a slot's design changes, its face is redrawn in place with no animation.

### 2.10 Marks on a card: locked, peeked, burned (added 1.7.0)

Stickers on the slot (`slotBadge`, board.js:1042-1047; style.css:2681-2701): `position: absolute; z-index: 3; line-height: 0`, no pointer, no idle drift, **upright whatever the card's tilt**, and fixed to the slot (they do not follow the card's springs). They appear and go with no animation.

| Mark | When | Drawn |
|---|---|---|
| Lock | `players[seat][i].locked`, or `discard_locked` on the discard pile (Interlocking 10s) — everyone sees it | `lock.fill` at size 30 in the middle of the slot (`top: 50%; left: 50%`, centered), `--fill: var(--black); --stroke: var(--paper)` |
| Peeked | a face-down card this player has peeked at (`players[seat][i].peeked` carries the card; sent only to them; never to spectators; never in a puzzle race that has not started) | the card's face shown, whole card at `opacity: 0.72`; `eye.fill` at size 22, its box's corner at `top: -0.9rem; left: -0.9rem`, in the page's `--fw` with a `--paper` edge |
| Burned place | `players[seat][i].burned` | no card, no shadow: `::before` `inset: 0; border: 0.35rem dashed var(--on-bg2); border-radius: 1.2rem; opacity: 0.7`, rotated by the slot's static tilt. It fades in over `0.4s ease-out` once the card has burned (§4.11) |

`--on-bg2`: `--fw` on Original, `#14756f` Pool, `--gold` Poker, `#7fd18f` Night, `#6a6a6a` Focus. A burned place that becomes a drop target shows the target outline of §2.7 instead of its dashes.

---

## 3. View model

### 3.1 State consumed (server.py:1399-1417, 1522-1680)

The snapshot's schema is Appendix A's; with no connection the on-device engine returns **the same snapshot** (`server.snapshot(…)` plus `offline: true`, offline_table.py:125-128; Appendix J), so the renderer has one input. Fields the renderer reads:

`id`, `round`, `version`, `viewer`, `status` (`playing` / `round_over` / `finished` / `closed`), `spectator`, `local`, `solo`, `practice`, `rated`, `ratings[]`, `names[]`, `avatars[]`, `rules{}` (with `royal_only` `"J"`/`"Q"` in a Rule Draft), `connected[]`, `watchers_by_seat[]`, `odds[]|null`, `streak` (number, `{current, best, draws}`, or null), `modifier_counts`, `emotes[]`, `ready[]`, `wins[]`, `points[]`, `best_of`, `series_mode`, `history[]` (`{round, scores[], winner, …}`), `champion`, `series_complete`, `timeline[]` (`{turn, scores[], final}`), `rematch_votes[]`, `tournament`, `message`, `void_offer`, and since 1.4.0:

| Field | Type | Read for |
|---|---|---|
| `skins[]` | per seat `{card: design id}` | §2.9 |
| `quick`, `rule_draft` | bool | wording and buttons of the results (§10) |
| `tutorial`, `tutorial_offer`, `tutorial_paused` | bool, bool, int\|null | results held back for the house-rules offer (§10.1); no friends panel (§16.1) |
| `puzzle` | object\|null: Daily `{number, day, theme, last, board, …}`; Rule Puzzle `{kind: "move", rule, difficulty, count, last, …}`, plus `race` in a Puzzle Rush | §15; contents are F's |
| `move_seconds` | `90` at a timed table (people playing each other), else null | the standing clock (§5.9) |
| `clock` | `{seats[], left, paused}`\|null; `left` in seconds to 2 decimals, as of sending | §5.9 |
| `forced` | `{seats[], version}`\|null | the "out of time" toast (§5.9) |
| `draft` | the Rule Draft in progress\|null | G |

`game`: `phase`, `current`, `decision_player`, `final_turn`, `ending`, `turn_order[]`, `turns`, `next_up`, `up_in[]`, `players[seat][i]`, `draw_count`, `discard` (card|null), `held` (card|null), `scores[]`, `effect_totals[]`, `effects[][]` (strings), `modifier_counts[]`, `rule_previews`, `near_rules[]`, `legal{flip[], swap[], draw, discard, end_turn, bonus, guess, trade[[],[]], pick[], arrange[], keep_layout, set_rules}`, `last_move`, `guess_target`, `last_guess`, `table_refs`, and since 1.4.0 `discard_locked` (bool), `last_burn` (`{ref, count}`|null), `ability` (`{kind, player, left?, target?}`|null, `kind` ∈ `socialism`, `peek`, `lock`, `burn`), `bot_moves_left` (int in a Daily Puzzle, else null).

`players[seat][i]` is `{visible, card|null}` plus, only when true, `burned: true`, `locked: true`, and `peeked: card` (server.py:1649-1657). A burned place arrives as `visible: false, card: null, burned: true`.

A card is `{rank: 1..13, label, suit: "S"|"H"|"D"|"C", points}`. A hidden card is `card: null`: the client never knows a face-down card, **except one this player has peeked at**.

`game.discard_owner` and `game.base_scores` are sent but not read by the client.

### 3.2 `boardView()` (board.js:784-814)

Returns `{id, round, me, opp, table, phase}` where `me = state.viewer`, `opp = opponentSeat()`, and `table` maps slot keys to `{key, card, skin, …}`:

| Slot key | `key` (identity of what the slot shows) | Also |
|---|---|---|
| `` `${me}:${i}` ``, `` `${opp}:${i}` `` (i = 0..5) | first match: `"B"` if burned; `cardKey(card)` = `label + suit` (e.g. `"10H"`) if `visible`; `cardKey(peeked)` if you have peeked at it; else `"X"` | `card` (or the peeked card, or null), `skin` (§2.9), `locked`, `burned`, `peeked` |
| `discard:` | `cardKey(g.discard)`, or `""` if none | `skin`, `locked = discard_locked` |
| `held:` | `cardKey(g.held)`, or `""` if none | `skin` |
| `draw:` | `"X"` if `g.draw_count > 0`, else `""` | — |
| `under:` | `"X"` if `g.draw_count > 1`, else `""` | — |

Only two hands are ever on the table: the viewer's (bottom) and one opponent's (top). The held card (anyone's) is shown on the go-fish pile; whose it is is not shown by the card itself (only, if its design differs, by that).

In a Puzzle Rush that has not started (`race.status` `gathering` or `countdown`) every hand card reads `"X"`: the puzzle lies face down and is turned over, with the ordinary staggered flips, when the race starts (board.js:789-791).

Key identity is `label + suit` only. With more than one deck two different physical cards can share a key; a change between identical keys is no change (no animation). Likewise:

- **Peeking flips the card.** `"X"` → `"9S"` is a reveal to the differ, so the card turns over with the full flip (§4.7, H3) and comes to rest face up at 72% opacity, on your screen only (confirmed in the running client).
- **Turning up a card you have already peeked at animates nothing**: the key does not change. The card simply becomes opaque and the eye goes (confirmed). `primeFlip` does nothing either, as the slot is already `is-face`.

### 3.3 `applySlot(slot, entry, ref)` (board.js:815-858)

| Step | Behavior |
|---|---|
| Burn | if the stored key exists, is not `"B"`, and the new key is `"B"`: `burnCard(slot)` first, while the card is still drawn (§4.11) |
| Content | if the slot's stored key ≠ `entry.key` **or the design it wears changed**: store both and replace the `.card-flip` content with `faceHtml(entry.card, entry.skin or the ordinary face)` |
| `is-face` | on iff key is not `""`, `"X"` or `"B"` |
| `empty` | on iff key is `""` |
| Marks | `locked`, `burned`, `peeked` classes; lock sticker, eye sticker (§2.10) |
| Accessibility | §2.8 |

### 3.4 Who is "me": viewer, spectator, pass-and-play

| Mode | `state.viewer` | Consequences |
|---|---|---|
| Player | your seat | `isYou(p)` = `p === state.viewer` (board.js:1635) |
| Spectator (`state.spectator`) | the seat being watched from, chosen client-side (`watchSeat`, clamped to the seat count; app.js:3586-3592). No hidden cards are revealed from any seat. | `isYou` is always false; `myTurn()`/`ownTurn()` false (board.js:1638, 1655); every result is told by name (§10); the bottom tag can read `Their turn` (§5.2); odds may show (§5.4); the cycle button turns the whole table (§11.1) |
| Pass-and-play (`state.local`) | the seat acting now (server.py:1529); the client keeps showing the previous seat until the hand-over card is acknowledged (app.js:3247-3283) | `isYou` always false; results told by name; each change of viewer **remounts the table** (§12.1) |

Table colors: the viewer's seat color is "mine" (§0.2) in all three modes.

### 3.5 Which opponent is shown (`opponentSeat`, board.js:140-156)

State: `board.viewedOpponent`, `board.viewedTurn`.

```
turn = `${state.id}:${state.round}:${g.turns}:${g.current}`
if turn !== board.viewedTurn
   or board.viewedOpponent === state.viewer
   or board.viewedOpponent is not in g.turn_order:
       board.viewedTurn = turn
       board.viewedOpponent = (g.current === state.viewer)
           ? turn_order[(indexOf(g.current) + 1) % length]     // the seat after you
           : g.current                                          // whoever's turn it is
return board.viewedOpponent
```

So: the shown opponent **resets on every turn change** (any change of table, round, `turns` counter or `current`) to the player whose turn it is — or, on your own turn, to the next seat in turn order. A manual choice (cycle button, swipe, tapping the turn tooltip) lasts only until the turn changes. Note it follows `g.current` (the turn's owner), not `decision_player`.

| Function | Behavior | Source |
|---|---|---|
| `otherPlayers()` | `g.turn_order` without `state.viewer` | board.js:157-159 |
| `canCycle()` | a game exists, `state.names.length > 2`, and the table is mounted | board.js:160 |
| `neighbor(direction)` | the opponent `direction` (±1) steps round `otherPlayers()` from the one showing, wrapping | board.js:162-165 |
| `showOpponent(player)` | set `viewedOpponent`, re-render with `board.quiet = true` (the new hand does **not** pop) | board.js:166-171 |
| `cycleOpponent(direction)` | if `canCycle()`: start a slide (§11.2) and commit it; if no slide could start (reduced motion): set `viewedOpponent = neighbor(direction)` and re-render (non-quiet: the hand pops, §4.6). Then `spinCycle(direction)` | board.js:172-181 |
| `goToOpponent(player)` | no-op if `!canCycle()` or already showing; if `player` is the next/previous neighbor, `cycleOpponent(±1)`; otherwise jump straight there (re-render, hand pops) and `spinCycle(1)` | board.js:183-190 |

### 3.6 Seat colors (`colorFor`, board.js:13-17, 291-293)

`SEAT_COLORS = ["c-s0","c-s1","c-s2","c-s3","c-s4","c-s5","c-s6","c-s7"]`; `colorFor(player) = SEAT_COLORS[player % 8]`. `OPPONENT_COLORS = ["c-p1", ...SEAT_COLORS]` is the set of classes removed before a tag is given its current color. Both players' tags, both avatars, the cycle button (color of the opponent it leads to), result tiles, emote tooltips and chart lines are colored by **seat**, so every screen shows the same player in the same color. Your own tags start as `c-p1` in the markup and are switched to `c-s{viewer % 8}` on first render — the same color (§0.2).

---

## 4. Motion engine and state-change animation

### 4.1 The spring table (`MOTION_SPEC`, motion.js:13-25)

One simulation per slot drives eight independent one-dimensional springs. **Mass is 1.** Stiffness is in s⁻², damping in s⁻¹, velocity in (property unit) per second. This must be a custom integrator; SwiftUI's built-in spring presets will not reproduce interrupted gestures, impulses (`kick`) or the settle thresholds.

| Key | CSS variable | Unit | Rest value | Stiffness `k` | Damping `c` | Epsilon `ε` | Derived damping ratio `c / (2√k)` |
|---|---|---|---|---|---|---|---|
| `x` | `--dx` | px | 0 | 520 | 34 | 0.15 | 0.745 |
| `y` | `--dy` | px | 0 | 520 | 34 | 0.15 | 0.745 |
| `lean` | `--lean` | deg | 0 | 190 | 16 | 0.05 | 0.580 |
| `scale` | `--scale` | — | 1 | 420 | 20 | 0.002 | 0.488 |
| `lift` | `--lift` | — | 0 | 300 | 30 | 0.01 | 0.866 |
| `rx` | `--rx` | deg | 0 | 260 | 24 | 0.05 | 0.744 |
| `ry` | `--ry` | deg | 0 | 260 | 24 | 0.05 | 0.744 |
| `face` | `--face` | deg | `0` if the slot has `is-face`, else `180` (evaluated when the spring is created and again at settle) | 340 | 31 | 0.4 | 0.841 |

What each drives: `x`/`y` translate card and shadow; `lean` adds to the static tilt (in-plane rotation); `scale` scales card and shadow; `lift` raises the shadow (offset, blur, opacity); `rx`/`ry` tilt the card in 3D under a hovering pointer; `face` is the flip angle (§2.6).

### 4.2 Integrator (motion.js:77-102, 151-169)

Per animation frame, for every awake slot:

```
elapsed = min(0.05, (now − lastFrameTime) / 1000)        // seconds; a long frame is clamped to 50 ms
steps   = max(1, round(elapsed / 0.004))                 // ≈ fixed 4 ms substeps
dt      = elapsed / steps
repeat steps times, for each spring:
    force     = −k × (value − target) − c × velocity
    velocity += force × dt                               // semi-implicit (symplectic) Euler:
    value    += velocity × dt                            //   position uses the NEW velocity
    if |value − target| > ε  or  |velocity| > 8ε:  still active
    else: value = target; velocity = 0                   // snapped to rest
write all values (3 decimals) + sheen (§2.6)
if no spring was active on the last substep: remove from the awake set and settle()
```

| Operation | Behavior | Source |
|---|---|---|
| `to(targets)` | set targets, wake | motion.js:47-51 |
| `jump(values)` | set value, zero velocity, write immediately, wake | motion.js:53-61 |
| `kick(impulses)` | **add** to velocity (units/s), wake. No-op under reduced motion | motion.js:63-68 |
| `wake()` | joins the frame loop; if the loop was idle, the clock starts now (the first step happens on the next frame with that frame's delta) | motion.js:69-76 |
| `settle()` | every spring whose **target equals its rest value** is deleted and its variable removed (the stylesheet's resting value applies again); springs resting at a non-rest target (e.g. a selected card's `scale: 1.07`) stay. Then the one-shot `onRest` callback runs | motion.js:125-138 |
| `reset()` | drop all springs and variables (and the sheen) immediately; used when a slot's content is replaced | motion.js:140-148 |
| A slot removed from the document | dropped from the loop silently | motion.js:156-159 |

Reduced motion: each step sets `value = target`, `velocity = 0` (changes are instantaneous on the next frame) (motion.js:81-83).

### 4.3 `poseOf(slot)` (motion.js:182-193)

`{x, y, angle, scale}` = on-screen center of the slot's `.card` (so it includes the current `--dx/--dy` offset), `angle = --rot + --lean` (degrees), `scale = --scale` (1 if unset). Every flight's start and end is expressed in these.

### 4.4 Flip (`flipSlot(slot, faceUp, delay = 0, from = faceUp ? 180 : 0)`, motion.js:206-226)

"Balatro-style": the card pops off the table, spins over, settles.

1. Immediately: unless the `face` spring is already exactly at `from`, `jump({face: from})` (value set, velocity zeroed). Toggle `is-face` to `faceUp`. Unless motion is reduced, the table is marked busy for `delay + 650` ms (§4.12).
2. After `delay` ms (skipped if the slot left the document):
   - `to({face: faceUp ? 0 : 180, lift: 1, scale: 1.1})`
   - `kick({scale: 2.2, lean: (random − 0.5) × 70})` — scale velocity +2.2 /s; lean velocity uniformly in [−35, +35] deg/s (a random wobble each flip)
   - if `faceUp`: `tearOpen(slot)` (does something only on the Ripped design, §2.5)
   - `170 ms` later: `to({lift: 0, scale: 1})`
3. The card settles through the springs; when all rest, their variables are removed.

The slot's content was already replaced before the flip starts (§4.7): a card turning **face down** shows a blank front while its first half-turn plays.

**Primed flips** (started by C2's `primeFlip` when you double-tap, before the server answers; board.js:3812-3822, 3796-3809): the card is already lifted and turning — `to({face: 140, lift: 1, scale: 1.1, rx: 0, ry: 0})` + `kick({scale: 2.2})`, then `to({face: 92})` while the request is in flight (or held at `face: 140` during a Beggars guess; `unprime` returns it with `to({face: 180, lift: 0, scale: 1})`). When the new state arrives, the flip continues **from the angle and velocity it has reached**: `flipSlot(slot, true, 0, currentFaceValue)` (board.js:1328-1333, 1429), so there is no jump and no restart.

### 4.5 Flight (`flyCard({html, from, to, faceFrom, faceTo, delay = 0, onLand})`, motion.js:250-321)

A temporary copy of the card (the "flyer") travels from a pose to a slot; the slot's real card is hidden (`incoming`) until it lands, so the table always ends showing the true state.

| Step | Detail |
|---|---|
| Where it lives | on top of the whole page; but while the Tutorial's coach or a Rule Draft shades the table, inside the board at `z-index: 59`, under the shade (motion.js:273-276) |
| Target | `target = poseOf(to)`; flyer box = the slot's untransformed size (8.822 × 12.3rem), centered on `(target.x, target.y)`; `position: fixed; z-index: 80; perspective: 60rem; pointer-events: none` |
| Content | `shadow` + `card` + `card-flip` holding `html` (a `faceHtml(card, design)`, in the design of the place it is flying **to**); shadow at `--lift: 0.7` |
| Hide destination | `to` gets `incoming` at once (even during `delay`) |
| Reduced motion, or the target has zero width | no flyer: `incoming` removed immediately, `onLand` called, **no landing pop** |
| Distance | `dx = from.x − target.x`, `dy = from.y − target.y`, `distance = hypot(dx, dy)` (CSS px) |
| Duration | `min(560, 300 + distance × 0.55)` ms |
| Path keyframes (flyer `transform`) | offset 0: `translate(dx, dy) rotate(from.angle) scale(from.scale or 1)` → offset 0.45: `translate(0.42·dx, 0.42·dy − min(26, distance × 0.08)) rotate((from.angle + target.angle) / 2 + (dx > 0 ? −5 : 5)) scale(1.14)` → offset 1: `translate(0, 0) rotate(target.angle) scale(1)` |
| Turn told to the art | `--fly` runs through the same three angles (`from.angle`, the middle keyframe's angle, `target.angle`) so a picture design's shadow keeps falling down-right on screen as the card turns (§2.9) |
| Busy | the table is marked busy for `delay + duration + 60` ms (§4.12) |
| Path timing | `duration`, `delay`, `easing: cubic-bezier(0.3, 0.7, 0.25, 1)`, `fill: both`. The easing is applied to the **whole** animation's progress; the keyframes are then interpolated linearly, with the middle keyframe at eased progress 0.45 |
| Spin keyframes (`.card-flip` `transform`) | `rotateY(a)` → `rotateY(b)`, `a = faceFrom ? 0 : 180`, `b = faceTo ? 0 : 180`; same duration and delay, `easing: cubic-bezier(0.45, 0, 0.3, 1)`, `fill: both`. If `a = b` the card does not turn |
| During `delay` | `fill: both` holds the flyer at its start pose (visible at the source) |
| Landing (when the spin finishes) | remove the flyer, remove `incoming`, call `onLand`, then `popSlot(to, 0.8)` if the slot's card is still in the document |
| Cancel | `cancelFlights()` runs the landing step **now** for every flyer in the document (flyer removed, slot shown, pop 0.8); it is idempotent per flyer. A burning card (§4.11) is not cancelled |

The arc: at 45% the card is 42% of the way along, raised by up to 26 px (8% of the distance), 14% larger, and rotated 5° off the mean angle (counter-clockwise when travelling leftward, i.e. source to the right of the target; clockwise otherwise).

### 4.6 Pop (`popSlot(slot, strength = 1)`, motion.js:243-248)

`kick({scale: 2.6 × strength, lean: (random − 0.5) × 90 × strength})` — a squash-and-settle from velocity alone (targets unchanged). No-op under reduced motion.

| Use | Strength | Source |
|---|---|---|
| A flyer lands | 0.8 | motion.js:316 |
| A card changes in place; the discard pile changes with no flight | 1 | board.js:1404, 1433 |
| A different opponent's hand appears (not by sliding) | 0.7, staggered `i × 28 ms` over slots 0..5 | board.js:1365-1368 |
| Tap that selects/deselects; tap on the pinned card (C2) | 0.45 | board.js:4453, 4469 |
| Tap when it is not your turn or on a non-destination; controller grab with no moves (C2) | 0.3 | board.js:4067, 4435, 4453 |

### 4.7 `syncCards(prev, view)` — what animates between two snapshots (board.js:1312-1435)

Definitions: `before = prev.table` (or `{}`), `after = view.table`; `fresh` = no previous view, or table `id` changed, or `round` changed; `opponentChanged` = `fresh` or `prev.opp !== view.opp`; `changedKeys` = slot keys in `after` (in the order: your slots 0..5, opponent slots 0..5, `discard:`, `held:`, `draw:`, `under:`) whose `key` is missing from or different in `before`; `handKeys` = the changed keys that are hand slots.

**Step order**

1. If `opponentChanged`: re-index the top hand's six slots to the new seat (`indexSlots`, §12.2).
2. **Nothing changed** (not fresh, same opponent, no changed keys): refresh every slot via `applySlot` (labels only) and stop. Flights in progress are **not** cancelled; nothing re-animates.
3. `cancelFlights()` — every flight in progress lands immediately (§4.5).
4. For each changed key that was primed (§4.4): remember its current face angle (`primedFace[key]`) and un-register it.
5. Pending drop (a card the player just released, C2 `pendingDrop = {key, pose}`): reset that slot's springs and remove `dragging`/`returning`; its recorded release pose is used as its start pose below.
6. Record `poses[key]` for **every** slot key = the release pose for the dropped key, else the slot's current on-screen pose (so a card left displaced by a staged-move preview or a spring in motion starts its flight from where it visibly is).
7. For every slot: if changed, `reset()` its springs and, unless it is in the player's hand right now, drop `returning` (a card on its way back down does not stay lifted over the table); then `applySlot` (content, marks, `is-face`, `empty` switch **immediately**, and a burn starts — flights and flips then play over the already-correct table).
8. If `fresh`: if `view.phase === "setup"` run the deal (§4.8); otherwise nothing animates (cards are simply there). Stop.
9. If `opponentChanged`: unless `board.quiet`, pop each top-hand slot at 0.7 with a 28 ms stagger. Stop — **no other change in this snapshot is animated** (see table below).
10. Otherwise run the pile/hand rules below.

Helper: `fly(fromKey, toKey, card, faceFrom, delay = 0)` = `flyCard` from `poses[fromKey]` to the slot of `toKey`, showing `card` in `after[toKey]`'s design, with `faceTo = !!card && after[toKey].key !== "X"`.

**Pile rules** — exactly one branch runs (`held` = `before["held:"]`, `discard` = `before["discard:"]`, `discardChanged` = the discard key differs):

| # | Condition | Meaning | Animation |
|---|---|---|---|
| A | `held` empty before, present after | drew from the go-fish pile | `fly("draw:" → "held:", the held card, faceFrom: false)` — leaves the pile face down, turns face up in flight, lands on the held slot |
| B1 | `held` present before, empty after, and a changed hand slot `target` now shows the held card's key | the drawn card went into a hand | `fly("held:" → target, after[target].card, faceFrom: true)`; and if `discardChanged`: `fly(target → "discard:", the new top discard, faceFrom: before[target] was face up, delay 60 ms)` — the replaced card leaves the hand slot (turning face up in flight if it was face down) |
| B2 | `held` present before, empty after, no such hand slot, `discardChanged` | the drawn card was discarded — or it went into a hand that is **not on screen** | `fly("held:" → "discard:", the new top discard, faceFrom: true)` (the flyer shows the *new discard's* face) |
| B3 | `held` present before, empty after, nothing else | — | nothing |
| C1 | otherwise, `discardChanged`, the old discard non-empty, and a changed hand slot `target` now shows the old discard's key | a hand card was swapped with the top discard | `fly("discard:" → target, after[target].card, faceFrom: true)` and `fly(target → "discard:", the new top discard, faceFrom: before[target] was face up, delay 60 ms)` |
| C2 | otherwise, `discardChanged`, the old discard non-empty, no such slot | the discard changed for a hand not on screen (or otherwise) | `popSlot(discard slot)` (strength 1) |
| D | otherwise, the old discard was **empty** and there is one now, with nothing held before or after | the first discard of a Tutorial game, turned over once the opening flips are in | `fly("draw:" → "discard:", the discard, faceFrom: false)` |

`target` slots from B1/C1 are marked handled.

**Hand rules** — for each remaining changed hand slot `key`, in key order (your 0..5, then the opponent's 0..5), with a shared counter `reveal` starting at 0:

| # | Condition | Meaning | Animation |
|---|---|---|---|
| H1 | another unhandled changed hand slot `partner` exists such that both are face up after, `after[key] = before[partner]` and `after[partner] = before[key]` | two face-up cards traded places (bonus swap, Beggars trade, Socialism's swap, Fantastic 4) — within one hand or across the two hands on screen | `fly(partner → key, after[key].card, faceFrom: true)` and `fly(key → partner, after[partner].card, faceFrom: true)`, no delay; both handled |
| H2 | was `"X"`, now face up, and it was primed | your own flip, already turning | `flipSlot(slot, true, 0, primedFace[key])` |
| H3 | was `"X"`, now face up | any other reveal | `flipSlot(slot, true, reveal++ × 70)` |
| H4 | now `"X"` (was face up) | a face-up card replaced by a hidden one | `flipSlot(slot, false, reveal++ × 70)` |
| H5 | face up before and after, different card, no partner | changed in place | `popSlot(slot)` (strength 1) |

A burned place's key `"B"` is neither `"X"` nor `""`, so a burn also runs H3 (the card was face down) or H5 (face up) on the slot. Nothing of it shows, as the slot's card is hidden, but H3 marks the table busy.

**Catalogue by game event**

| Event | What runs |
|---|---|
| Flip one of your cards (double-tap) | H2: continues the primed turn. Without priming (reduced motion, or the flip came from elsewhere): H3 |
| Opening flips (setup) | yours: H2; an opponent's on screen: H3 (several in one snapshot stagger by 70 ms) |
| Opponent / bot flips a card | H3 |
| Draw | A. If the pile empties, the `draw`/`under` slots just become `empty` (no animation); the label count updates |
| Go-fish pile refill (server reshuffles the discards into the pile when a draw finds it empty, game.py:804-815; never in a puzzle) | A for the drawn card; the pile slots simply reappear (`draw:`/`under:` are never animated) |
| Discard the drawn card | B2 |
| Swap the drawn card into a hand on screen | B1 (two flights, the second 60 ms later) |
| Swap a hand card with the top discard | C1 (two flights, the second 60 ms later) |
| Card dragged and dropped by you | same branch; the dragged card's flight starts from the release pose (step 5), so it is short (≈300 ms) |
| Move confirmed after a staged preview | same branch; flights start from the previewed poses (step 6) |
| Bonus swap / Beggars trade of two face-up cards both on screen | H1 |
| Bonus swap of a face-up with a face-down card (both on screen) | the face-up slot: H4 (flips down, blank front); the face-down slot: H3 (flips up) — no flight |
| Bonus swap of two face-down cards | no key changes → nothing |
| Any swap where one card is in a hand not on screen | only the on-screen slot changes: H5 (face-up to face-up), H3 or H4 |
| Fantastic 4 arrange | every mutually swapped face-up pair: H1; other changed slots: H5/H3/H4 |
| Lock (a column of 10s) | the lock sticker appears; nothing moves |
| Peek (Capitalism, a column of 9s) | on the peeker's screen: H3, coming to rest faded with the eye (§3.2). On everyone else's: nothing |
| Socialism's swap | H1 if both hands are on screen; else H5 on the one that is |
| Burn a card in a hand | the card burns away (§4.11), then its dashed place fades in |
| Burn the top discard | the top card burns where it lay and the one under it shows through as it goes. The pile itself also runs C2 (a pop), under the burning copy |
| Filling a burned place with the drawn card | B1's first flight only |
| Filling a burned place with the top discard | C1: the discard flies in, and 60 ms later **a second card flies out of the empty place to the discard pile**, showing the card that was under it all along. **Quirk** (confirmed in the running client): no card really moves there |
| The Tutorial's first discard | D |
| A Puzzle Rush starting | every card that is face up: H3, staggered 70 ms |
| Final reveal (game over) | each hidden card on screen: H3, staggered 70 ms in key order (your hand first, then the opponent's), together with whatever the last move animates |
| New deal (new round, or arriving at a table in `setup`) | §4.8 |
| Arriving at / refreshing a table mid-game; remount (§12.1) | nothing animates |
| The shown opponent changes (turn passes at a 3+ table, cycle without slide, jump) | step 9: pop 0.7 × 6, staggered 28 ms; **all other changes in that snapshot (discard, held, your own hand) appear without animation** |
| The shown opponent changes by sliding or by a cancelled swipe (`board.quiet`) | no card animation; the slide is the animation (§11) |
| A move by an opponent who is not on screen | only pile rules can fire: A (draw), B2 (their swap from the drawn card looks like a discard), C2 (discard pile pops); their flips show nothing |
| Identical snapshot / cosmetic update (emote, ready, watcher count) | step 2: nothing |

Server message → animation is purely a diff of two snapshots; there is no move event. A snapshot that skips intermediate states animates as the net difference.

### 4.8 Deal (`dealIn`, board.js:1437-1462)

1. All 12 hand slots on screen get `incoming` (hidden) immediately.
2. One frame later (so the layout has settled): if the go-fish pile slot is still mounted, take `from = poseOf(draw pile)`; then for each slot in the order **opponent 0..5, then you 0..5** (`order` = 0..11): `flyCard({from, to: slot, faceFrom: false, faceTo: slot is face up, delay: order × 45 ms})`. Each lands with the usual pop 0.8. If the table was re-mounted in that frame, nothing flies (the new table shows its cards).
3. Haptics: `hapticFlurry(12, 45, 380)` — 12 ticks 45 ms apart starting 380 ms after the deal begins (ui.js:662-675).

### 4.9 Beggars guess report and held card (board.js:1272-1310)

`reportGuess()` (after every render): `guess = g.last_guess` (`{count, player, owner, rank, correct, card, saved}`), key `` `${id}|${round}|${guess.count}` ``. A toast is shown when the key changed since the last render, a previous render existed (a guess made before you arrived is not announced), and the guesser is not you — **or is you and the guess was your saved one**, made without asking (§10.8). `named(rank)` = `an Ace` / `an 8` / `a Jack` / `a Queen` / `a King` / `` `a ${rank}` `` (article `an` only for 1 and 8). `who` = guesser's name; `whose` = `your card` if you own it, else `` `${owner name}'s card` ``.

| Case | Toast text |
|---|---|
| saved guess, yours, correct | `` `Beggars: your saved guess, ${rank word without its article}, was right for ${whose}!` `` |
| saved guess, yours, wrong | `` `Beggars: your saved guess, ${rank word without its article}, missed ${whose}. It was ${named(guess.card)}.` `` |
| saved guess, theirs, correct | `` `Beggars: ${who} guessed ${named(guess.rank)} (their saved guess) for ${whose}, and got it right!` `` |
| saved guess, theirs, wrong | `` `Beggars: ${who} guessed ${named(guess.rank)} (their saved guess) for ${whose}. It was ${named(guess.card)}.` `` |
| `guess.rank === null` | `` `Beggars: ${who} passed on guessing ${whose}.` `` (a guess can no longer be passed on from this client; kept for older ones) |
| correct | `` `Beggars: ${who} guessed ${named(guess.rank)} for ${whose}, and got it right!` `` |
| wrong | `` `Beggars: ${who} guessed ${named(guess.rank)} for ${whose}. It was ${named(guess.card)}.` `` |

`settlePrimed()`: a card held up for a guess (`board.guessHeld`) is laid back down (`unprime`) once no request is in flight and the phase is no longer `guess` — unless it has already turned over.

### 4.10 Reduced motion summary (the device's setting, or Settings > Reduce motion; §0.3)

| Thing | Behavior | Source |
|---|---|---|
| Springs | values jump to targets; `kick` does nothing (no pops, no pickup overshoot) | motion.js:64, 81-83 |
| Flights | none; destination shown at once, no landing pop | motion.js:265-268 |
| Flips | instantaneous; no tear | motion.js:234 |
| Burn | none: the card is gone and its dashed place is there at once | board.js:912 |
| Deal | cards appear at once (haptic flurry still runs) | — |
| Score roll, cycle spin, cycle glide | none | board.js:194, 271, 1472 |
| Opponent slide | none: the opponent just changes (C2: a swipe > 24 px or scroll > 60 px cycles once) | board.js:208 |
| Results leaving | gone at once, no fade (§10.1) | board.js:3609 |
| Waiting for the table to settle | nothing marks the table busy, so results wait only their 750 ms | motion.js:216, 265-268 |
| CSS | `.result-title .stk { animation: none }`; no idle drift; no selected/target outline breathing; no `turn-pulse` / `bar-pulse` / clock flash; `.modal`, `.callout.pop`, `.summary` animations last `0.01s` | style.css:6453-6494 |

**Quirk:** three things stop only for the *device's* setting, not for Settings > Reduce motion, because no `:root.reduce-motion` rule matches them: the clock's flash (`.clock-low > .turn-label`, style.css:6463), the rule-puzzle prompt's fade-out (`.callout.tip-out`, style.css:3646-3651), and Puzzle Rush's beating clock and flash card (style.css:11922-11927).

### 4.11 A card burning (`burnCard(slot)`, board.js:859-1035; added 1.7.0, `79d1087`, `5212f91`)

Burn a card takes a card out of the game. Where it lay, the card **burns away**: a fire catches at one spot and spreads out through the card with a ragged front, its edge drawn in flat colors with an ink line.

| When | Trigger |
|---|---|
| A card in a hand on screen | its slot's key becomes `"B"` (§3.3) |
| The top discard | `g.last_burn.ref[0] === "discard"` and `last_burn.count` rose since the last render at this same table (board.js:1064-1069). It starts *before* the new state is drawn, so the copy shows the old top card |
| Never | on first seeing a table (a burn that already happened), under reduced motion |

The steps:

1. The table is marked busy for `1310` ms (`BURN_MS` 1250 + 60; §4.12), so results wait for the fire.
2. A copy of the card as it lies, face up or face down, is laid exactly over the slot at the card's pose (`poseOf`: center, angle, scale), on the flying-card layer (z 80; inside the board while it is shaded). It has no shadow. The slot goes on with whatever the move does to it underneath; the copy is independent and always burns to the end, unless the player leaves the table.
3. The slot gets `burning` (its dashed outline hidden) until the copy is done.
4. **The field** — when the fire reaches each point, on an 84 × 118 grid over the card: `value = 0.6 × distance(point, source) / distance(source, farthest corner) + 0.4 × noise`, then normalized to 0…1. The source is random in the middle half of the card (25-75% across and down). The noise is three octaves of value noise (random lattice values, smoothstep interpolation) with 3, 6 and 12 cells across *and* down and weights 0.55, 0.30, 0.15. A new field every burn.
5. **The front** — over `1250` ms, with `t` the elapsed fraction: `front = −0.1 + 1.2 × t² × (1.6 − 0.6 t)` (it catches slowly, then takes hold).
6. A point with `field < front` is burned away: cut out of the copy (an exact outline traced through the grid, not a soft mask). A point with `0 < field − front < 0.1` is the **burning edge**, colored by `k = (field − front) / 0.1`: `k ≤ 0.34` yellow `rgb(255 214 107)`; `k ≤ 0.78` the theme's `--flame`; above, ink `rgb(51 33 24)`. All opaque and hard-edged: no gradient, no glow.
7. At the end the copy is removed and the burned place's outline fades in over `0.4s`.

**Quirk** (confirmed in the running client): slots are re-used between opponents and the trigger is only "this slot's key became `B`", so at a table of three or more, **turning to an opponent who has a burned place plays the fire again** on that place, burning a copy of whatever card the previous opponent showed there.

Porting note: the edge bands are computed on the 84 × 118 grid and stretched over the card plus 0.1rem on each side, so they look slightly soft at full size. A shader over the card's snapshot with the same field, front and three thresholds gives the same picture.

### 4.12 When the table is at rest (`tableBusy`, `tableSettleIn`, motion.js:195-204; added 1.7.0, `597cd61`)

Every card animation says how long it will run as it starts: a flip `delay + 650` ms, a flight `delay + duration + 60` ms, a burn `1310` ms. `tableSettleIn()` is the time until the latest of them ends (0 if past). Only the results use it (§10.1). Spring pops, staged moves and the opponent slide do not count.

---

## 5. Score tags (`renderTags`, board.js:1765-1950)

Runs for `["me", state.viewer]` then `["opp", board.view.opp]`.

### 5.1 Per-side values

| Value | Definition | Source |
|---|---|---|
| `label` (name line) | `state.names[player]` + (`state.rated` ? `` ` (${state.ratings[player]})` `` : `""`) — e.g. `Alex (1512)` | board.js:1790 |
| `color` | `colorFor(player)`; applied to the score tag, rules bar and avatar | board.js:1791, 1802-1805, 1836-1837 |
| `score` | `g.phase === "over"` ? `g.scores[player]` (final score, all cards counted) : `g.effect_totals[player]` (the **active score**: face-up cards with the rules in play applied) | board.js:1841 |
| `shown` | while a staged move has a preview and the game is not over: `preview.effect_totals[player]`; else `score` | board.js:1843-1844 |
| `faceValue(player)` | sum of `card.points` over the hand's **visible** cards (plain points: no column matching, no rules) | board.js:1629-1631 |
| `offline` | `!state.connected[player] && !state.solo` → class `offline` (§1.4) | board.js:1845-1846 |
| Avatar | `icon(avatarIcon(state.avatars[player]), 54)`; redrawn only when the avatar id changes | board.js:1834-1840 |

Score tag content: `<span class="who">label</span>` + (spectators only) `<span class="odds" hidden>` + `<span class="score">` holding `scoreDigits(shown, side)` (board.js:1851-1858).

`scoreDigits(value, side)` (board.js:1529-1532): `<span class="digits [long]">` with one sticker per character of `String(value)` (a minus sign is its own sticker; `long` when the text has more than 2 characters) followed by the sticker text `pts`. Each character drifts on its own idle loop, seeded by position (`score:${side}:${i}`, `pts:${side}`) so a changed number keeps each place's drift (ui.js:305-317).

Score semantics, in the words the UI uses (rules sheet, board.js:4709-4711): `Face-up cards` = `faceValue`; `Active score` = `effect_totals` during play; `Final score` once `phase === "over"`. Face-down cards are not counted until the game ends.

### 5.2 Turn labels — every string

Helpers (board.js:1635-1682): `ownTurn()` = not a spectator and, in phases `guess`/`guess_trade`, `status === "playing" && g.current === viewer`; otherwise `myTurn()` (`setup`: you still have cards to flip, `g.legal.flip.length > 0`; else `g.decision_player === viewer`; false when not playing or over). `turnPlayer()` = `g.current` in `guess`/`guess_trade`, else `g.decision_player`. `theirTurn(p)` = `status === "playing"`, phase not `setup`/`over`, and `turnPlayer() === p`. `nextUp()` = null at tables under 3 or when not playing; else `g.next_up`. `turnsUntil(p)` = null at tables under 3 or when not playing; else `g.up_in?.[p] ?? null`.

Per side:

```
turn       = ownTurn()
theirs     = (side === "opp" || state.spectator) && theirTurn(player)
wait       = turnsUntil(player)
puzzleLeft = state.puzzle && player <= 1 && g.bot_moves_left != null && g.phase !== "over"      // a Daily Puzzle
movesLeft  = player === 1 ? g.bot_moves_left : max(g.bot_moves_left − (g.current === 1 ? 1 : 0), 0)
next       = (player === nextUp() || wait > 1 || puzzleLeft) && !theirs && !(side === "me" && turn)
```

| Class on the score tag | Condition | Label text (shown uppercase) | Look |
|---|---|---|---|
| `my-turn` (also on your rules bar) | `side === "me" && turn` | `Your turn` | white; both your tags pulse |
| `their-turn` | `theirs` | `Their turn` | white |
| `up-next` | `next`, and `puzzleLeft` | `` `${movesLeft} left` `` — the moves that side still has in the Daily Puzzle; between their turns each tag always shows it | dark multiply, 45% |
| `up-next` | `next`, and `player === nextUp()` | `Up next` | dark multiply, 45% |
| `up-next` | `next`, otherwise | `` `Up in ${wait}` `` | dark multiply, 45% |
| `clock-low` (added to the above) | that player is on the move clock with 15 s or less (§5.9) | `` `${seconds}s left!` ``, the `s` kept lower-case and the rest in capitals: `9s LEFT!` | white, flashing |
| none | otherwise | (label fades out) | — |

Rules that matter:

- Precedence when the text is written: `next` → `theirs` → `Your turn`.
- **The text is only rewritten when a label is coming in** (`next || theirs || (side === "me" && turn)`); while it fades out it keeps its old wording (board.js:1823-1832).
- Initial text in the markup: opponent `Up next`, you `Your turn` (board.js:643, 684).
- A spectator's bottom tag is someone else's: it can read `Their turn` and never `Your turn`.
- `clock-low` overrides whatever the label said, and keeps the label up on a tag that would otherwise show none.
- During opening flips (`setup`) nobody's tag reads `Their turn`; yours reads `Your turn` while you still have flips to make.
- `Up in N` only appears at tables of 3+ where the server reports `up_in`; `N ≥ 2`.

Side effects in the same pass: a haptic `turn` (pattern `[18, 70, 18]` ms, ui.js:569) once per turn that comes to you — key `` `${id}|${round}|${g.turns}|${g.phase === "setup"}|${guessing}` `` where `guessing = !turn && myTurn()` (an opponent's flip asks you for a Beggars guess) (board.js:1768-1779).

### 5.3 Rolling score (`rollScore`, board.js:1470-1520)

Triggered when the score tag's content changes **and the same player was already shown on that side** (so not when the opponent changes, not on first render) (board.js:1867-1869). Not under reduced motion.

| Item | Value |
|---|---|
| Direction | `up = +1` if `parseInt(new) > parseInt(old)`, else `−1` (equal or lower) |
| Ghost | a copy of the old digits laid exactly where they stood (same left/top/width), not interactive, removed when its last animation ends |
| Places | compared right-aligned: place 0 = ones, 1 = tens, … (a sign counts as a place) |
| Unchanged place (same character in old and new) | old digit hidden instantly, new digit not animated |
| New digit ("come") | keyframes: `translate: 0 (up × 0.9)em; filter: blur(0.3rem); opacity: 0` → at 45% `translate: 0 (up × 0.3)em; blur(0.1rem); opacity: 1` → `translate: 0 0; blur(0); opacity: 1` |
| Old digit ("gone") | keyframes: `translate: 0 0; blur(0); opacity: 1` → at 45% `translate: 0 (−up × 0.6)em; blur(0.2rem); opacity: 0.6` → `translate: 0 (−up × 0.9)em; blur(0.3rem); opacity: 0` |
| Timing | `duration: 380 ms; delay: place × 60 ms; easing: cubic-bezier(0.3, 0.75, 0.3, 1.08)` (applied to the whole animation); new digit `fill: backwards`, old digit `fill: both` |
| Units | `em` = the digit's font size (4.8rem, or 3.6rem when `long`) |
| Clip | the panel clips vertically, so digits travel out through its top/bottom edge |

So a rising score brings each new digit **up from below** while the old one leaves upward; a falling score comes **down from above**. The ones turn first, each higher place 60 ms later. A place that exists only in the old number just leaves; one only in the new number just arrives. The digits' static ±2° tilt and idle drift are unaffected (independent `translate` property).

### 5.4 Spectator odds (`oddsText`, board.js:1523-1528, 1849-1866)

Shown only when `state.spectator && prefs.showOdds` and `state.odds?.[player]` is not null/undefined (the server sends `odds` only to spectators, only while playing, and only if the host allows it; server.py:1463-1471, 1551). `value` is a percentage:

| `value` | Text |
|---|---|
| `0 < value < 1` | `<1%` |
| `99 < value < 100` | `>99%` |
| otherwise | `` `${Math.round(value)}%` `` |

Rendered as split sticker text between the name and the points (style.css:2269-2334): `display: flex; justify-content: center; margin: -0.6rem 0 -1.1rem` (tucked under the top of the numerals, which sit above it at `z-index: 1`); `--fill: var(--c2); --stroke: var(--c)`; each character `font: 700 1.5rem/1 var(--round); letter-spacing: 0; --sw: 0.4rem; margin-right: 0.18rem`, textured but with no shadow of its own; the leftmost character on top (`z-index` 4, 3, 2, 1); one shadow for the whole group: `drop-shadow(0.3rem 0.3rem 0 var(--shadow))`; idle drift at 35% amplitude (`idle-soft`). The element is hidden (not removed) when there are no odds; it only exists for spectators.

### 5.5 Watcher badge

`watchers = state.watchers_by_seat?.[player] || 0`. Hidden at 0; otherwise the `eye.fill` icon (size 12, no idle; CSS sizes it 2.1rem) followed by the count as sticker text (no idle). `aria-label`: `` `${watchers} watching` `` (board.js:1794-1801). Geometry §1.4.

### 5.6 The rules bar

```
preview  = board.staged?.preview                        // C2: server's answer for a staged move
after    = !!preview && (side === "me" || preview.effect_totals[player] !== score)
total    = after ? preview.effect_totals[player] : score
count    = after ? preview.modifier_counts[player] : (g.modifier_counts || state.modifier_counts || [])[player] ?? 0
delta    = total − (after ? preview.face_values[player] : faceValue(player))
signed(n) = (n > 0 ? "+" : "") + n                      // "+3", "0", "-4"
modifiers = `${count} Rule${count === 1 ? "" : "s"}`
```

| State | `.txt` content (two lines) | Source |
|---|---|---|
| Normal | `` `${modifiers} in` `` ⏎ `` `play (${signed(delta)}pts)` `` — e.g. `2 Rules in` / `play (+3pts)`, `1 Rule in` / `play (0pts)` | board.js:1898 |
| Previewing a staged move (`after`; tag gets class `previewing`, which has no styling of its own) | **`` `New score: ${total}pts` ``** (in `<b class="new-score">`) ⏎ `` `${modifiers} (${signed(delta)}pts)` `` | board.js:1891, 1897 |

`delta` is what the rules in play **and matched columns** add to or take off the face value of the visible cards.

`.icons`: the hand's rule stickers (§6.5), first three only, each at size 36 with static tilts `[-13, -4, 16]` degrees by position, overlapping by 0.6rem (board.js:1900-1909). While previewing, the stickers are those of the previewed effects, stably re-sorted so what the move newly sets off comes first: rank 0 = `poisoned_card` if not already active, rank 1 = other rules not active now, rank 2 = rules already active (board.js:1884-1889).

### 5.7 Accessibility labels

Score tag (board.js:1870-1873), concatenated in this order:
`` `${state.names[player]}: ${shown} points` `` + (`` `, ${chance} chance to win` `` if odds shown) + (` once this move is confirmed` if `shown !== score`) + (`, offline`) + (`, your turn` if `side === "me" && turn`) + (`, their turn` if `theirs`) + (`, up next` or `` `, up in ${wait} turns` `` if `next`; **Quirk:** in a Daily Puzzle, where `next` is true for the moves left and `wait` is null, this reads `, up in null turns`) + (`. Open their stats.` for the opponent / `. Open your stats.` for you).

Rules bar (board.js:1910-1913): `` `${state.names[player]}: ${after ? `new score ${total} points. ` : ""}${count} rule${count === 1 ? "" : "s"} in play, ${signed(delta)} points against the cards' face value. Open details.` ``

Tapping a score tag opens that player's stats; tapping a rules bar opens the rules sheet (app.js:5093-5101; Appendix C2 §9).

### 5.8 Cycle button state (board.js:1915-1944)

| Item | Value |
|---|---|
| Shown | spectator: `state.names.length > 1` (even at a 1v1); player: more than one other player |
| `next` | spectator: `(state.viewer + 1) % state.names.length`; player: the opponent after the one showing in `otherPlayers()`, wrapping |
| Color | `colorFor(next)` — the player it leads to (it cross-fades over 0.4 s, §1.6) |
| Name | `state.names[next]` on the arc (§11.4); re-laid-out only when the name changes |
| `aria-label` | spectator: `` `Watch from ${state.names[next]}'s seat.` ``; player: `` `Show ${state.names[next]}'s cards. Swipe to browse opponents.` `` |

After the tags are drawn, `glideCycle` (§11.5) eases the button to its new height if the tag above it changed height.

### 5.9 The move clock as drawn (`renderClock`, `clockLeft`, `tellForced`; board.js:1710-1763; added 1.5.2, `69d5f46`)

People playing each other have 90 s for a move (`move_seconds`; server.py:1242, 1591); what it covers and what is forced when it runs out is Appendix A's. There is no clock against Golfbot, in Pass & Play, or while nobody else is at the table.

`clock = {seats, left, paused}`. The client counts down from the moment the snapshot *arrived*: `left − (now − arrival) / 1000`, never below 0, never by comparing the two machines' clocks. While `paused` (a void offer is pending) it stands at `left`. `seconds = ceil(left)`. Redrawn on every render and four times a second while `state.clock` is set.

**Phone and wide: the last 15 seconds** (`CLOCK_LOW = 15`). The turn label of every tag on screen whose player is in `clock.seats` — yours or the opponent's, for spectators too — changes to `` `${seconds}s left!` `` (§5.2) and the tag gets `clock-low`. The label is white and flashes: 0.5 s at full white, 0.5 s at 45% white, switching without a fade (`clock-flash 1s steps(1, end) infinite`; style.css:2124-2140). Above 15 s **a phone shows no clock at all**. There is no sound or haptic. In the opening flips both players may be on the clock at once.

**Wide layout only: the standing clock** at the head of the action bar, at timed tables, not for spectators (board.js:2175-2192, style.css:6327-6355):

| Part | Style |
|---|---|
| `.act-clock` (`role="timer"`) | `column; align-items: center; gap: 0.2rem; font-size: 1.6rem; line-height: 1.3; transition: opacity 0.2s` |
| Number | the seconds alone (no `s`) as split sticker digits without drift: `font: 700 3.4rem/1.1 var(--round); --sw: 0.6rem; min-width: 5rem`, centered, in your color with a paper edge |
| Word under it | `left` |
| Line under that | `.act-rule`: `border-top: 0.3rem solid color-mix(in srgb, var(--p1) 45%, transparent); border-radius: 0.2rem; margin: 0.4rem 0.4rem 0.6rem`, the bar's full inner width |
| While you are on the clock | counts down; `aria-label` `` `${n} seconds left for your move` `` |
| Otherwise (`resting`) | full (`90`) at `opacity: 0.35`; `aria-label` `` `${n} seconds for each move` `` |

**When time runs out.** The snapshot that carries the forced move has `forced = {seats, version}` with `version` equal to its own; if you are one of the seats a toast says `Out of time: your move was made for you`, once. The move itself animates like any other.

The Rule Draft has its own clock beside the two cards (Appendix G), fed by the same `clockLeft()`.

---

## 6. Rule stickers / effects

### 6.1 `RULE_ICON` (board.js:18-41) — rule key → SF Symbol

| Rule key | Symbol |
|---|---|
| `royal_pairs` | `crown.fill` |
| `angel_numbers` | `sparkles` |
| `king_queen` | `paintpalette.fill` |
| `holdem` | `hand.raised.fill` |
| `v10` | `v.circle` |
| `tricky_straights` | `stairs` |
| `ripped_five` | `scissors` |
| `roman_fives` | `building.columns.fill` |
| `beggars` | `questionmark.circle.fill` |
| `four_kind` | `square.grid.2x2.fill` |
| `poisoned_card` | `flag.pattern.checkered` |
| `suited_rows` | `rectangle.split.1x2.fill` |
| `all_in_color` | `circle.lefthalf.filled` |
| `socialism` (1.7.0) | `person.2.fill` |
| `capitalism` (1.7.0) | `dollarsign.circle.fill` |
| `colorblind` (1.7.0) | `drop.fill` |
| `interlocking_tens` (1.7.0) | `lock.fill` |
| `peeking_nines` (1.7.0) | `eye.fill` |
| `burn_card` (1.7.0) | `flame.fill` |
| `v3` (1.7.0) | `triangle.circle.fill` |
| `royal_rows` (1.7.0) | `rectangle.split.3x1.fill` |
| `v_color` (1.7.0) | `chevron.down` |
| (any other key) | `star.fill` (fallback, board.js:1574) |

### 6.2 `RULE_VARIANTS` (board.js:42-81) — rule key → ordered `[symbol, meaning]`

| Rule | Index | Symbol | Meaning (verbatim) |
|---|---|---|---|
| `angel_numbers` | 0 | `flame.fill` | `666: opponents ×6` |
| | 1 | `dice.fill` | `777: your score ÷7` |
| | 2 | `8.circle.fill` | `888: opponents ×8` |
| | 3 | `star.fill` | `999: your score ÷9` |
| `royal_pairs` | 0 | `j.circle.fill` | `Jack pair` |
| | 1 | `q.circle.fill` | `Queen pair` |
| `king_queen` | 0 | `equal.circle.fill` | `Same color: 5 pts` |
| | 1 | `notequal.circle.fill` | `Different colors: 15 pts` |
| `holdem` | 0 | `heart.circle.fill` | `Flush` |
| | 1 | `arrow.right.circle.fill` | `Straight` |
| | 2 | `house.circle.fill` | `Full house` |
| | 3 | `4.circle.fill` | `Four of a kind` |
| `tricky_straights` | 0 | `arrow.up.right.circle.fill` | `Ascending: adds to opponents` |
| | 1 | `arrow.down.right.circle.fill` | `Descending: subtracts from you` |
| `suited_rows` | 0 | `suit.diamond.fill` | `Red row: adds to opponents` |
| | 1 | `suit.club.fill` | `Black row: subtracts from you` |
| `all_in_color` | 0 | `suit.heart.fill` | `All red: opponents ×2` |
| | 1 | `suit.spade.fill` | `All black: your score ÷2` |
| `v_color` | 0 | `suit.diamond.fill` | `Red V: adds to opponents` |
| | 1 | `suit.club.fill` | `Black V: subtracts from you` |

### 6.3 `EFFECT_RULE` (board.js:82-98) — server effect text → rule

The server sends each hand's active effects as strings (`g.effects[player]`). The **first** matching pattern, in this order, names the rule:

| Order | Pattern (regex, case-sensitive) | Rule |
|---|---|---|
| 1 | `/Ripped 5/` | `ripped_five` |
| 2 | `/V10/` | `v10` |
| 3 | `/^V2 /` | `roman_fives` |
| 4 | `/Angel \d{3}/` | `angel_numbers` |
| 5 | `/Hold/` | `holdem` |
| 6 | `/traight row/` | `tricky_straights` |
| 7 | `/uited row/` | `suited_rows` |
| 8 | `/All in/` | `all_in_color` |
| 9 | `/Poisoned/` | `poisoned_card` |
| 10 | `/King-Queen/` | `king_queen` |
| 11 | `/^V3\b/` | `v3` |
| 12 | `/oyal row/` | `royal_rows` |
| 13 | `/(Red\|Black\|red) V\b/` | `v_color` |
| 14 | `/Colorblind/` | `colorblind` |

(In patterns 13 and below `\|` is a plain alternation bar.) The texts of the new ones (scoring.py:457-505): `V3: 0 (-12)`, `Royal row 1: opponents +4, -2`, `Incoming royal row 1: +4`, `Red V: opponents +3`, `Black V: -3`, `Incoming red V: +3`, `Colorblind: -4`.

No match → the effect contributes no sticker (a plain `Column 1 pair: …` line, for one). `beggars`, `four_kind`, `socialism`, `capitalism`, `interlocking_tens`, `peeking_nines` and `burn_card` never appear as effects (no score line), so **they never put a sticker on the rules bar**; their icons are only seen in lists of rules.

### 6.4 `effectStickers(effect)` — variants from the text (board.js:1549-1568)

| Rule | Variant index |
|---|---|
| `king_queen` | `0` if the text matches `/: 5 \(/`, else `1` |
| `holdem` | one entry **per** hand word contained in the text: `flush` → 0, `straight` → 1, `full house` → 2, `four kind` → 3 (substring tests, lower-case; an effect may yield several) |
| `tricky_straights` | `0` if the text matches `/Incoming\|opponent/`, else `1` |
| `suited_rows` | `0` if the text matches `/Incoming\|opponents/`, else `1` |
| `all_in_color` | `0` if the text matches `/red/`, else `1` |
| `v_color` | `0` if the text matches `/Red\|red/`, else `1` |
| `angel_numbers` | `Number(effect.match(/Angel (\d)/)[1]) − 6` (666 → 0 … 999 → 3) |
| all others | no variant |

### 6.5 `ruleStickers(player, effects = g.effects[player])` and `groupStickers` (board.js:1569-1579, 1605-1623)

1. If `state.rules.royal_pairs`: for each column (0..2), if both its cards (indices `col` and `col + 3`) are visible, equal in rank, and the rank is 11 or 12 (only 11 when `rules.royal_only` is `"J"`, only 12 when it is `"Q"`: a Rule Draft can put one half of the rule in play, board.js:1082-1103) → `{rule: "royal_pairs", variant: rank === 11 ? 0 : 1}`. (A Jack/Queen pair has no score line of its own, so it is derived from the cards.)
2. Then every effect string's stickers (§6.4), in order.
3. `groupStickers`: one entry per rule in first-appearance order: `{rule, icon: RULE_ICON[rule] || "star.fill", subs: [variant symbols, de-duplicated, in appearance order]}`.

A rule that is merely enabled shows nothing; only rules affecting that hand right now appear.

### 6.6 `ruleStickerHtml(sticker, size, opts)` (board.js:1584-1600; style.css:5684-5694)

| Part | Rendering |
|---|---|
| Main | the rule's symbol as a sticker at `size` |
| Each variant (`subs[i]`) | its symbol at `round(size × 0.5)` with `sw: 2.4`, positioned `right: -0.4rem; bottom: -0.4rem` on the main sticker's bottom-right corner, `z-index: 1`, shifted left by `i × 1.1rem` (`translate: calc(var(--n) * -1.1rem) 0`) |
| On the table (`opts.tilt` given) | main sticker statically tilted by `opts.tilt` (shadow counter-rotated to still fall down-right); the idle drift is on the wrapper (seed `rule:${rule}`), so the variants move as if stuck to the main sticker |
| Elsewhere (rules sheet tally) | size 24, no tilt, no idle |

Colors come from the tag (`--fill: var(--c)`, `--stroke: var(--paper)`).

### 6.7 `effectParts(effect)` (board.js:1542-1548) — splitting an effect line for the rules sheet

If the text contains `": "` (not at position 0): name = before, op = after. Else if it matches `/^(.*\S) (\/\d+)$/`: name = group 1, op = group 2. Else name = whole text, no op. Examples from the source comment: `Poisoned Card: +1` → `Poisoned Card` | `+1`; `V2 /2` → `V2` | `/2`. Rendered `<span class="effect-name">` + `<b class="effect-op">`.

### 6.8 `activeRules(player)` and rule states (board.js:1624-1627; app.js:4649-4655)

`activeRules(player)` = the keys of `g.rule_previews[player]` when the server sends `rule_previews`; otherwise the distinct rules of `ruleStickers(player)`.

| State | Condition | Shown as (rules sheet, C2/D) |
|---|---|---|
| active | `activeRules(player).includes(rule.key)` | pill `active` |
| one move away | not active, the hand is your own, and `g.near_rules` includes the key | pill `one move away` |
| off | the rule is not in play at the table (`!state.rules[key]`) | the rule card is dimmed (`.rule-card.off`) |
| in play, idle | none of the above | no pill |

Pill colors: style.css:220-243. On the table itself only *active* rules appear, as stickers in the rules bar (§5.6).

---

## 7. Streak (`renderStreak`, board.js:1687-1709; style.css:2456-2510)

| Item | Value |
|---|---|
| Source | `saved` = `state.streak` when `state.practice` and it is an object `{current, best, draws}`; `count` = `saved.current ?? 0`, else `state.streak` when `state.solo` and it is a number, else `null` |
| Shown | iff `count !== null` (solo tables only). It sits in the opponent column's `.side-row`, under Golfbot's tag |
| Lit (`hot`) | `count > 0 && saved?.draws !== 1` — a saved streak that has just drawn once is "on notice" and shows unlit until the next win |
| `--heat` | `min(count, 10)` |
| Content | `flame.fill` sticker at size 40, over the count as split sticker digits (`long` at 3+ digits) |
| `aria-label` | saved: `` `Solo streak: ${count}. Best: ${saved.best}. Draws in a row: ${saved.draws}.` ``; otherwise `` `Win streak against Golfbot: ${count}` `` |
| Tooltip (`title`) | saved: `` `Best streak: ${saved.best}` ``; otherwise empty |
| Redraw | only when `count` changes; if it **increased** since the last draw, the number plays `bump`: `animation: bump 0.5s var(--spring)`, keyframe `30% { transform: scale(1.3) rotate(-4deg) }` (style.css:2402-2409) |

| State | Style |
|---|---|
| Unlit | `--fill: var(--gray); --stroke: var(--paper); opacity: 0.5` |
| Lit | `--fill: var(--flame); opacity: 1`; flame and number `--stroke: var(--flame-edge)`: paper on Original and Pool; `color-mix(in srgb, var(--flame) 55%, var(--paper))` on Focus; `38%` on Poker and Night (style.css:154, 476-485) |
| Lit glow (flame only), with `h = --heat` | `drop-shadow(0 0 (0.3 + 0.3h)rem rgb(255 140 40 / (0.3 + 0.06h))) drop-shadow(0 0 (0.1h)rem rgb(255 210 90 / (0.07h)))`, animated `flame-glow 1.6s ease-in-out infinite alternate` to `drop-shadow(0 0 (0.45 + 0.4h)rem rgb(255 160 50 / (0.4 + 0.06h))) drop-shadow(0 0 (0.16h)rem rgb(255 220 100 / (0.08h)))` |
| Opacity change | `transition: opacity 0.4s` |
| Digits | `.digits { height: 3rem }`, digit `font-size: 3.8rem` (other properties as the score digits, §1.4); `.score { padding: 0 }` |
| Size | `zoom: 0.72` when the cycle button is also showing (not the case at a 2-seat solo table) |

`--flame`: `#ff8a3d` Original and Pool, `#ff8a24` Poker and Night, `#9a9a9a` Focus (style.css:153, 305, 405, 432). The burning edge of a card uses it too (§4.11).

A game played with no connection does not add to the saved streak (offline_table.py:10-13; Appendix J). In a puzzle or the Tutorial `streak` is null and nothing shows (server.py:1545).

---

## 8. Prompt, callout and chrome

### 8.1 Prompt text (`promptFor`, `promptText`; board.js:1952-2047)

Returns `[text, side]`; `side` is `"me"` or `"opp"` and decides color and placement. Evaluated top to bottom; first match wins. `final` = `g.final_turn ? "Final turn · " : ""` (separator is U+00B7 with a space each side).

| # | Condition | Text (verbatim) | Side |
|---|---|---|---|
| 1 | `status === "closed"`, spectator | `Table closed · waiting for their next game…` | me |
| 2 | `status === "closed"` | `Table closed` | me |
| 3 | `status !== "playing"` | none | me |
| 4 | spectator, `phase === "setup"` | `Opening flips…` | opp |
| 5 | spectator, otherwise; `p = turnPlayer()` | `` `${final}${names[p]}'s turn` `` | `me` if `p === state.viewer` (the watched seat), else `opp` |
| 6 | `phase === "setup"`, you still have flips (`g.legal.flip.length`) | `` `Double-tap ${n === 1 ? "one more card" : "two cards"} to flip` `` with `n = 2 − (your visible cards)` → `Double-tap two cards to flip` / `Double-tap one more card to flip` | me |
| 7 | `phase === "setup"`, your flips are done | `Waiting for opening flips…` | opp |
| 8 | phase `guess`, someone else decides; `guesser = names[g.decision_player]`, `whose` = `your` if `g.current === viewer` else `` `${names[g.current]}'s` `` | `` `${final}${guesser} is guessing ${whose} card…` `` | `me` if `g.current === viewer`, else `opp` |
| 9 | phase `guess_trade`, someone else decides | `` `${final}${guesser} guessed right! Trading cards…` `` | as #8 |
| 10 | someone else is using an ability (`g.ability`); `who = names[g.decision_player]`, by `g.ability.kind` | `` `${final}${who} is swapping a card (Socialism)…` `` / `` `${final}${who} is peeking at a card…` `` / `` `${final}${who} is locking a card…` `` / `` `${final}${who} is burning a card…` `` | opp |
| 11 | `g.decision_player !== viewer` | `` `${final}${names[g.decision_player]}'s turn` `` | opp |
| 12 | your decision, phase `choose` | `` `${final}Your turn` `` | me |
| 13 | phase `revealed` | `` `${final}Swap it, draw, or end turn` `` | me |
| 14 | phase `drawn` | `` `${final}Place your card or discard it` `` | me |
| 15 | phase `drawn_revealed` | `` `${final}Swap with the flipped card or discard` `` | me |
| 16 | phase `bonus` | `` `${final}Bonus swap! Drag any two cards together` `` | me |
| 17 | phase `guess` | `` `${final}Guess the hidden card` `` | me |
| 18 | phase `guess_trade` | `` `${final}Correct! Trade the highlighted cards` `` | me |
| 19 | phase `arrange` | `` `${final}Arrange your four of a kind` `` | me |
| 20 | phase `socialism` | `` `${final}Socialism! Swap a card with theirs` `` | me |
| 21 | phase `peek` | `` `${final}Tap a face-down card to peek` ``, + `` ` (${g.ability.left} left)` `` when more than one is left | me |
| 22 | phase `lock` | `` `${final}Tap any card to lock it in place` `` | me |
| 23 | phase `burn` | `` `${final}Tap any card in a hand to burn it` `` (the top discard can be burned too; the prompt does not say so) | me |
| 24 | any other phase | `` `${final}Your turn` `` | me |

All ellipses are the single character `…`. A spectator is told only whose turn it is, never that an ability is in use.

**Bonus moves** (`bonusMove()`): while it is *your* move in one of the phases `bonus`, `guess_trade`, `socialism`, `peek`, `lock`, `burn`, the root gets `bonus-move`.

**"Show tooltips" off** (`prefs.hideTips`): while `status === "playing"`, every `me`-side prompt is replaced by `Final turn` if `g.final_turn && ownTurn()`, otherwise by nothing (callout hidden) — **unless** it is a bonus move (always told, since 1.7.0) or a rule puzzle's prompt in its first seconds (§15.2). `opp`-side prompts (whose turn it is) are unaffected.

### 8.2 The callout (`renderChrome`, `placeCallout`; board.js:2062-2102, 2122-2162; style.css:3422-3651)

One element, hidden when there is no text. It is also not shown at all while the Tutorial's coach is up, while a Rule Draft is on, or before a Puzzle Rush starts (style.css:11524-11527, 11972-11974, 11801).

**Look**: `position: absolute` in the board; `left: var(--callout-x, 50%)`; `transform: translate(-50%, -50%)` (so `top`/`left` position its **center**); `z-index: 20; display: flex; align-items: center; gap: 0.6rem; max-width: 38rem; padding: 0.5rem 1.2rem; border-radius: 1.6rem; background: var(--c); color: #fff; font-size: 1.4rem; line-height: 1.3; white-space: nowrap; box-shadow: 0.25rem 0.25rem 0 var(--shadow); pointer-events: none`. Transitions: `top 0.45s var(--spring), left 0.45s var(--spring), background 0.3s` — it **glides** between positions. A rule puzzle's has a second line and a ring of its own (§15.2).

**Arrow** (`::after`): a triangle from `border: 0.8rem solid transparent`, at `left: var(--tip-x, 50%); margin-left: -0.8rem`. `.down`: `top: calc(100% - 0.1rem)`, top border colored `var(--c)` (points down, 0.8rem tall, 1.6rem wide). `.up`: `bottom: calc(100% - 0.1rem)`, bottom border colored (points up).

**Pop**: when `text + side` (with the hint and difficulty, §15.2) differs from the last shown, the text is replaced and the callout plays `pop 0.4s var(--spring)` (`from { scale: 0.6; opacity: 0 }`). A redraw with the same text does not replay it.

**Derived attributes** (`player` = `state.viewer` when side is `me`, else `g.decision_player`):

| Attribute | Rule |
|---|---|
| Color class | side `me` → `c-p1` (your color); else `colorFor(player === state.viewer ? board.view.opp : player)` |
| `anchor` | `"card"` if `phase === "setup"` and you have flips to make and tooltips are on; else `"turn"` if side is `opp` and `theirTurn(player)`; else `""` |
| Arrow | `down` if side is `me`, or if `anchor === "turn"` and `player !== board.view.opp` (it points down at the cycle button that leads to them); otherwise `up` |
| Tappable (`data-goto = player`) | side `opp`, `theirTurn(player)`, `player` is neither you nor the opponent showing, and `canCycle()`. Then `pointer-events: auto; cursor: pointer`, pressed `scale: 0.94`; a tap calls `goToOpponent(player)` (§3.5; wiring board.js:4584-4585) |

**Placement** (all coordinates relative to the board's top-left; `W` = callout width, `H` = its height, `B` = board width):

| Anchor | `left` (center x) | `top` (center y) | Arrow x (`--tip-x`) |
|---|---|---|---|
| `card` (opening hint, points down at your first card) | `clamp(centerX of your slot 0, W/2 + 6px, B − W/2 − 6px)` | `top of your slot 0 − H/2 − 10px` (its bottom edge 10 px above the card) | 50% |
| `turn` (in the gap between the opponent's avatar and the cycle button) | `clamp(c, W/2 + 6px, B − W/2 − 6px)` with `c` = center x of `.turn-slot` | vertical center of `.turn-slot` | `clamp(c − left + W/2, 20px, W − 20px)` from the callout's left edge — the arrow stays under the middle of the opponent column even where the box is held in from the table's edge |
| none, side `opp` | 50% of the board | midway between the bottom of `.b-top` and the top of `.b-mid` | 50% |
| none, side `me` | 50% of the board | midway between the bottom of `.b-mid` and the top of `.b-bottom` | 50% |

The `turn` anchor is measured from the layout (resting positions), not from the screen, so it is correct while the opponent's side is mid-slide. Re-placed on window resize and after the action bar is drawn (board.js:2193, 4648).

Resulting cases for an opponent's turn: the opponent showing is the one to move → callout in the turn slot in **their** color, arrow **up** at their avatar; someone not on screen is to move → same spot, in **that player's** color, arrow **down** at the cycle button, tappable to go to them.

### 8.3 Actions (`ACTIONS`, `sideAction`, `PAD_ACTION_KEY`; board.js:547-562)

| Action key | Label | Symbol | Controller button (`PAD_ACTION_KEY`) |
|---|---|---|---|
| `flip` | `Flip` | `rectangle.portrait.rotate` | `lb` |
| `swap` | `Swap` | `rectangle.2.swap` | `rb` |
| `draw` | `Draw` | `figure.fishing` | `y` |
| `discard` | `Discard` | `trash.fill` | `x` |
| `end_turn` | `End Turn` | `flag.pattern.checkered` | none |
| (Undo) | `Undo` | `delete.left.fill` | `b` |
| (Confirm) | `Confirm` | `checkmark.circle.fill` | `a` |

Controller glyphs (`<kbd class="pad-key" data-key>`) only show while a controller is connected (Appendix E). The gear carries pad tag `start`.

**Where they appear**

| Layout | Left of the go-fish pile (top→bottom) | Right of the discard pile (top→bottom) | Action bar |
|---|---|---|---|
| Phone | Undo, Flip, Draw | Confirm, Swap, Discard, End Turn | hidden |
| Wide | Undo | Confirm | Flip, Swap, Draw, Discard, End Turn (**top→bottom**, §1.11); End Turn has tooltip `Enter` |

**Visibility / enabled rules** (board.js:2194-2197, 3906-3919):

| Control | Rule |
|---|---|
| Phone side action (Flip/Draw/Swap/Discard/End Turn) | **hidden** when a move is staged or when `!actionAllowed(action)`; shown (with a `pop`) only while usable |
| Action-bar button (wide) | always shown; `disabled` (35% opacity) when `!actionAllowed(action)` |
| Confirm, Undo | shown only while `board.staged?.ready`; Confirm's `aria-label` is `` `Confirm: ${staged.label}` `` |

`actionAllowed(action)` (board.js:2103-2121) — false when there is no game, a request is in flight (`busy`), a void offer is pending, or `status !== "playing"`. Otherwise, with `picked = board.selected` (C2), `own` = exactly one card selected and it is in your hand (index `i`):

| Action | Allowed when |
|---|---|
| `flip` | exactly one selected and it is the go-fish pile → `legal.draw`; otherwise `own && legal.flip.includes(i)` |
| `draw` | `legal.draw` |
| `discard` | `legal.discard` |
| `end_turn` | `legal.end_turn` |
| `swap` | two selected → the second is a legal destination from the first (`movesFrom`, C2); otherwise `own && legal.swap.includes(i)` |

Spectators have no legal moves, so they see no side actions and a fully disabled bar.

### 8.4 Pass-and-play hand-over (app.js:3247-3283; style.css:5134-5154) — for completeness; owned by Appendix D1

When the acting seat changes at a `local` table the client keeps the previous player's view, covers the screen with an invisible tap-blocker for `750 ms`, then switches `state.viewer` (remounting the table) and shows a modal card in the new seat's color: avatar sticker (size 64), heading `` `Pass to ${name}` ``, line `Flip two of your cards to start.` (setup) or `It's your turn.`, button `` `I'm ${name}` ``.

---

## 9. Emotes on the table

### 9.1 Data and lifetime (app.js:72-124, 187-276; server.py:1457-1460, 5074-5097)

Each snapshot carries `emotes[]`: `{id, player, sequence, remaining_ms}` and, for a spectator's, `{seat, slot, name}` with `player = "spectator:<slot>"`. `syncEmotes`:

| Rule | Behavior |
|---|---|
| New table or round | all active emotes and timers cleared |
| Per `player` key | an emote is taken only if its `sequence` is greater than the last seen for that key (and its id is known) |
| Muted | with `opponentEmotesMuted`, any emote not from `state.viewer` is dropped on arrival |
| Lifetime | `remaining = clamp(remaining_ms, 0, 4000)`; `ends = now + remaining`; a timer removes the bubble's element after `remaining` ms (if it is still the same emote) |
| **Your own, at once** (1.6.0) | at a table, your emote is drawn the moment you send it, with a provisional sequence (last seen + 0.5) and a 4 s life. When the table's word for it arrives it takes that one's place **and keeps its end time**, so the bubble carries on rather than restarting. If sending fails, it comes down and the error is toasted. Not for spectators, nor in a waiting room |
| Resume | every bubble is drawn with `animation-delay: -${age}ms`, `age = max(0, 4000 − (ends − now))`, so its 4 s animation is already `age` in — a redraw or late arrival **never restarts it** |

Emote names (the text shown / spoken; app.js:73-113):

| Kind | Ids and names |
|---|---|
| Sayings (`TEXT_EMOTES`) | `luck` `Good luck!`, `thanks` `Thanks!`, `oops` `Oops!`, `wow` `Wow!`, `save` `What a save!`, `ofc` `Ofc!`, `tempo` `Not my tempo.`, `ranked` `Join Ranked!`, `wellplayed` `Well played!`, `rushing` `Rushing.`, `dragging` `Dragging.`, `isit` `Is it in you?`, `gg` `Good game!`, `brb` `Brb!`, `goodswap` `Good swap!`, `locked` `I'm locked`, `gtg` `gtg!`; on a debug server only, `freemmr` `Free MMR!` |
| Faces | `unamused` `Unamused`, `shocked` `Shocked`, `laughing` `Laughing`, `cackling` `Cackling`, `nervous` `Nervous`, `pogcat` `Pog cat`, `giveheart` `Heart`, `crocscreech` `Croc screech`, `poop` `Poop`, `doyouknow` `Do you know?`, `goat` `GOAT`, `shouldveknown` `I should've known`, `study` `Study`, `popcorn` `Popcorn`, `tv` `TV`, `crystalball` `Crystal ball`, `pencil` `Pencil` |
| Faces not offered, but drawn if received | `woah` `Woah`, `what` `What?` |

A face is the picture `/static/emotes/{id}.png?v={content hash}`; the hashes come with the page, so new artwork replaces old at once (app.js:8-11). Pictures are fetched and decoded before they are needed — your own bar's 1.5 s after start, the rest a few at a time once a table is up — so a bubble never shows before its picture (app.js:134-168). Which emotes are unlocked by flags is H's; choosing the bar is D1's.

### 9.2 Art (`emoteArt`, board.js:2364-2370)

| Kind | Rendering |
|---|---|
| Face | the PNG, `alt` `` `${who}: ${name} emote` `` |
| Text | a speech-bubble sticker `.emote-say`: `padding: 0.8rem 1.4rem; border: 0.4rem solid var(--ink); border-radius: 2rem; background: var(--paper); color: var(--ink); font: 700 2rem/1.1 var(--text); white-space: nowrap; box-shadow: 0.3rem 0.3rem 0 var(--shadow)`; `aria-label` `` `${who}: ${name}` `` (style.css:4312-4322) |

`who` = `Spectator` for a spectator key, else the player's name.

### 9.3 Where each bubble appears (`renderEmotes`, `placeEmotes`, `playerEmote`; board.js:2205-2281, 2422-2436)

| Who | Where | Variant |
|---|---|---|
| You (`state.viewer`) | beside your avatar | `.player-emote.me` |
| The opponent showing | beside their avatar | `.player-emote.them` |
| Any other player (3+ tables) | a tooltip left of the cycle button | `.player-emote.other` |
| Everyone, while the results are up | above their own result tile (§10.5); the three placements above are suppressed | `.player-emote.tile` |
| A Puzzle Rush's players, on its result | a bubble in their color right of their name in the list (`rowEmote`, board.js:2411-2421; F) | `.spectator-emote.cup-emote` |
| Spectators | speech bubbles at the screen/board edges, over the results too | `.spectator-emote` |

`playerEmote` returns nothing if the emote is someone else's and emotes are muted, or it has expired.

Common `.player-emote` (style.css:4334-4348): `position: absolute; z-index: 87; display: grid; justify-items: center; pointer-events: none; animation: emote 4s both`; face image `7.2rem × 7.2rem`, `object-fit: contain`, `filter: drop-shadow(0.3rem 0.3rem 0 var(--shadow))`.

```
@keyframes emote {
  0%        { transform: scale(0) rotate(-20deg) }
  8%        { transform: scale(1.25) rotate(6deg) }
  14%, 88%  { transform: scale(1) rotate(0); opacity: 1 }
  100%      { transform: scale(0.6) translateY(-2rem); opacity: 0 }
}
```
(4 s total: pops in over 0–0.56 s, holds until 3.52 s, shrinks/rises/fades to 4 s; default `ease` per segment.)

| Variant | Position | Source |
|---|---|---|
| `.me`, `.them` | **placed from the avatar, on every layout** (since 1.5.0): vertically centered on the avatar as drawn; yours starts `1.2rem` to the right of your avatar's right edge, theirs ends `1.2rem` to the left of their avatar's left edge (whole px). Re-placed after each redraw and on resize. The fixed `left`/`right`/`top`/`bottom` values in the stylesheet (4350-4357, 6425-6431) are only a fallback until then | board.js:2205-2229 |
| `.tile` | `position: static` inside the tile's holder; `transform-origin: 50% 100%`; face `5.2rem`; text bubble `padding: 0.4rem 0.9rem; border-width: 0.3rem; font-size: 1.4rem` | style.css:4329-4333, 5339-5346 |

**Off-screen opponent** (`.other`, style.css:4323-4328, 4361-4385, 4557-4584): held in `.cycle-emotes` — `position: absolute; right: calc(100% + 1.2rem); top: 2.2rem; translate: 0 -50%; display: grid; justify-items: end; gap: 3.2rem` relative to `.cycle-wrap` (i.e. to the left of the cycle button, several stacked 3.2rem apart). Each is a white tooltip: `position: relative; display: flex; align-items: center; gap: 0.8rem; padding: 0.5rem 0.8rem 0.5rem 1rem; border-radius: 1.6rem; background: var(--paper); color: var(--c); font-size: 1.4rem; line-height: 1.3; white-space: nowrap; box-shadow: 0.25rem 0.25rem 0 var(--shadow); transform-origin: 100% 50%`, with an arrow on its right edge pointing at the button (`left: calc(100% - 0.1rem); top: 50%; margin-top: -0.8rem; border: 0.8rem solid transparent; border-left-color: var(--paper)`). Content: `.emote-who` (the player's avatar sticker at size 26, no idle, `--fill: var(--c); --stroke: var(--paper)`, then their name in bold, `max-width: 11rem` with ellipsis; `gap: 0.6rem`), then the art: face `6.4rem × 6.4rem` with `margin: -1.5rem 0` (it stands taller than the tooltip), or a small bubble (`padding: 0.4rem 0.8rem; border-width: 0.3rem; font-size: 1.5rem; box-shadow: none`). Colored with the player's seat class. Same `emote` animation.

### 9.4 Spectator bubbles (`spectatorEmote`, `measureBoardEdges`; board.js:2376-2410; style.css:4386-4556, 10200-10214)

Shown unless expired, or muted **and** the viewer is a player (a spectator viewer always sees them), or `seat` is not a valid seat index.

| Item | Value |
|---|---|
| Side | `from-left` if the cheered seat is `state.viewer` (the hand at the bottom), else `from-right` |
| Color | the cheered seat's color: `background: var(--c)`; `border: 0.45rem solid var(--paper)`; `border-radius: 1.5rem`; `padding: 0.3rem 1.1rem`; `color: #fff`; `white-space: nowrap`; `box-shadow: 0.25rem 0.25rem 0 var(--shadow)`; `position: fixed` (screen coordinates); `z-index: 87` |
| Art | face: image `4.6rem × 4.6rem`, `margin: -1rem 0`, `drop-shadow(0.15rem 0.15rem 0 var(--shadow))`; text: `<b class="spectator-say">`, `font: 700 1.5rem/1.1 var(--text)` |
| Name | `item.name` after the art; **700 px and wider only**: `max-width: 14rem; margin-left: 0.7rem;` ellipsis; `color: var(--c2); font: 700 1.4rem/1.1 var(--text)` |
| Tail | two triangles on the edge it came from, vertically centered: outer `border-width: 1rem` in `var(--paper)` at `calc(100% + 0.05rem)` outside; inner `border-width: 0.5rem` in `var(--c)` at `calc(100% - 0.05rem)` |
| `aria-label` | `` `${item.name or "A spectator"}, watching ${names[seat]}: ${emote name}` `` |
| Row | `--slot = item.slot % 6` (0 if absent) |

| Screen | Which bubbles | Position |
|---|---|---|
| Under 700 px wide | only the **newest** (highest `sequence`) per side | `from-left`: `left: 0.5rem; top: 38%`. `from-right`: `right: 0.5rem; top: 36%` (of the screen) |
| 700-759 px (no action bar) | all, one row per spectator | `top: calc(18% + var(--slot) * 7.4rem)`. `from-left`: its **right** edge at `max(boardLeft − 1.4rem, 9rem)` from the screen's left. `from-right`: its **left** edge at `min(boardRight + 1.4rem, screenWidth − 9rem)` |
| 760 px and wider (action bar showing: root class `spectators-over-bar`, new in 1.5.0) | all, stacked **upward** from just above the action bar | `bottom = (screenHeight − bar's top + 12 px) + slot × 6.4rem`. `from-left`: its left edge at the bar's left edge. `from-right`: the same spot mirrored across the board's middle, i.e. its right edge as far right of the middle as the bar's left edge is left of it |

`boardLeft`/`boardRight` and the bar's box are read from the screen (rounded px), re-measured on every bubble drawn and on resize.

Animation: `spectator-in-left` / `spectator-in-right`, `4s both`, `transform-origin` at the edge it comes from (`0 50%` / `100% 50%`):

| Keyframe | `from-left` | `from-right` | Easing to the next keyframe |
|---|---|---|---|
| 0% | `translate: calc(-100% - 1.6rem) 0; scale: 0.85; opacity: 0` | `translate: calc(100% + 1.6rem) 0; scale: 0.85; opacity: 0` | `cubic-bezier(0.22, 1.2, 0.36, 1)` |
| 14% | `translate: 0 0; scale: 1; opacity: 1` | same | default (`ease`) |
| 84% | `translate: 0 0; scale: 1; opacity: 1` | same | `cubic-bezier(0.55, 0, 0.75, 0.2)` |
| 100% | `translate: calc(-60% - 1.6rem) 0; scale: 0.92; opacity: 0` | `translate: calc(60% + 1.6rem) 0; scale: 0.92; opacity: 0` | — |

(Percentages are of the bubble's own width.)

### 9.5 Emote tray (`emoteButtons`, `keepEmoteScroll`; board.js:2270-2363; style.css:3906-4064)

Opened/closed by the emote button (`board.emotesOpen`); closed by sending an emote or by a press anywhere outside it (app.js:5137-5165, 5445-5452). Also embedded under the results (§10.5).

| Item | Value |
|---|---|
| Box (`.emote-pop`) | `position: absolute; left: 7rem; bottom: 12rem` (wide: `left: 17.2rem; bottom: 26rem`); `z-index: 70; display: flex; flex-direction: column; gap: 0.6rem; padding: 0.8rem; border: 0.4rem solid var(--ink); border-radius: 2.4rem; background: var(--paper); box-shadow: 0.3rem 0.3rem 0 var(--shadow)`; `max-width: calc(100vw - 8.2rem)`; with sayings on it, `min-width: min(33.2rem, calc(100vw - 8.2rem))` |
| Open animation | `pop 0.3s var(--spring)` from `transform-origin: 0 100%` (grows out of its bottom-left corner). Redrawn while it is open (the bell pressed, the bar changed) it does **not** pop again |
| Row 1 (`.emote-row`, `gap: 0.6rem`) | the faces strip, then the mute bell pushed to the right end (`margin-left: auto`) |
| Faces strip (`.emote-faces`, 1.5.0) | the player's chosen faces in their order (`emoteBar("faces")`), each a fixed `5.2rem` square, `gap: 0.6rem`, **scrolling sideways in a strip at most four and a half faces wide** (`max-width: calc(4.5 * 5.2rem + 5 * 0.6rem)`; snap `x proximity`, no scrollbar). Its right `1.2rem` fades out until it is scrolled to within 2 px of the end; with four faces or fewer there is no fade |
| Face button | `border-radius: 1.2rem`; image `88%`; `aria-label` `` `Send ${name.toLowerCase()} emote` `` |
| Mute button | `flex: 0 1 5.2rem`, square; icon `bell.fill` (or `bell.slash.fill` when muted) at size 28, `--fill: var(--paper); --stroke: var(--ink)`; `aria-pressed`; `aria-label` `Mute opponent emotes` / `Unmute opponent emotes` |
| Sayings (`.emote-words`) | the chosen text emotes (`emoteBar("words")`) in **two rows**: the first `ceil(n / 2)` over the rest (one row for one saying; no block for none). The block scrolls sideways as one (snap `x proximity`, no scrollbar), takes the faces' width, `gap: 0.6rem` between rows and between buttons; its right `1.2rem` fades out (`mask-image: linear-gradient(to right, #000 calc(100% - 1.2rem), transparent)`) until scrolled to within 2 px of the end (`.at-end`) |
| Saying button | `height: 4rem; padding: 0 0.8rem; border: 0.3rem solid color-mix(in srgb, var(--ink) 25%, var(--paper)); border-radius: 1.2rem; color: var(--ink); font: 700 1.5rem/1 var(--text); white-space: nowrap`; `aria-label` `` `Say ${name}` `` |
| Scroll kept (1.5.0) | reopened within `3000` ms of closing, both strips are where they were left; later, back at their starts (`EMOTE_SCROLL_KEPT_MS`, board.js:2282-2308) |
| Mouse wheel | a vertical wheel over a strip scrolls it sideways, with snapping off until the next touch (board.js:2346-2363) |
| Closed table | every emote button `disabled` when `status === "closed"` |
| Hover (fine pointer only) | face `scale(1.15) rotate(-5deg)`; saying `scale(1.06) rotate(-2deg)`; `transition: transform 0.25s var(--spring)` |

Mute toggle: flips `opponentEmotesMuted`, persists it (`localStorage "golf-mute-emotes"`), and on muting removes every active emote that is not your own (app.js:5145-5158).

---

## 10. Post-game

### 10.1 When the results appear, and go (`renderSummary`, board.js:3427-3629)

At a puzzle's table everything in this section but the shared look is Appendix F's (`renderPuzzle` takes over; board.js:3428).

| Rule | Behavior |
|---|---|
| Shown for | `state.status` ∈ {`round_over`, `finished`, `closed`} |
| While playing | `summaryHidden = false`; `summaryEmotes = false` (the next results open with the emotes tucked away); `sawPlay = true`; results still up **fade out** (below) |
| Delay | if this client saw the game being played (`sawPlay`) and the status is not `closed`, the results wait for **both**: `RESULTS_DELAY = 750` ms from the final snapshot, and the table coming to rest (§4.12) **plus `RESULTS_SETTLE = 350` ms**. So after a final reveal of five cards (last flip starts at 280 ms, busy to 930 ms) they come at ≈ 1.28 s; after a burn at ≈ 1.66 s. The wait is re-checked 10 ms after it should end. Once up they stay up, whatever moves later. Arriving at an already finished game, or a closed table: shown at once. Keyed by `` `${id}\|${history.length}` `` so it holds once per game |
| The Tutorial | at the end of its game, while `tutorial_offer` is on, the results are held back and the coach offers the house rules (Appendix G); they come when it is answered (board.js:3459-3464) |
| On showing | `settleLifted()`: any staged move is dropped, a controller-carried card is put back, a card still under a finger is let go of, and every card still `dragging`/`returning` springs home: `to({x: 0, y: 0, lean: 0, scale: 1, lift: 0, rx: 0, ry: 0})` (board.js:2661-2676) |
| Redraw | only when the signature changes: `status`, `round`, `ready[]`, `summaryHidden`, `history.length`, `rematch_votes[]`, `timeline.length`, chart view, mute, emote-bar prefs. (Opening the emotes no longer redraws the results, §10.5) |
| After a redraw | `fitSummary()` (§10.7) — only then, so other updates leave the results scrolled where they were |
| **Leaving** (1.7.0) | when the next game is dealt the results fade out over it rather than vanish: panel `summary-out 0.22s ease-in both` (`to { opacity: 0; scale: 0.94 }`), dim `scrim-out 0.22s ease-in both`; they take no taps meanwhile and are removed after 240 ms. At once under reduced motion (board.js:3603-3629, style.css:4735-4755) |

Derived values:

```
viewer   = (state.spectator || state.local) ? −1 : state.viewer     // −1: every result is told by name
result   = state.history.at(-1)                                      // {round, scores[], winner|null, …}
left     = status === "closed" && !!state.series_complete && history.length > 0
finished = status === "finished" || left
closed   = status === "closed" && !left
between  = status === "round_over"
series   = state.names.length > 2 || state.best_of !== 1
verdict  = finished ? state.champion : result.winner
mood     = (verdict is null/undefined) ? "draw" : (verdict === viewer ? "win" : "lose")
toTournament = !!state.tournament && (finished || state.spectator)
```

### 10.2 Result sentences — every string

`title` (the spoken sentence; also the line under "You Lose" and under a spectator's heading):

| Condition | `title` |
|---|---|
| `closed`, a Quick Play table (`state.quick`) | `Lobby closed` |
| `closed` | `Table closed` |
| `finished`, `champion === null` | `Series drawn` |
| `finished`, `champion === viewer` | `You win the series!` |
| `finished`, otherwise | `` `${names[champion]} wins the series` `` |
| game over, `result.winner === null` | `Game drawn` |
| game over, `result.winner === viewer` | `You win this game!` |
| game over, otherwise | `` `${names[result.winner]} wins this game` `` |

Big word and the small line under it:

| Viewer | Mood | Big word | Small line (`sub`) |
|---|---|---|---|
| Player | win, game | `You Win!` | `Lowest score this game` |
| Player | win, series (`finished`) | `You Win!` | `The series is yours` |
| Player | lose | `You Lose` | `title` (e.g. `` `${name} wins this game` ``) |
| Player | draw, game | `Draw` | `Nobody takes this game` |
| Player | draw, series | `Draw` | `The series is tied` |
| Spectator or pass-and-play, a draw (`verdict` null) | drawn in the `draw` style | `Draw` | `title` |
| Spectator or pass-and-play, series over | `draw` style | `Series Over` | `title` |
| Spectator or pass-and-play, game over | `draw` style | `Game Over` | `title` |

The heading's `aria-label` is `title`.

There are **no** dedicated sentences for forfeits, voided games or rating changes in the results: a forfeit arrives as an ordinary history entry (and, when the table closes with the series decided, as `finished` via `left`); a closed table shows the server's `state.message` (§10.3). **No MMR change is displayed on the results** — `history[-1].mmr` exists on the server (server.py:1008, 5378) but the client never reads it at the table; ratings only appear in the name line of the score tags (§5.1), which show the updated `state.ratings` behind the dim.

Match line above the tiles (`matchProgress(finished)`, board.js:3631-3649); `played = history.length`, `n = state.best_of`, `games(c)` = `` `${c} game${c === 1 ? "" : "s"}` ``:

| Condition | Text |
|---|---|
| `n` null/undefined (continuous play), a Rule Draft table | `` `Rule Draft · ${games(played)} played` `` |
| `n` null/undefined, a Quick Play table | `` `Quick Play · ${games(played)} played` `` |
| `n` null/undefined, otherwise | `` `Play until you leave · ${games(played)} played` `` |
| `n === 1` | `Single game` |
| `finished`, points mode | `` `Lowest total over ${n} games · Match over` `` |
| `finished`, wins mode | `` `Best of ${n} · Match over` `` |
| points mode (`series_mode === "points"`) | `` `Lowest total over ${n} games · ${games(max(n − played, 0))} left` `` |
| wins mode | `` `Best of ${n} · ${fewest === most ? games(most) : `${fewest}–${most} games`} left` `` (en dash) |

Wins mode: `target = floor(n / 2) + 1`; `fewest = max(target − max(0, ...wins), 1)`; `most = max(Σ_p max(target − 1 − wins[p], 0) + 1, fewest)`.

### 10.3 Layouts

**A. Set aside** (`board.summaryHidden`): only `<div class="summary mini">` with one button `btn small c-p1`: chevron-up glyph (size 16) + ` Results`. No dim. `.summary.mini`: horizontally centered, `bottom: 43%; transform: translate(-50%, 50%)`, no box, no animation (style.css:5381-5392). `.btn.small`: `min-height: 4.8rem; padding: 0.6rem 1.4rem; border-radius: 1.8rem; font-size: 1.6rem` (style.css:1262-1267).

The results are set aside by the `View` button or by tapping the dimmed table anywhere that is not the panel, graph, emote area or a button; `Results` brings them back (app.js:5003-5016, 5131-5136). (In the Tutorial, with a lesson left part-way, `View` goes back to that lesson instead; G.) Remounting the table resets this to shown.

**B. Table closed** (`closed`): `section.summary.panel.c-p2` (`role="dialog"`, `aria-label="Results"`): heading `title`; paragraph `state.message` (`margin: 1rem 0; text-align: center`); then the way on (board.js:3503-3514):

| Table | Buttons |
|---|---|
| Quick Play or Rule Draft, a player | a row, `gap: 1.6rem`: `Exit` (`close-btn c-p2`, icon `rectangle.portrait.and.arrow.right` 30 over the word; leaves the table) and, filling the rest, `Play again` (`btn c-p1 summary-main`, tilted `bolt.fill` 30, or `rectangle.stack.fill` for Rule Draft; straight back into that queue; pad `y`) |
| a tournament's | `Back to the bracket` (`btn c-p4`, tilted `trophy.fill` 28) |
| any other | `Back to menu` (`btn c-p1`, tilted `house.fill` 28) |

Server messages for a closed table (server.py:1416-1426): `This match is over. The bracket has the result, and your next match if there is one.` (tournament); Quick Play, to the player whose opponent left: `Your opponent left. Play again against someone else, or exit to the menu.`; Quick Play, to the player who was away too long: `You were away a while, so this table closed. Nothing is lost by it.`; otherwise `The other player left. Return to the menu to find a new table.` Box: `.summary` — centered in the board, `width: 36rem; max-width: calc(100vw - 1.6rem); max-height: 92%; overflow: auto; z-index: 86; box-shadow: 0.4rem 0.4rem 0 var(--shadow), 0 0 0 200vmax var(--scrim)` (its own shadow is the dim); heading `font-size: 2.4rem; text-align: center` (style.css:4602-4616, 4766-4769).

**C. Results** (everything else), top to bottom:

```
div.summary-scrim                                  full-screen dim
section.summary.floating  (role=dialog, "Results")
├─ h2.result-title.{win|lose|draw}                 big word + small line
├─ figure.eval-chart                               the graph (omitted with fewer than 2 points)
├─ div.panel.c-fw.summary-panel
│  ├─ p.summary-match                              match line
│  ├─ div.ready-tiles                              one tile per player
│  └─ div.stack > div.summary-actions              Quit · main button · View
└─ div.summary-emote-anchor                        emote tab + emotes
```

| Element | Style | Source |
|---|---|---|
| `.summary-scrim` | `position: fixed; inset: 0; z-index: 85; background: var(--scrim); backdrop-filter: blur(3px); animation: scrim-in 0.4s ease-out both` (`from { opacity: 0 }`). `--scrim`: `rgb(20 44 12 / 0.58)` Original; `rgb(6 48 50 / 0.55)` Pool; `rgb(0 0 0 / 0.6)` Poker/Night; `rgb(0 0 0 / 0.72)` Focus | style.css:123-132, 347, 421, 4934-4949 |
| `.summary.floating` | centered in the board; `display: flex; flex-direction: column; gap: 1.2rem; width: calc(100vw - 2.4rem); max-width: 50rem; max-height: 100%; overflow: auto; padding: calc(env(safe-area-inset-top) + 0.6rem) 0 calc(env(safe-area-inset-bottom) + 1rem); box-shadow: none`. Wide: `width: 42.4rem; padding: 0.6rem 0.8rem 1rem` (as wide as what is on the table) | style.css:4918-4932, 6275-6279 |
| Entrance | `summary-in 0.5s var(--spring) both`: `from { transform: translate(-50%, -50%) scale(0.5) rotate(-4deg); opacity: 0 }` | style.css:4615, 4760-4765 |
| `.summary-panel` | a `.panel` (`border: 0.4rem solid var(--c); border-radius: 2.4rem; background: var(--c2); color: var(--ct); padding: 1.6rem 1.4rem`) in `c-fw`, `box-shadow: 0.4rem 0.4rem 0 var(--shadow)` | style.css:1456-1464, 4950-4952 |
| `.summary-match` | `margin: -0.2rem 0 0.8rem; text-align: center; color: var(--ct); font: 700 1.4rem/1.2 var(--text)` | style.css:5031-5036 |

**Redraw continuity**: the scrim, the panel entrance and every title letter take `--t: -<seconds since the result first appeared>` as an animation delay offset, so a redraw (someone readies up) continues the animations where they were instead of replaying them (board.js:2608-2613, 3595-3597; style.css:4770-4773). The clock is keyed by `` `${id}|${round}|${status}` ``; a haptic plays once per key: `win` `[14, 50, 14, 50, 30]`, `lose` `[40]`, `tie` `[16, 90, 16]` ms (ui.js:562-573).

### 10.4 The result word (`resultTitle`, board.js:2603-2623; style.css:4774-4915, 5037-5068)

Each character of the word is a sticker letter; a space becomes a `1.4rem` gap. For the character at index `i` (spaces count): `--i: i`; `--sag: ((i % 2) ? −1 : 1) × (3 + ((i × 7) % 5))` degrees; plus its own idle-drift parameters (seed `result:${i}`). Example `You Win!`: sag = +3, −5, +7, (space), +6, −3, +5, −7.

| Item | Value |
|---|---|
| `.result-title` | `display: flex; flex-direction: column; align-items: center; gap: 0.4rem; margin: 0.2rem 0` |
| `.word` | `display: flex; align-items: flex-end; padding-top: 0.6rem; font: 700 5rem/1 var(--round); letter-spacing: -0.03em; --sw: 1rem; --stroke: var(--paper)` |
| Letter | `margin: 0 0.02em; transform-origin: 50% 100%` |
| Fill | win `var(--p3)`; lose `var(--sad)` (`#8b80c4` Original/Night, `#7d78a8` Poker, `var(--f-edge)` Focus); draw `var(--fw)` |
| Small line | `color: var(--paper); font: 1.6rem/1.2 var(--text); opacity: 1`, inside an outline `0.225rem` thick in `--black` (near-white on the dark themes, where `--paper` is dark) made of 16 copies of the letters set round it, so its corners are round, with no spikes; under `lose` it has `margin-top: 0.9rem` |

**Win** — three animations per letter, delays `i × 60ms`, `i × 70ms + 0.55s`, `i × 70ms + 3.55s` (each `+ --t`):

```
win-pop 0.55s var(--spring) both          from { transform: scale(0) rotate(-24deg) }
win-hop 3s ease-in-out
    0%, 16.67%, 33.33%, 50%   { translate: 0 0;        rotate: 0deg;                 scale: 1 }
    8.33%, 25%, 41.67%        { translate: 0 -0.4rem;  rotate: calc(var(--sag) * 0.6); scale: 1.05 }
    100%                      { translate: var(--ix) var(--iy); rotate: var(--ir);   scale: 1 }
idle var(--idle-d, 5s) ease-in-out infinite alternate-reverse
```
The letters spring in left to right, hop three times (0.5 s per hop, 0.4rem up, leaning 60% of their sag), ease over 1.5 s to one end of their idle sway, and the idle drift carries on from that end (no jump).

**Lose** — resting pose `transform: translateY(0.5rem) rotate(var(--sag))`; delays `i × 80ms` and `i × 150ms + 1.5s` (each `+ --t`):

```
lose-drop 1.4s ease-in-out both
    0%    { transform: translateY(-1.6rem) rotate(0deg); opacity: 0 }
    25%   { transform: translateY(0) rotate(0deg);       opacity: 1 }
    55%   { transform: translateY(0.8rem) rotate(var(--sag)) }
    72%   { transform: translateY(0.35rem) rotate(calc(var(--sag) * 0.6)) }
    100%  { transform: translateY(0.5rem) rotate(var(--sag)) }
lose-sag 2.8s ease-in-out infinite alternate     to { translate: 0 0.3rem; rotate: calc(var(--sag) * 0.5) }
```

**Draw** (also every spectator / pass-and-play heading): `win-pop 0.55s var(--spring) both` at `i × 60ms`, then `idle … infinite alternate` from `i × 60ms + 0.6s`.

Idle keyframes and the per-sticker parameters (`--ix`, `--iy`, `--ir`, `--idle-d`) are Appendix B (style.css:864-881; ui.js:33-52). Reduced motion: no letter animation at all (lose letters rest slumped).

### 10.5 Player tiles, buttons, emote tab

**Tiles** (board.js:3521-3543; style.css:5307-5380, 10143-10198). Redesigned in 1.5.0: no box of their own, points first. One per player, sorted by this game's score ascending (best on the left), ties by seat. Grid: `grid-template-columns: repeat(auto-fit, minmax(9.6rem, 1fr)); gap: 0.6rem; margin: 0 0 1.2rem`.

| Part, top to bottom | Content | Style |
|---|---|---|
| Tile | class `ready-tile` + seat color (+ `won`, which has no styling of its own) | `position: relative; column; align-items: center; gap: 0.3rem; padding: 0.2rem 0.6rem 0.8rem`; **no border, no background**; `color: var(--fw-text); text-align: center; --fill: var(--c); --stroke: var(--paper)` |
| Emote holder | `.tile-emote` for this player's reaction | `position: absolute; left: 50%; bottom: calc(100% + 0.2rem); translate: -50% 0; z-index: 2` |
| Points line (`.tile-points`) | a mark, then the points as sticker digits, then `pts`; no idle drift. `–` (en dash) for the digits with no result | `inline-flex; align-items: baseline; font: 700 3.6rem/1 var(--round); --sw: 0.7rem`; `pts`: `margin-left: 0.3rem; font-size: 1.5rem; --sw: 0.45rem` |
| The mark | the winner (of the game; the champion when `finished`): `trophy.fill` at 22 in `--fill: var(--p3); --stroke: var(--paper)`. Everyone else: their avatar at 16 in their color | `align-self: center; margin-right: 0.4rem` |
| Name | only `between` games, the ready mark hung to the left of it, out of the centering (`right: calc(100% + 0.3rem)`): `checkmark.circle.fill` (18) at full opacity, `aria-label` `Ready`, or `hourglass` (18) at `opacity: 0.55`, `Not ready` (no words are shown any more). Then the "you" star before your own name (players only), and the name, which alone truncates with an ellipsis | `font-size: 1.4rem; white-space: nowrap; gap: 0.3rem` |
| Series line (only if `series`) | points mode: `` `${state.points[p]} total` ``; wins mode: `` `${state.wins[p]} ${wins === 1 ? "win" : "wins"}` `` | `font: 700 1.4rem/1.2 var(--text); color: var(--fw-text)` |

**Buttons** (board.js:3544-3590; style.css:4680-4759, 5613-5631): a row `display: flex; justify-content: space-between; align-items: center; gap: 1rem; padding: 0.4rem 0.8rem 0`: **Quit** — main button — **View**. With no main button (a tournament match over, or anyone watching one) the two stickers stand side by side in the middle, `gap: 5rem`.

| Button | Spec |
|---|---|
| `Quit` | sticker-over-label (`close-btn c-fw`): icon `rectangle.portrait.and.arrow.right` at 30 above the word; leaves the table (`data-leave`, C2) |
| `Return` (in Quit's place when `toTournament`) | icon `trophy.fill` at 30; opens the tournament's page; pad `y` |
| `View` | `close-btn c-fw`: icon `binoculars.fill` at 30; `aria-label="View the board"`; sets the results aside |
| `.close-btn` | `column; align-items: center; gap: 0.5rem; color: var(--ct); font-size: 1.6rem; line-height: 1.2; --fill: var(--c2); --stroke: var(--c); padding: 0 0.6rem`; hover `scale(1.14)`, pressed `scale(0.88)` |
| Main | `btn c-p1 summary-main` (`flex: 1; min-width: 0; justify-content: center; white-space: nowrap`; a full `.btn`: `min-height: 7.2rem; padding: 1rem; border: 0.4rem solid var(--c); border-radius: 2.4rem; background: var(--c2); color: var(--ct); font: 700 2.4rem/1 var(--text); gap: 0.8rem`), tilted icon (−6°) at size 30 before the label (none on Focus, style.css:6955-6958); controller tag `y` where noted. Disabled: `opacity: 0.6` and `filter: saturate(0.35) opacity(0.65)` |
| Main, pressed (1.7.0) | it answers at once: held in at `scale(0.96)`, full color, no shadow, breathing (`pending-breathe 0.7s ease-in-out 0.15s infinite alternate` to `scale: 0.97; opacity: 0.8`) until the table answers; a move still on its way is waited for (up to 8 s) rather than the press being lost. Refused: the button is as it was (app.js:3889-3916; style.css:4719-4734) |

Main button — first matching row:

| # | Condition | Label | Icon | Enabled / action |
|---|---|---|---|---|
| 1 | `toTournament` | no main button | | |
| 2 | spectator | `Watching…` | `binoculars.fill` | disabled |
| 3 | pass-and-play, `between` | `Next game` | `checkmark.circle.fill` | action `next_round`, pad `y` |
| 4 | pass-and-play, otherwise | `Play again` | `arrow.clockwise` | action `rematch`, pad `y` |
| 5 | `between`, you are ready (`state.ready[viewer]`) | `Waiting…` | `hourglass` | disabled |
| 6 | `between`, solo | `Play Again` (capital A) | `arrow.clockwise` | action `next_round`, pad `y` |
| 7 | `between`, Quick Play or Rule Draft, and the other player is ready | `Accept` ⏎ `rematch` (two lines; `aria-label="Accept rematch"`) | `checkmark.circle.fill` | action `next_round`, pad `y` |
| 8 | `between`, Quick Play or Rule Draft | `Rematch` | `arrow.clockwise` | action `next_round`, pad `y` |
| 9 | `between`, otherwise | `Ready` | `checkmark.circle.fill` | action `next_round`, pad `y` |
| 10 | `left` (someone has left a decided series) | solo `Play again`, else `Rematch` | `arrow.clockwise` | disabled; tooltip `A player has left the table.` |
| 11 | rated and you have already voted (`rematch_votes` includes you) | `Waiting…` | `hourglass` | disabled |
| 12 | rated and someone else has voted | `Accept` ⏎ `rematch` (as #7) | `checkmark.circle.fill` | action `rematch`, pad `y` |
| 13 | otherwise | solo `Play again`, else `Rematch` | `arrow.clockwise` | action `rematch`, pad `y` |

`.two-line`: `padding-block: 0.6rem; font-size: 1.7rem; line-height: 1.1; text-align: left`, its icon to the left of the two lines (it had none at 1.4.0). (Rule Draft tables are also `quick`; server.py:3713, 3745.)

**Emote tab** (`summaryEmotesHtml`, board.js:3678-3687; `setEmoteDrawer`, app.js:169-186; style.css:4953-5026): a green tab tucked under the bottom of the panel that drops the emote tray down.

| Part | Spec |
|---|---|
| Anchor | centered under the panel, never wider than the results; lets taps through except on the tab and the open tray |
| Drawer (`c-fw`) | `position: relative; z-index: -1` (behind the panel); `margin-top: -2rem; padding: 2rem 1.2rem 0.4rem; border: 0.4rem solid var(--c); border-top: none; border-radius: 0 0 1.8rem 1.8rem; background: var(--c2); box-shadow: 0.4rem 0.4rem 0 var(--shadow)` |
| Tab button | `text.bubble.fill` sticker (22, no idle) + chevron glyph (14): `chevron.down` closed, `chevron.up` open; `display: flex; align-items: center; gap: 0.5rem; padding: 0.2rem 0.8rem`; pressed `scale(0.9)`; `aria-label` `Show quick emotes` / `Hide quick emotes`. The tab never changes size |
| Tray | the same content as §9.5, `position: static; max-width: 100%; margin-top: 0.6rem; justify-content: center; transform-origin: 50% 0`; the sayings take their natural width (up to the results' width, then scroll), and the faces strip fills the row up to the bell instead of stopping at four and a half (style.css:10906-10911) |
| Opening | `pop 0.35s var(--spring) both`, **only when its tab opens it**; nothing else is redrawn. Results drawn again with it open show it simply open |
| Closed | the tray is `visibility: hidden`, inert, not animated — **it still keeps its room**, so nothing moves when it opens |

Tile reactions (§9.3) are refreshed per tile only when that player's emote sequence or the mute state changes (board.js:2261-2269).

### 10.6 The graph (`evalChart` and friends, board.js:2438-2600, 2624-2659; style.css:5069-5306)

**Frame**: `figure.eval-chart` — `padding: 0.8rem 0.6rem 0.2rem; background: var(--paper); border: 0.3rem solid var(--black); border-radius: 2rem; color: var(--black); box-shadow: 0.4rem 0.4rem 0 var(--shadow)`. Caption row (`display: flex; justify-content: space-between; align-items: baseline; padding: 0 0.6rem 0.4rem; font-size: 1.4rem`): left = [view toggle] + title; right = `lower is better` (`font-size: 1.1rem; color: var(--gray)`).

**Views** (`CHART_VIEWS`, `chartViews`, `chartDefault`, `chartView`; board.js:2454-2481):

| View key | Title | Available when |
|---|---|---|
| `game` | `Points through the game` | `state.timeline.length >= 2` |
| `games` | `Points per game` | `state.history.length >= 2` and not solo |
| `series` | `Points through the series` | `state.history.length >= 2`; or after the **first** game of a series of a set length (`best_of >= 2`) |

Order `game`, `games`, `series`.

**Which one opens** (changed in 1.6.0): in a series of a set number of games, once `history.length >= floor(best_of / 2)`, the `series` view; otherwise the first available. A view picked by hand holds **for that game's results only** (keyed by `` `${id}|${history.length}` ``); the next results choose again. (At 1.4.0 a picked view was kept for the session.)

With more than one view a toggle precedes the title: a `2.8rem` circle (`border: 0.2rem solid var(--ink); background: var(--paper); color: var(--ink)`) with glyph `arrow.left.arrow.right` (14); pressed `scale(0.9)`; `aria-label` `` `Show ${next title in lower case}` ``; a tap steps to the next view, wrapping (app.js:5125-5130). With fewer than 2 points in the current view there is no graph at all.

**Points** (`chartPoints`):

| View | Points (`scores[]` per player, `label` for the read-out) | Axis labels (start / middle / end) |
|---|---|---|
| `game` | one per `timeline` entry: `label` = `Reveal` if `final`, `Start` for the first, else `` `Turn ${turn}` `` | `Start` / `` `${turns} turn${turns === 1 ? "" : "s"}` `` (`turns` = the last non-final entry's `turn`, or 0) / `Reveal` |
| `games` | one per game in `history`: that game's `scores`, `` `Game ${i + 1}` `` | `Game 1` / (empty) / `` `Game ${count}` `` |
| `series` | a `Start` point of all zeros, then the running totals after each game, `` `After game ${i + 1}` `` | `Start` / (empty) / `` `Game ${count}` `` |

**Coordinates** — an SVG `viewBox="0 0 300 160"` scaled to the plot's width (height follows, 300:160). `CHART = {w: 300, h: 160, left: 24, right: 84, top: 12, bottom: 22}` → plot area x ∈ [24, 216], y ∈ [12, 138].

```
lo = min(0, every score in the view)      hi = max(every score);  if hi − lo < 6: hi = lo + 6
x(i) = 24 + (n > 1 ? i / (n − 1) : 0.5) × 192
y(v) = 12 + (1 − (v − lo) / (hi − lo)) × 126              // lower scores are lower on the graph
```

**Grid and ticks**: candidates in order `[hi, lo, 0 (only if lo < 0), round((hi + lo) / 2)]`; each is kept only if it is at least 14 units (in y) from every tick already kept. Each kept tick: a line from x = 24 to 216 (`stroke: var(--gray); stroke-width: 1; opacity: 0.3`; the zero line `stroke-dasharray: 3 3; opacity: 0.6`) and its value at x = 18, right-aligned, vertically centered, `font-size: 10` (SVG units), `fill: var(--gray)`.

**Axis labels**: at y = 154; start at x = 24 left-aligned, middle at x = 120 centered, end at x = 216 right-aligned; same text style.

**Lines**: featured players (`evalFeatured`) = everyone at tables of ≤ 4; at bigger tables only the viewer's seat and the last game's winner. Draw order: non-featured first, then featured, the viewer's own line last (on top). Paths are straight segments through `(x(i), y(score))`, coordinates to 1 decimal, round joins and caps.

| Line | Style |
|---|---|
| Non-featured | `stroke: var(--gray); stroke-width: 1.5; opacity: 0.35` |
| Featured, casing | `stroke: var(--s{seat}t); stroke-width: 5` (the seat's dark tone, so yellow still reads) |
| Featured, line | `stroke: var(--s{seat}); stroke-width: 2.6` |
| Featured, end dot | circle `r = 4` at the last point, `fill: var(--s{seat}); stroke: var(--s{seat}t); stroke-width: 2` |

`seat = p % 8`.

**End tags** (one per featured player, to the right of the plot): sorted by end-point y; pushed down so consecutive tags are ≥ 19 units apart; if the lowest then passes y = 138, all are shifted up by the overflow; then a bottom-up pass restores the 19 gap. With `endX = 216`, `point` = the line's true end y and `at` = the tag's y:

| Part | Spec |
|---|---|
| Arrow | triangle with its tip at `(endX + 4.5, point)` and base from `(endX + 11, mid − 4)` to `(endX + 11, mid + 4)`, `mid = clamp(point, at − 4, at + 4)`; `fill: var(--s{seat})` — it keeps pointing at its own line however far the tag moved |
| Tag | positioned at `left = (endX + 10) / 300` of the plot width, `top = at / 160` of its height, vertically centered on that point; `height: 1.7rem; padding: 0 0.6rem; border-radius: 0.6rem; background: var(--s{seat}); color: var(--s{seat}on); font-size: 1.15rem; line-height: 1; white-space: nowrap; gap: 0.3rem; box-shadow: 0.1rem 0.1rem 0 var(--shadow)` |
| Text | `` `${short} ` `` + bold final value (`font: 700 1.15rem/1 var(--round)`); `short` = `You` for your own line (players only), else the name; longer than 7 characters → first 6 + `…` |

Note the tags are sized in rem while the plot is in SVG units: when `fitSummary` narrows the plot the tags keep their size.

**Read-out (hover / scrub)** (`evalHover`): any pointer move or press over the figure selects the point `i` whose `x(i)` is nearest the pointer's x (converted to SVG units). A dashed vertical crosshair (`stroke: var(--gray); stroke-width: 1; stroke-dasharray: 3 3; opacity: 0.5`) is drawn at `x(i)` from y = 12 to 138, and a tip box shows:

- first line: the point's `label` (bold);
- one row per featured player, sorted by value ascending: a `0.9rem` dot in the seat color, the name (`You` for yourself), and the value right-aligned in bold `var(--round)`.

Tip box: `position: absolute; top: 0.2rem; padding: 0.6rem 0.9rem; border: 0.2rem solid var(--gray); border-radius: 1rem; background: var(--paper); color: var(--black); font-size: 1.2rem; white-space: nowrap; box-shadow: 0.2rem 0.2rem 0 var(--shadow)`; rows `display: flex; align-items: center; gap: 0.5rem`. Horizontal position (px within the plot, `px` = the crosshair's x): if `px` is in the left half, `left = px + 8`; else `left = px − 8 − tipWidth`; then clamped to `[0, plotWidth − tipWidth]`. Hidden (with the crosshair) when the pointer leaves the figure or is cancelled. **Touch** (board.js:736-757): one finger on the plot reads out from where it lands and follows it sideways *or* vertically, and nothing scrolls meanwhile (the touch itself is followed, as Safari would otherwise take the slide for a scroll); lifting it, or a cancel, hides the read-out. Two fingers do nothing.

The SVG's `aria-label`: `` `${title}. ${summary}` `` where `summary` joins, with `; `, each featured player's `` `${You|name}: ${all their values joined with ", "}` ``.

### 10.7 Fitting short screens (`fitSummary`, board.js:3651-3676)

Each time the results are drawn, and on resize: clear the plot's `max-width`; if the results are taller than their box by `over` px, set the plot's `max-width = max(width × 0.5, width − (over + 2) × (width / height))` px (the graph narrows, keeping its shape, exactly enough for everything to fit) and scroll the results to the top. Only if it would have to shrink below half its width does the panel scroll instead. The plot stays centered. Measured on laid-out sizes, not on screen (the results are still springing in from half size as they are fitted). Also marks each sayings row and faces strip `at-end` when it has nothing left to scroll.

### 10.8 Modals (`renderModal`, board.js:3689-3727; style.css:5393-5451, 5489-5499, 12133-12144)

Shade: `position: fixed; inset: 0; z-index: 100; background: var(--scrim); backdrop-filter: blur(3px); display: flex; align-items: center; justify-content: center; padding: 1.6rem; animation: fade 0.2s both`. Card: `.modal.panel.c-p4` — `width: 100%; max-width: 37rem; box-shadow: 0.4rem 0.4rem 0 var(--shadow); animation: pop 0.4s var(--spring)`; heading `font: 700 2.2rem/1.2 var(--text)`. Redrawn only when its signature changes; removed when neither condition holds.

**Beggars rank guess** — when `g.legal.guess` (signature `` `guess${g.guess_target}|${guessSave}` ``); `aria-label="Beggars rank guess"`. **Since 1.7.0 a guess has to be made: there is no ✕ and no passing**, and the rank can be saved.

| Part | Content |
|---|---|
| Heading | `Beggars Will be Choosers` |
| Text | `` `Guess the hidden card in row ${floor(target / 3) + 1}, column ${(target % 3) + 1}.` `` |
| Ranks | 13 sticker letters `A 2 3 4 5 6 7 8 9 10 J Q K` in a 5-column grid (`gap: 0.6rem; margin: 1.2rem 0`; rows of 5, 5, 3); each `min-height: 5.6rem; font: 700 3.8rem/1 var(--round); --sw: 0.7rem; --fill: var(--c); --stroke: var(--paper)`, idle drift (seed `rank:${i}`); hover `scale(1.12) rotate(-3deg)`, pressed `scale(0.88)`; `aria-label` `` `Guess ${label}` `` → `guess` with `rank: 1..13` and `save` (app.js:5417-5421) |
| Save switch | `btn c-p4`, full width, `margin-top: 0.4rem; font-size: 1.5rem`, `role="switch"`: tilted `checkmark.circle.fill` 24, `Save choice and don't show again`, and a value pill `On` / `Off` (`background: var(--c); color: var(--paper)`, at `opacity: 0.45` when off). A tap flips it (haptic `snap`) and redraws the card, which pops again |
| Note under it | off `Just for this game.`; on `The rank you pick now is guessed for you for the rest of this game.` — `margin: 0.6rem 0 0; font: 600 1.3rem/1.3 var(--text); text-align: center; opacity: 0.85` |

The switch goes back to off once a guess has been taken by the server; a guess refused leaves it as it was.

**Fantastic 4** (called 4 of a Kind until 1.7.0) — when `g.legal.keep_layout` (signature includes `g.legal.arrange`); `aria-label="Arrange four of a kind"`:

| Part | Content |
|---|---|
| Heading | `Fantastic 4` |
| Text | `Choose two columns for the four matching cards, or keep your layout. Hidden cards stay hidden.` |
| Choices | three `btn c-p4` in a one-column grid (`gap: 0.6rem; margin: 1.2rem 0`; each `min-height: 4.8rem; border-radius: 1.6rem; font: 700 2rem/1 var(--text); padding: 0.4rem`): `Columns 1 + 2`, `Columns 1 + 3`, `Columns 2 + 3`; each disabled unless its pair is in `g.legal.arrange` → `arrange` with `columns: [a, b]` (0-based) |
| Keep | `btn small c-fw`, full width: `Keep layout` → `arrange` with `columns: null` (app.js:5422-5428) |

No other modal is rendered by the table itself (the rules sheet, table menu, stats, void offer and pass card are Appendices C2 and D1).

---

## 11. Opponent cycling and the slide

### 11.1 Triggers (gesture detection is C2)

| Trigger | Effect |
|---|---|
| Tap the cycle button (player) | `cycleOpponent(1)` |
| Tap the cycle button (spectator) | `watchNextSeat()`: the next seat's hand comes to the bottom and the one that was there goes up top (`viewedOpponent = previous viewer`); the table remounts (no slide, no pops); then `spinCycle(1)` (app.js:2703-2711; board.js:4577-4581) |
| Horizontal drag / trackpad scroll on the opponent's side | the slide follows the finger (`beginSlide` + `setSlide`), then `settleSlide(commit)` |
| Tap a tappable turn tooltip | `goToOpponent(player)` |
| The turn changes | the shown opponent resets (§3.5) — hand pops, no slide |

### 11.2 Slide model (board.js:201-290; style.css:2589-2613)

The opponent's whole side (rules bar, hand, score tag, avatar, turn slot, streak) moves as one page; **the cycle button and its arc name stay put**.

`beginSlide(direction)` (`direction = +1`: to the next opponent, content travels left; `−1`: previous, content travels right). Returns nothing if cycling is not possible or under reduced motion.

1. Any slide in progress is ended first (§11.3).
2. A **ghost**: a visual copy of the opponent's side exactly as it is now, at rest (no card mid-flight, pressed, popping or highlighted; all per-card spring offsets removed), not interactive, hidden from accessibility, with its cycle button invisible. It is layered **under** the live table, so the live cycle button stays on top of both sides.
3. `width` = the board's width in px.
4. The live side is switched to the new opponent immediately and quietly (`showOpponent(to)`: content swaps, no pops, no score roll — the tag's player changed); color transitions on the tags are disabled while sliding.
5. `setSlide(slide, 0)`.

`setSlide(slide, x)` — `x` = how far the side being left has travelled:

```
x      = direction > 0 ? clamp(x, −width, 0) : clamp(x, 0, width)
gone   = |x| / width                                   // 0 at rest … 1 fully gone
ghost (outgoing):   translateX = x                      opacity = 1 − gone²          blur = gone × 4 px
live  (incoming):   translateX = x + direction × width  opacity = 1 − (1 − gone)²    blur = (1 − gone) × 4 px
```
`SLIDE_BLUR = 4` px. Opacity is written to 3 decimals, blur to 2. The incoming side starts exactly one board-width away on the side the content is travelling from, fully transparent and blurred 4 px; the two cross over as a pair. On the live side the offset/opacity/blur apply to the hand column, to every child of the score column except the streak/cycle row, and to the streak — not to the cycle button.

`settleSlide(slide, commit)`:

```
from = slide.x          to = commit ? −direction × width : 0
duration = 170 + 250 × (|to − from| / width)   ms        // 170 ms … 420 ms
each frame: t = clamp((now − start) / duration, 0, 1);  setSlide(from + (to − from) × (1 − (1 − t)³))   // ease-out cubic
at t = 1: endSlide
```

`endSlide(slide)`: stop; if the slide was **not** committed and the live side is still showing the destination, switch it back to the original opponent (quietly); remove the offsets and the ghost; tag color transitions resume.

`cycleOpponent(direction)` = `beginSlide` + `settleSlide(commit: true)` from `x = 0` → a full-width slide of 420 ms, plus `spinCycle`.

### 11.3 Interruption rules

- Starting any new slide while one runs ends the old one instantly: a committed one snaps to its destination; an uncommitted (finger-following) one snaps back to its origin opponent. The new slide starts from the resulting resting state.
- A table remount cancels the slide's frame loop and forgets it (board.js:702-703).
- If the live side leaves the document mid-settle, the settle completes immediately.
- Under reduced motion there is no slide at all: the opponent changes in place (§3.5).

### 11.4 Cycle arrows and the arc name

`spinCycle(direction)` (board.js:192-199): the arrows icon rotates `0deg → direction × 360deg` over `620 ms`, `cubic-bezier(0.3, 1.25, 0.5, 1)` (slight overshoot), not held afterwards. Not under reduced motion. Played on: button tap, a committed swipe/scroll, and `goToOpponent` jumps (direction +1).

**Arc name** (`layoutCycleName`, `stackCycleName`; board.js:295-362, 1932-1939; style.css:2541-2572). The name of the player the button leads to is set on up to two concentric arcs under the arrows, inside a `12rem × 12rem` square centered on the button; coordinates below are a `0 0 120 120` space (1 unit = 0.1rem), center (60, 60).

| Item | Value |
|---|---|
| Arcs (`CYCLE_ARCS`) | radii `40` (first line) and `54` (second, outer line). Each is the **lower** semicircle from `(60 − r, 60)` through `(60, 60 + r)` to `(60 + r, 60)` |
| Text direction | left to right along the bottom; baseline on the arc, glyph tops toward the center (the text "smiles") |
| Alignment | each line centered on the arc's lowest point |
| Max line length (`CYCLE_SWEEP`) | `135°` of its arc = `r × 135π/180`: `94.25` units on the first arc, `127.23` on the second (measured advance width including letter spacing) |
| Type | `font: 800 12px var(--text)` (12 units), `letter-spacing: 0.16em`, `fill: var(--c2)`, `stroke: var(--c)`, `stroke-width: 3.2` units, round joins, stroke painted behind the fill |
| Shadow | `drop-shadow(0.15rem 0.15rem 0 var(--shadow))` on the whole name |
| Stacking | every letter is drawn as its own sticker at the position the whole line gave it, painted **right to left so the leftmost letter is on top** (each letter's outline overlaps the one to its right) |

Line breaking (`fits(text, r)` = measured width ≤ `r × CYCLE_SWEEP`; characters are Unicode code points):

1. If the whole name fits the first arc: one line, second empty.
2. Otherwise `cut = length − 1`; while `cut > 1` and `first cut characters + "-"` does not fit the first arc, `cut −= 1`.
3. `space` = index of the last space within the first `cut + 1` characters. If `space > 0` and the text before that space fits the first arc: line 1 = that text, and the rest starts after the space. Otherwise line 1 = first `cut` characters + `-` (hyphen-minus).
4. Line 2 = the rest. If it does not fit the second arc: drop characters from its end until `trimmedRest + "…"` fits (at least one character is kept); line 2 = that with the `…`.

### 11.5 Cycle button glide (`glideCycle`, board.js:266-279)

The button sits under the opponent's score tag, which is one line taller for a long name. When a redraw moves the button vertically by ≥ 0.5 px (and it was already showing before the redraw), it animates from its old position to the new one: `translate: 0 <oldTop − newTop>px → 0 0` over `450 ms`, `cubic-bezier(0.34, 1.4, 0.64, 1)`. Any glide in progress is cancelled first. Not under reduced motion.

---

## 12. Mounting and patching

### 12.1 Mount (`mountBoard`, board.js:627-761)

The table is (re)built from scratch when: there is no table, it has left the document, or the key `` `${state.id}:${state.viewer}` `` changed. Consequences an implementation must preserve:

| On mount | Detail |
|---|---|
| Structure | §1.1, with every slot face down and empty of content until the first sync |
| "Mine" color | `data-seat = viewer % 8` (§0.2) |
| Reset | all patch signatures; the previous view (`board.view = null`, so the next sync is `fresh`); selection, drag, pending drop, primed flips, held guess card, guess-seen marker, queued flip, staged move, carried card; emote tray closed; results shown (not set aside); any slide cancelled |
| **Not** reset | the shown opponent and its turn key (§3.5), a graph view picked by hand (§10.6), the results-emote tab state, the result-title clock, the results-delay key, `sawPlay`, the guess card's save switch, the last burn seen (§4.11) |
| Also | every emote's picture starts to be made ready (§9.1); the friends panel is drawn and refreshed (§16.1) |
| Effect | the first sync after a mount is `fresh`: **no flights, flips or pops** — unless the phase is `setup`, in which case the deal plays (§4.8) |

Because the key includes the viewer, the table remounts whenever the viewer's seat changes: a spectator turning the table (§11.1) and every pass-and-play hand-over (§8.4). A remount during `setup` replays the deal.

### 12.2 `indexSlots(opponent)` (board.js:762-773)

Rebuilds the key → slot map. The six top-hand slots are re-keyed to the current opponent's seat (`[opponent, i]`); the slot views themselves persist across opponent changes — only their identity and content change. `slotFor(ref)` looks a slot up by `refKey`.

### 12.3 Render pipeline (`renderBoard`, board.js:1050-1081)

Runs on every accepted snapshot (snapshots older than the current `version` for the same table are ignored, app.js:3559), on opponent changes, and on preference changes. In order:

1. No game → nothing. Mount if needed (§12.1). Mark the page in-game (§0.1).
2. Drop anything half-done that belongs to an older table state: a staged move or controller carry whose recorded `version` ≠ `state.version`, or when `status !== "playing"` (cards return without repainting; C2).
3. `tellTableDeck()`: if the table's copy of your card designs differs from your own, send them once (H).
4. If the top discard was burned since the last render of this table, start its fire (§4.11).
5. `view = boardView()`; `syncCards(previousView, view)` (§4.7); remember `view`.
6. `renderTags()` — streak, then per side: watcher badge, colors, turn label, avatar, score (+ roll), odds, rules bar; then the cycle button and name, the pile label, the cycle glide (§5, §7); then the move clock and the out-of-time toast (§5.9).
7. `renderChrome()` — callout; queue badge; action bar (drawn once) and its enabled states and pulse; then `renderSummary()`, `renderEmotes()` (after the results, because tiles host the reactions), the first-puzzle tooltip (§15.3), `renderModal()`, the Tutorial's coach (G).
8. `renderRace()` (§15.4), `renderDraft()` (G).
9. `paintSelection()` (C2): selection, highlights, side-action visibility.
10. `drainFlip()` (C2): send a flip that was queued behind another move.
11. `settlePrimed()`, `reportGuess()` (§4.9).

Between snapshots, timers redraw only their own part: the move clock every 250 ms, a race's clock every 200 ms, the friends panel at most every 20 s.

### 12.4 Diffing (`patch`, board.js:776-781) — what must not re-animate

Each region has a signature string; its content is replaced **only when the signature changes**. Replacing content recreates the views in it, so CSS entrance animations inside would replay — the web compensates where that matters. The contract for iOS:

| Region | Redrawn only when | Must not happen on an unrelated redraw |
|---|---|---|
| Card slots | per slot, its `key` or the design it wears changes (§3.3); its marks (lock, eye, dashes) come and go on their own | no flip/flight/pop for unchanged slots; in-progress flights continue when nothing changed (§4.7 step 2) |
| Score (`score-{side}`) | player, name label, shown score or spectator flag changes | no digit roll unless the same player's content changed; idle drift of each digit continues (seeded by place) |
| Odds (`odds-{side}`) | player or odds text changes | — |
| Watcher badge | count changes | — |
| Avatar | avatar id changes | idle drift continues |
| Rules bar text | `count`, `delta`, or the previewed total changes | — |
| Rules bar stickers | color or the sticker set changes | drift continues (seed per rule) |
| Turn label | class toggles drive the fade; text changes only when a label is appearing | wording must not change while fading out |
| Cycle icon | never (static) | — |
| Cycle name | the next player's name changes | re-layout only then |
| Streak | count changes | bump only on an increase |
| Callout | text, side, hint or difficulty changes | pop only then; position changes glide (0.45 s) |
| Queue badge | queue status or mode changes | — |
| Action bar | the table starts or stops being timed; otherwise only enabled/pulse states update | the standing clock's digits are redrawn only when the number changes |
| Move clock | the whole second changes | the label keeps flashing in step |
| Friends panel | any friend's status, name, avatar or order changes | its scroll position |
| Side actions | hidden ↔ shown | a button pops only when it becomes shown |
| Emote bubbles | any player's emote sequence, the spectator set, the shown opponent, results up/down, or viewer changes | a bubble resumes at its age (§9.1), never restarts |
| Emote tray | open state, mute, status, or the emote-bar prefs change | no second pop; both strips keep their scroll (§9.5) |
| Results | signature in §10.1 | entrance, scrim and letters resume via `--t` (§10.3); the emote tray under it keeps its room |
| Modal | guess target, its save switch, or the arrange options change | no re-pop for the same question |

All idle-drifting stickers run against one shared clock and a seed derived from what the sticker is, so redrawing the same sticker continues its drift (ui.js:26-52; Appendix B).

---

## 13. Porting notes (DOM/CSS-dependent behavior, stated as observable behavior)

1. **Poses are read from the screen.** Flights start/end at `poseOf` = the card's current on-screen center, in-plane angle (`static tilt + lean`) and scale (§4.3). iOS needs each slot's resting frame in table coordinates plus its live spring offsets; a flyer lives in a layer above the table (z 80: over lifted cards at 60, under the results scrim at 85; under the shade while a Tutorial or a Rule Draft dims the table).
2. **One transform stack per card** (§2.6): outer = translate → rotate(tilt + lean) → scale; inner = perspective(60rem) → rotateX(rx) → rotateY(ry + face). The shadow uses the same translate/rotate/scale (×0.97) but never the 3D part. The selection outline and drop-target outline follow the outer transform too.
3. **Resting values come from "the stylesheet", moving values from springs.** A spring that reaches its rest value is discarded (§4.2 `settle`). The `face` rest value flips between 0 and 180 with `is-face`; `flipSlot` toggles `is-face` *before* the turn starts and pins `face` at the starting angle so nothing snaps.
4. **Web Animations API timing**: for flights, score rolls, the cycle spin and the cycle glide the easing curve is applied to the **overall** progress and keyframes are then interpolated **linearly** between offsets (§4.5, §5.3). CSS `@keyframes` animations (tear, emote, spectator bubbles, result letters, pop, bump) apply their easing **per keyframe segment**; default `ease` = `cubic-bezier(0.25, 0.1, 0.25, 1)`.
5. **`fill` modes**: flights `both` (flyer sits at its start pose during its delay — visible in the deal stagger and the 60 ms second flight); new score digits `backwards` only (they return to their natural rendering at the end); tear `backwards`; emote/spectator/summary/scrim/title-pop `both`.
6. **Negative animation delays** are how the web resumes an animation mid-way after a redraw (emote age, `--t` on results). On iOS, drive these from a stored start time instead of restarting on view updates.
7. **`isConnected` guards**: delayed work (a staggered flip, the deal's next-frame start, a flight's landing pop, the results-delay timer, a slide's frame) checks that its view still exists and does nothing if the table was remounted meanwhile. Model as cancellation on remount.
8. **The slide's ghost** is a snapshot of the outgoing side (§11.2). A rendered snapshot image is sufficient: it is inert and never updates.
9. **Layout-dependent motion**: the callout's `turn` anchor uses resting layout positions (not transformed positions) so it is stable mid-slide (§8.2); the deal waits one frame for layout (§4.8); the cycle glide compares the button's position before and after a redraw (§11.5); the score roll places the old digits at their previous on-screen box (§5.3).
10. **Hover-only behavior** (not applicable to touch): card tilt under the pointer (`rx`/`ry`, C2), `.act` hover lift, `.icon-btn` / `.close-btn` / `.rank-sticker` / emote button hover scales, chart read-out on hover. The sheen (§2.6) is still reachable on touch through `lean` (drags, pops, flips).
11. **Text measurement**: the arc name's line breaking depends on measured advance widths in Seurat at 12 units with 0.16em tracking (§11.4); the score tag grows when the name wraps (§1.4); the callout clamps use its measured width (§8.2); `fitSummary` uses measured heights (§10.7).
12. **Blend and filter effects**: the `Up next` label is black multiplied onto the frame at 45% (§1.4); a sticker's rough edge is baked into its outline, and letters use rough cuts of their fonts (Appendix B; the displacement filter of 1.4.0 is gone); a card face blends its edge layer (overlay) and its grain (color burn, overlay) with the card (§2.3); dims use a 3 px backdrop blur; the slide blurs up to 4 px; rolling digits blur up to 0.3rem; shadows blur `0.12rem + lift × 0.4rem`.
13. **Phone vs wide breakpoints are CSS media queries on width alone**: wide table layout at `min-width: 760px` (§0.1); spectator bubbles change at 700 px (§9.4) and again where the action bar shows; the friends panel at `min-width: 900px` and landscape (§16.1).
14. **Random values**: each flip and pop draws a fresh uniform random lean impulse (§4.4, §4.6); they are not seeded.
15. **Cutting a card away.** The burn (§4.11) needs the card's real face as a texture and a per-pixel (or per-cell) threshold; the grid, curve and thresholds are exact, the random field is not reproducible and need not be.
16. **Haptics tied to rendering** (pattern values are web vibration ms; choose iOS equivalents in the main doc): `turn` when a turn comes to you (§5.2), deal flurry (§4.8), `win`/`lose`/`tie` once per result (§10.3), and in a Puzzle Rush a tick per second of the countdown and more (§15.4). `flip`/`grab`/`snap`/`drop` are C2.

---

## 15. Puzzle and race tables as drawn

A puzzle is played at an ordinary table: same mount, cards, tags and animations. `state.puzzle` is set, and the seats are you (0) and PuzzleBot (1). What the puzzles are, how they are judged, the result panels, levels and the waiting are Appendix F. This section is what *differs on the table*.

### 15.1 Daily Puzzle

| Part | Difference |
|---|---|
| Turn labels | between their turns both tags read `` `${n} left` ``: the moves each side still has (§5.2) |
| Opponent | `PuzzleBot`, whose name takes two lines on its tag: `Puzzle` / `Bot` (§1.4) |
| Move clock, streak | none |
| Results | Appendix F |

### 15.2 Rule Puzzle: the prompt with its rule and difficulty (board.js:1970-2061, 2140-2160; style.css:3462-3600)

While it is your move at a Rule Puzzle (`puzzle.kind === "move"`, playing, not a spectator), your own prompt (§8.1) is drawn as a two-line callout:

- Second line (`.callout-hint`): `` `Hint: only "${rule name}" is in play` ``, the name from the rules catalogue for `puzzle.rule`; `font-size: 1.2rem; line-height: 1.25`. The callout becomes a column, `gap: 0`, centered.
- With a difficulty (`puzzle.difficulty`; a Puzzle Rush's puzzles have none), the first line is prefixed: `` `${difficulty} • ${prompt}` `` (U+2022 with a space each side), with the names `Easy`, `Medium`, `Hard`, `Expert`, `Impossible`, and the callout (`.graded`) takes the difficulty's color instead of yours, inside a `0.25rem` white ring that runs on round the tip:

| Difficulty | Background | Text |
|---|---|---|
| `easy` | `--p1` (inside the table: your seat's blue) | `#fff` |
| `medium` | `--p8` | `#fff` |
| `hard` | `--p3` | `#3d2e08` (`#fff` on Focus) |
| `expert` | `--p5` | `#fff` |
| `impossible` | `--p4` | `#fff` |

The hint is in the text color at 82% (on an ungraded callout: `color-mix(in srgb, var(--c) 30%, #fff)`). The tip of a graded callout is a colored triangle 2rem wide at the box's edge and 1rem tall, its two sides ringed in white at the ring's width and its point rounded by it; there is no white line between box and tip. The ring is `#fff` on every theme.

**With tooltips off** this prompt still shows for its first `5000` ms from when the puzzle is dealt (`PUZZLE_TIP_MS`), then fades away over `320` ms, shrinking toward its foot (`tip-out 0.32s ease-in forwards`, `transform-origin: 50% 100%`, `to { opacity: 0; transform: translate(-50%, -50%) scale(0.5) }`), and stays gone as any prompt does with that setting. Keyed by `` `${id}|${puzzle.count}` ``, so each new puzzle shows it again.

The same names in a pill (`difficultyPill`, `.pz-diff`) are used on results and sheets (F).

### 15.3 The first-puzzle tooltip (`renderPuzzleTip`, board.js:4728-4779; style.css:10924-10952)

At a puzzle's table (not a race), while it is being played, with tooltips on, no sheet open, and the how-to not yet read on this device (`localStorage` `golf-puzzle-help-seen`, or `golf-rule-puzzle-help-seen` for a Rule Puzzle): a callout beside the gear, `New to puzzles? Tap here to read how to play`.

`position: fixed`, its left edge 12 px right of the gear's right edge, vertically centered on the gear; `z-index: 60; max-width: min(24rem, calc(100vw - 10rem)); white-space: normal; text-align: left; font: 700 1.4rem/1.3 var(--text)`, `c-p1` colors (it is outside the board, so Original's blue whatever your seat), with a `0.7rem` triangle on its left edge pointing at the gear; `pop 0.35s var(--spring)`. A tap opens the how-to (F) and it is not shown again; finishing a puzzle also ends it.

### 15.4 Puzzle Rush (`renderRace`, `tickRace`, `playRacePoints`; board.js:2863-3183; style.css:11529-11927)

Nobody sits across a race, so **the opponent's side is put away** (hidden, keeping its room, so the rest of the table stands where it always does) and the race stands there: `state.puzzle.race = {id, status: "gathering"|"countdown"|"running"|"over", players[], duration, starts_in, remaining, place, …}` (F).

| Part | Drawn |
|---|---|
| Title bar | exactly over the opponent's rules bar, same width, frame `0 0 2.4rem 2.4rem`, running up under the notch, in dark blue (`c-s5`): tilted `flag.pattern.checkered` (26) and `Puzzle Rush` (`font: 700 2rem/1 var(--text)`, `gap: 0.8rem`), centered; panel `padding: 0.8rem 1.4rem`, no minimum height |
| Clock tag | exactly over the opponent's score tag, `c-s5`, with the 2.6rem chin: the seconds left as score digits (§1.4, tabular figures) over `seconds` (`second` at 1) at `1.5rem`; panel `padding: 1.2rem 0.2rem 1rem`; the chin reads `Time left`, or `Time's up` when over, always shown in white |
| Last 10 seconds | number and word turn `--p2` (dark themes: `--p2b` fill in a `--p2` edge); the number beats (`race-low 1s ease-in-out infinite`, `50% { scale: 1.12 }`) and the chin flashes like the move clock |
| Standings | in the middle of the room under them (`.race-panel`: `inset: 0 0.8rem 0.4rem; padding-top: calc(env(safe-area-inset-top) + 10.8rem); z-index: 2`; wide: the 42.4rem the table spans). Each player floats, no box: avatar over name over points, colored by seat, leader first, wrapping, `gap: 0.8rem 0.6rem`. One who left is at `opacity: 0.5`. Your name carries the star |
| Two players | half the width each: avatar 40, name `2.2rem`, points `7.2rem` (`pts` `2.4rem`) |
| Three | avatar 22, name `1.45rem`, points `3.8rem` (`pts` `1.5rem`), three to a row; four or five: points `3.2rem`, the rest on a second centered row |
| A change | a score that moves pops (`scale 1 → 1.3 → 1`, 520 ms, spring); a player passed slides to their new place (560 ms, `cubic-bezier(0.22, 1, 0.36, 1)`); tabs.js:2402-2460 |

**Before the start** (`gathering`, `countdown`): every card face down (§3.2); piles and your hand take no taps; your score tag, the callout and the action bar are hidden. Where the players will be: gathering, `Waiting for another player…` over `The race starts 5 seconds after someone joins`; countdown, `Race starts in` over the number (`9rem` digits; each new second drops from `scale: 1.35` over 320 ms with a light tick) over `vs` and each rival's avatar (20) and name in their color. When it starts the countdown grows and goes (`scale 1 → 1.5`, fading, 380 ms, ease-in), the players pop in where it was (`0.6 → 1`, 480 ms after 200 ms, `cubic-bezier(0.34, 1.5, 0.64, 1)`), the `win` haptic plays, and the cards turn over.

**After each puzzle**: a card in the open between race and piles (`top: 39.5%`, centered): `` `+${points}` `` in `5rem` sticker digits over `Best move!`, `Top 3 move` or `Missed`, in `c-p4` (or `c-p2` for nothing), for `650` ms: in from half size, held, out (`race-flash 0.65s cubic-bezier(0.34, 1.5, 0.64, 1)`). The next puzzle is asked for at 650 ms.

**The points fly in.** If anything was earned (and motion is not reduced), your shown score is held back; 380 ms in, the card flies to your points over 460 ms: a wind-up (8-10% back, `scale: 1.1`, ±5°, to 26%), then away, shrinking to 0.16 and fading at the end. As it lands your score takes them, with the `snap` haptic, `5 + 2 × points` sparks, and a 0.6rem hop of your avatar; if that puts you first, 300 ms later a ring (7rem, `0.5rem solid var(--p3)`) opens round you over 620 ms with 12 sparks and the `win` haptic. Exact keyframes: board.js:3077-3151, 3247-3265.

Each clock is kept on this device's own timer from `starts_in` / `remaining`, corrected only when a snapshot disagrees by more than 700 ms; when either runs out the client asks the server how things stand, at most every 700 ms.

Spectators of a race see the same table but never ask for the next puzzle.

---

## 16. What stands beside and over the table

### 16.1 Friends beside the table (`boardFriendsHtml`, board.js:563-626; style.css:9289-9388; added 1.6.0)

A slim list of your friends to the right of the table, mirroring the action bar. Only at `min-width: 900px` **and** landscape or square (`min-aspect-ratio: 1/1`): an iPad in landscape shows it. Nobody else owns this panel.

| Item | Value |
|---|---|
| Shown | signed in, at least one friend, not in the Tutorial. Otherwise no panel at all |
| Place | `left: calc(100% - (62rem - 42.4rem) / 2 + 3.6rem)` of the board (3.6rem clear of what is on the table, as the bar is), vertically centered; `width: min(19.6rem, (100vw - 42.4rem) / 2 - 3.6rem - 1.2rem)`; **as tall as the action bar**, kept in step with it; longer lists scroll inside, no scrollbar |
| Box | `.boxed c-fw`: `border: 0.4rem solid var(--fw); border-radius: 2rem; background: var(--fw3); padding: 1.7rem 1rem 1rem 0.8rem; box-shadow: 0.3rem 0.3rem 0 var(--shadow)`, with the label `Friends` set on its top edge at `left: 1.2rem` (outlined text, B) |
| Rows | in the server's order (in a game, online, the rest), `gap: 0.5rem`, `min-height: 2.9rem`: avatar (19) in a 3.2rem column, name (`700 1.45rem/1.2`, ellipsis), mark in a 3.6rem column |
| Mark | a dot, `circle.fill` 12: **orange** (`--fill: var(--s4b); --stroke: var(--s4)`) for `in_game` or `puzzle`; **green** (`--fill: var(--fw); --stroke: var(--paper)`) for `online`; none otherwise, with the avatar greyed (40% of its chroma, mixed 75/25 into the panel) and the name at 55% |
| `aria-label` of a row | `` `${name}, in a game` `` / `solving the puzzle` / `online` / `offline` |
| Touch | nothing: rows are not buttons |
| Data | `homeData.friends` (`GET /api/friends`, H), asked for on mounting and then every 20 s while the table is on screen, visible and the layout shows the panel. A failed ask changes nothing |

### 16.2 Layers owned elsewhere

| Layer | What the table must do | Owner |
|---|---|---|
| Rule Draft overlay (`rgb(0 0 0 / 0.6)` over the whole table while `draft` is not done) | hide the callout; fly cards under the shade (§4.5) | G |
| Tutorial coach (the same shade with holes cut for the lesson) | hide the callout; fly cards under the shade; hold the results for its offer (§10.1) | G |
| Table menu, rules sheet, stats sheet, void offer | — | C2 |
| Pass-and-play hand-over | §8.4 | D1 |

---

## 17. Changes since 1.4.0 (`2b39bc0` → `4b87c8f`)

The patch given is the first one numbered after the commit; a change could reach players a little sooner, under the number before. (1.6.1 was never released: it became 1.7.0.) Rule Draft is in the code but not released (`RELEASED = False`, rule_draft.py:21): only a debug server has it.

**Added**

- Pool theme at the table: colors and scrim 1.5.0 `5d84b16`; the caustics drifting over everything 1.5.2 `69057b2` (§0.2)
- Settings > Reduce motion counts as reduced motion everywhere (§0.3, §4.10) — 1.5.0, `7d97e0a`
- Custom card designs drawn at the table, and whose design each card wears (§2.9) — 1.5.0 `5d84b16`, `96f7b69` (the Ripped design); the piles in the looker's own designs 1.5.4 `7b45096`; geese 1.6.0 `31e4301`; raccoons and bucks 1.6.0 `1c4947d`; puzzle card and golf club 1.7.0 `79d1087`, `5212f91`, `4fb6b71`
- A picture design's shadow stays down-right through a flight (`--fly`, §2.9, §4.5) — 1.6.0, `31e4301`
- 6 and 9 underlined (§2.3) — 1.6.0, `31e4301`
- Locked, peeked and burned cards (§2.10) — 1.7.0, `79d1087`
- A burned card burns away, in a hand and on the discard pile (§4.11) — 1.7.0, `79d1087`, `5212f91`
- Nine rule icons, the V-Color variants, four effect patterns, half of J-J / Q-Q for Rule Draft (§6.1-6.5) — 1.7.0, `79d1087`; the halves `af9c190`
- Prompts for Socialism, peek, lock and burn, yours and others' (§8.1); bonus moves' prompts and move labels shown even with tooltips off (§2.7, §8.1) — 1.7.0, `79d1087`
- The move clock: last 15 s on the tag, a standing clock on the wide action bar, the out-of-time toast (§5.9) — 1.5.2, `69d5f46`
- `N left` on both tags of a Daily Puzzle (§5.2) — 1.5.0, `5d84b16`
- The rule puzzle's hint line (1.5.2, `575b8df`), difficulty color and ring, and its first 5 s with tooltips off (1.7.0, `9a4c3aa`, `adad8bf`) (§15.2)
- First-puzzle tooltip (§15.3) — 1.5.1, `a01a306`
- Puzzle Rush table: bar, clock, standings, countdown, flash and flying points (§15.4) — 1.6.0, `6248e92`
- Friends panel beside the table (§16.1) — 1.6.0, `331a4c9`
- The first discard turned over from the go-fish pile in the Tutorial (§4.7 branch D) — 1.5.4, `7b45096`
- Your own emote shows at once (§9.1) — 1.6.0, `31e4301`
- New emotes, versioned pictures fetched ahead of need (§9.1) — 1.5.0 `96f7b69`, 1.5.2 `69d5f46`, 1.6.0 `12f1884`, `31e4301`
- Saved Beggars guess: the switch on the card, its toasts (§4.9, §10.8) — 1.7.0, `af9c190`
- Closed Quick Play table: `Lobby closed`, its messages, `Exit` and `Play again`; `Quick Play` / `Rule Draft` on the match line; `Accept rematch` and `Rematch` between Quick Play games (§10.2, §10.3, §10.5) — 1.5.3 `037b0b2`, 1.7.0 `af9c190`
- Queue badge for Quick Play and Rule Draft (§1.10) — 1.5.3 `037b0b2`, 1.5.4 `5583d5d` (its orange), 1.7.0 `af9c190`
- Results fade out as the next game is dealt; the main button answers at once and breathes (§10.1, §10.5) — 1.7.0, `9a4c3aa`
- Results wait for the table to come to rest (§4.12, §10.1) — 1.7.0, `597cd61`
- The graph read-out follows a finger on iPhone (§10.6) — 1.5.1, `a01a306`
- The results' graph can show the series after its first game (§10.6) — 1.6.0, `5d2d1a9`
- The emote tray keeps its place for 3 s; a mouse wheel scrolls its strips (§9.5) — 1.5.0, `96f7b69`

**Changed**

- The wide layout applies by width alone, so iPads have it; `--u` there divides the height by 860, not 960 (§0.1) — 1.5.0, `8a4e759`
- The action bar is a column at the table's left, not a row under your hand (§1.11) — 1.5.0, `8a4e759`
- Your tags run off the bottom of the screen in the panel's fill, less 2rem of the safe area, on every layout (§1.4) — 1.5.1, `216ad55`
- The card face: two-layer rank and suit, rim, grain, new colors and sizes; the sticker edges are baked in, no filter (§2.2-2.4) — 1.5.0 `7d97e0a`, 1.6.0 `31e4301`, `4e9c651`
- The Ripped 5 rule no longer tears the 5 of diamonds; only its design does (§2.5) — 1.6.0, `4e9c651`
- Hot drop labels and the drag note are in your own color, not yellow (§2.7) — 1.7.0, `79d1087`
- The lit flame's edge on Poker and Night is darker, and both use `#ff8a24` (§7) — 1.6.0, `7f05221`
- Emotes of the two players showing are placed from their avatars (§9.3) — 1.5.0, `8a4e759`
- Spectators' bubbles stack over the action bar on wide screens (§9.4) — 1.5.0, `8a4e759`
- The emote tray's faces scroll in a strip four and a half wide instead of shrinking; tray above lifted cards (`z-index: 70`) and not popping on redraw; under the results the faces fill the row (§9.5, §10.5) — 1.5.0 `96f7b69`, 1.5.1 `a551c30`, 1.5.2 `e9a6b32`, 1.6.0 `31e4301`
- Result tiles: no box, points first, trophy for the winner and an avatar for the rest, ready mark without words (§10.5) — 1.5.0, `8a4e759`, `5d84b16`
- The results' line under the verdict is ringed in the primary text color with round corners (§10.4) — 1.6.0, `6248e92`
- `View` and `Watching…` use binoculars, not the eye; solo between games reads `Play Again` (§10.5) — 1.5.0, `5d84b16`; `Accept rematch` has a check — 1.5.2, `69057b2`
- A finished tournament match shows `Return` and `View` alone; `Bracket` is gone (§10.5) — 1.6.0, `31e4301`
- Which graph opens depends on how far the series is; a picked view lasts for that game (§10.6) — 1.6.0, `5d2d1a9`
- Opening the results' emotes redraws nothing else (§10.5) — 1.6.0, `31e4301`
- Beggars must guess (§10.8) — 1.7.0, `af9c190`
- 4 of a Kind is `Fantastic 4` (§10.8) — 1.7.0, `79d1087`
- Long names break between their words first (§1.4) — 1.5.0, `5d84b16`

**Removed**

- Removed in 1.5.0: the `#texture` displacement filter on cards and stickers (their edges are now baked in).
- Removed in 1.5.0: the `crown.fill` beside a game's winner, and the words `Ready` / `Not ready` on the tiles.
- Removed in 1.7.0: the ✕ that passed on a Beggars guess.

---

## 14. Open items

| # | Item |
|---|---|
| 1 | Resolved at 1.7.0: heights of the rules bar, the score tag and the three rows are measured (§1.12). UNVERIFIED: the free space with real safe-area insets on a device; §1.12 derives it. |
| 2 | Resolved at 1.7.0: the go-fish label *is* wider than its pile area from two digits up, and moves the discard pile (§1.8). Owner: keep the half-rem step of the discard pile, or hold it still? |
| 3 | Resolved by Appendix B: icon box sizes (avatar at 54, cycle arrows at 44, action icons) come from each symbol's bounding box via `icon()` (ui.js:231-249), and B §4.2 gives the formula (layout box = glyph height × glyph width + 2 × outline, each symbol's bounds from `icons.js`). This appendix gives only the nominal `size`. |
| 4 | Not present in the source (confirmed by search of `web/board.js`): an MMR-change display, or special result sentences for forfeits / voided games (§10.2). If the owner expects them, they are a new feature, not a port. |
| 5 | Multi-deck tables: slot identity is `label + suit`, so swapping identical cards animates nothing (§3.2). Preserve or flag. |
| 6 | **Quirk / owner:** on an iPad in portrait the action bar is cut off by the screen's left edge by about 4.1rem (§1.11). Copy it, or fit it? |
| 7 | Resolved at 1.5.0: the graph read-out hides on finger lift (§10.6). |
| 8 | **Quirk:** turning to an opponent who has a burned place plays the fire again on another player's card (§4.11). |
| 9 | **Quirk:** filling a burned place from the discard pile also flies a card out of it (§4.7). |
| 10 | **Quirk:** the clock's flash, the rule-puzzle prompt's fade and a race's beats ignore Settings > Reduce motion (§4.10). |
| 11 | **Quirk:** a Daily Puzzle's tags are read out as `up in null turns` (§5.7). |
| 12 | **Quirk:** turning up a card you have peeked at has no flip (§3.2). Owner: wanted? |
| 13 | **Quirk:** your prompt for Burn a card says `in a hand`, though the top discard can be burned (§8.1). |
| 14 | **Dead:** `game.discard_owner` and `game.base_scores` are sent and never read (§3.1); the fixed emote positions of `.player-emote.me` / `.them` in the stylesheet (§9.3); the "passed on guessing" toast (§4.9), unless an older client is at the table. |
| 15 | UNVERIFIED: how the burn's stretched edge bands and the cards' blend layers look at 3× on a device; compare with the web client side by side (§2.3, §4.11). |
