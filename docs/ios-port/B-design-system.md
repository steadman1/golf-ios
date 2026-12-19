# Appendix B — Design system

The visual foundation of the web client ("the sticker design system"), extracted from source so it can be rebuilt natively. **Verified against commit `4b87c8f` (patch 1.7.0).** Everything here is shared by the menus (Appendices D1, D2, H, I) and the game table (Appendices C1, C2, F); those appendices build on the tokens, the sticker primitive and the shared components defined here.

## 0. Sources and conventions

| Source | What it holds |
|---|---|
| `web/style.css` (12,144 lines) | All tokens, themes, components, keyframes. Cited as `style.css:LINE`. |
| `web/ui.js` (812 lines) | The rough paper edge (`roughPath`, `roughCuts`), sticker helpers (`icon`, `glyph`, `textSymbol`, `tilted`, `stickerText`, `arcText`, `idleStyle`, `shadowVars`), prefs and themes, count badges, logo, haptics. Cited as `ui.js:LINE`. |
| `web/icons.js` (4 lines, 150 KB) | `const ICONS = {...}`: 158 SF Symbols as smooth SVG path data. |
| `web/index.html` | Viewport meta, `theme-color`, preloads, boot structure, the `#backdrop` and `#caustics` layers. |
| `web/app.js` | Page/sheet/toast/pill behavior that the CSS depends on. Cited as `app.js:LINE`. |
| `web/tabs.js` | `tabTitle`, `sectionTitle`, `boxed`, the low-frame-rate measure. Cited as `tabs.js:LINE`. |
| `tools/design/*` | How icons, rough fonts and card art are generated. |
| `web/assets`, `web/fonts`, `web/emotes` | Binary assets (inventory in section 10). |

Conventions used in this appendix:

- **Units.** Source units are kept. `1rem = 10 Figma px` when the unit scale is 1 (style.css:4-5, 141-142). A value written `2.4rem (24)` means 2.4rem in CSS, 24 px in the 402 x 874 Figma frame. Values in `px`, `em`, `%`, `vw`, `dvh` are quoted as written.
- **Theme names.** "Golf" is the default look (label "Original" in the UI; no `data-theme` attribute). "Poker" = `data-theme="poker"`, "Night" = `data-theme="night"` (label "Night Golf"), "Pool" = `data-theme="pool"`, "Focus" = `data-theme="focus"`. The last four are each held back by a flag (section 8.1).
- **"Dark themes"** means Poker, Night and Focus together; the CSS addresses them with `:root:is([data-theme="poker"], [data-theme="night"], [data-theme="focus"])`. **"Light themes"** means Golf and Pool.
- Where a table has columns only for Golf, Poker, Night and Focus, Pool behaves as Golf with Pool's own tokens (section 2.1); where Pool differs in any other way it is stated.
- **Easing keywords** are the CSS ones: `ease` = cubic-bezier(0.25, 0.1, 0.25, 1); `ease-in` = (0.42, 0, 1, 1); `ease-out` = (0, 0, 0.58, 1); `ease-in-out` = (0.42, 0, 0.58, 1). A `transition` with no easing uses `ease`.
- `UNVERIFIED:` marks anything not provable from the repository alone. All such items are collected again in section 14.

---

## 1. Units and scaling

### 1.1 The unit `--u` and the root font size

Every size in the interface is in `rem`, and the root font size is `calc(var(--u) * 10)` (style.css:142). `--u` is "CSS px per Figma px". There are three definitions:

| Context | Selector | `--u` | Source |
|---|---|---|---|
| Menus and every non-table page | `:root` | `min(1px, 100vw / 402)` | style.css:141 |
| At the game table, phone layout | `:root.in-game` | `min(100vw / 402, 100dvh / 880, 1.5px)` | style.css:200-202 |
| At the game table, wide layout | `:root.in-game` inside `@media (min-width: 760px)` | `min(100vw / 620, 100dvh / 860, 1.6px)` | style.css:6274, style.css:6282 |

Consequences:

- Menus never scale up: at 402 px wide and above, 1rem = 10 px exactly. Below 402 px wide, everything shrinks in proportion to the width. Menus do not look at the height; a tall page scrolls.
- The table scales both ways: it fits a 402 x 880 design box inside the viewport (width and height), and may grow to 1.5x. The table never scrolls (`:root.in-game, :root.in-game body { overflow: hidden; height: 100%; position: fixed; inset: 0; user-select: none }`, style.css:633-641).
- The class `in-game` is added to `<html>` when the board is drawn (board.js:1057) and removed whenever a menu page is shown (app.js:606).
- The wide table layout is chosen **by the screen's width alone** (at least 760 px), "so a tablet or a phone on its side has it too" (style.css:6272-6274). The hover requirement it had in 1.4.0 is gone, and its design box is 620 x 860 (it was 620 x 960). Every iPad of 760 pt or more, and every iPhone held sideways, gets the wide layout.
- Off the table the page always keeps room for its scrollbar (`:root:not(.in-game) { scrollbar-gutter: stable; overflow-y: scroll }`, style.css:621-624), so a short page and a long one line up. A phone's overlay scrollbar takes no room; natively there is nothing to do.

### 1.2 Formula for a native implementation

With `W`, `H` the full screen size in points (including the safe areas; the web page uses `viewport-fit=cover`, index.html:8, and the board is `position: fixed; inset: 0`, style.css:2015-2017):

```
menuUnit    = min(1, W / 402)                    // style.css:141
tableUnit   = min(W / 402, H / 880, 1.5)         // style.css:201
wideUnit    = min(W / 620, H / 860, 1.6)         // style.css:6282; when W >= 760, whatever the pointer

points(x rem)       = x * 10 * unit
points(p Figma px)  = p * unit
```

`100dvh` is the dynamic viewport height. In a browser tab it excludes Safari's bars; installed to the Home Screen (standalone, `apple-mobile-web-app-capable`, index.html:11, and `"display": "standalone"` in manifest.webmanifest:6) it is the full screen height. A native app has no browser bars, so `H` above is the full screen height.

### 1.3 Worked examples

Screen sizes in points, portrait. "rem" is the size of 1rem in points.

| Device (W x H) | Menu unit | Menu rem | Table layout | Table unit | Table rem | Board width |
|---|---|---|---|---|---|---|
| iPhone SE (375 x 667) | 0.93284 | 9.3284 | phone | 0.75795 (height-bound) | 7.5795 | 304.7 (40.2rem) |
| iPhone 16 (393 x 852) | 0.97761 | 9.7761 | phone | 0.96818 (height-bound) | 9.6818 | 389.2 |
| iPhone 16 Pro Max (440 x 956) | 1 | 10 | phone | 1.08636 (height-bound) | 10.8636 | 436.7 |
| iPad mini (744 x 1133) | 1 | 10 | phone (W < 760) | 1.28750 (height-bound) | 12.8750 | 517.6 |
| iPad 10.9"/11" (820 x 1180) | 1 | 10 | wide | 1.32258 (width-bound) | 13.2258 | 820.0 (62rem) |
| iPad Pro 13" (1024 x 1366) | 1 | 10 | wide | 1.58837 (height-bound) | 15.8837 | 984.8 |
| iPad 10.9" landscape (1180 x 820) | 1 | 10 | wide | 0.95349 (height-bound) | 9.5349 | 591.2 |
| iPad mini landscape (1133 x 744) | 1 | 10 | wide | 0.86512 (height-bound) | 8.6512 | 536.4 |
| iPhone 16 landscape (852 x 393) | 1 | 10 | wide | 0.45698 (height-bound) | 4.5698 | 283.3 |

Notes:

- On every iPhone held upright the table is height-bound, so the board is narrower than the screen and centered (`.board { margin: 0 auto; width: 40.2rem }`, style.css:2015-2024).
- On menus at W >= 402 the page column is `max-width: 48rem` (480 pt) and centered; scrolling pages are `max-width: 76rem` (760 pt) (style.css:920-923, 958-961), except a player's profile page, which keeps 48rem (style.css:9487-9489). On an iPhone 16 Pro Max (440 pt) the column simply fills the width with its 1.6rem side padding.
- An iPhone on its side is legal on the web and lands on a 4.57 pt rem, far too small to play on. Nothing in the code forbids or handles it; whether the native app should allow landscape on a phone is the owner's decision (section 14).

### 1.4 Every viewport, safe-area and dynamic-height rule

| Rule | Value | Source |
|---|---|---|
| `<meta name="viewport">` | `width=device-width, initial-scale=1, viewport-fit=cover` | index.html:6-9 |
| `html, body` | `margin: 0; min-height: 100%` | style.css:608-612 |
| `body` | `overscroll-behavior: none; -webkit-text-size-adjust: 100%; touch-action: manipulation` | style.css:625-632 |
| `#backdrop` | `position: fixed; inset: 0; min-height: 100lvh` (the large viewport: Safari's bars put away) | style.css:652 |
| `#backdrop` image size | `auto min(148vh, max(122vh, 250vw))`; Pool: `auto 100%`, hung from the top | style.css:654-655, 673-675 |
| `#caustics` (Pool only) | `position: fixed; inset: 0; min-height: 100lvh` | style.css:689-698 |
| `--home-bar` | `max(0px, env(safe-area-inset-bottom) - 2rem)`: the room kept at the foot of a panel that runs off the bottom of the screen, for an iPhone's home bar. The safe area less 2rem, so the panel tucks partly down beside the bar. Read by the table's bottom tags, the tab bar, and the home page's bottom padding. | style.css:133-139, 2188, 7180, 7184, 7380 |
| `#app` | `min-height: 100dvh` | style.css:891-893 |
| `.page` | `min-height: 100dvh; padding: 1.6rem; padding-top: max(1.6rem, env(safe-area-inset-top)); padding-bottom: max(1.6rem, env(safe-area-inset-bottom))` | style.css:920-927 |
| `.b-top .tag` (table, top tags) | `padding-top: env(safe-area-inset-top)` | style.css:2171-2173 |
| `.b-bottom .tag > .tag-in` (table, bottom tags) | `padding-bottom: calc(1.2rem + var(--home-bar))` | style.css:2184-2190 |
| `:root.pad-on .topbar > .nav-float` | `top: calc(max(1.6rem, env(safe-area-inset-top)) + 0.65rem)` | style.css:3853-3855 |
| `:root.pad-on .row > .nav-float` | `bottom: max(1.6rem, env(safe-area-inset-bottom))` | style.css:3859-3861 |
| `.emote-pop` (not under the results) | `max-width: calc(100vw - 8.2rem)`; with sayings `min-width: min(33.2rem, calc(100vw - 8.2rem))` | style.css:3955-3957, 3960-3962 |
| `.spectator-emote` (>= 700 px) | positions use `100vw`, `--board-l`, `--board-r` | style.css:4484-4495 |
| `.summary` | `max-width: calc(100vw - 1.6rem)`; scrim ring `0 0 0 200vmax var(--scrim)` | style.css:4608, 4614 |
| `.summary.floating` | `width: calc(100vw - 2.4rem); max-width: 50rem; padding: calc(env(safe-area-inset-top) + 0.6rem) 0 calc(env(safe-area-inset-bottom) + 1rem)`; wide layout `width: 42.4rem; padding: 0.6rem 0.8rem 1rem` | style.css:4918-4932, 6276-6279 |
| `.debug-bar` | `top: calc(0.8rem + env(safe-area-inset-top))` | style.css:5480 |
| `.sheet` | `--sheet-tail: max(10rem, 7dvh); bottom: calc(-1 * var(--sheet-tail)); max-height: calc(86dvh + var(--sheet-tail)); padding-bottom: calc(max(2rem, env(safe-area-inset-bottom)) + var(--sheet-tail))` | style.css:5547-5556 |
| `.split-sheet` (the split recap) | `max-height: calc(100% - max(1.6rem, env(safe-area-inset-top)) - 7.4rem + var(--sheet-tail))`: up to just under the logo | style.css:8454-8456 |
| `.toast` | `bottom: max(2.4rem, env(safe-area-inset-bottom)); max-width: min(46rem, calc(100vw - 3.2rem))` | style.css:5880-5884 |
| `.queue-banner` | `--safe-top: env(safe-area-inset-top)` (read by app.js:1042, 1170: the pill floats at `max(8px, safe-top)`) | style.css:5951 |
| `.queue-pill.open` | `width: min(30rem, calc(100vw - 3.2rem))` | style.css:6040 |
| `.invite-banner`, `.flag-banner` | `top: max(0.8rem, env(safe-area-inset-top))` | style.css:6127-6133 |
| `.social-dialog` | `width: min(42rem, calc(100vw - 3.2rem)); max-height: 86dvh` | style.css:6194-6195 |
| `.page.home.tabbed` | `padding-bottom: calc(11rem + var(--home-bar))`; on Play `calc(20rem + var(--home-bar))` (room for the dock) | style.css:7178-7182, 7183-7185 |
| `.tab-bar` | `padding-bottom: calc(0.2rem + var(--home-bar))` | style.css:7375-7386 |
| `.home-dock` with Start a Game open | `max-height: calc(100dvh - env(safe-area-inset-top) - 1.2rem)` | style.css:7565-7567 |
| `.round-dock` (tournament rounds) | `bottom: calc(1.2rem + env(safe-area-inset-bottom))` | style.css:9965-9970 |
| `.race-panel` (Puzzle Rush) | `padding-top: calc(env(safe-area-inset-top) + 10.8rem)` | style.css:11607-11614 |
| `.draft-overlay` (Rule Draft) | `padding: max(1.6rem, env(safe-area-inset-top)) 1.6rem max(1.6rem, env(safe-area-inset-bottom))` | style.css:11953-11963 |
| `.callout.puzzle-tip` | `max-width: min(24rem, calc(100vw - 10rem))` | style.css:10925-10937 |
| `.bracket` | `width: 100vw; margin-inline: calc(50% - 50vw)` (full width of the screen) | style.css:9769-9776 |

There is no use of `env(safe-area-inset-left/right)` anywhere.

### 1.5 Every media / feature query

| # | Condition | Lines | What it changes |
|---|---|---|---|
| 1 | `@media (max-width: 759px)` | style.css:661-666 | `html` and `#backdrop` get `background-color: var(--edge)` instead of `--bg` (so Safari's bars continue the course's edge color). |
| 2 | `@supports not selector(::-webkit-scrollbar)` | style.css:1163-1168 | Firefox scrollbars: `scrollbar-width: thin; scrollbar-color: var(--scroll-thumb) transparent`. |
| 3 | `@media (hover: hover)` | style.css:1211-1219, 8206-8210 | Hover lift for `.btn`, `.chip`, `button.list-item`, `button.record-card` (translate + hard shadow); a selector strip's unselected tab lifts `translateY(-0.2rem) scale(1.06)`. |
| 4 | `@media (prefers-reduced-motion: reduce)` | style.css:729-734, 1403-1408, 3646-3651, 6453-6474, 6920-6925, 6939, 8940-8950, 9283-9287, 11922-11927 | See section 7.5. |
| 5 | `@media (hover: hover) and (pointer: fine)` | style.css:3936-3940, 4060-4064 | Hover tilt on emote buttons only with a real pointer. |
| 6 | `@media (min-width: 700px)` | style.css:4472-4496 | Spectator emote bubbles show the spectator's name and sit beside the board. |
| 7 | `@media (max-width: 699px)` | style.css:4498-4505 | Spectator emote bubbles sit 0.5rem from the screen edge. |
| 8 | `@media (min-width: 760px)` | style.css:6274-6451 | Wide table: `--u` formula, board 62rem, the action bar in a column at the board's left, sheets centered as a card (`sheet-in-center`), results 42.4rem wide. The sheet rule applies **off the table too**: any sheet on a screen 760 px or wider is a centered card. |
| 9 | `@media (pointer: coarse)` | style.css:5503-5508 | While a sheet, dialog or modal is up the page under it stops scrolling. |
| 10 | `@supports (color: oklch(from red l c h))` | style.css:7815-7820, 9376-9381 | An offline friend's avatar keeps 40% of its color's chroma (section 5.22). |
| 11 | `@media (min-width: 900px) and (min-aspect-ratio: 1/1)` | style.css:9297-9388 | The friends list beside the table (H, C1). |
| 12 | `@media (max-width: 560px)` / `(min-width: 561px)` | style.css:9565-9575 | The tab bar runs the full screen width (`margin-inline: -1.6rem`) / reaches 2.8rem past the dock each side (I). |
| 13 | `@media (max-width: 480px)` | style.css:10256-10265 | Tournament standings show the status as its icon alone (D2). |
| 14 | `@media (min-width: 760px)` (second) | style.css:11649-11653 | Puzzle Rush's panel is 42.4rem wide, centered (F). |
| 15 | `@media (min-width: 900px)` | style.css:12118-12132 | Rule Draft's cards are larger (G). |
| 16 | `@supports (width: calc(1px * sin(1deg)))` | style.css:3167-3177 | A card picture's shadow is turned back by the card's angle (section 2.9). |

JavaScript media queries: `matchMedia("(pointer: coarse)")` = "touch device" (ui.js:574) and `matchMedia("(prefers-reduced-motion: reduce)")` (motion.js:6). `reducedMotion.matches` (motion.js:6-10) is true when **either** the device asks for reduced motion **or** the player's own `prefs.reduceMotion` is on; it is used throughout to skip Web Animations.

Hover rules that are **not** inside a hover media query (they also apply to a tapped element on a touch screen until the next tap elsewhere): style.css:989-991 (`.icon-btn`), style.css:5626-5628 (`.close-btn`), style.css:5445-5447 (`.rank-sticker`), style.css:5768-5770 (`.rule-check`), style.css:6934 (`.rule-eye`), style.css:6384-6386 (`.act`, wide layout), style.css:12079-12081 (`.draft-card`), style.css:1182-1186 (`.credit a`), scrollbar thumb style.css:1145-1148.

### 1.6 State classes on `<html>` that change presentation

| Class / attribute | Set by | Effect |
|---|---|---|
| `booting` | index.html:2; removed by `booted()` (ui.js:64-66) | Hides `#backdrop` until the first page is drawn (style.css:913-915). |
| `in-game` | board.js:1057 / app.js:606 | Table unit formula; page fixed, no scroll, no text selection. |
| `data-theme="poker" / "night" / "pool" / "focus"` | index.html:18-24, ui.js:430-442 | Theme tokens (sections 2, 8). |
| `data-debug` | server.py:6082 (debug launch) | Debug buttons, the debug-only saying (app.js:113-117). It no longer gates any theme (section 8.1). |
| `contrast-cards` | ui.js:434 (`prefs.contrastCards`) | Four-color suits (sections 2.7, 2.9). |
| `reduce-motion` | ui.js:435 (`prefs.reduceMotion`, Settings > Reduce motion) | Same effect as the device's reduced-motion setting (section 7.5). |
| `low-fps` | tabs.js:207-231: the median of 24 frame gaps is over 24 ms, twice running, while nothing moves | Stickers hold still and home-screen rows do not pop in (style.css:9619-9622). |
| `safari-touch` | ui.js:576-580 (Safari's engine on a touch device) | Set, but no rule in `style.css` and no script reads it at this commit. |
| `home-tabbed` | app.js:608 | The home screen's sideways-drag rules (I). |
| `home-moving`, `paging`, `carrying`, `wheeled`, `bonus-move`, `spectators-over-bar` | tabs.js, board.js | Transient states of the pager, a carried deck card, a mouse wheel over an emote strip, a bonus move, spectators' bubbles (I, H, C1, C2). |
| `no-tips` | ui.js:433 (`prefs.hideTips`) | Hides `.move-label` and `.drag-note`, except during a bonus move (style.css:5830-5833). |
| `no-haptics` | ui.js:432 | Web-only: removes the invisible haptic switches (style.css:5862-5865). |
| `keyboard` | ui.js:479-490 (any key press without Cmd/Ctrl/Alt adds; any pointerdown removes) | Enables focus rings (section 5.19). |
| `pad`, `pad-on` | gamepad.js:498-504, 707 | Controller cursor / controller glyphs (see E §5). |

### 1.7 Constants that are not in rem (do not scale with `--u`)

| Constant | Value | Source |
|---|---|---|
| Scrim blur | `blur(3px)` | style.css:127 |
| Rough edge grain | amplitude 0.5 px, wavelength 1.3 px, walked every 0.42 px (section 4.4) | ui.js:75 |
| Caustics tiles (Pool) | 480 px and 640 px (section 6.8) | style.css:699-713 |
| Start a Game's scrim blur | `blur(2px)` | style.css:7617 |
| Unit caps | `1px`, `1.5px`, `1.6px` | style.css:141, 201, 6282 |
| Toast swipe thresholds | 60 px sideways, 40 px down, fade distance 260 px | app.js:474-481 |
| Queue pill edge inset | 8 px | app.js:1035, 1042, 1170 |
| Press-travel tolerance for a tap | 12 px | ui.js:526 |

### 1.8 Global stacking order (`z-index`)

| Layer | z-index | Source |
|---|---|---|
| `#backdrop` | -1 | style.css:653 |
| Page content | auto | |
| Scrim behind Start a Game's list / the home dock | 29 / 30 | style.css:7615, 7358 |
| Board callouts / Quickplay badge | 20 / 21 | style.css:3425, 3744 |
| A picked / returning / carried Your Deck card | 50 / 55 / 60 | style.css:10559, 10600-10602, 10595-10598 |
| Returning card / dragged card | 55 / 60 | style.css:3316, 3310 |
| A card in flight under the Tutorial's or Rule Draft's shade | 59 | style.css:11341-11344 |
| Floating Back (controller), first-puzzle tip, the Tutorial's coach, Rule Draft's overlay | 60 | style.css:3848, style.css:10927, 11332, 11956 |
| Emote pop-up | 70 | style.css:3911 |
| Flying card | 80 | style.css:3402 |
| Results scrim / results / emotes over results | 85 / 86 / 87 | style.css:4938, 4606, 4337, 4393 |
| Drag note, debug bar, queue banner | 90 | style.css:3408, 5481, 5950 |
| Invite banner, Puzzle Rush's flash / flag and record banner, Puzzle Rush's flying points | 95 / 96 | style.css:6131, 11841, 6156, 11878 |
| Modal shade, sheet shade | 100 | style.css:5397 |
| Pass-and-play shade | 120 | style.css:5135 |
| Toast | 200 | style.css:5881 |
| Controller cursor | 400 | style.css:3767 |
| Caustics (Pool's sunlight: over everything, never takes a tap) | 1000 | style.css:694 |
| Native `<dialog>` (`.social-dialog`) | browser top layer, above all of the above, the caustics included | app.js:1399 (`showModal()`) |

---

## 2. Design tokens

All tokens are CSS custom properties on `:root`. A theme is a block that redefines them (style.css:283-289). Tokens not listed in a theme block keep the Golf value. Each theme block has a second selector, `[data-theme-art="<key>"]` (style.css:291, 345, 364, 416): any element with that attribute wears the theme's own tokens whatever theme is in use (the locked theme's logo on a flag card, tabs.js:3420). Derived aliases declared on `:root` (2.3) are not re-resolved there.

### 2.1 Surface, text and effect tokens

| Token | Role | Golf (default) | Pool | Poker | Night | Focus | Source |
|---|---|---|---|---|---|---|---|
| `--bg` | Page color ("the rough"; Pool: the water) | `#c4efab` | `#a8ecea` | `#021b14` | `#0f2018` | `#000` | style.css:143, 348, 293, 366, 422 |
| `--edge` | Page color on phones (<= 759 px wide): the course's color at the screen's top and bottom | `#cff5bc` | `#a8ecea` | `#032017` | `#193422` | `#000` | style.css:144, 350, 294, 367, 423 |
| `--fw` | Fairway green: the neutral accent (borders, default sticker fill) | `#73d542` | `#22bdb4` | `#3f8a64` | `#3f8f5a` | `#4a4a4a` (`--f-edge`) | style.css:145, 351, 297, 368, 424 |
| `--fw2` | Fairway mid tone. **Dead:** no `var(--fw2)` use | `#a0e970` | `#6fd9d2` | `#4f9674` | `#57a86f` | `#4a4a4a` | style.css:146, 352, 298, 369, 425 |
| `--fw3` | Fairway pale: neutral panel fill | `#c3f3a4` | `#c6f4f1` | `#183d2c` | `#17301f` | `#161616` (`--f-fill`) | style.css:147, 353, 299, 370, 426 |
| `--fw-text` | Text on a fairway panel | `#224715` | `#08403c` | `#e2ecdc` | `#dcefd2` | `#cfcfcf` (`--f-text`) | style.css:148, 354, 300, 371, 427 |
| `--accent` | Secondary text on the bare table (hints, pile labels, credit) | `#b5e59e` | `#2a958e` | `#b89b5e` | `#5b8a66` | `#6a6a6a` | style.css:149, 358, 301, 372, 428 |
| `--ink` | Dark neutral: paper-sticker outlines, toast border | `#333` | Golf | `#ece4cf` | `#e4eee0` | `#dcdcdc` | style.css:150, 302, 373, 429 |
| `--black` | Primary text on paper (graph, results line, selector-strip words), the lock on a card | `#000` | Golf | `#ece4cf` | `#e4eee0` | `#dcdcdc` | style.css:151, 303, 374, 430 |
| `--gray` | Secondary text; the unlit streak flame | `#8e8e93` | Golf | `#9a9682` | `#8e9a90` | `#858585` | style.css:152, 304, 375, 431 |
| `--paper` | "Paper": default sticker outline, toast/emote fill | `#fff` | Golf | `#18241d` | `#13221a` | `#0e0e0e` | style.css:155, 306, 376, 433 |
| `--flame` | Lit win-streak flame | `#ff8a3d` | Golf | `#ff8a24` | `#ff8a24` | `#9a9a9a` | style.css:153, 305, 405, 432 |
| `--flame-edge` | Lit flame's outline | `var(--paper)` = `#fff` | `#fff` | `color-mix(in srgb, var(--flame) 38%, var(--paper))` = `#704b20` | 38% mix = `#6d4a1e` | 55% mix = `#5b5b5b` | style.css:154, 478-485 |
| `--red` | Red suits' headings and named cards (`.deck-suit-head`, `.pz-card`) on the light themes; dark themes use literals (2.7). Card faces no longer read it. | `#f47979` | Golf | `#c4544f` | `#e06c6c` | `#b04a46` | style.css:156, 307, 377, 434 |
| `--red2` | Pale red. **Dead:** no `var(--red2)` use | `#fde6e6` | Golf | `#3a1f1d` | `#3a1b1a` | `#161616` | style.css:157, 308, 378, 435 |
| `--on-bg` | Text straight on the table (body text color) | `var(--fw-text)` = `#224715` | `var(--fw-text)` = `#08403c` | `#efe7cf` | `#dcefd2` | `#cfcfcf` | style.css:197, 335, 406, 470 |
| `--on-bg2` | Secondary text straight on the table (loading, empty, credit links) | `var(--fw)` = `#73d542` | `#14756f` | `var(--gold)` = `#c9a961` | `#7fd18f` | `#6a6a6a` | style.css:198, 359, 336, 407, 471 |
| `--sad` | "You Lose" letters | `#8b80c4` | Golf | `#7d78a8` | `#8b80c4` | `#4a4a4a` | style.css:281, 337, 408, 472 |
| `--shadow` | Every hard shadow on boxes and icon stickers | `rgb(0 0 0 / 0.25)` | Golf | `rgb(0 0 0 / 0.45)` | `rgb(0 0 0 / 0.45)` | `rgb(0 0 0 / 0.6)` | style.css:183, 338, 409, 473 |
| `--shadow-alpha` | The same strength as a number: the opacity of a sticker letter's black shadow copy (4.3) | `0.25` | Golf | `0.45` | `0.45` | `0.6` | style.css:184, 339, 410, 474 |
| `--scrim` | Dim behind results, sheets, dialogs | `rgb(20 44 12 / 0.58)` | `rgb(6 48 50 / 0.55)` | `rgb(0 0 0 / 0.6)` | `rgb(0 0 0 / 0.6)` | `rgb(0 0 0 / 0.72)` | style.css:126, 347, 130-132, 421 |

The remaining tokens (Pool takes Golf's formula or value for each):

| Token | Role | Golf (and Pool) | Poker | Night | Focus | Source |
|---|---|---|---|---|---|---|
| `--scrim-blur` | Blur behind the scrim | `blur(3px)` | same | same | same | style.css:127 |
| `--p3-edge` | Outline of the yellow Ranked-queue stickers | `var(--paper)` = `#fff` | `color-mix(in srgb, var(--p3) 62%, #000)` = `#7d632a` | same formula = `#907316` | `#4a4a4a` | style.css:210-219, 468 |
| `--p1-edge` | Outline of the blue invitation stickers | `var(--paper)` = `#fff` | `color-mix(in srgb, var(--p1) 62%, #000)` = `#31516d` | same formula = `#2e628b` | `#4a4a4a` | style.css:210-219, 469 |
| `--s4-edge` | Outline of the orange Quick Play stickers | `var(--paper)` = `#fff` | `color-mix(in srgb, var(--s4) 62%, #000)` = `#784721` | same formula = `#955625` | same formula = `#2e2e2e` (Focus overrides only `--p3-edge` and `--p1-edge`) | style.css:213, 218 |
| `--home-bar` | Room for an iPhone's home bar (1.4) | `max(0px, safe-area-bottom - 2rem)` | same | same | same | style.css:138 |
| `--scroll-thumb` | The scrollbar pill (5.13) | `color-mix(in srgb, var(--c) 50%, var(--c2))` | same | same | same | style.css:1125-1130 |
| `--felt` | Poker only: "the lit middle of the table". No `var(--felt)` use found | n/a | `#17573b` | n/a | n/a | style.css:295 |
| `--gold` | Poker only: antique gold (feeds `--on-bg2`) | n/a | `#c9a961` | n/a | n/a | style.css:296 |
| `--f-edge` | Focus only: every border and sticker outline | n/a | n/a | n/a | `#4a4a4a` | style.css:418 |
| `--f-fill` | Focus only: every panel and button | n/a | n/a | n/a | `#161616` | style.css:419 |
| `--f-text` | Focus only: every label | n/a | n/a | n/a | `#cfcfcf` | style.css:420 |

Resolved `color-mix` hex values in this appendix are computed as `A * p + B * (1 - p)` per sRGB channel and rounded; a browser may differ by 1 in a channel.

### 2.2 Player palette (`--pN` = strong, `--pNb` = pale fill, `--pNt` = text on the pale fill)

| Token | Meaning | Golf | Poker | Night | Focus |
|---|---|---|---|---|---|
| `--p1` / `--p1b` / `--p1t` | Blue ("mine") | `#53aaef` / `#c8f8f8` / `#0f3c51` | `#4f82b0` / `#1c2c3a` / `#cfe1f2` | `#4a9ee0` / `#142a3b` / `#cfeaff` | `#4a4a4a` / `#161616` / `#cfcfcf` |
| `--p2` / `--p2b` / `--p2t` | Red | `#f55753` / `#f6cbc5` / `#63201a` | `#b8524c` / `#3a1f1d` / `#f3d2cc` | `#e0605b` / `#3a1b1a` / `#ffd6d2` | same grays |
| `--p3` / `--p3b` / `--p3t` | Yellow | `#ffcb20` / `#f6e7c5` / `#634c1a` | `#c9a043` / `#362b17` / `#f2e1b4` | `#e8b923` / `#352b0f` / `#fde9b0` | same grays |
| `--p4` / `--p4b` / `--p4t` | Purple | `#c945f1` / `#eac5f6` / `#3b1547` | `#8a63a3` / `#2d2238` / `#e6d5f0` | `#b65ad8` / `#2c1938` / `#f0d6fb` | same grays |
| `--p5` / `--p5b` / `--p5t` | Orange | `#ff8a2b` / `#f9dcc4` / `#5e2d0c` | `#c27236` / `#3a2416` / `#f5dcc6` | `#f08a3c` / `#3a2312` / `#ffe0c7` | same grays |
| `--p6` / `--p6b` / `--p6t` | Dark blue | `#2f55c2` / `#c9d3f3` / `#121f4a` | `#3d5a9e` / `#1a2238` / `#d3dcf3` | `#4a6fd6` / `#151f3d` / `#d6e0ff` | same grays |
| `--p7` / `--p7b` / `--p7t` | Lavender | `#a99af0` / `#e6e1fb` / `#2e2654` | `#8f86c2` / `#26233a` / `#e2ddf5` | `#a99af0` / `#25203f` / `#e9e4ff` | same grays |
| `--p8` / `--p8b` / `--p8t` | Dark green | `#2e8a4a` / `#c6ebd1` / `#0f3a1d` | `#4f9a62` / `#16301e` / `#d4ecd9` | `#3fae62` / `#12301c` / `#d2f3dc` | same grays |

Sources: Golf style.css:158-182; Poker 309-332; Night 379-402; Focus 436-459 (every `--pN` = `--f-edge`, every `--pNb` = `--f-fill`, every `--pNt` = `--f-text`). Pool does not touch the palette: its player and seat colors are Golf's.

### 2.3 Seat colors

Seat colors are the same for everyone at a table (style.css:244-282). They are aliases:

| Seat | Strong / pale / text | Alias of | "On" color (text on the solid strong color, used by the graph's tags) | Golf | Poker | Night | Focus |
|---|---|---|---|---|---|---|---|
| 0 | `--s0` / `--s0b` / `--s0t` | `--p1*` | `--s0on` | `#fff` | `#fff` | `#fff` | `#cfcfcf` |
| 1 | `--s1*` | `--p2*` | `--s1on` | `#fff` | `#fff` | `#fff` | `#cfcfcf` |
| 2 | `--s2*` | `--p3*` | `--s2on` | `var(--p3t)` = `#634c1a` | `#fff` | `var(--p3b)` = `#352b0f` | `#cfcfcf` |
| 3 | `--s3*` | `--p4*` | `--s3on` | `#fff` | `#fff` | `#fff` | `#cfcfcf` |
| 4 | `--s4*` | `--p5*` | `--s4on` | `#fff` | `#fff` | `#fff` | `#cfcfcf` |
| 5 | `--s5*` | `--p6*` | `--s5on` | `#fff` | `#fff` | `#fff` | `#cfcfcf` |
| 6 | `--s6*` | `--p7*` | `--s6on` | `var(--p7t)` = `#2e2654` | `#fff` | `var(--p7b)` = `#25203f` | `#cfcfcf` |
| 7 | `--s7*` | `--p8*` | `--s7on` | `#fff` | `#fff` | `#fff` | `#cfcfcf` |

Sources: style.css:246-279 (aliases and Golf on-colors; Pool the same), 333-334 (Poker), 403-404 (Night), 460-467 (Focus). The graph's end tags read them as `var(--s{n}on)` (board.js:2584).

**Re-pointing "mine" at the table.** Inside the board, `--p1`/`--p1b`/`--p1t` are re-pointed at the viewer's own seat: `.board[data-seat="N"] { --p1: var(--sN); --p1b: var(--sNb); --p1t: var(--sNt) }` for N = 1...7 (style.css:531-565). Seat 0 needs no rule. Everything inside the board that uses `--p1` or `.c-p1` (selection outlines, Confirm, action bar, focus rings) therefore takes the viewer's seat color. The seat aliases are not affected: `--s0: var(--p1)` is declared on `:root`, where it is resolved against the root's `--p1` and then inherited as a finished value, so `--s0` (and `.c-s0`) stay the theme's blue inside the board for every viewer. In a native implementation: seat colors are fixed per theme; "mine" (`p1`) is a per-table alias of the viewer's seat color; outside the table "mine" is blue.

The same resolution rule applies to every alias declared on `:root` (`--on-bg`, `--flame-edge`, `--p1-edge`, `--p3-edge`, `--sNon`): they follow the theme, never a local override. `--p1-edge` is therefore always derived from the theme's blue, even at the table.

### 2.4 The context triple `--c` / `--c2` / `--ct` and the color classes

Every surface draws itself from three context properties: `--c` (strong: border), `--c2` (pale: fill), `--ct` (text on the fill). Stickers inside a surface read `--fill` and `--stroke`, which the surface sets (section 4.10).

Default on `:root`: `--c: var(--fw); --c2: var(--fw3); --ct: var(--fw-text)` (style.css:193-195).

| Class | `--c` | `--c2` | `--ct` | Source |
|---|---|---|---|---|
| `.c-fw` | `--fw` | `--fw3` | `--fw-text` | style.css:203-207 |
| `.c-p1` ... `.c-p4` | `--pN` | `--pNb` | `--pNt` | style.css:573-592 |
| `.c-s0` ... `.c-s7` | `--sN` | `--sNb` | `--sNt` | style.css:491-530 |
| `.c-silver` / `.c-bronze` (second and third on the split recap's podium; **not themed**: the same on every theme) | `#a7b1bb` / `#d2812f` | `#eef1f4` / `#f9e4cc` | `#4a545e` / `#6e421a` | style.css:594-603 |
| `.c-passplay` (always written together with `.c-s7`) | Golf only: `--fw` / `--fw3` / `--fw-text`. On Pool and the dark themes the rule does not apply and `.c-s7` (dark green) shows. | | | style.css:568-572 |
| `.chip[aria-pressed="true"]` | `--p1` | `--p1b` | `--p1t` | style.css:1451-1455 |
| `.queue-pill` (Ranked) | `--p3` | `--p3b` | `--p3t` | style.css:5986-5988 |
| `.queue-pill.quick` (Quick Play) | `--s4` | `--s4b` | `--s4t` | style.css:6101-6108 |
| `.queue-pill.race` (Puzzle Rush, Rule Draft) | `--s5` | `--s5b` | `--s5t` | style.css:11806-11813 |
| `.queue-pill.invite-pill`, `.social-dialog`, `.actionbar` | `--p1` | `--p1b` | `--p1t` | style.css:6138-6140, 6203-6205, 6321-6323 |
| `.queue-pill.flag-pill` (a flag earned) | `--p4` | `--p4b` | `--p4t` | style.css:6158-6165 |
| `.queue-pill.flag-pill.record-pill` / `.lost` (a record taken / lost) | `--p3` / `--p2` | `--p3b` / `--p2b` | `--p3t` / `--p2t` | style.css:10862-10869, 10875-10882 |

The home screen's five tabs show the intended use (tabs.js:7-13): Flags `c-p4` (purple), You `c-p1` (blue), Play `c-p3` (yellow), Watch `c-s4` (orange), Aces `c-p2` (red); neutral things are `c-fw`. Ways to play keep their colors everywhere (button, queue pill, table badge): Ranked yellow, Quick Play orange, the limited-time modes dark blue (`c-s5`) (app.js:1243-1246; list in I).

### 2.5 Derived colors (`color-mix`) used by shared components

`color-mix(in srgb, A p%, B)` = `A * p + B * (1 - p)` per channel.

| Where | Expression | Golf | Poker | Night | Focus | Source |
|---|---|---|---|---|---|---|
| `.btn`, `.chip` border, dark themes only (light themes keep `var(--c)`) | `color-mix(in srgb, var(--c) 30%, var(--c2))` | n/a | see next table | see next table | `#262626` | style.css:488-490 |
| `.icon-btn` sticker outline, dark themes only (light themes: `var(--ink)` `#333`) | `color-mix(in srgb, var(--ink) 50%, var(--paper))` | n/a | `#828476` | `#7c887d` | `#757575` | style.css:986-988 |
| `.pill.rule-state.near` background, dark themes | `color-mix(in srgb, var(--c) 40%, var(--c2))` | n/a | per class | per class | `#2b2b2b` | style.css:234-237 |
| `.tag.my-turn` pulse target, `.actionbar.my-turn` | `color-mix(in srgb, var(--c) 93%, black)` | per class | per class | per class | `#454545` | style.css:2146, 6362 |
| Drop-target wash | `color-mix(in srgb, var(--p1) 14%, transparent)` = `--p1` at 14% alpha (Your Deck's card under the carried one: 34%) | | | | | style.css:3348, style.css:10571, 10618 |
| Text-emote button border | `color-mix(in srgb, var(--ink) 25%, var(--paper))` | `#cccccc` | `#4d544a` | `#47554c` | `#424242` | style.css:4053, 4260 |
| Empty emote bar note | `color-mix(in srgb, var(--ink) 55%, var(--paper))` | `#8f8f8f` | `#8d8e7f` | `#869287` | `#7f7f7f` | style.css:8371 |
| `.tally`, `.stat-tiles > div`, `.series-info` well, dark themes (light themes: `rgb(255 255 255 / 0.55)`) | `color-mix(in srgb, var(--c2) 55%, #000)` | n/a | per class | per class | `#0c0c0c` | style.css:5638, 5643-5645, 6568, 9499-9503 |
| `.rule-check` unchecked outline | `color-mix(in srgb, var(--c) 55%, var(--c2))` | per class | per class | per class | `#333333` | style.css:5760 |
| `.queue-pill.open` border | `color-mix(in srgb, var(--p3) 45%, var(--p3b))` | `#fada7b` | `#78602b` | `#866b18` | `#2d2d2d` | style.css:6078 |
| `.queue-pill.quick.open` / `.race.open` border | the same 45% mix of `--s4` / `--s5` | `#fcb77f` / `#849add` | `#774724` / `#2a3b66` | `#8c5125` / `#2d4382` | `#2d2d2d` | style.css:6117-6119, 11823-11825 |
| `.queue-pill.invite-pill` border | `color-mix(in srgb, var(--p1) 45%, var(--p1b))` | `#93d5f4` | `#33536f` | `#2c5e85` | `#2d2d2d` | style.css:6135 |
| `.flag-pill .queue-accept` border (the strokes are the other way round: the pill is full color, its button quiet) | `color-mix(in srgb, var(--p4) 45%, var(--p4b))`; record pill the same with `--p3` / `--p2` | `#db8bf4` | `#573f68` | `#6a3680` | `#2d2d2d` | style.css:6166-6170 |
| `.record-pr` border | `color-mix(in srgb, var(--c) 45%, var(--c2))` | per class | per class | per class | `#2d2d2d` | style.css:6862 |
| Light row lines: sub-rules, match tables, `.mh-rule` | `color-mix(in srgb, var(--c) 45%, transparent)`; stats and compare tables 30%; standings 35% of `--fw`; puzzle moves 40% of `--gray` | alpha | alpha | alpha | alpha | style.css:1896-1901, 8988-8990, 10432-10434, 9912-9917, 11000-11002 |
| Opened pill's quiet line of text | `color-mix(in srgb, var(--ct) 75%, transparent)` | alpha | alpha | alpha | alpha | style.css:6054-6060 |
| Start a Game's scrim | `color-mix(in srgb, var(--ink) 35%, transparent)` | `#333` at 35% | `#ece4cf` at 35% | `#e4eee0` at 35% | `#dcdcdc` at 35% | style.css:7612-7618 |
| Offline friend's avatar | fill `oklch(from --c2 l calc(c * 0.4) h)` 75% over `--c2`; outline the same of `--c` over `--c2`; shadow at `--shadow-alpha * 0.75` | computed | computed | computed | computed | style.css:7810-7814, 7816-7819 |
| `.callout-hint` (a prompt's second line) | `color-mix(in srgb, var(--c) 30%, #fff)` | per class | per class | per class | per class | style.css:3472 |

Resolved per color class (strong `--c`, pale `--c2`). Pool differs from Golf only in fw: 45% `#7cdbd6`, 55% `#6cd6cf`, turn pulse `#20b0a7`.

| Class | Poker 30% (button border) | Night 30% (button border) | Poker 40% / 45% / 55% | Night 40% / 45% / 55% | Golf 45% / 55% | Poker well (c2 55% black) | Night well |
|---|---|---|---|---|---|---|---|
| fw | `#24543d` | `#234d31` | `#285c42` / `#2a6045` / `#2d674b` | `#275637` / `#295b3a` / `#2d643f` | `#9fe678` / `#97e36e` | `#0d2218` | `#0d1a11` |
| p1 | `#2b465d` | `#244d6d` | `#304e69` / `#33536f` / `#385b7b` | `#2a587d` / `#2c5e85` / `#326a96` | `#93d5f4` / `#88cdf3` | `#0f1820` | `#0b1720` |
| p2 | `#602e2b` | `#6c302e` | `#6c3330` / `#733632` / `#7f3b37` | `#7c3734` / `#853a37` / `#95413e` | `#f69792` / `#f58b86` | `#201110` | `#200f0e` |
| p3 | `#624e24` | `#6b5615` | `#715a29` / `#78602b` / `#876b2f` | `#7d6417` / `#866b18` / `#97791a` | `#fada7b` / `#fbd86a` | `#1e180d` | `#1d1808` |
| p4 | `#493658` | `#552d68` | `#523c63` / `#573f68` / `#604673` | `#633378` / `#6a3680` / `#783d90` | `#db8bf4` / `#d87ff3` | `#19131f` | `#180e1f` |
| p5 (s4) | `#633b20` | `#71421f` | `#704323` / `#774724` / `#854f28` | `#834c23` / `#8c5125` / `#9e5c29` | `#fcb77f` / `#fcaf70` | `#20140c` | `#20130a` |
| p6 (s5) | `#253357` | `#25376b` | `#283861` / `#2a3b66` / `#2d4170` | `#2a3f7a` / `#2d4382` / `#324b91` | `#849add` / `#748ed8` | `#0e131f` | `#0c1122` |
| p7 (s6) | `#464163` | `#4d4574` | `#504b70` / `#555077` / `#605985` | `#5a5186` / `#60578f` / `#6e63a0` | `#cbc1f6` / `#c4baf5` | `#151320` | `#141223` |
| p8 (s7) | `#275032` | `#205631` | `#2d5a39` / `#30603d` / `#356a43` | `#246238` / `#26693c` / `#2b7543` | `#82bf94` / `#72b687` | `#0c1a11` | `#0a1a0f` |

Turn-pulse target (`--c` 93% + black 7%), Golf: fw `#6bc63d`, p1 `#4d9ede`, p2 `#e4514d`, p3 `#edbd1e`, p4 `#bb40e0`, p5 `#ed8028`, p6 `#2c4fb4`, p7 `#9d8fdf`, p8 `#2b8045`. Formula for any theme: each channel x 0.93.

### 2.6 Rule-state pills (`.pill.rule-state`)

| State | Light themes (Golf, Pool) | Dark themes | Source |
|---|---|---|---|
| base | background `--ct`, text `--c` | same | style.css:222-225 |
| `.active` | background `--ct`, text `--paper` (white) | background `--ct`, text `--paper` (the dark page color) | style.css:228-231 |
| `.near` ("one move away") | background `--c`, text `--c2` | background `color-mix(in srgb, var(--c) 40%, var(--c2))`, text `--ct` | style.css:234-243 |

### 2.7 Card and suit colors (literals outside the token set)

C1 owns card layout; the colors are listed here because they are part of the palette. Since patch 1.6.0 (`31e4301`) a card face is drawn from two colors of its own, `--card-1` (the border, and the inside of the rank and suit) and `--card-2` (the paper, and the edge of the rank and suit), no longer from `--ink` / `--red` / `--paper` (style.css:2800-2880). Pool uses Golf's column.

| Item | Golf, Pool `--card-1` / `--card-2` | Poker, Focus | Night | Source |
|---|---|---|---|---|
| Black suits | `#333333` / `#e8e8e8` | `#70726c` / `#1e211f` | `#a2aca0` / `#1e211f` | style.css:2805-2814, 2823-2828, 2836-2840 |
| Red suits | `#f47979` / `#fde6e6` | `#9c504c` / `#2f1c1c` | `#d46c64` / `#2f1c1c` | style.css:2815-2820, 2829-2834, 2841-2845 |
| High contrast: diamonds (orange) | `#f4a467` / `#fdeee3` | `#9c6840` / `#2f2319` | `#d48b53` / `#2f2319` | style.css:2848-2853, 2860-2865, 2872-2876 |
| High contrast: clubs (blue) | `#79b2f4` / `#e6f1fd` | `#4c719c` / `#1c252f` | `#6498d4` / `#1c252f` | style.css:2854-2859, 2866-2871, 2877-2881 |
| Card contact shadow | `rgb(20 60 10 / 0.26)` in every theme | | | style.css:3269 |
| Hot drop target wash | `rgb(255 203 32 / 0.3)` in every theme | | | style.css:3358 |

**A suit's own colors away from a card** (Your Deck's suit headings `.deck-suit-head`, and a card named in a sentence `.pz-card`): the symbol is a sticker outlined in the suit color (`--suit`) and filled with the card's paper (`--fill`).

| Suit | Golf, Pool `--suit` / `--fill` | Poker, Night | Focus | Source |
|---|---|---|---|---|
| Spades, clubs | `--ink` / `#e7e7e7` | `--ink` / `#1e211f` | `--ink` / `#1e211f` | style.css:10473-10486, 10487-10489, 11084-11091, 11099-11101 |
| Hearts, diamonds | `--red` `#f47979` / `#fce5e5` | `#f08a86` / `#2e1c1c` | `#c25e59` / `#2e1c1c` | style.css:10490-10501, 11102-11112 |
| High contrast diamonds | `#e8782a` / `#fcede2` | `#f2a061` / `#2e2219` | same as Poker | style.css:10502-10513, 11113-11124 |
| High contrast clubs | `#3f7fd6` / `#e5f0fc` | `#7fb0f2` / `#1c242e` | same as Poker | style.css:10506-10517, 11117-11128 |

Other hard-coded colors in shared components: `#fff` text on style.css:1516 (`.pill`), style.css:1504 (`.new-tag`), style.css:3433 (`.callout`), style.css:3371 (`.move-label`), style.css:4402 (`.spectator-emote`), style.css:8542 (`.flag-new`), style.css:6706 (`.rank-move`); `.guide-shot` background `#fff` (style.css:1496); the well `rgb(255 255 255 / 0.55)` (style.css:5638, 6568, 9499); `.rule-card` divider `rgb(0 0 0 / 0.08)` (style.css:5717); `.turn-label` `#000` with `mix-blend-mode: multiply`, or `#fff` while it is someone's turn (style.css:2074-2092, 2116-2120); streak flame glows `rgb(255 140 40 / ...)`, `rgb(255 210 90 / ...)`, `rgb(255 160 50 / ...)`, `rgb(255 220 100 / ...)` (style.css:2490-2501); the shade of the Tutorial's coach and of Rule Draft `rgb(0 0 0 / 0.6)` with `#fff` lettering (style.css:11356, 11960, 11989-12058); a puzzle move's good mark `#6fd13f` (style.css:11010: written `var(--bg-stroke, #6fd13f)`, and `--bg-stroke` is defined nowhere, so it is this green on every theme, Focus included).

### 2.8 Non-color tokens

| Token | Value | Role | Source |
|---|---|---|---|
| `--u` | section 1.1 | Unit scale | style.css:141, 201, 6282 |
| `--text` | `"FOT-Seurat Pro", "Hiragino Maru Gothic ProN", "Arial Rounded MT Bold", system-ui, sans-serif` | Display and body face | style.css:185-186 |
| `--round` | `"SF Pro Rounded", ui-rounded, "FOT-Seurat Pro", "Arial Rounded MT Bold", system-ui, sans-serif` | Sticker numerals | style.css:187-189 |
| `--spring` | `cubic-bezier(0.34, 1.56, 0.64, 1)` | The overshooting ease used by almost every entrance and press. Peaks at 1.098 (9.8% overshoot) at 57% of the duration. | style.css:190 |
| `--glide` | `cubic-bezier(0.22, 1, 0.36, 1)` | "A soft landing with no bounce (the tab bar, pages coming to rest)" | style.css:192 |
| `--scrim-blur` | `blur(3px)` | Backdrop blur behind scrims | style.css:127 |

Component-scoped custom properties (set per element, not themes): `--fill`, `--stroke`, `--sw`, `--shx`, `--shy`, `--tilt`, `--ix`, `--iy`, `--ir`, `--idle-d`, `--idle-delay`, `--idle-scale`, `--grain-scale` (section 4); `--card-1`, `--card-2`, `--rim`, `--skin-tint`, `--skin-ink`, `--sh`, `--fly` (2.9); `--i`, `--n`, `--p` (stagger indexes), `--at` (which tab a strip's pointer stands at), `--t` (animation time offset for redraws), `--sheet-tail`, `--safe-top`, `--page-w`, `--club-fill`, `--club-stroke`.

### 2.9 Card surface: the tokens and layers under C1's cards

A front face is a stack; C1 §2 describes it as laid out. The design-system parts, bottom to top:

| Layer | What it is | Source |
|---|---|---|
| Face image | `card-face-<color>[-dark|-night].png`: paper `--card-2`, border `--card-1`, stretched to the box (`.face { inset: -0.1rem }`) | style.css:2776-2783, 2805-2814 |
| Custom color | `.skin::before`: `--skin-tint` over the paper, `inset: 0.7rem; border-radius: 1.1rem`. The face's `--card-2` becomes the tint; `.inked` sets `--card-1: var(--skin-ink)` | style.css:10668-10675, 10684-10686, 10687-10689 |
| Picture | `.art`: a whole-face image (`card-art-*.png`) with one hard shadow `0.33rem` right and down, `--shadow` | style.css:3150-3159 |
| Edges of the marks | `.marks.edge`: rank, suit and the 6/9 bar filled and stroked in `--card-2` (`0.8rem` centered stroke = 4 px outside), the layer blended `mix-blend-mode: overlay` | style.css:3059-3061, 3084-3088 |
| Marks | `.marks`: the same shapes in `--card-1`, no stroke | style.css:3050-3058, 3078-3083, 3130-3133 |
| Border again | `.rim`: the border alone (`card-rim-*.png`) over everything, "so nothing there, nor the shadow it casts, ever shows on the border" | style.css:3219-3224 |
| Grain | `::before` `card-grain-dark.png`, `mix-blend-mode: color-burn`, opacity 0.65; `::after` `card-grain-light.png`, `overlay`, opacity 0.65. Dark themes, and a card with a dark color of its own (`.skin.inked`): 0.2 and 0.33 | style.css:3229-3262 |

- **The picture's shadow points down-right on screen** whatever the card's angle: `--turn = --rot + --lean + --fly`, `shx = sh * (cos turn + sin turn)`, `shy = sh * (cos turn - sin turn)` (style.css:3172-3176). `--fly` is a registered `<angle>` property animated with a card's flight (style.css:3162-3166; motion.js:292-303).
- A puzzle card (`.puzzle`) swaps the face and rim for `card-face-*-puzzle.png` / `card-rim-*-puzzle.png` and masks the grain with the face (style.css:2913-2917, style.css:2962-2969). The ripped five is C1's.
- Focus shows the marks once, centered, at scale 1.6 (style.css:6963-6973).

---

## 3. Typography

### 3.1 Font faces

| # | `font-family` | Weight | `src` order | Extra | Source |
|---|---|---|---|---|---|
| 1 | `"FOT-Seurat Pro"` | 700 | `local("FOT-Seurat Pro B")`, `local("FOT-SeuratPro-B")`, `url(fonts/seurat-pro-b.woff2)` | `font-display: block` | style.css:6-14 |
| 2 | `"FOT-Seurat Pro"` | 700 | `local("SF Pro Rounded Bold")`, `local("SFProRounded-Bold")`, `url(fonts/sf-pro-rounded-bold.woff2)` | `unicode-range: U+2026; font-display: block` | style.css:19-28 |
| 3-8 | `"Golf Rough Seurat 14"`, `20`, `28`, `40`, `56`, `80` | `600 900` (one file answers every weight in the range) | `url(fonts/seurat-pro-b-rough-<n>.woff2)` only: "Never taken from the computer: no local() source" | `font-display: block` | style.css:33-68 |
| 9-14 | `"Golf Rough Round 14"`, `20`, `28`, `40`, `56`, `80` | `600 900` | `url(fonts/sf-pro-rounded-bold-rough-<n>.woff2)` only | `font-display: block` | style.css:69-104 |
| 15 | `"SF Pro Rounded"` | 700 | `local("SF Pro Rounded Bold")`, `local("SFProRounded-Bold")`, `url(fonts/sf-pro-rounded-bold.woff2)` | `font-display: block` | style.css:105-113 |
| 16 | `"SF Pro Rounded"` | 800 | `local("SF Pro Rounded Heavy")`, `local("SFProRounded-Heavy")`, `url(fonts/sf-pro-rounded-heavy.woff2)` | `font-display: block` | style.css:114-122 |

**The rough cuts (faces 3-14)** are the sticker fonts with the paper edge in the outlines themselves; section 4.4 says which text gets which cut.

**The ellipsis fix (face 2).** Seurat is a Japanese face whose ellipsis floats at mid-height. Face 2 is declared after face 1 under the same family name and restricted to U+2026, so the single character "…" is drawn from SF Pro Rounded Bold (dots on the baseline) everywhere Seurat is used. This covers typed "…" and the ellipsis the browser adds for `text-overflow: ellipsis` (style.css:15-18). It does not apply inside a rough Seurat cut, which has a family name of its own.

**Only one Seurat weight exists.** Every rule that asks for Seurat at another weight (`font: 800 12px var(--text)` at style.css:2562; `font: 1.4rem/1.2 var(--text)` with normal weight at style.css:4823-4827; weight 600 at style.css:1903-1908, 9862-9864, 11026-11030, 12088-12090, 12139-12144; `font-weight: 800` at style.css:7120-7122) is rendered with the 700 "B" face, since it is the only face declared. `UNVERIFIED:` whether the browser applies synthetic bolding for the 800 requests; compare `.cycle-name text` against a screenshot.

**Loading.** Fonts use `font-display: block`; the first page waits, at most 1.5 s, for both smooth families and for the rough cuts Round 14, 20, 28, 40, 56 and Seurat 14, 56, "so no sticker is first drawn smooth" (app.js:5704-5709). The logo stays at `opacity: 0` (`.logo.pending`) until `Golf Rough Seurat 56` is loaded or 4 s have passed (ui.js:771-783; style.css:1004-1006). index.html:26-31 preloads `seurat-pro-b`, `sf-pro-rounded-bold`, and the rough cuts Round 20, Round 40, Seurat 14, Seurat 56. Natively the fonts are bundled, so none of this waiting is needed.

### 3.2 Where each family is used

- **`--text` (Seurat 700)** is the body font: `body { font: 700 1.6rem/1.4 var(--text); color: var(--on-bg); -webkit-font-smoothing: antialiased }` (style.css:625-629). Every label, button, title, hint, table and paragraph is Seurat Bold unless listed below. `button, input, select { font: inherit; color: inherit }` (style.css:747-752).
- **`--round` (SF Pro Rounded)** is for "sticker numerals only (score, pts, card ranks), as in Figma" (style.css:187). Every use:

Rows marked † are stickers, so at run time their family is the rough cut nearest their size (4.4).

| Selector | `font` | Extra | Source |
|---|---|---|---|
| `.credit` | `700 1.6rem/1` | | style.css:1170 |
| `.turn-label` | `800 1.2rem/1` | `letter-spacing: 0.03em; text-transform: uppercase` | style.css:2082-2084 |
| `.score` (family only) | | | style.css:2233 |
| `.score .digits .stk` † | `700 4.8rem/1` | `letter-spacing: -0.144rem` | style.css:2245-2246 |
| `.score .pts` † | `700 2rem/1` | `letter-spacing: -0.06rem` | style.css:2262-2263 |
| `.tag-score .odds .stk` † | `700 1.5rem/1` | `letter-spacing: 0` | style.css:2287-2288 |
| `.corner b` (card rank) † | `700 1.94rem/0.72` | `letter-spacing: -0.06rem` | style.css:3078-3083 |
| `.result-title .word` † | `700 5rem/1` | `letter-spacing: -0.03em` | style.css:4782-4790 |
| `.watch-badge .stk` † | `700 1.6rem/1` | | style.css:5130 |
| `.end-tag b` | `700 1.15rem/1` | | style.css:5262 |
| `.eval-tip b` (family only) | | | style.css:5305 |
| `.ready-tile b` | `700 2rem/1` | | style.css:5365 |
| `.rank-sticker` † | `700 3.8rem/1` | | style.css:5438 |
| `.clock-num` (action bar's move clock) † | `700 3.4rem/1.1` | | style.css:6342-6348 |
| `.board-row .rank` † | `700 3rem/1` | | style.css:6502 |
| `.board-row .rate` | `700 2.4rem/1` | `letter-spacing: -0.04rem` | style.css:6515-6516 |
| `.lead-num .stk` † / `.lead-stack > .stk.pts` † | `700 3.8rem/1` (other rows `2.9rem`) / `700 1.4rem/1` (`1.2rem`) | | style.css:6613-6617, 6630-6636 |
| `.rank-move` | `700 1.3rem/1.2` (`.new` `1.1rem`) | `letter-spacing: 0.02em` (`0.06em`) | style.css:6697-6712, 6713-6716 |
| `.board-row .rate .streak-now` | `700 1.4rem/1` | | style.css:6733-6740 |
| `.stat-rate .stk` † | `700 6.4rem/1` | | style.css:6549 |
| `.stat-tiles b` | `700 2rem/1.2` | | style.css:6572 |
| `.record-value` † | `700 4.4rem/1` | | style.css:6814 |
| `.record-pr-value` † | `700 3.2rem/1` | | style.css:6871 |
| `.tab-title` (arched titles) † | `700 3.6rem/1.1`; `.section` `2.6rem` | | style.css:7297-7306, 9080-9085 |
| `.pb-score` † | `700 1.7rem/1` (at the table `2.6rem`) | | style.css:7750-7758, 8878-8881 |
| `.mh-streak-n` † | `700 2.2rem/1` | | style.css:8003-8007 |
| `.wc-score` † | `700 3.8rem/1` (two players `3.2rem`) | | style.css:8127-8134 |
| `.flag-new` (NEW pill) | `700 1.5rem/1.2` | `letter-spacing: 0.06em` | style.css:8533-8548 |
| `.flag-pct` † | `700 2.8rem/1` | | style.css:8678-8681 |
| `.pb-rank` | `700 1.7rem/1` | | style.css:8847-8853 |
| `.pts-inline` † | `700 2rem/1` (unit `1.3rem`) | unit `letter-spacing: -0.04rem` | style.css:8961-8972, 8973-8978 |
| `.round-num` | `700 1.5rem/1` | | style.css:9994-10005 |
| `.tile-points` † | `700 3.6rem/1` (unit `1.5rem`) | | style.css:10159-10164, 10165-10169 |
| `.friend-pts` † | `700 2.6rem/1` (unit `1.3rem`) | | style.css:10735-10742, 10746-10750 |
| `.pz-move-place` / `.pz-move-pts` | `700 2rem/1` / `700 1.7rem/1.1` | | style.css:11017-11022, 11036-11041 |
| `.pz-level-word` † / `.pz-level-num` † | `700 1.7rem/1` / `700 4rem/0.95` | | style.css:11222-11225, 11229-11236 |
| `.pz-orb > span` | `700 1.4rem/1` | | style.css:11263-11278 |
| `.tutor-values .tv-dots` / `.tv-pts` † | `700 2rem/1` / `700 2.6rem/1` | dots `letter-spacing: 0.05rem` | style.css:11500-11503, 11505-11513 |
| `.race-count .stk` † / `.race-flash-pts .stk` † | `700 7rem/1` (before the start `9rem`) / `700 5rem/1` | | style.css:11591-11594, 11770-11773, 11887-11890 |
| `.tournament-host summary` | `800 1.6rem/1.4` | | style.css:7130 |

Weight 800 (SF Pro Rounded Heavy) now reaches the screen only in `.turn-label` and `.tournament-host summary`; its other rules (`.watch-streak`, `.section-title`, `.bracket-section h3`, `.bracket-round h4`) match no markup (12.2).

- `td { font-family: var(--text) }` and `.tally b { font-family: var(--text) }` explicitly keep Seurat (style.css:1893, 5697).

### 3.3 Shared text styles (Seurat 700 unless noted)

| Style | Size / line-height | Color | Other | Source |
|---|---|---|---|---|
| Body | `1.6rem (16) / 1.4` | `--on-bg` | | style.css:626-627 |
| Logo letters | `6.4rem (64) / 1` | per letter | text sticker, section 5.2 | style.css:999 |
| `.tab-title` (page titles, arched sticker letters) | `3.6rem (36) / 1.1`, Rounded | `--p1b` in `--p1` | section 5.2 | style.css:7297-7306 |
| `.tab-sub` (the line under a title) | `1.45rem / 1.3` | `--ct` | `margin-top: 0.4rem` | style.css:7321-7325 |
| `.boxed > .box-label` (a box's name on its edge) | `1.5rem / 1.4` | `--c2` with a `0.5rem` `--c` stroke | section 5.21 | style.css:7337-7347 |
| `.page-title` (h1) | `2.4rem (24) / 1.1` | `--on-bg` | **Dead** since 1.5.0: titles are `.tab-title` | style.css:1047-1052 |
| `.hint` | `1.6rem / 1.4` | `--accent`; `.hint.dark` `--on-bg2`; inside `.sheet`, `.summary`, `.modal`, and `.panel .hint.dark`: `--c` | | style.css:1087-1091, 1110-1121 |
| `.loading`, `.empty` | body size | `--on-bg2` (inside a sheet: `--c`) | `padding: 4rem 1.6rem; text-align: center` | style.css:894-899, 1118-1121 |
| `.btn` | `2.4rem (24) / 1` | `--ct` | section 5.3 | style.css:1201 |
| `.btn .sub` | `1.6rem` | `--c` | `margin-top: 0.8rem; display: block` | style.css:1268-1273 |
| `.field` value | `2.4rem / 1` (inputs `line-height: 1.4`) | `--ct` | | style.css:1305, 1331 |
| `.field > .label` | `1.6rem / 1.4` | `--c2` with a `0.5rem` `--c` stroke | section 5.4 | style.css:1311-1321 |
| `.chip` | `1.6rem / 1.4` | `--ct` | | style.css:1441 |
| `.panel h2, .panel h3` | `2rem (20) / 1.2` | inherits `--ct` | `margin-bottom: 0.8rem` | style.css:1465-1469 |
| `.pill` | `1.3rem (13)`, inherits line-height 1.4 | `#fff` on `--c` | | style.css:1509-1519 |
| `.new-tag` | `0.8rem (8) / 1.4` | `#fff` on `--p2` | | style.css:1498-1508 |
| `.list-item strong` | `2rem / 1.2` | `--ct` | `overflow-wrap: anywhere` | style.css:1832-1837 |
| `.list-item small` | `1.3rem / 1.4` | `--ct` at `opacity: 0.75` | | style.css:1838-1843 |
| `table` | `1.4rem (14)` (match tables, standings, stats cards `1.3rem`) | inherits | | style.css:1869-1873, style.css:8983-8985, 10238-10240, 10418-10420 |
| `details > summary` | `1.6rem` | inherits | prefix "▸ " closed, "▾ " open | style.css:1926-1940 |
| `.sheet-head h2` | `2.4rem / 1.1` | `--ct` | | style.css:5590-5594 |
| `.sheet-head h2 .sheet-sub` | `700 1.5rem/1.3` | `opacity: 0.75` | `display: block; margin-top: 0.4rem` | style.css:3886-3891 |
| `.sheet h3` | `1.6rem` | `opacity: 0.7` | `margin: 1.8rem 0 0.8rem` | style.css:5595-5599 |
| `.close-btn` label | `1.6rem / 1.2` | `--ct` | | style.css:5619-5621 |
| `.modal h2` | `2.2rem (22)` | | | style.css:5420-5422 |
| `.social-dialog` | `700 1.6rem/1.4`; `h2` `2.4rem / 1.15` | `--p1t` | | style.css:6201, 6252-6256 |
| `.toast` | `1.4rem (14) / 1.3` | `--ink` | left-aligned | style.css:5890-5892 |
| `.queue-text b` / `small` | `1.3rem` / `1.1rem`, `line-height: 1.15`; open pill `1.6rem` / `1.2rem` | `--ct`; `small` at `opacity: 0.75` (open pill: `--ct` at 75% alpha, the opponent's name full) | | style.css:5999-6016, 6052-6070 |
| `.menu-list .btn` / `.pref` | `2rem` / `1.7rem` | | | style.css:5798-5807 |
| `.pref-value` | `700 1.5rem/1.5` | `--paper` on `--c` | | style.css:5814-5827 |
| `.rule-section` | `1.5rem`, `opacity: 0.7` | | `margin: 1.6rem 0 0.2rem` | style.css:5788-5792 |
| `.form-wrap h1` / `h2` | `2.8rem` / `2rem` | | privacy page only | style.css:1987-1994 |

### 3.4 Text outline techniques

Four techniques draw outlined text. In the stroked ones the stroke is centered on the glyph outline and painted **under** the fill (`paint-order: stroke fill`), so the visible outline outside the letter is **half** the declared stroke width and the letter's own shape is not thinned. "Edge" says whether the letters have the rough paper edge (4.4).

| Technique | Declared stroke | Visible outline | Rough edge | Shadow | Used by | Source |
|---|---|---|---|---|---|---|
| Text sticker `.stk` | `-webkit-text-stroke: var(--sw, 0.6rem) var(--stroke, var(--paper))` | `--sw / 2` (default 0.3rem = 3) | yes | hard, 0.3rem (a black copy, 4.3) | score digits, logo, titles, results, records (section 4.3) | style.css:836-845 |
| Stroked label (no sticker) | `-webkit-text-stroke: 0.5rem var(--c)`; text color `--c2` | 0.25rem (2.5) | yes (Seurat 14) | none | `.field > .label`, `.rules-box > .label` (stroke `--fw`, text `--fw3`), `.boxed > .box-label`, `.emote-box > .box-label` | style.css:1311-1321, 1671-1680, 7337-7347, 8334-8343 |
| The same label, left smooth | `0.5rem` as above | 0.25rem | **no**: its class is not in `ROUGH_TEXT` (**Quirk**) | none | `.tutor-label` | style.css:11397-11407 |
| Card rank | `-webkit-text-stroke: 0.8rem var(--card-2)` on the edge layer, which is blended as an overlay (2.9) | 0.4rem | yes | none | `.marks.edge .corner b` (the Tutorial's small cards `1.2rem`) | style.css:3084-3088, 11493-11495 |
| Streak number | `-webkit-text-stroke: 0.4rem var(--flame-edge)`; text color `--flame` | 0.2rem (`.streak-now` `0.25rem` declared) | no | none | `.board-row .rate .streak-num` | style.css:6582-6586, 6742-6745 |
| SVG text on an arc | `stroke: var(--c); stroke-width: 3.2px; stroke-linejoin: round; paint-order: stroke fill`; `fill: var(--c2)`; `font: 800 12px var(--text); letter-spacing: 0.16em`; plus `drop-shadow(0.15rem 0.15rem 0 var(--shadow))` on the SVG | 1.6 SVG units | no | 0.15rem | `.cycle-name text` | style.css:2550-2572 |
| Ring of shadows (no stroke) | sixteen `text-shadow`s of `--black` at radius `0.225rem`, every 22.5 degrees, over four `0.04rem` ones of the text's own color | 0.225rem | no | none | `.summary.floating .result-title small` (text `--paper`) | style.css:5041-5068 |

**Corners.** The design asks for flat-cut corners on every outlined text (Figma "join: bevel"), declared as `stroke-linejoin: bevel` (style.css:9117-9132). The source notes that "Chrome joins a text's stroke with a miter whatever it is asked for" (style.css:5038-5041), and the rough font cuts are drawn as one smooth closed curve with no corners, partly so that a mitered outline throws no spikes (tools/design/roughen.py:282-287). For the port: bevel joins on text outlines, round joins on icon outlines. `UNVERIFIED:` which join Safari draws.

### 3.5 Numerals

- Elsewhere numerals use each font's default figures.
- Sticker numbers are built one character per sticker (`stickerText(text, { split: true })`), with negative letter-spacing or negative margins so the outlines overlap (score: `letter-spacing: -0.144rem`, `margin-inline: -0.6rem calc(-0.6rem - 0.12rem)`, alternate digits rotated `2deg` / `-2deg`, style.css:2244-2257; records: `margin-right: -0.03em`, style.css:6817-6820).
- `font-variant-numeric: tabular-nums` is asked for in three places, all limited-time modes: style.css:11557-11563, 11675-11677, 12023-12027.
- `UNVERIFIED:` whether the bundled SF Pro Rounded subset's default digits are proportional or tabular. Inspect the woff2 (`fontTools`).

### 3.6 Bundled font files: facts relevant to licensing

- `web/fonts/seurat-pro-b.woff2` (151,936 bytes, WOFF2/CFF) is FOT-Seurat Pro B, a commercial Fontworks typeface. It is committed to the repository and served to every visitor. No license file for it exists in `web/fonts/` or the repository root.
- `web/fonts/sf-pro-rounded-bold.woff2` (23,272 bytes) and `web/fonts/sf-pro-rounded-heavy.woff2` (22,844 bytes) are Apple's SF Pro Rounded, committed and served the same way. No license file is present.
- The twelve `*-rough-*.woff2` files are modified copies of these two commercial faces (renamed "Golf Rough ...", TrueType outlines, 36 to 108 KB each), committed and served the same way.
- The CSS tries `local()` copies of the smooth faces first and lists `ui-rounded` in the `--round` stack (style.css:188), the WebKit keyword for the system rounded face. The rough cuts are never local.
- On iOS, SF Pro Rounded is available natively as the system font with the rounded design (`.system(size:weight:design: .rounded)`), at weights `.bold` (700) and `.heavy` (800), without bundling a file.
- iOS has no built-in equivalent of FOT-Seurat Pro. The CSS fallback order after Seurat is `"Hiragino Maru Gothic ProN"` (present on iOS), `"Arial Rounded MT Bold"` (present on iOS), `system-ui`.
- `UNVERIFIED:` the glyph coverage of the Seurat subset (151 KB is far smaller than a full Japanese font, so it is a subset; the rough cuts keep exactly the characters it maps, tools/design/roughen.py:316-321), and whether Core Text can register a `.woff2` directly or the file must first be converted to OTF/TTF.

---

## 4. The sticker primitive

### 4.1 What is a sticker

A sticker is a shape (an SF Symbol or a run of text) drawn with four things: a flat **fill**, a thick contrasting **outline** around it, a slightly ragged "cut paper" **edge**, and a **hard drop shadow** (no blur) falling down and to the right. Most stickers also **drift** slowly (idle animation) and many have a small static **tilt**.

Two kinds exist, and they share the same paint model:

| Kind | Element | Built by | CSS |
|---|---|---|---|
| Icon sticker | `<svg class="ico ...">` with one `<path>` per layer | `icon()`, `tilted()`, `glyph()` (ui.js:231-254, 299-303) | style.css:787-815 |
| Text sticker | `<span class="stk ..." data-t="...">` per string or per character | `stickerText()` (ui.js:306-316), `arcText()` (ui.js:323-338), `logoHtml()` (ui.js:790-794) | style.css:836-845, 851-863 |

What is **not** a sticker: buttons, fields, chips, panels, sheets, pills, toasts and list rows are plain boxes with a solid border and fill. They have crisp edges and (with the exceptions in 4.5) no shadow at rest. The rough edge is on icon stickers, sticker text, stroked labels, card ranks and suits, and the logo's club; plain glyphs are smooth.

### 4.2 Icon sticker anatomy

`icon(name, size = 24, opts = {})` (ui.js:231-249). `size` is the SF Symbol's font size in Figma px. Icon data is drawn at 100 pt, so:
```
data   = ICONS[name]                    // { b: [x, y, w, h], d | l }
scale  = size / 100                     // design px per glyph unit
stroke = opts.sw ?? (size >= 40 ? 4 : 3)   // visible outline thickness in design px
pad    = stroke / scale + 1             // glyph units of room around the bounds
viewBox = (x - pad) (y - pad) (w + 2*pad) (h + 2*pad)          // each to 1 decimal
width   = (w + 2*pad) * scale / 10  rem                        // 3 decimals
height  = (h + 2*pad) * scale / 10  rem
margin  = -(pad * scale / 10)rem  -( (opts.tight ? pad : 1) * scale / 10 )rem     // vertical, horizontal
path stroke-width = (stroke * 2) / scale   glyph units         // 1 decimal
```

Resulting geometry, in design px:

- The glyph is `w * scale` wide and `h * scale` tall.
- The outline is `stroke` px thick **outside** the glyph on every side (a centered stroke of `2 * stroke`, painted under the fill).
- The layout box (after the negative margins) is exactly the glyph height, and the glyph width plus `2 * stroke` (or exactly the glyph width when `tight`). The outline and shadow overflow the box vertically (`overflow: visible`).
- Outline thickness rule: **4 px for sizes >= 40, 3 px below 40**, unless `opts.sw` is given. Explicit values used in the code: 6.5, 5, 4.2, 4, 3.6, 3.4, 3, 2.5, 2.4, 1.4 and 0 (`glyph`).
- The path itself is roughened for the size before it is drawn (4.4), unless `opts.flat`.

Paint (style.css:787-815):

| Part | Rule | Value |
|---|---|---|
| Body paths | `.ico path` | `fill: var(--fill, var(--c)); stroke: var(--stroke, var(--paper)); stroke-linejoin: round; stroke-linecap: round; paint-order: stroke fill` |
| Cut-out paths | `.ico path.cut` | `fill: var(--stroke, var(--paper)); stroke: none` |
| Element | `.ico` | `display: inline-block; flex: none; overflow: visible; filter: drop-shadow(var(--shx, 0.3rem) var(--shy, 0.3rem) 0 var(--shadow))` |

Layer order: the layers in `data.l` are drawn in array order; a symbol with a single path uses `data.d`. A "cut" layer is an inner detail that SF Symbols knocks out of the shape (the check inside `checkmark.circle.fill`, the pips on `dice.fill`, the lines in `text.bubble.fill`). The web client paints these details **in the outline color** on top of the body, so the detail reads as the outline color showing through (white on Golf). A hole that is part of a single-path symbol (the center of `gear`, the ring of `4.circle`) is a real hole: the outline is also drawn along its inner edge, `stroke` px into the hole, and anything wider than that stays transparent.

Worked examples:

| Call | Bounds `b` | scale | stroke | pad | SVG size (rem) | Margins (rem, vertical / horizontal) | Path `stroke-width` | Glyph size (px) |
|---|---|---|---|---|---|---|---|---|
| `icon("xmark.circle.fill", 44)` | `[19, 19, 103.1, 103.1]` | 0.44 | 4 | 10.09 | 5.424 x 5.424 | -0.444 / -0.044 | 18.2 | 45.4 x 45.4 |
| `tilted("play.fill", 30)` | `[22, 19, 80.2, 89.8]` | 0.30 | 3 | 11 | 3.066 x 3.354 | -0.330 / -0.030 | 20.0 | 24.1 x 26.9 |
| `icon("gear", 44)` | `[19, 19, 116.5, 116.5]` | 0.44 | 4 | 10.09 | 6.014 x 6.014 | -0.444 / -0.044 | 18.2 | 51.3 x 51.3 |
| `glyph("chevron.right", 20)` | `[29, 19, 53, 89.4]` | 0.20 | 0 | 1 | 1.100 x 1.828 | -0.020 / -0.020 | 0.0 | 10.6 x 17.9 |

### 4.3 Text sticker anatomy

`.stk` (style.css:836-845, 851-863):

| Property | Value |
|---|---|
| `display` | `inline-block`; `position: relative; isolation: isolate` |
| `color` (the fill) | `var(--fill, var(--c))` |
| Outline | `-webkit-text-stroke: var(--sw, 0.6rem) var(--stroke, var(--paper)); paint-order: stroke fill`. Visible outline = `--sw / 2`. |
| Shadow | Not a filter: a `::before` **copy of the letter** (`content: attr(data-t)`), same font and stroke width, fill and stroke both `#000`, behind it (`z-index: -1` inside the isolated letter), moved by `translate: var(--shx, 0.3rem) var(--shy, 0.3rem)`, the whole copy at `opacity: var(--shadow-alpha, 0.25)`. So the shadow is one flat silhouette of letter plus outline, black at the theme's strength. |
| Font | inherited from the container (see table below), then replaced by the rough cut for its size (4.4) |

`data-t` must repeat the letter exactly; `stickerText` and the logo write it. Porting note: the visible result is the same hard shadow an icon has.

Every text sticker context and its outline:

| Context | Font | `--sw` | Visible outline (Figma px) | Fill / outline | Other | Source |
|---|---|---|---|---|---|---|
| Default | inherited | `0.6rem` | 3 | `--fill` / `--stroke` of the context | | style.css:839 |
| Logo letters `.logo .stk` | Seurat `700 6.4rem/1` | `1.2rem` | 6 | per letter (section 5.2) | static rotate -4 / 0 / 8 deg | style.css:1018-1020 |
| Arched title `.tab-title` / `.section` | Rounded `700 3.6rem/1.1` / `2.6rem` | `0.8rem` / `0.6rem` | 4 / 3 | `--p1b` / `--p1` (`.seat`: `--c2` / `--c`) | shadow `0.3rem 0.35rem`; drift at half (`--idle-scale: 0.5`); longer titles smaller (5.2) | style.css:7297-7306, 7307-7313, 9080-9085, 9087-9090 |
| Welcome title `.welcome-title` | Rounded `4.4rem` | `0.8rem` | 4 | as a title | G | style.css:9168-9171 |
| Score digits `.score .digits .stk` | Rounded `700 4.8rem/1` | `0.8rem` | 4 | context | `rotate(2deg)`, even children `rotate(-2deg)`; `.long` (3+ digits) `3.6rem` | style.css:2244-2260 |
| "pts" `.score .pts` | Rounded `700 2rem/1` | `0.6rem` | 3 | context | | style.css:2261-2268 |
| Odds percent `.tag-score .odds .stk` | Rounded `700 1.5rem/1` | `0.4rem` | 2 | `--c2` / `--c` | no shadow per character; one `drop-shadow` on the group; drift at 35% (`idle-soft`) | style.css:2276-2334 |
| Streak count `.streak .score .digits .stk` | `3.8rem` | `0.8rem` | 4 | `--gray` or `--flame` / `--paper` or `--flame-edge` | | style.css:2465-2510 |
| Result title `.result-title .word` | Rounded `700 5rem/1`, `letter-spacing: -0.03em` | `1rem` | 5 | win `--p3`, lose `--sad`, draw `--fw` / `--paper` | own animations (C1) | style.css:4782-4790 |
| Move clock `.clock-num` (wide layout) | Rounded `700 3.4rem/1.1` | `0.6rem` | 3 | `--p1` / `--paper` | | style.css:6342-6348 |
| Spectator count `.watch-badge .stk` | Rounded `700 1.6rem/1` | `0.45rem` | 2.25 | `--c` / `--paper` | | style.css:5129-5132 |
| Rank guess `.rank-sticker` | Rounded `700 3.8rem/1` | `0.7rem` | 3.5 | `--c` / `--paper` | | style.css:5430-5444 |
| Leaderboard rank `.board-row .rank` | Rounded `700 3rem/1` | `0.6rem` | 3 | `--c` / `--paper` | | style.css:6497-6506 |
| Leaderboard number `.lead-num .stk` / unit | `700 3.8rem/1` (others `2.9rem`) / `1.4rem` (`1.2rem`) | `0.65rem` (`0.5rem`) / `0.4rem` (`0.35rem`) | 3.25 (2.5) / 2 (1.75) | `--c` / `--paper`; a streak `--flame` / `--flame-edge` | | style.css:6613-6617, 6630-6636, 6673-6676, 6677-6681 |
| Stat hero `.stat-rate .stk` | Rounded `700 6.4rem/1`; `.pts` `3.2rem` | `0.9rem` | 4.5 | `--c` / `--paper` | | style.css:6539-6556 |
| Record value `.record-value` / `.pts` | Rounded `700 4.4rem/1` / `1.8rem` | `0.7rem` / `0.5rem` | 3.5 / 2.5 | context | | style.css:6808-6816, 6824-6828 |
| Personal record `.record-pr-value` / `.pts` | Rounded `700 3.2rem/1` / `1.4rem` | `0.55rem` / `0.4rem` | 2.75 / 2 | `--c2` / `--c` | | style.css:6866-6873, 6877-6881 |
| Daily Puzzle margin `.pb-score` (at the table) | `1.7rem` (`2.6rem`) | `0.5rem` (`0.6rem`) | 2.5 (3) | `--c` / `--paper`; leader `--p3` | shadow `0.2rem 0.2rem` | style.css:7750-7758, 7760-7762, 8878-8881 |
| Inline points `.pts-inline` / `.pts` | `2rem` / `1.3rem` | `0.5rem` / `0.4rem` | 2.5 / 2 | `--c` / `--paper` | shadow `0.2rem 0.2rem` | style.css:8961-8972, 8973-8978 |
| Watch card score `.wc-score` / `.pts` | `3.8rem` (`3.2rem`) / `1.5rem` | `0.7rem` / `0.45rem` | 3.5 / 2.25 | `--c` / `--paper` | | style.css:8127-8134, 8135-8139 |
| Results tile `.tile-points` / `.pts` | `3.6rem` / `1.5rem` | `0.7rem` / `0.45rem` | 3.5 / 2.25 | `--c` / `--paper` | | style.css:10159-10164, 10165-10169 |
| Friend's live points `.friend-pts` / `.pts` | `2.6rem` / `1.3rem` | `0.55rem` / `0.4rem` | 2.75 / 2 | `--p2` / `--paper` | | style.css:10735-10742, 10746-10750 |
| Match row streak `.mh-streak-n` | `2.2rem` | `0.5rem` | 2.5 | `--gray` or `--flame` | | style.css:8003-8007 |
| Flag progress `.flag-pct` | `2.8rem` | `0.6rem` | 3 | context | | style.css:8678-8681 |
| Puzzle level `.pz-level-word` / `-num` | `1.7rem` / `4rem` | `0.5rem` / `0.75rem` | 2.5 / 3.75 | `--c` / `--paper` | badge `rotate: -3deg` | style.css:11214-11221, 11222-11225, 11229-11236 |
| Tutorial card points `.tv-pts` | `2.6rem` (`.words` `1.7rem`) | `0.6rem` (`0.45rem`) | 3 (2.25) | `--c2` / `--c` | shadow `0.2rem 0.2rem` | style.css:11505-11513, 11515-11523 |
| Puzzle Rush countdown / earned | `7rem` (`9rem`) / `5rem` | `1rem` (`1.2rem`) / `0.8rem` | 5 (6) / 4 | `--c` / `--paper` | | style.css:11591-11594, 11770-11773, 11887-11890 |
| Bracket row title `.bk-row-title` | Seurat `700 2rem/1.4` | `0.6rem` | 3 | `--c2` / `--c` | | style.css:10285-10297 |

Because the outline is wider than the letter spacing, adjacent letter stickers overlap; each is its own element, so a later letter's outline (and shadow) paints over the previous letter (the odds badge reverses this with `z-index` 4, 3, 2, 1, style.css:2309-2320).

### 4.4 The rough paper edge

**Changed in 1.5.0:** through 1.4.0 the edge was a live SVG filter (`#texture`: `feTurbulence` + `feDisplacementMap`). It was slow in Safari and flickered, so "the same wobble is put into the shapes themselves, once" (tools/design/roughen.py:1-9). There is no texture filter anywhere now; the grain is also finer (0.5 px and a 1.3 px wave, where the filter came to about 0.75 and 2.2, tools/design/roughen.py:29-31).

What it looks like: the outline of every letter and icon wanders by up to half a pixel, with a wave about 1.3 px long, so the silhouette reads as hand-torn paper. Fill, outline and shadow all follow the same ragged path (the outline is a stroke of that path). There is no grain inside flat areas, the pattern is fixed to the shape (it does not shimmer as the sticker drifts), and two identical stickers are identical.

`GRAIN = { amplitude: 0.5, wavelength: 1.3, step: 0.42 }`, in screen px (ui.js:75; the same numbers in tools/design/roughen.py:34-36).

**The algorithm** (ui.js:76 to ui.js:181; the Python twin is tools/design/roughen.py:40-117):

```
hash(ix, iy, seed):                                        // 32-bit wrapping multiply
  n = (ix * 374761393 + iy * 668265263 + seed * 2147483647) as uint32
  n = ((n ^ (n >>> 13)) * 1274126177) as uint32
  return ((n ^ (n >>> 16)) & 0xffff) / 0xffff              // 0...1
noise(x, y, seed):                                         // smooth value noise, -1...1, one wave per unit
  bilinear blend of hash at the 4 surrounding integer points, each fraction eased by t*t*(3 - 2t); then * 2 - 1
roughen(path, perPx):                                      // perPx = path units in one screen pixel
  A = 0.5 * perPx;  W = 1.3 * perPx;  S = 0.42 * perPx
  flatten: every cubic becomes 24 straight pieces; close the contour
  walk it, taking a point every S units of length (contours of fewer than 3 points are dropped)
  u = x / W;  v = y / W
  x' = x + (noise(u, v, 11) * 0.72 + noise(2.1u, 2.1v, 13) * 0.28) * A
  y' = y + (noise(u, v, 17) * 0.72 + noise(2.1u, 2.1v, 19) * 0.28) * A
  // coordinates rounded to 0.1 unit; the result is a closed polygon
```

**Icons** are roughened in the browser, once per name and size, when first drawn (ui.js:220-230): the size is rounded to the half pixel and `perPx = 100 / size`. Every layer is roughened, cut-outs included. `opts.flat` (so every `glyph()`) and `textSymbol()` use the smooth path. `size` is in design px, so an icon's grain scales with `--u`: at the table's 1.5 cap it is 1.5 times coarser on screen. `opts.grainScale` exists and no caller passes it.

**Text** uses fonts cut in advance, at six sizes: 14, 20, 28, 40, 56, 80 px. Each piece of text whose selector is in `ROUGH_TEXT` is marked `data-cut="<seurat|round>-<n>"` as it enters the page, and again 150 ms after a resize (ui.js:187-198, ui.js:199-217); `style.css:9634-9673` maps each mark to its font family with `!important`.

| Matter | Rule | Source |
|---|---|---|
| Which text | `.stk, .field > .label, .rules-box > .label, .emote-bar-name, .boxed > .box-label, .emote-box > .box-label, .corner b` | ui.js:186 |
| Which face | Seurat if the first family named contains "Seurat", else Round | ui.js:191 |
| Which size | The computed `font-size` in CSS px (so `--u` is in it), times `--grain-scale` if set; the nearest step **by ratio**: the changes come at 16.7, 23.7, 33.5, 47.3 and 66.9 px | ui.js:192-195 |
| `--grain-scale` | `0.6` on a theme flag's scaled-down logo; the only use | style.css:9674-9676 |

A rough letter is written as one smooth closed quadratic curve through the displaced points, not a polygon (tools/design/roughen.py:277-297); outlines are walked in font units at `unitsPerEm / size`. Weight does not matter: one Bold cut answers 600 to 900.

**The logo's club** was roughened once into `LOGO_CLUB` for its drawn height (83 px for 138 units, tools/design/roughen.py:221-232; ui.js:789). **Cards** have an edge of their own: Figma's texture effect baked into the PNGs, with a displacement of up to 1 unit (10.4).

Porting note: the visible contract is the edge on screen, not where it is computed. The twelve font files and the icon algorithm can both be used as they are; the icon paths can equally be roughened once per size at build time, since the noise is deterministic.

Where the edge or the shadow is left out:

| Class / context | Edge | Shadow | Meaning | Source |
|---|---|---|---|---|
| `.ico`, `.stk` | rough | hard | Full sticker | style.css:787-794, 851-863 |
| `.ico.flat` | smooth | none | `glyph()` | style.css:806-808 |
| `.ico.bare` | rough | none | Lying flat: unchecked circles | style.css:810-812 |
| `.field > .field-info .ico` | rough | none | Drawn flat on the field's border | style.css:1375-1377 |
| `.avatar > .ico` | rough | none of its own | The shadow is a separate black copy `.avatar-shade` at `opacity: 0.25` in every theme | style.css:1612-1614, 1615-1624 |
| `.tag-score .odds .stk` | rough | none of its own; the group has `drop-shadow(var(--shx, 0.3rem) var(--shy, 0.3rem) 0 var(--shadow))` | One shadow for the whole number | style.css:2303-2305, 2306-2308 |
| `.corner > .ico`, `.corner b` | rough | none | Card suit and rank | style.css:3126-3129 |
| `.bk-match > .box-label .bk-label-ico` | rough | none | The binoculars on a live match's label | style.css:9808-9812 |
| `.logo .club-art` | rough | inside its own SVG | The logo's club | style.css:1038-1046 |

### 4.5 The hard shadow and `shadowVars`

- Shadow: offset 3 px right and 3 px down, zero blur, black at 25% on Golf and Pool, 45% on Poker and Night, 60% on Focus, in the shape of the sticker's silhouette including its outline. An icon casts it with `filter: drop-shadow(var(--shx, 0.3rem) var(--shy, 0.3rem) 0 var(--shadow))`; a letter with the black copy of 4.3. The two look the same.
- The rule of the design: "Light always comes from the top-left, so every sticker's shadow falls down and to the right on screen" (ui.js:285-289). The filter is applied before the element's transform, so a rotated sticker would carry its shadow round with it. `shadowVars()` counter-rotates the offset:

```
function shadowVars(degrees = 0, mirrored = false)       // ui.js:290-296
  angle = degrees * PI / 180;  reach = 0.3
  x = reach * (cos(angle) + sin(angle))
  y = reach * (cos(angle) - sin(angle))
  return "--shx:" + (mirrored ? -x : x).toFixed(3) + "rem;--shy:" + y.toFixed(3) + "rem;"
```

| Static tilt | Mirrored | `--shx` | `--shy` |
|---|---|---|---|
| -6 deg (default for `tilted`) | no | 0.267rem | 0.330rem |
| 6 deg wrapper, mirrored (`tilted(..., { mirror: true })`) | yes | -0.330rem | 0.267rem |
| 6 deg (`{ tilt: 6 }`) | no | 0.330rem | 0.267rem |
| -4 deg (logo "G") | no | 0.278rem | 0.320rem |
| 0 deg (logo "o") | no | 0.300rem | 0.300rem |
| 8 deg (logo "f") | no | 0.339rem | 0.255rem |

- Hand-set equivalents in CSS: the opponent's upside-down avatar uses `--shx: -0.3rem; --shy: -0.3rem` (style.css:2433-2438); a mirrored sparkle uses `--shx: -0.3rem` (style.css:6095-6098); page titles `0.3rem 0.35rem` (style.css:7297-7306); a profile's big avatar `0.5rem 0.6rem` (style.css:9406-9414); small sticker numbers `0.2rem 0.2rem` (`.pb-score`, `.pts-inline`, `.tv-pts`); a card named in a sentence `0.14rem 0.14rem` (style.css:11084-11091).
- The idle rotation (up to 3.6 deg either way) is not compensated: the shadow swings with it by that small angle.
- The same shadow language on boxes is `box-shadow: <x> <y> 0 var(--shadow)` (no blur, no spread). Offsets in use: `0.4rem 0.4rem` (modal, results, dialogs, graph, the Tutorial's bubble, Rule Draft's cards), `0.3rem 0.3rem` (hover lift, toast, emote bubbles, selected theme row, emote bar, the tab bar, selector strips, Start a Game's buttons, Watch and bracket cards), `0.25rem 0.25rem` (queue pill, callouts, spectator bubbles), `0.2rem 0.2rem` (badge, move label, drag note, tooltips, NEW pill, round numbers), `0.15rem 0.15rem` (place-change pill, new dot, level bar), `0.1rem 0.1rem` (graph end tags).

### 4.6 Static tilt

`tilted(name, size, opts = {})` (ui.js:298-303) wraps an icon in `<span class="tilt [mirror]" style="--tilt:Ndeg">`:

| Rule | Value | Source |
|---|---|---|
| `.tilt` | `display: inline-flex; transform: rotate(var(--tilt, -6deg))` | style.css:882-885 |
| `.tilt.mirror` | `transform: rotate(calc(var(--tilt, -6deg) * -1)) scaleX(-1)` | style.css:886-888 |

- Default tilt is -6 deg (counter-clockwise). `opts.tilt` overrides it: the House rules preset 6 deg (app.js:3046), the pieces beside a puzzle's verdict -8 and 8 deg (board.js:2734, 2837), the tab bar's icons `(i - at) * 6` deg, so the tab showing is upright and the others lean away from it (tabs.js:22).
- `mirror: true` flips the icon horizontally and tilts it the other way; it is used for the right-hand twin of a pair. Buttons that start something put the same symbol on both sides of the label, e.g. `[tilted(name, 33), tilted(name, 33, { mirror: true })]`.
- The icon inside receives the compensated shadow offset from `shadowVars(opts.mirror ? -tilt : tilt, opts.mirror)`.
- The static tilt lives on `transform`; the idle drift uses the independent `translate` and `rotate` properties, "so the two never fight" (style.css:864-865). Other static tilts set directly in CSS: `.tag-avatar { rotate: -6deg }` (style.css:2420), `.record-ico { rotate: -10deg }` (style.css:6805), `.pz-level-badge { rotate: -3deg }` (style.css:11220), `.flag-new { rotate: 8deg }` (style.css:8546), `.rank-move { rotate: 4deg }` (style.css:6710), the limited-time pill `-4deg` (`-2deg` in its sheet) (style.css:11551, 11540-11544), `.logo .club-box { transform: rotate(2deg) }` (style.css:1036).

### 4.7 Idle drift

Every sticker with class `idle` sways continuously (style.css:866-870, 872-881; `--idle-scale`, default 1, turns the whole motion down):

```
.idle {
  animation: idle var(--idle-d, 5s) ease-in-out var(--idle-delay, 0s) infinite alternate;
  will-change: translate, rotate;
}
@keyframes idle {
  from { translate: calc(var(--ix, 0.08rem) * var(--idle-scale, 1) * -1) calc(var(--iy, 0.1rem) * var(--idle-scale, 1) * -1); rotate: calc(var(--ir, 1.5deg) * var(--idle-scale, 1) * -1); }
  to   { translate: calc(var(--ix, 0.08rem) * var(--idle-scale, 1)) calc(var(--iy, 0.1rem) * var(--idle-scale, 1));           rotate: calc(var(--ir, 1.5deg) * var(--idle-scale, 1)); }
}
```

Motion: the sticker moves along a short diagonal from up-left `(-ix, -iy)` to down-right `(+ix, +iy)` while rotating from `-ir` to `+ir` about its center, eased `ease-in-out`, then back (`alternate`). One leg lasts `--idle-d`; a full there-and-back cycle is twice that.

Per-sticker randomization, `idleStyle(seed)` (ui.js:26-51):

| Variable | Formula | Range | Fallback if unset |
|---|---|---|---|
| `--ix` | `0.07 + r1 * 0.1` rem (3 decimals) | 0.070 to 0.170rem (0.7 to 1.7 px) | 0.08rem |
| `--iy` | `0.1 + r2 * 0.13` rem (3 decimals) | 0.100 to 0.230rem (1.0 to 2.3 px) | 0.1rem |
| `--ir` | `1.4 + r3 * 2.2` deg (2 decimals) | 1.40 to 3.60 deg | 1.5deg |
| `--idle-d` | `3 + r4 * 2.8` s (2 decimals) | 3.00 to 5.80 s per leg | 5s |
| `--idle-delay` | `-(r5 * 6 + age)` s (2 decimals), `age` = seconds since the script loaded | negative | 0s |

`r1...r5` are five successive draws from a seeded generator:

```
state = 2166136261
for each char of `${seed}#${nth}`:  state = Math.imul(state ^ char.charCodeAt(0), 16777619)
r():                                                   // mulberry32
  state = (state + 0x6d2b79f5) | 0
  t = Math.imul(state ^ (state >>> 15), 1 | state)
  t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t
  return ((t ^ (t >>> 14)) >>> 0) / 4294967296
```

- `nth` counts how many stickers with the same seed came before this one **in the same render** (the counter is reset in a microtask, ui.js:34-39), so two identical icons on a page still drift differently.
- The seed is what the sticker is, not where it is: `icon` uses `opts.key ?? "${name}@${size}"` (ui.js:245); `stickerText` uses `"${seed}:${i}"` with `seed = opts.key ?? "text:${cls}:${split ? "" : text}"` and `i` the character index (ui.js:309-313); an arched title's letter `i` uses `key:i` with key `tab-title:page:<title>` or the like (ui.js:335; tabs.js:42); the logo uses `logo:G`, `logo:o`, `logo:f`, `logo:club` (ui.js:792-793). Split numbers are keyed by position, so a score that changes keeps each digit's drift.
- **One shared clock.** The negative delay includes the page's age, so the drift of a given sticker at time `T` (seconds since load) is a pure function of its seed: the animation behaves as if it started at `-(r5 * 6)` s on a clock that began when the script loaded. Redrawing a sticker continues its drift instead of restarting it. Equivalent closed form:

```
elapsed = T + r5 * 6
n       = floor(elapsed / idle_d);  f = elapsed / idle_d - n
if n is odd: f = 1 - f                         // alternate
k       = easeInOut(f)                         // cubic-bezier(0.42, 0, 0.58, 1)
translate = (-ix + 2*ix*k, -iy + 2*iy*k);  rotate = -ir + 2*ir*k
```

Composition order: CSS applies `translate`, then `rotate`, then `transform`. A tilted icon is `span.tilt (transform: rotate(-6deg))` > `svg.ico.idle`, so the drift happens inside the tilted frame (and inside the mirrored frame for a mirrored twin, which reverses its horizontal direction and its rotation on screen). A logo letter has its static `transform: rotate()` on the same element as the drift; there the drift's translate is in the parent's axes.

Where the drift is off or different:

| Case | Behavior | Source |
|---|---|---|
| `icon(..., { idle: false })`, `stickerText(..., { idle: false })`, every `glyph()` | No `idle` class: perfectly still | ui.js:240, 253, 313 |
| Stickers inside a rising sheet (`.sheet.entering .idle`) | `animation: none` for the first 500 ms after the sheet opens, and again for the 240 to 340 ms in which late content slides in | style.css:5532-5535; app.js:639-645, 695-701 |
| Arched titles | Half amplitude (`--idle-scale: 0.5`) | style.css:7307-7313 |
| Odds percent (`.tag-score .odds .idle`) | `idle-soft`: the same motion at 35% amplitude | style.css:2322-2334 |
| Results title | The idle is chained after the win/lose animations (C1) | style.css:4836-4914 |
| Toast close mark | Built with `idle: false`, so nothing on the toast's layer is redrawn while it moves | app.js:422; style.css:5895-5898 |
| The home screen while a page or the tab bar moves; a page being brought in | Paused (holds its pose), then carries on | style.css:7224-7226, 7234-7236 |
| A parked or waiting home page | No drift at all | style.css:7228-7231, 7241-7244 |
| `low-fps`: a phone drawing about 30 frames a second | `animation: none` everywhere | style.css:9619-9622; tabs.js:207-227 |
| Reduced motion (device or setting) | `.idle { animation: none }` | style.css:6457-6465, 6479-6486 |

Stickers that are deliberately built with `idle: false` in shared UI: avatar badges (app.js:388), the field info sticker (app.js:820), the theme row's check and lock (app.js:2402), checkbox circles in the rules picker (app.js:3035), rule icons in rule cards (app.js:4674), the pointer on a selector strip (tabs.js:2605), the toast's close mark (app.js:422).

### 4.8 Sticker classes and modifiers

| Class | Applies to | Effect | Source |
|---|---|---|---|
| `ico` | svg | Icon sticker (fill, outline, rough edge, shadow) | style.css:787-794 |
| `ico flat` | svg | No shadow; the smooth path | style.css:806-808 |
| `ico bare` | svg | Rough edge, no shadow | style.css:810-812 |
| `ico ink` | svg | `fill: currentColor; stroke: none` on every path (so it takes the surrounding text color). Always combined with `flat` by `glyph()` | style.css:813-816 |
| `idle` | svg or span | Idle drift | style.css:866-870 |
| `tilt`, `tilt mirror` | wrapper span | Static tilt / mirrored twin | style.css:882-888 |
| `stk` | span | Text sticker | style.css:836-845 |
| `arc`, `arc-ch`, `arc-ch space` | spans | An arched title and its letters (5.2); a space is `0.3em` wide | style.css:7307-7313, 7314-7317, 7318-7320 |
| `text-symbol` | svg | A symbol set like a letter: `display: inline-block; fill: currentColor; overflow: visible`; no outline, texture or shadow | style.css:818-822 |
| `you-star` (with `text-symbol`) | svg | `width: 0.86em; margin-right: 0.12em; vertical-align: -0.06em` (marks your own name; "as close to the name as its letters are to each other") | style.css:824-829 |
| `friend-mark` (with `you-star`) | svg | The same, `width: 1.15em` (marks a friend's name) | style.css:9690-9692 |
| `out-arrow` (with `text-symbol`) | svg | `width: 0.62em; margin: 0 0.12em 0 0.2em; vertical-align: 0.02em` (follows a link that leaves the game) | style.css:831-835 |
| `pts`, `pad-ico`, `mirrored` | extra classes passed with `opts.cls` | Context-specific sizing | style.css:2261, 3809, 6095 |

In a row that lays avatar, star and name out with a 0.3rem gap, the star's margin is `calc(0.12em - 0.3rem)` so it still hugs the name (style.css:9548-9551).

### 4.9 `ui.js` helper API

| Function | Signature and defaults | Output | Lines |
|---|---|---|---|
| `icon` | `icon(name, size = 24, opts = {})`; opts: `sw` (outline px; default 4 if size >= 40 else 3), `idle` (default true), `flat`, `ink`, `cls` (extra class), `tight` (horizontal margin hugs the glyph), `key` (idle seed), `style` (extra inline CSS), `grainScale`. Returns `""` for an unknown name. | `<svg class="ico [idle] [flat] [ink] [cls]" viewBox=... style=... aria-hidden="true">` with one `<path>` per layer (`class="cut"` for cut-outs), roughened unless `flat` | ui.js:231-249 |
| `glyph` | `glyph(name, size = 20)` = `icon(name, size, { idle: false, flat: true, ink: true, sw: 0, tight: true })` | A plain single-color glyph in the current text color (chevrons, small marks in pills) | ui.js:251-254 |
| `textSymbol` | `textSymbol(name, cls, label = "")` | `<svg class="text-symbol cls" viewBox="x y w h" style="aspect-ratio:w/h">`, cut-out layers skipped; sized in `em` by its class; `role="img"` with the label, or `aria-hidden` without one | ui.js:256-271 |
| `youStar` | `youStar()` = `textSymbol("star.fill", "you-star", "you")` | | ui.js:273 |
| `friendMark` | `friendMark()` = `textSymbol("figure.2", "you-star friend-mark", "friend")` | | ui.js:275 |
| `nameMark` | `nameMark(id, self = false)` | What goes before a player's name: the star if it is you, the two figures if a friend, else nothing | ui.js:281-283 |
| `shadowVars` | `shadowVars(degrees = 0, mirrored = false)` | `"--shx:...rem;--shy:...rem;"` | ui.js:290-296 |
| `tilted` | `tilted(name, size, opts = {})`; extra opts: `tilt` (default -6), `mirror` | `<span class="tilt [mirror]" style="--tilt:Ndeg">icon(...)</span>` | ui.js:298-303 |
| `stickerText` | `stickerText(text, opts = {})`; opts: `split` (one sticker per character), `key` (idle seed), `cls`, `idle` (default true) | One or more `<span class="stk [idle] [cls]" data-t="..." style="idle vars">` | ui.js:306-316 |
| `arcText` | `arcText(text, key = text)` | One sticker per letter, set on a circle (5.2); hidden from screen readers, the heading carries the label | ui.js:323-338 |
| `showBadge` | `showBadge(badge, count, key = badge.id)` | Brings a count badge up to date, with its pop, bump or exit (5.24) | ui.js:599-632 |
| `idleStyle` | `idleStyle(seed = "")` | The five idle variables as inline CSS | ui.js:33-51 |
| `logoHtml` | `logoHtml()` | The wordmark (section 5.2) | ui.js:790-794 |
| `booted` | `booted()` | Removes `booting` from `<html>` | ui.js:64-66 |

### 4.10 Where a sticker gets its colors

A sticker reads `--fill` (falling back to `--c`) and `--stroke` (falling back to `--paper`). Containers set them:

| Container | `--fill` | `--stroke` | Look | Source |
|---|---|---|---|---|
| (none) | `--c` | `--paper` | Strong color, paper outline | style.css:796-797 |
| `.btn`, `.field`, `.chip`, `.panel`, `.list-item`, `.sheet`, `.boxed` | `--c2` | `--c` | Pale fill, strong outline (matches the box it sits in) | style.css:1204-1205, 1306-1307, 1442-1443, 1462-1463, 1824-1825, 5562-5563, style.css:7327-7336 |
| `.close-btn`, `.dialog-x`, `.avatar-badge`, `.cycle`, `.social-dialog`, `.tab-btn`, `.tab-arrow`, `.mh-kind`, `.note-ico` | `--c2` | `--c` | Same pale-in-strong look, without a box | style.css:5622-5623, 4672-4673, 1658-1659, 2529-2530, 6206-6207, 7390-7403 |
| `.aces-tab` / `.on` | `--fw3` / `--c2` | `--fw` / `--c` | A selector strip's tab at rest / chosen | style.css:8180-8193, 8199-8203 |
| Trophies (`.tile-trophy`, `.wc-trophy`, `.cup-trophy`, `.bk-trophy`, `.record-alltime .ico`) | `--p3` | `--paper` | Yellow in a paper edge, in any box | style.css:10153-10157, 9713-9717 |
| `.slot-lock` (a locked card) | `--black` | `--paper` | | style.css:2691-2697 |
| `.icon-btn` (settings gear) | `--paper` | `--ink` (dark themes: `color-mix(in srgb, var(--ink) 50%, var(--paper))`) | Paper sticker with a dark outline | style.css:981-988 |
| `.toast-close` | `--ink` | `--paper` | | style.css:5919-5920 |
| `.rules-box`, `.rule-row` | `--fw3` | `--fw` | | style.css:1668-1669, 1791-1792 |
| `.rule-row[aria-checked="true"]` | `--p1b` | `--p1` | Checked | style.css:1794-1798 |
| `.rule-card`, `.pass-card`, `.ready-tile`, `.tag`, `.watch-player`, `.emote-who`, `.rank-sticker`, `.board-row .rank`, `.stat-rate` | `--c` | `--paper` | Strong color, paper outline | style.css:5718-5719 and others |
| `.rule-check` unchecked / checked | `--c2` / `--c` | `color-mix(in srgb, var(--c) 55%, var(--c2))` / `--paper` | | style.css:5754-5767 |
| `.queue-info` | `--p3` | `--paper` | | style.css:5996-5997 |
| `.side-act.queue-leave` | the pill's strong color (`--p3`, `--s4`, `--s5`, `--p1`) | that color's edge (`--p3-edge`, `--s4-edge`, `--paper` for `--s5`, `--p1-edge`) | | style.css:6020-6029, 6112-6116, 11817-11821, 6142-6146 |
| `.queue-accept` sparkles | the pill's pale | the pill's strong | | style.css:6090-6091 |
| Cards (`.corner`) | `--card-1` | `--card-2`, on the overlay layer | Section 2.9 | style.css:3126-3141 |
| `.streak` / `.streak.hot` | `--gray` / `--flame` | `--paper` / `--flame-edge` | | style.css:2471-2489 |
| `.theme-name` | `--fw` (locked: `--paper`) | `--paper` (locked: `--ink`) | Of the row's own theme | style.css:4109-4121, 4132-4136 |
| Dark themes: `.tag-avatar`, `.tag-score .score`, `.watch-badge` | `--c2` | `--c` | Dark fill in a colored outline | style.css:2427-2430 |

### 4.11 Icon sizes in use

Sizes passed to the helpers across `web/*.js` (Figma px): `icon` 12, 13, 14, 15, 16, 17, 18, 20, 22, 24, 26, 30, 40, 44, 64; `tilted` 20, 22, 24, 26, 28, 30, 32, 33, 34, 40, 44, 52; `glyph` 11, 12, 14, 16, 20. Avatars beside a name are fitted: no more than a given width in rem, so a wide animal is drawn smaller (app.js:383). Typical roles: 44 = sheet Close, settings gear, chat; 40 = Back, streak flame; 34 = tab bar; 33 = buttons that start something; 30 = Refresh, Copy, rule icons, theme check and lock; 26 = settings rows, strip tabs, dialog x; 24 = field icons (`field()`, app.js:803), avatar badges, pill actions; 20 = info sticker, toast close; 15 = a strip's pointer (with `sw: 4.2`).

### 4.12 Interaction states

A sticker has no states of its own. The control that holds it scales (or lifts) as a whole:

| Control | Rest | Hover | Pressed | Disabled | Transition | Source |
|---|---|---|---|---|---|---|
| `.icon-btn` | none | `scale(1.1)` | `scale(0.9)` | | `transform 0.25s var(--spring)` | style.css:975-994 |
| `.close-btn` (Back, Close, Refresh, Copy, Quit) | none | `scale(1.14)` | `scale(0.88)` | `opacity: 0.6; transform: none` (results, invite rows) | `transform 0.25s var(--spring)` | style.css:5613-5631, 4756-4759, 6240-6243 |
| `.dialog-x`, `.toast-close`, `.emote-remove` | none | | `scale(0.85)`, `transition-duration: 0.08s` (emote-remove keeps 0.28s) | | `transform 0.28s var(--spring)` | style.css:4662-4679, 5910-5926, 4288-4310 |
| `.rank-sticker` | none | `scale(1.12) rotate(-3deg)` | `scale(0.88)`, `0.08s` | | `transform 0.28s var(--spring)` | style.css:5443-5451 |
| `.rule-check` | none | `scale(1.12)` (`.locked`: none) | | | `transform 0.25s var(--spring)` | style.css:5754-5762, 5768-5770, 5777-5779 |
| `.rule-eye` | pulses `scale: 1.14` (`eye-pulse`) until it has been opened | `scale(1.12)`, opacity 1 (rest 0.85) | | | `opacity 0.2s, transform 0.25s var(--spring)` | style.css:6933-6940 |
| `.side-act` | none | | `scale(0.9)`, `0.08s` | `opacity: 0.35` | `transform 0.28s var(--spring)` | style.css:3672-3719 |
| `button.pill` | none | | `scale(0.92)` | | `transform 0.25s var(--spring)` | style.css:1522-1532 |
| `.btn` | none | (hover devices) `translate(-0.15rem, -0.15rem)` + `box-shadow: 0.3rem 0.3rem 0 var(--shadow)` | `scale(0.96); box-shadow: none`, `0.08s` | `filter: saturate(0.35) opacity(0.65)` | `transform 0.28s var(--spring), box-shadow 0.2s, filter 0.2s` | style.css:1206-1227 |
| `.chip` | none | same lift as `.btn` | `scale(0.94)` | | `transform 0.28s var(--spring), box-shadow 0.2s` | style.css:1444-1450 |
| `.theme-choice` | none | | `scale(0.97)` (locked: none) | | `transform 0.28s var(--spring)` | style.css:4084-4088, 4137-4139 |
| `.tab-btn .tab-ico` | none (the tab showing `scale(1.2)`) | | `scale(0.95)` in 0.15 s (showing: `scale(1.14)`) | | `transform 0.64s cubic-bezier(0.4, 0, 0.1, 1)` | style.css:7423-7439 |
| `.aces-tab` | none | `translateY(-0.2rem) scale(1.06)` (hover devices, not the chosen one) | `scale(0.96)` | | `transform 0.4s var(--glide), color 0.3s ease` | style.css:8180-8193, 8211-8213 |
| `.friend-name`, `.st-player`, `.mt-player` / `.friend-watch` | none | | `scale(0.96)` / `scale(0.88)` | | `transform 0.25s var(--spring)` (`.st-player` 0.28s; `.mt-player` none) | style.css:7836-7838, 7904-7906, 9958-9960, 9028-9030 |
| `.watch-card`, `.bk-match`, `.record-card` (buttons) | none | | `scale(0.97)` | | `transform 0.28s var(--spring)` | style.css:8090-8093, 9797-9799, 10332-10336 |
| `.pill.pill-btn` | none | | `scale: 0.95` | | `scale 0.15s ease` | style.css:9534-9540, 9541-9543 |

"`0.08s`" means the press-in uses `transition-duration: 0.08s` (still with the spring curve); the release returns over the control's normal duration with the spring's overshoot.

---

## 5. Shared components

Global resets that every component assumes (style.css:604-773): `* { box-sizing: border-box; -webkit-tap-highlight-color: transparent }`; `button, input, select { font: inherit; color: inherit }`; `button { cursor: pointer; border: 0; background: none; padding: 0; margin: 0 }`; `button:disabled { cursor: not-allowed }`; `h1, h2, h3, p { margin: 0 }`; `[hidden] { display: none !important }`; `a { color: var(--p1t) }`.

A tap only counts when the press began and ended on the same control and moved less than 12 px; a drag across a button never activates it. If the control was redrawn under the finger meanwhile (results redrawn as the other player readies up), its replacement counts as the same control when it has the same tag and the same `data-*` attributes (ui.js:492-554).

### 5.1 Layout primitives

| Class | Properties | Source |
|---|---|---|
| `.page` | `width: 100%; max-width: 48rem (480); margin: 0 auto; min-height: 100dvh; padding: 1.6rem` (top and bottom at least the safe-area inset); `display: flex; flex-direction: column; justify-content: flex-start; gap: 2.4rem`; entrance `page-in` (section 7.3) | style.css:920-935 |
| `.page:not(.scroll) > :last-child:not(:first-child)` | `margin-top: auto`: the last block of a page is pinned to the bottom of the screen | style.css:936-938 |
| `.page.top` | last child not pinned (`margin-top: 0`) | style.css:940-942 |
| `.page.home.tabbed` | The home screen: `gap: 1.6rem`, its own entrance (7.3), room for the dock at the foot | style.css:7171-7173, 7178-7182 |
| `.page.home > .stack`, `.page.centered`, `.row.split` | **Dead:** rules of the 1.4.0 home menu and setup page; no markup uses them | style.css:944-957, 1080-1082 |
| `.page.scroll` | `max-width: 76rem (760)`; content hangs from the top, nothing pinned; the document scrolls. A profile page keeps 48rem. | style.css:958-961, style.css:9487-9489 |
| `.page.welcome-page` | Space between its middle and its foot; `overflow: hidden`; no page entrance (G) | style.css:9151-9156 |
| `.stack` / `.stack.wide` | column, `gap: 1rem` / `gap: 2.4rem` | style.css:1067-1074 |
| `.row` / `.row.split` | row, `gap: 0.8rem; align-items: stretch` / `gap: 1rem` | style.css:1075-1082 |
| `.grow` | `flex: 1 1 0; min-width: 0` | style.css:1083-1086 |
| `.meta` | wrapping row of pills, `gap: 0.6rem` | style.css:1844-1848 |
| `.chips` | row, `gap: 0.6rem; justify-content: space-between` | style.css:1424-1428 |
| `.empty-fill` | `flex: 1; display: grid; place-items: center; text-align: center` (an empty list's note, centered in the free space; built by `emptyNote()`, app.js:828-830) | style.css:1054-1062 |

### 5.2 Page head: top bar, Settings, Back, logo, title

Two heads (app.js:785-801):

- **Home screen** (`topbar()`): `<header class="topbar">[Settings gear, with the new-things dot]<div class="queue-slot"></div>[logo]</header>`. Each tab draws its own title inside its pane.
- **Every other page** (`pageHead(backAttrs, title, extra, sub)`): the same bar with Back in the gear's place, then the page's **arched title**, centered, with an optional line under it. Something to press beside the title (Refresh, Leave) sits at the right of the title's row (`titleWith`); with no title it is centered on a line of its own (`.page-extra`).

| Part | Properties | Source |
|---|---|---|
| `.topbar` | `display: flex; align-items: center; justify-content: space-between; min-height: 6.5rem; flex: none; position: relative` | style.css:968-974, 3625-3627 |
| Settings `.icon-btn` | `display: grid; place-items: center; width: 5.9rem; height: 6.5rem`; sticker `icon("gear", 44)`: fill `--paper`, outline `--ink` (dark themes: 50% mix toward paper); hover `scale(1.1)`, pressed `scale(0.9)`, `transition: transform 0.25s var(--spring)`; a red dot on its corner while something is new (5.24) | style.css:975-994; app.js:786 |
| Back `.close-btn.c-fw.back-btn` | Stacked sticker: `icon("arrowshape.backward.fill", 40)` over the label "Back" (`1.6rem / 1.2`, `--ct`), `gap: 0.5rem`; sticker fill `--c2`, outline `--c`; hover `scale(1.14)`, pressed `scale(0.88)`, `0.25s var(--spring)` | app.js:824-826; style.css:5613-5631 |
| Refresh `.close-btn.c-fw.watch-refresh` | Same component: `icon("arrow.clockwise", 30)` over "Refresh", `700 1.8rem/1.2`, `--fw-text`; beside a title `1.4rem` and no margin | app.js:831-833; style.css:8166-8171, 9112-9115 |
| `.head-row` / `.head-action` | `position: relative` / `position: absolute; right: 0; top: 1.2rem`: the title keeps to the middle of the page | style.css:9103-9105, 9106-9111 |
| `.page-extra` | centered row, `gap: 1.2rem; margin-top: -0.6rem` | style.css:9092-9097 |
| `.queue-slot` | Keeps the room of the queue pill between the two ends (section 5.18) | style.css:5962-5974 |

**The arched title** (`tabTitle(text, sub, key, cls)`, tabs.js:39-43; `sectionTitle(...)` is the same a size down, tabs.js:49-51; letters by `arcText`, ui.js:323-338):

| Part | Properties | Source |
|---|---|---|
| `.tab-head` | `text-align: center; margin-top: 0.4rem` (directly in a page also `margin-bottom: 0.4rem`) | style.css:7292-7295, 9077-9079 |
| `.tab-title` | `margin: 0; padding-bottom: 0.6rem; font: 700 3.6rem/1.1 var(--round)`; every letter its own sticker: fill `--p1b`, outline `--p1`, `--sw: 0.8rem` (4 px), shadow `0.3rem 0.35rem`. **Blue on every page**, whatever the tab's color. | style.css:7297-7306 |
| `.tab-title.section` | `margin-top: 0.8rem; text-align: center; font-size: 2.6rem; --sw: 0.6rem` | style.css:9080-9085 |
| `.tab-title.seat` (Pass & Play) | fill `--c2`, outline `--c` | style.css:9087-9090 |
| `.tab-sub` | `margin: 0.4rem 0 0; color: var(--ct); font: 700 1.45rem/1.3 var(--text)` | style.css:7321-7325 |
| Long titles | More than 15 characters: `font-size = max(1.8, 34 / (length * 0.6))` rem, 2 decimals (16 characters 3.54rem, 24 characters 2.36rem) | tabs.js:40-41 |

The arch: all titles lie on one circle of radius `30em`, letters counted at `0.58em` each. Letter `i` of `n` is at `x = (i - (n - 1) / 2) * 0.58`, lowered by `x * x / 60` em and rotated by `(x / 30) * 57.2958` degrees about the middle of its foot (`transform-origin: 50% 100%`), so the middle rides high and the ends droop and lean outward; a longer title bends more. A space is `0.3em` wide and takes a position. Each letter drifts at half amplitude. Read aloud as one word (`aria-label` on the heading).

**The logo** (`logoHtml()`, ui.js:790-794; style.css:995-1046) is a link to the home page made of four overlapping pieces, left to right:

| Piece | Box width | Fill | Outline | Static tilt | Idle seed |
|---|---|---|---|---|---|
| "G" | 6.2797rem | `--p1b` | `--p1` | -4 deg | `logo:G` |
| "o" | 4.5rem | `--p3b` | `--p3` | 0 deg | `logo:o` |
| Club (stands in for the "l") | 2.514rem | `--p2b` (`--club-fill`) | `--p2` (`--club-stroke`) | 2 deg | `logo:club` |
| "f" | 4.2571rem | `--fw3` | `--fw` | 8 deg | `logo:f` |

| Rule | Properties |
|---|---|
| `.logo` | `display: flex; align-items: center; height: 6.4rem; font: 700 6.4rem/1 var(--text); text-decoration: none; transition: opacity 0.25s`; `.logo.pending { opacity: 0 }` until the font is ready |
| `.logo .lg` (each piece's box) | `flex: none; display: flex; align-items: center; justify-content: center; height: 6.4rem; margin-right: -1rem` (each piece overlaps the next by 10); last piece `margin-right: 0` |
| `.logo .stk` | `--sw: 1.2rem` (6 px visible outline); `transform: rotate(tilt)`; shadow offsets from `shadowVars(tilt)`; class `idle` |
| `.logo .club` | `width: 2.514rem; margin-right: -1.3rem` |
| `.logo .club-box` | `position: relative; width: 1.86rem; height: 7.334rem; transform: rotate(2deg)`; class `idle` |
| `.logo .club-art` | `position: absolute; left: 0.4rem; top: -0.3rem; height: 8.3rem; width: auto; overflow: visible`. The rough edge is in its own path. |

Total width: 6.2797 + 4.5 + 2.514 + 4.2571 - (1 + 1 + 1.3) = **14.2508rem**; height 6.4rem. The club is an inline SVG (`LOGO_CLUB`, ui.js:789; viewBox `0 0 39 138`, the design's `golf_club.svg` turned head-down). Its outline is drawn 10 viewBox units outside the shape (= 0.60rem at this size, matching the letters' 0.6rem), and its shadow is baked into the SVG: offset 3 viewBox units right and down (= 0.18rem) in black at 25% alpha, regardless of theme (it does not use `--shadow`).

The same logo, still and not a link, stands for a theme on its flag: the theme's own tokens (`data-theme-art`), `scale(0.6)`, `blur(2rem)` while locked and in focus once earned (style.css:8727-8738; H).

### 5.3 Buttons

**`.btn`** (style.css:1189-1230). Typical content: `[tilted icon] <span>Label[<span class="sub">second line</span>]</span> [mirrored twin icon] [<span class="badge">n</span>]`.

| Property | Value |
|---|---|
| Layout | `position: relative; display: flex; align-items: center; justify-content: center; gap: 0.8rem; min-height: 7.2rem (72); padding: 1rem` |
| Border | `0.4rem solid var(--c)`; on dark themes `color-mix(in srgb, var(--c) 30%, var(--c2))` (style.css:488-490) |
| Radius | `2.4rem (24)` |
| Fill / text | `background: var(--c2); color: var(--ct)` |
| Type | `font: 700 2.4rem/1 var(--text); text-align: center`; direct `span` children `white-space: nowrap` |
| Stickers inside | `--fill: var(--c2); --stroke: var(--c)` |
| Shadow at rest | none |
| Hover (only `@media (hover: hover)`) | `transform: translate(-0.15rem, -0.15rem); box-shadow: 0.3rem 0.3rem 0 var(--shadow)` |
| Pressed | `transform: scale(0.96); box-shadow: none; transition-duration: 0.08s` |
| Disabled | `filter: saturate(0.35) opacity(0.65)`; `cursor: not-allowed` |
| Transition | `transform 0.28s var(--spring), box-shadow 0.2s, filter 0.2s` |

Variants and contexts:

| Variant | Changes | Source |
|---|---|---|
| `.btn.tile` | **Dead** since 1.5.0 (the home menu's tiles). `flex-direction: column; gap: 1.2rem; min-height: 10.8rem` | style.css:1241-1253 |
| `.btn.small` | `min-height: 4.8rem; padding: 0.6rem 1.4rem; border-radius: 1.8rem; font-size: 1.6rem` | style.css:1262-1267 |
| `.btn.round` | `width: 7.2rem; height: 7.2rem; min-height: 0; border-radius: 50%; color: var(--c)`. No reference found in `web/*.js`. | style.css:1254-1261 |
| `.btn.btn-note` | A note in a button's frame: `font-size: 1.6rem; line-height: 1.3; text-wrap: balance; filter: saturate(0.35) opacity(0.65); pointer-events: none`. No reference found in `web/*.js`. | style.css:1233-1240 |
| `.btn .sub` | Second line: `display: block; margin-top: 0.8rem; font-size: 1.6rem; color: var(--c)` | style.css:1268-1273 |
| `.btn .badge` (count bubble) | `position: absolute; top: -1rem; right: -0.6rem; min-width: 2.8rem; height: 2.8rem; padding: 0 0.7rem; border-radius: 1.4rem; display: grid; place-items: center; background: var(--c); color: var(--c2); font: 700 1.6rem/1 var(--text); box-shadow: 0.2rem 0.2rem 0 var(--shadow)` | style.css:1274-1289 |
| `.menu-list .btn` (settings and game-menu rows; list `gap: 0.8rem`) | `min-height: 5.6rem; font-size: 2rem; justify-content: flex-start; padding: 0.8rem 1.6rem; gap: 1.2rem`; `.pref` rows `font-size: 1.7rem`, their label wraps (`line-height: 1.15`) | style.css:5793-5813 |
| `.dialog-actions .btn` | `flex: 1 1 12rem; min-height: 5.6rem; font-size: 2rem` | style.css:6260-6270 |
| `.start-game .btn`, `.solve-btn` | `min-height: 6.4rem; font-size: 2.2rem`; `.sub` `margin-top: 0.4rem; font-size: 1.4rem`; Start a Game's also `box-shadow: 0.3rem 0.3rem 0 var(--shadow)` at rest | style.css:7596-7600, 7601-7604, 7770-7773, 7774-7777 |
| `.start-btn.dimmed` (Start a Game while its list is open, reading "Close") | `filter: saturate(0.3) opacity(0.75)`, over `0.25s` | style.css:7606-7608, 7609-7611 |
| `.btn.start-mode.offline`, `.btn.race-mode.locked` | Everything but the corner pill (and, offline, the count) at `opacity: 0.5`; still pressable, and says why (I, J) | style.css:11572-11574, 11575-11577 |
| `.panel .btn.panel-action` | `width: 100%; justify-content: center; margin-top: 1.2rem` | style.css:11943-11947 |
| `.profile-friend` | `width: 100%; justify-content: center` | style.css:9430-9433 |
| `.friend-req .btn.small` | `min-height: 4rem; padding: 0.4rem 1rem; font-size: 1.4rem` | style.css:7935-7939 |
| `.summary-main.pending:disabled` (a results button waiting for the server) | `opacity: 1; filter: none; transform: scale(0.96)`, breathing `pending-breathe` (`scale: 0.97; opacity: 0.8`) `0.7s ease-in-out 0.15s infinite alternate` | style.css:4721-4728 |
| `.cols .btn` | **Dead.** `min-height: 4.8rem; border-radius: 1.6rem; font: 700 2rem/1 var(--text); padding: 0.4rem` | style.css:5489-5499 |
| `.leader-tabs .btn` | **Dead** since 1.5.0 (the old leaderboard's tabs) | style.css:6580-6581 |
| `.queue-accept` | Section 5.18 | style.css:6080-6092 |
| `.armed` (a button that has asked "Sure?") | `filter: saturate(1.4) brightness(0.95); outline: 0.3rem solid var(--p2); outline-offset: 0.2rem` | style.css:7136-7140 |
| Focus theme | `.btn > .tilt` and `.field > .tilt` are `display: none` (no decorative icons) | style.css:6952-6961 |
| `.signin-wrap` | A Sign in button: our `.btn` with Google's own button laid invisibly over it, scaled to cover it, so a press goes to Google. Natively: our button, starting the platform's Google sign-in (D2). | app.js:3996-3998; style.css:8266-8270, 8275-8285 |

**Stacked sticker button `.close-btn`** (Back, Close, Refresh, Copy, Quit, Leave): an icon sticker over a text label, no box.

| Property | Value | Source |
|---|---|---|
| Layout | `display: flex; flex-direction: column; align-items: center; gap: 0.5rem; flex: none` | style.css:5613-5618 |
| Label | `color: var(--ct); font-size: 1.6rem; line-height: 1.2` | style.css:5619-5621 |
| Sticker | `--fill: var(--c2); --stroke: var(--c)` | style.css:5622-5623 |
| States | hover `scale(1.14)`; pressed `scale(0.88)`; `transition: transform 0.25s var(--spring)` | style.css:5624-5631 |

### 5.4 Fields, inputs and selects

`field(label, body, iconName, extra)` (app.js:802-804) produces `<label class="field extra"><span class="label">Label</span>[tilted(iconName, 24)]body</label>`.

| Part | Properties | Source |
|---|---|---|
| `.field` | `position: relative; display: flex; align-items: center; gap: 0.8rem; min-height: 7.2rem; padding: 0.8rem 1.2rem; border: 0.4rem solid var(--c); border-radius: 2.4rem; background: var(--c2); color: var(--ct); font: 700 2.4rem/1 var(--text); text-align: left; width: 100%`; stickers `--fill: var(--c2); --stroke: var(--c)`. The dark-theme border softening applies to `.btn` and `.chip` only: a field keeps the full `--c` border in every theme. | style.css:1294-1310 |
| `.field > .label` | Sits on the top border: `position: absolute; left: 2rem; top: -1.25rem; font: 700 1.6rem/1.4 var(--text); color: var(--c2); -webkit-text-stroke: 0.5rem var(--c); paint-order: stroke fill; white-space: nowrap`. Reads as pale letters with a 2.5 px outline in the border's color, interrupting the border. Rough edge (Seurat 14). | style.css:1311-1321 |
| `.field input`, `.field select` | `flex: 1; min-width: 0; width: 100%; border: 0; outline: 0; background: transparent; font: inherit; line-height: 1.4; color: inherit; padding: 0; appearance: none; text-overflow: ellipsis`. No placeholder style is defined. | style.css:1322-1340 |
| `.field .value` | The shown value of a select: `flex: 1; min-width: 0; line-height: 1.4; white-space: nowrap; overflow: hidden; text-overflow: ellipsis` | style.css:1345-1352 |
| `.field select.cover` | The real `<select>` laid invisibly over the whole field: `position: absolute; inset: 0; width: 100%; height: 100%; opacity: 0; font-size: 1.6rem`. Tapping the field opens the platform's own picker; the field shows the chosen option's text in `.value` (`selectField()`, app.js:806-814). | style.css:1353-1361 |
| Names: `data-max-chars="12"` | A display name is cut to 12 **characters as a person counts them** (grapheme clusters: an emoji is one) as it is typed | ui.js:799-812 |
| `.field.hug`, `.field.compact`, `.field.locked` | **Dead:** no markup | style.css:1413-1423, 1953-1957 |
| `.field.locked` | `filter: saturate(0.5) opacity(0.7)` | style.css:1421-1423 |
| Placeholder | Only the Friends sheet styles one: `color: var(--c); opacity: 1` | style.css:10723-10726 |
| `.share .field` | `font-size: 1.5rem; min-height: 5.6rem` (the invite link beside its Copy sticker; `.share { display: flex; align-items: center; gap: 1.2rem }`, `.share-copy { margin-top: 0.4rem }`) | style.css:1969-1981 |
| Keyboard focus | `:root.keyboard .field:focus-within { outline: 0.3rem solid var(--p1); outline-offset: 0.2rem }` | style.css:1341-1344 |
| `.form-grid` | **Dead.** `display: grid; grid-template-columns: repeat(auto-fit, minmax(16rem, 1fr)); gap: 1.8rem 1rem; margin-top: 1.2rem` | style.css:1947-1952 |
| `.rules-box` (a field-like frame that expands) | `position: relative; border: 0.4rem solid var(--fw); border-radius: 2.4rem; background: var(--fw3)`; its `.label` is the same stroked label (`font-size: 1.6rem; color: var(--fw3); -webkit-text-stroke: 0.5rem var(--fw)`, `left: 2rem; top: -1.25rem`) | style.css:1663-1680 |

### 5.5 Info sticker and unfolding explanation

`infoField(key, fieldHtml, text)` (app.js:815-822) wraps a field in a `.stack`, adds an info button inside the field, and an explanation after it.

| Part | Properties | Source |
|---|---|---|
| `.field > .field-info` | On the border's top edge at the end opposite the label: `position: absolute; right: 1.2rem; top: -1.9rem; z-index: 1; display: grid; place-items: center; padding: 0.8rem` (a fingertip-sized target). Sticker: `icon("info.circle.fill", 20, { idle: false })`, drawn flat (`filter: none`): fill `--c2`, outline `--c`, "i" in the outline color. | style.css:1362-1377 |
| `.info-hint` (closed) | `display: grid; grid-template-rows: 0fr; margin-top: -1rem; opacity: 0; transform: translateY(-0.6rem); visibility: hidden`. The negative margin gives back the stack's 1rem gap, so a closed hint takes no room at all. | style.css:1380-1389 |
| `.info-hint.open` | `grid-template-rows: 1fr; margin-top: 0; opacity: 1; transform: none; visibility: visible` | style.css:1394-1402 |
| Opening transition | `grid-template-rows 0.28s ease, margin-top 0.28s ease, opacity 0.24s ease 0.06s, transform 0.28s ease, visibility 0s` | style.css:1399-1400 |
| Closing transition | `grid-template-rows 0.28s ease, margin-top 0.28s ease, opacity 0.2s ease, transform 0.28s ease, visibility 0s 0.28s` | style.css:1386-1387 |
| Content | `.info-hint > .hint { min-height: 0; overflow: hidden }`: a `.hint` paragraph (1.6rem / 1.4, `--accent`) | style.css:1390-1393 |
| Reduced motion (device or setting) | `transition: none` | style.css:1403-1412 |

Visual result: the explanation's height grows from 0 to its natural height over 0.28 s while it fades in and slides down 6 px; everything below it is pushed down smoothly. Open hints are remembered for the session (`openInfo`, app.js:817, 5042-5048).

### 5.6 Chips

| Part | Properties | Source |
|---|---|---|
| `.chip` | `flex: 1 1 auto; display: flex; align-items: center; justify-content: center; gap: 0.8rem; min-height: 6.4rem; padding: 1.2rem 0.8rem; border: 0.4rem solid var(--c)` (dark themes: the 30% mix); `border-radius: 2.4rem; background: var(--c2); color: var(--ct); font: 700 1.6rem/1.4 var(--text)`; stickers `--fill: var(--c2); --stroke: var(--c)` | style.css:1429-1447 |
| States | hover (hover devices): same lift as `.btn`; pressed `scale(0.94)`; `transition: transform 0.28s var(--spring), box-shadow 0.2s` | style.css:1211-1219, 1444-1450 |
| Selected `.chip[aria-pressed="true"]` | Switches to the blue triple: `--c: var(--p1); --c2: var(--p1b); --ct: var(--p1t)` (no animation) | style.css:1451-1455 |
| `.rules-closed .chip` (three presets in a row) | `flex: 1 1 0; min-width: 0; gap: 0.5rem; padding: 1.2rem 0.4rem; font-size: 1.5rem; white-space: nowrap` | style.css:1743-1750 |
| `.chip.patch-chip` (a news chip: the new patch in `c-p4` with `newspaper.fill`, unread notifications in `c-p2` with `bell.fill`; each `icon(..., 20, { idle: false })`, words, `glyph("chevron.right", 12)`) | `flex: none; align-self: center; display: inline-flex; gap: 0.6rem; min-height: 0; padding: 0.5rem 1.2rem; border-width: 0.3rem; border-radius: 2rem; font-size: 1.4rem; animation: pop 0.45s var(--spring) both` | style.css:4621-4632; app.js:1873, 2109 |

The 1.4.0 tabs (`.chips.list-tabs` on Match history, `.leader-tabs` on the Leaderboard) are **Dead** CSS (style.css:7144-7157, 6580-6581): both pages now use the selector strip or the tab bar (5.23).

### 5.7 Panel

| Part | Properties | Source |
|---|---|---|
| `.panel` | `border: 0.4rem solid var(--c); border-radius: 2.4rem; background: var(--c2); color: var(--ct); padding: 1.6rem 1.4rem`; stickers `--fill: var(--c2); --stroke: var(--c)` | style.css:1456-1464 |
| Headings | `.panel h2, .panel h3 { font: 700 2rem/1.2 var(--text); margin-bottom: 0.8rem }`; an icon in a heading or paragraph: `margin-right: 0.8rem; vertical-align: middle` | style.css:1465-1475 |
| Stats cards `section.panel.stats-card`, `.profile-compare` | `padding-block: 1rem 0.4rem` (compare `0.6rem 0.4rem`); centered `h2` `1.7rem`; table `1.3rem`, fixed layout, first column 44% (rule activations 40%, compare 30%), cells `0.45rem 0.3rem`, centered, wrapping; row names in `--c`; lines between rows `--c` at 30%, the one under the heading full | style.css:10397-10452, 10380-10396 |
| Paragraphs | `.panel p + p { margin-top: 0.8rem }` | style.css:1476-1478 |
| `.guide`, `.guide-shot` (Home Screen guide; web only) | list `gap: 1.6rem`; image `max-width: 24rem; border: 0.3rem solid var(--c); border-radius: 1.6rem; background: #fff` | style.css:1481-1497 |

### 5.8 Pills, tags and value bubbles

| Component | Properties | Source |
|---|---|---|
| `.pill` | `display: inline-flex; align-items: center; gap: 0.5rem; padding: 0.2rem 1rem; border-radius: 1.4rem; background: var(--c); color: #fff; font-size: 1.3rem; white-space: nowrap`. Icons inside are `glyph(name, 14)` (text-colored, flat). | style.css:1509-1519 |
| `button.pill` | tappable: pressed `scale(0.92)`, `transition: transform 0.25s var(--spring)` | style.css:1522-1532 |
| `.pill.pill-btn` (rules in play, on a player's sheet) | with a `glyph("chevron.right", 11)`, `gap: 0.4rem`; pressed `scale: 0.95`, `0.15s ease` | style.css:9534-9540, 9541-9543 |
| `.pill.rule-state` | Section 2.6 | style.css:220-243 |
| `.new-tag` | `display: inline-grid; place-items: center; padding: 0.3rem; border-radius: 0.4rem; background: var(--p2); color: #fff; font-size: 0.8rem; line-height: 1.4; vertical-align: middle` (text "NEW") | style.css:1498-1508 |
| `.btn .badge` | Section 5.3 | style.css:1274-1289 |
| `.pref-value` | Section 5.9 | style.css:5814-5827 |
| `.flag-new`, `.rank-move`, `.pz-diff`, `.new-dot` | Section 5.24 | |

### 5.9 Toggles and checkboxes

There is no sliding switch in the interface.

| Component | Structure and properties | Source |
|---|---|---|
| **Setting row** (`prefRow`) | `<button class="btn c-fw pref" role="switch" aria-checked>` containing `tilted(symbol, 26)` (`size` smaller for a wide symbol), `<span class="grow">Label</span>` (left-aligned), `<b class="pref-value [on]">On / Off</b>`. A disabled row has the disabled button look. | app.js:1886-1890 |
| `.pref-value` | `flex: none; min-width: 5.6rem; padding: 0.2rem 1rem; border-radius: 99rem; background: var(--c); color: var(--paper); font: 700 1.5rem/1.5 var(--text); text-align: center; opacity: 0.45`; `.on { opacity: 1 }`. The value pill is the only thing that changes (text and opacity); there is no transition. | style.css:5814-5827 |
| **Checkbox row** `.rule-row` (rules picker) | `display: flex; align-items: center; gap: 1rem; font-size: 1.6rem; color: var(--fw); text-align: left`. Unchecked sticker: `tilted("circle.fill", 24, { idle: false, sw: 2.5, cls: "bare" })` (fill `--fw3`, outline `--fw`, rough edge, no shadow). Checked (`aria-checked="true"`): `tilted("checkmark.circle.fill", 24, { idle: false, sw: 2.5 })` with fill `--p1b`, outline `--p1`, the check in the outline color, with shadow; text `--fw-text`. `small` under the name: `1.2rem / 1.3`, `--fw`. A rule added in 1.7.0 has the `.new-tag` "NEW" after its name. | style.css:1784-1807; app.js:3034-3035 |
| Preset picture buttons (`.rule-row` with `data-preset`) | A column: `tilted(symbol, 52)` over the name; chosen: fill `--p1b`, outline `--p1` | app.js:3046 |
| Locked rule `.rule-check.locked` (a House rule in puzzles) | `icon("lock.fill", 22, { idle: false, sw: 2.5 })` where the check would be, fill `--c`, outline `--paper`; no hover | app.js:4670-4671; style.css:5772-5776 |
| **Round check** `.rule-check` (rules sheet) | `display: grid; place-items: center; padding: 0.4rem`; unchecked fill `--c2`, outline `color-mix(in srgb, var(--c) 55%, var(--c2))`; checked fill `--c`, outline `--paper`; hover `scale(1.12)`, `transition: transform 0.25s var(--spring)` | style.css:5754-5770 |
| `.check` (native checkbox), `.filter-row` | **Dead.** | style.css:1958-1968, 6518-6528 |

### 5.10 Lists and tables for the long pages

| Part | Properties | Source |
|---|---|---|
| `.list` | column, `gap: 1rem` | style.css:1810-1814 |
| `.list-item` | `display: flex; align-items: center; gap: 1.2rem; padding: 1.2rem 1.4rem; border: 0.4rem solid var(--c); border-radius: 2.4rem; background: var(--c2); color: var(--ct); text-align: left; width: 100%`; stickers `--fill: var(--c2); --stroke: var(--c)`; `transition: transform 0.28s var(--spring), box-shadow 0.2s`; a `button.list-item` gets the hover lift on hover devices. The dark-theme border softening does not apply (full `--c` border). | style.css:1815-1831, 1211-1219 |
| `.list-item strong` / `small` | `display: block; font-size: 2rem; line-height: 1.2; overflow-wrap: anywhere` / `display: block; font-size: 1.3rem; line-height: 1.4; opacity: 0.75` | style.css:1832-1843 |
| `.table-wrap` | `overflow-x: auto; margin: 0.8rem -0.4rem 0; padding: 0 0.4rem` | style.css:1849-1853 |
| In a panel / a sheet | The scroller runs out to the box's edges (`margin-inline: -1.4rem; padding-inline: 1.4rem`; sheet `1.6rem`), so columns slide under the border instead of being cut short of it; a card ending with a table has no padding under it but `0.7rem` | style.css:1856-1859, 1863-1865, 1866-1868, 10916-10919 |
| `table` | `width: 100%; border-collapse: collapse; font-size: 1.4rem` | style.css:1869-1873 |
| `th, td` | `padding: 0.7rem 0.8rem; text-align: left; border-bottom: 0.2rem solid var(--c); white-space: nowrap`; `tbody th` wraps; the last row of the table has no line | style.css:1874-1894 |
| `tr.sub-rule` (a rule's parts, tucked under it) | `padding-block: 0.4rem; font-size: 1.25rem`; lines `0.1rem` of `--c` at 45%; its name indented `3.6rem` behind a hanging `arrow.turn.down.right` (`0.95em`, opacity 0.8), at opacity 0.85; the last part ends on the full `0.2rem` line | style.css:1895-1925 |
| `.match-table` (a saved match) | `1.3rem`; row lines `--c` at 45%; cells `0.3rem` sideways, `1.4rem` between columns | style.css:8983-8985, 8988-8990, 8991-8994, 8996-8998 |
| `details > summary` | `cursor: pointer; list-style: none; font-size: 1.6rem; padding: 0.4rem 0`; text marker "▸ " (closed) / "▾ " (open) before the summary; no animation | style.css:1926-1940 |
| `.section-title` | **Dead.** Section headings are `.tab-title.section` | style.css:6978-6981 |
| `.rule-card` (a row with an icon, title and text) | `display: flex; gap: 1.2rem; align-items: flex-start; padding: 1rem 0; border-bottom: 0.2rem solid rgb(0 0 0 / 0.08)` (none on the last); icon column `width: 4rem`; `strong` `1.7rem / 1.3`; `p` `700 1.4rem/1.35` at `opacity: 0.8`; `.off` dims everything but its right-hand controls to `opacity: 0.5`; stickers fill `--c`, outline `--paper` | style.css:5712-5743 |
| `.tally` (score breakdown well) | column `gap: 0.5rem; padding: 1.2rem 1.4rem; border-radius: 1.8rem; background: rgb(255 255 255 / 0.55); font-size: 1.6rem` (dark themes: `color-mix(in srgb, var(--c2) 55%, #000)`); rows are `space-between` with `gap: 1.2rem`; `.total` has `border-top: 0.3rem solid var(--c); padding-top: 0.6rem; margin-top: 0.3rem; font-size: 2rem`; `.tally.plain` has no well on the light themes | style.css:5632-5711 |
| `.series-info` (a player's sheet: what is being played) | The same well: `padding: 1.2rem 1.4rem; border-radius: 1.8rem`, light and dark fills as `.tally` | style.css:9496-9500, 9501-9503 |

### 5.11 Expanding box (`.collapse`)

Used by the rules picker; the mechanism is generic.

| Part | Properties | Source |
|---|---|---|
| `.rules-head` (the tappable header) | `display: flex; align-items: center; justify-content: space-between; width: 100%; min-height: 6.4rem; padding: 0.8rem 1.2rem; font: 700 2.4rem/1 var(--text); color: var(--fw-text); text-align: left`; its left group is `display: flex; align-items: center; gap: 0.8rem` | style.css:1681-1696 |
| Chevron `.rules-head .chev` | `glyph("chevron.right", ...)`, `margin-right: 1.3rem; transition: transform 0.3s var(--spring)`; open: `transform: translateX(-0.3rem) rotate(90deg)` | style.css:1697-1706 |
| `.collapse` | `display: grid; grid-template-rows: 0fr; opacity: 0; transition: grid-template-rows 0.45s cubic-bezier(0.3, 1, 0.3, 1), opacity 0.3s`; `.open { grid-template-rows: 1fr; opacity: 1 }`; child `min-height: 0; overflow: hidden` | style.css:1707-1723 |
| Rows appearing | `.rules-box.opening .rule-row { animation: row-in 0.4s var(--spring) both; animation-delay: calc(var(--i, 0) * 22ms + 80ms) }`. **Quirk:** `row-in` is declared twice and the later one wins everywhere, so since 1.5.0 these rows rise (`from opacity: 0; transform: translateY(0.8rem)`, style.css:7779-7784) instead of sliding in from the left (style.css:1755-1760). | style.css:1751-1760 |
| Body | `.rules-body { display: flex; flex-direction: column; gap: 2.4rem; padding: 1.4rem 1.2rem 1.6rem }` | style.css:1724-1729 |

Visual result: the content's height animates between 0 and its natural height in 0.45 s with a fast-out ease (no overshoot) while fading; the clipped box is widened 0.6rem each side so chip shadows are not cut (style.css:1730-1734).

### 5.12 Notes, empty states, loading line

| Component | Properties | Source |
|---|---|---|
| `.hint` | `color: var(--accent); font-size: 1.6rem; line-height: 1.4`; `.hint.dark` uses `--on-bg2`; inside `.sheet`, `.summary`, `.modal` (and `.panel .hint.dark`) it uses `--c` | style.css:1087-1091, 1110-1121 |
| `.loading`, `.empty` | `padding: 4rem 1.6rem; text-align: center; color: var(--on-bg2)` (inside a sheet: `--c`) | style.css:894-899, 1118-1121 |
| Boot line `.loading.boot` | Text "Shuffling the table…" (index.html:50). `animation: boot-late 0.25s ease 0.8s both` with `from { visibility: hidden; opacity: 0 }`: it stays invisible for 0.8 s, then fades in over 0.25 s, so a quick start never shows it. The backdrop is hidden (`:root.booting #backdrop { visibility: hidden }`) until the first page is drawn or 800 ms have passed (app.js:5719). | style.css:900-915 |
| `.empty-fill` | Section 5.1. One use left: the open tables list, "No open tables yet." / "Host one and invite a friend!" (app.js:3453) | style.css:1054-1062 |
| `.watch-empty` (a dashed box with a line in it) | `padding: 1.4rem; border: 0.3rem dashed color-mix(in srgb, var(--fw) 70%, transparent); border-radius: 1.8rem; text-align: center; font: 700 1.5rem/1.35 var(--text)`; what is written in any dashed box is `--fw` | style.css:8156-8164, 9134-9141 |
| `.friends-empty`, `.pb-empty` (an empty box's line) | `margin: 0.4rem 0 0.8rem; font: 700 1.5rem/1.35 var(--text)` / `700 1.4rem/1.35`, `--ct` | style.css:7907-7910, 7764-7769 |
| `.profile-status` ("Saved") | `min-height: 1.4em; margin: -0.6rem 0 0; opacity: 0`; `.show { animation: profile-saved 1.8s ease-out }` (opacity 1 from 10% to 70% of the time, 0 at both ends) | style.css:1096-1109 |
| `.credit` | `font: 700 1.6rem/1 var(--round); color: var(--accent); text-align: center; padding-top: 0.6rem` | style.css:1169-1175 |
| `.sheet-note` | `margin-top: 2rem; text-align: center; text-wrap: balance` | style.css:5601-5605 |

### 5.13 Scrollbars

| Rule | Value | Source |
|---|---|---|
| Size | `::-webkit-scrollbar { width: 1.2rem; height: 1.2rem }` | style.css:1131-1134 |
| Track, corner | transparent | style.css:1135-1138 |
| Thumb | `border: 0.35rem solid transparent; border-radius: 99rem; background: var(--scroll-thumb) padding-box`: a 0.5rem-wide pill, the surrounding strong and pale colors half and half (`--fw` / `--fw3`: Golf `#9be473`, Pool `#74d8d2`, Poker `#2c6448`, Night `#2b603c`, Focus `#303030`). A table that scrolls sideways has the full `--c`. | style.css:1123-1156 |
| Thumb hover / active | `background-color: var(--c)` | style.css:1145-1148 |
| In `.sheet`, `.summary`, `.social-dialog` | track `margin-block: 2.4rem` (keeps the pill clear of the rounded corners) | style.css:1158-1162 |
| Firefox | `scrollbar-width: thin; scrollbar-color: var(--scroll-thumb) transparent` | style.css:1163-1168 |
| Hidden scrollbars | `.avatar-strip`, `.emote-faces`, `.emote-words`, `.bracket`, `.bf-list`, `.pz-leaders-scroll`, Start a Game's open list | style.css:1558-1565, 3990, 4021, 10018, 9326, 8809, 7587 |

`UNVERIFIED:` whether iOS Safari honors `::-webkit-scrollbar` styling at all (it normally shows its own overlay indicator); check on a device before reproducing this pill natively.

### 5.14 Links

| Context | Style | Source |
|---|---|---|
| Default `a` | `color: var(--p1t)`, browser underline | style.css:763-765 |
| `.credit a` | `color: var(--on-bg2); text-decoration: none; white-space: nowrap`; hover underline `0.15em` thick, offset `0.2em` (`Designed by Spencer & Alex`, tabs.js:1480) | style.css:1177-1186 |
| `.sheet-note a` with `out-arrow` | a link that leaves the game ends in the `arrow.up.right` text symbol, `0.62em` wide | style.css:831-835; app.js:2304 |
| `.sheet-note a` | `color: inherit; white-space: nowrap; text-decoration: underline; text-decoration-thickness: 0.12em; text-underline-offset: 0.2em` | style.css:5606-5612 |
| Privacy page header links (dark themes) | `color: var(--on-bg)` | style.css:2004-2007 |

### 5.15 Scrim, modal, sheet

**Scrim.** One look everywhere: `background: var(--scrim)` plus `backdrop-filter: var(--scrim-blur)` (a 3 px blur of everything behind). Used by `.modal-shade`, `.sheet-shade::before`, `.summary-scrim`, `.social-dialog::backdrop`.

**Modal** (a centered card inside a full-screen shade; markup `<div class="modal-shade"><section class="modal panel c-*">`):

| Part | Properties | Source |
|---|---|---|
| `.modal-shade` | `position: fixed; inset: 0; z-index: 100; background: var(--scrim); backdrop-filter: var(--scrim-blur); display: flex; align-items: center; justify-content: center; padding: 1.6rem; animation: fade 0.2s both; touch-action: auto` | style.css:5393-5412 |
| `.modal` | `position: relative; width: 100%; max-width: 37rem; box-shadow: 0.4rem 0.4rem 0 var(--shadow); animation: pop 0.4s var(--spring)`; plus the `.panel` frame; `h2` `2.2rem` | style.css:5413-5422 |
| Corner dismiss `.dialog-x` | `position: absolute; top: -1.5rem; right: -1.5rem; display: grid; place-items: center; width: 3.4rem; height: 3.4rem`; sticker `icon("xmark.circle.fill", 26)`, fill `--c2`, outline `--c`; pressed `scale(0.85)` in `0.08s`; `transition: transform 0.28s var(--spring)` | style.css:4662-4679 |

**Sheet** (the bottom sheet used for Settings, Theme, the game menu, rules, player cards, profiles, matches, friends, puzzle and mode introductions, patch notes, claims and the split recap). Markup (app.js:2363-2364, 2405-2410): `<div id="sheet" class="sheet-shade"><section class="sheet c-*" role="dialog"><div class="sheet-head"><h2>Title</h2><button class="close-btn" data-sheet-close>icon("xmark.circle.fill", 44)<span>Close</span></button></div> ... </section></div>`.

| Part | Properties | Source |
|---|---|---|
| `.sheet-shade` | `position: fixed; inset: 0; z-index: 100; display: flex; align-items: flex-end; justify-content: center; padding: 0`; no background of its own | style.css:5393-5407, 5509-5519 |
| `.sheet-shade::before` (the dim) | `position: absolute; inset: 0; background: var(--scrim); backdrop-filter: var(--scrim-blur); animation: fade 0.2s both`. The dim fades on its own layer so the sheet is not faded with it. | style.css:5520-5528 |
| `.sheet` box | `position: fixed; left: 0; right: 0; margin: 0 auto; width: 100%; max-width: 48rem; border: 0.4rem solid var(--c); border-bottom: 0; border-radius: 3.2rem 3.2rem 0 0; background: var(--c2); color: var(--ct)`; stickers `--fill: var(--c2); --stroke: var(--c)`; `user-select: text` | style.css:5536-5573 |
| Height and tail | `--sheet-tail: max(10rem, 7dvh); bottom: calc(-1 * var(--sheet-tail)); max-height: calc(86dvh + var(--sheet-tail))`: the visible sheet is at most 86% of the screen height; it continues `--sheet-tail` below the screen's bottom edge so its overshooting entrance never opens a gap. | style.css:5544-5551 |
| Padding | `2rem 1.6rem calc(max(2rem, env(safe-area-inset-bottom)) + var(--sheet-tail))` | style.css:5556 |
| Scrolling | `overflow: auto; overscroll-behavior: contain; scrollbar-gutter: stable both-edges`. The whole sheet scrolls (title included); only Close stays. | style.css:5552-5555 |
| Entrance | `animation: sheet-in 0.45s var(--spring) both` with `from { transform: translateY(60%); opacity: 0 }`: rises from 60% of its own height below, overshoots upward by up to about 6% of its height, settles. While it rises (first 500 ms, class `entering`) its stickers do not drift. | style.css:5564-5579, 5529-5535; app.js:629-646 |
| Content that arrives late (`fillSheet`) | Waits until the 450 ms rise is over, then goes in with a 220 ms `ease-out` fade; a bottom sheet that grows slides up by the difference (`translateY(grow)` to none, 340 ms `cubic-bezier(0.22, 1, 0.36, 1)`) so its top edge never jumps. Reduced motion: simply there. | app.js:685-707 |
| `.sheet.settled` | `animation: none` (a sheet redrawn in place after a table update) | style.css:5580-5583 |
| Exit | None: `closeSheet()` hides the shade immediately (app.js:760-775). Closed by the Close button, a tap on the dim outside the sheet (app.js:5004), Escape (app.js:5531), or any navigation (app.js:609). | |
| The page behind | Holds still while a sheet, dialog or modal is up: a vertical swipe or wheel only scrolls the pop-up (or a list in it), and what it cannot take goes nowhere. Sideways swipes are left alone. | app.js:708-759; style.css:5500-5508 |
| Head | `.sheet .sheet-head { display: contents }`; `h2 { float: left; max-width: calc(100% - 9rem); margin-bottom: 1.4rem; font-size: 2.4rem; line-height: 1.1 }`; `.close-btn { float: right; position: sticky; top: 0; z-index: 5; margin: 0 0 1.4rem 1rem }`; the next element clears both. Close therefore floats at the top right and stays there while the sheet scrolls under it. | style.css:3865-3894, 5584-5594 |
| Section headings | `.sheet h3 { font-size: 1.6rem; margin: 1.8rem 0 0.8rem; opacity: 0.7 }`; `.sheet-sub` `700 1.7rem/1.2` | style.css:5595-5599, style.css:7931-7934 |
| Two-line title | A `small.sheet-sub` inside the `h2`: `display: block; margin-top: 0.4rem; 700 1.5rem/1.3; opacity: 0.75` | style.css:3886-3891 |
| Player's sheet `.profile-sheet` | Its avatar comes right up to the sheet's top edge beside Close: Close gives up the room under it (`margin-bottom: -7.4rem`) | style.css:9556-9558, 9559-9561 |
| Claim sheet, split recap | Centered head, no Close button; `h2` `2.8rem` / `2.6rem` on one line (H) | style.css:8412-8418, 8459-8467 |
| Wide screens (`min-width: 760px`, any pointer) | The shade centers it with `padding: 1.6rem`; the sheet becomes a card: `position: relative; bottom: auto; --sheet-tail: 0rem; border-bottom: 0.4rem solid var(--c); border-radius: 3.2rem; animation-name: sheet-in-center` (`from { transform: translateY(6rem); opacity: 0 }`) | style.css:6432-6450 |

Sheets take a color class: Settings, Theme, the table menu, Friends, introductions and patch notes are `c-fw`; a lobby's rules, the account and the Daily Puzzle's help `c-p1`; How puzzles work `c-p4`; a player's stats `c-p3`; a player's rules sheet and profile take that player's seat color.

### 5.16 Dialogs (`.social-dialog` and its variants)

Native `<dialog>` elements opened with `showModal()` (centered by the browser, in the top layer, focus trapped, Escape closes).

| Part | Properties | Source |
|---|---|---|
| `.social-dialog` | `width: min(42rem, calc(100vw - 3.2rem)); max-height: 86dvh; padding: 2rem 1.6rem; border: 0.4rem solid var(--p1); border-radius: 2.8rem; background: var(--p1b); color: var(--p1t); font: 700 1.6rem/1.4 var(--text); box-shadow: 0.4rem 0.4rem 0 var(--shadow)`; context `--c/--c2/--ct` = blue triple; stickers `--fill: var(--p1b); --stroke: var(--p1)` | style.css:6193-6208 |
| Open | `.social-dialog[open] { animation: pop 0.4s var(--spring) }` (from `scale: 0.6; opacity: 0`) | style.css:6244-6246 |
| Backdrop | `::backdrop { background: var(--scrim); backdrop-filter: var(--scrim-blur) }` (no fade) | style.css:6247-6251 |
| `h2` | `font-size: 2.4rem; line-height: 1.15; margin-bottom: 0.8rem` | style.css:6252-6256 |
| `.hint` inside | `color: var(--p1)` | style.css:6257-6259 |
| `.dialog-actions` | `display: flex; flex-wrap: wrap; gap: 0.8rem; margin-top: 1.6rem`; buttons as in 5.3 | style.css:6260-6270 |
| `.leave-dialog` | `position: relative; overflow: visible` so the corner `.dialog-x` can sit outside the card | style.css:4642-4647 |
| `.dialog-actions.signin-actions` | `flex-wrap: nowrap; align-items: center; gap: 1.6rem`; its button stretches | style.css:4633-4641 |
| **Removed in 1.5.0:** `.patch-dialog` | A new patch's notes are a sheet now: `.patch-sheet`, its `.pill` "New update" over the title, and a full-width `c-p3` button at the end of the notes | style.css:4650-4654, 4658-4661; app.js:1661-1665 |
| `.social-dialog.invite-dialog` | `overflow: visible; display: flex; flex-direction: column`, so the corner `.dialog-x` can hang outside; everyone in it scrolls in one list: `.invite-scroll { flex: 1 1 auto; min-height: 0; margin-top: 1.2rem; overflow-y: auto; padding: 0.4rem 0.6rem 0.6rem 0.2rem; margin-inline: -0.2rem -0.6rem }`; rows `display: flex; align-items: center; gap: 1.2rem`; the Invite sticker column is `6.6rem` wide | style.css:6209-6243; app.js:1386-1398 |

### 5.17 Toast

One toast at a time (`#toast`, index.html:56; `toast(text)`, app.js:420-431). Content: the text and a close sticker.

| Part | Properties | Source |
|---|---|---|
| Position | `position: fixed; left: 0; right: 0; margin-inline: auto; bottom: max(2.4rem, env(safe-area-inset-bottom)); z-index: 200; width: max-content; max-width: min(46rem, calc(100vw - 3.2rem))` (centered, hugging its text) | style.css:5873-5884 |
| Box | `padding: 0.7rem 1.9rem 0.7rem 1.4rem; border: 0.4rem solid var(--ink); border-radius: 1.6rem; background: var(--paper); color: var(--ink); font-size: 1.4rem; line-height: 1.3; text-align: left; box-shadow: 0.3rem 0.3rem 0 var(--shadow)` | style.css:5885-5893 |
| Entrance | `animation: toast-in 0.4s var(--spring)` with `from { transform: translateY(3rem) scale(0.8); opacity: 0 }` | style.css:5894, 5938-5943 |
| Close mark `.toast-close` | `position: absolute; top: -1.2rem; right: -1.2rem; width: 2.8rem; height: 2.8rem; display: grid; place-items: center`; sticker `icon("xmark.circle.fill", 20, { idle: false })`, fill `--ink`, outline `--paper`; pressed `scale(0.85)` in `0.08s`; `transition: transform 0.28s var(--spring)` | style.css:5909-5926; app.js:422 |
| Lifetime | Auto-dismiss after 4200 ms (app.js:430). A new toast replaces the current one and restarts the entrance. | |
| Exit | Class `leaving`, `translate: 0px calc(100% + 4rem)` and `opacity: 0`, with `transition: translate 0.3s cubic-bezier(0.4, 0, 0.9, 0.6), opacity 0.18s ease-in 0.12s`; removed after 320 ms. It drops off the bottom of the screen. | style.css:5927-5933; app.js:436-447 |
| Swipe | It follows the finger (`translate: dx dy`; upward travel is divided by 4), with `opacity = max(0.3, 1 - distance / 260)`; while dragging `transition: none`. Released past 60 px sideways or 40 px down it leaves the way it was thrown (sideways: to `sign(dx) * max(screenWidth, 600)` px; otherwise down). Released short of that it springs back (`translate 0.3s var(--spring), opacity 0.25s`) and dismisses after another 2500 ms. | app.js:448-493; style.css:5905-5907, 5934-5937 |

### 5.18 Banners: the queue pill, the invitation pill, the flag and record pills

**Placement.** `#queue-banner` is one floating element positioned by script over an invisible placeholder (`.queue-slot`) in the current page's top bar, between the left control and the logo (app.js:1017-1078). When the page scrolls its spot out of view, the pill is pinned at the top of the screen (`.pinned { position: fixed }`, at `max(8px, safe-area top)`), and settles back when scrolled up (app.js:1164-1176). It never shows on the game board, except as a 5-second "peek" dropped from the top when the Quickplay badge is tapped (app.js:1080-1102). Opened with an offer it hangs from the top of its spot, kept 8 px inside the screen: it grows out from the side it is on if its spot is in the outer 30% of the screen, else from the center (app.js:1025-1035).

**One pill, three colors** (app.js:1234-1263): Ranked yellow; Quick Play orange (`.quick`); Puzzle Rush and Rule Draft dark blue (`.race`).

| Part | Properties | Source |
|---|---|---|
|---|---|---|
| `.queue-banner` | `position: absolute; left: 0; top: 0; z-index: 90` (script sets `left`/`top` in px) | style.css:5946-5961 |
| `.queue-slot` | `flex: 0 1 auto; min-width: 0; display: flex; justify-content: center`; its contents are `visibility: hidden` (they only keep the pill's room) | style.css:5962-5974 |
| `.queue-pill` (waiting) | `display: flex; align-items: center; gap: 0.6rem; min-width: 0; padding: 0.3rem 0.8rem 0.3rem 1.1rem; border: 0.3rem solid var(--p3); border-radius: 2rem; background: var(--p3b); color: var(--p3t); box-shadow: 0.25rem 0.25rem 0 var(--shadow)` | style.css:5975-5989 |
| Text `.queue-text` | Two lines: `<b>` the queue's name, "Ranked", "Quick Play", "Puzzle Rush" or "Rule Draft" (`1.3rem`) over `<small>In queue</small>` (`1.1rem`, `opacity: 0.75`); `line-height: 1.15`; both ellipsize | style.css:5999-6016; app.js:1261-1262 |
| Leave sticker `.side-act.queue-leave` | Stacked: `icon("rectangle.portrait.and.arrow.right", 24, { sw: 3.4 })` in a `2.8rem`-tall slot over "Leave" (`font-size: 1.05rem; line-height: 1.1`, the pill's text color), `gap: 0`; sticker fill the pill's strong color, outline its edge token (4.10); pressed `scale(0.9)` | style.css:6020-6032; app.js:1247 |
| `.queue-pill.open` (match found) | `flex-direction: column; align-items: stretch; gap: 0.7rem; width: min(30rem, calc(100vw - 3.2rem)); padding: 0.8rem 0.9rem 1rem 1.3rem; border-radius: 2.2rem`; border the 45% mix (2.5); `position: relative; overflow: visible; margin-bottom: 5.4rem`. Text: `<b>Match found!</b>` `1.6rem`; `<small>` `1.2rem`, wraps, `--ct` at 75% alpha: "vs <name>" (the name in full `--ct`), then the match style on its own line. A Decline sticker (`xmark.circle.fill`, 24, `sw: 3.4`) takes Leave's place in the row. | style.css:6034-6079; app.js:1248-1260 |
| Accept `.queue-accept` | A `.btn` in the pill's color hanging below it: `position: absolute; left: 0; right: 0; top: calc(100% + 0.8rem); min-height: 4.6rem; font-size: 1.7rem; box-shadow: 0.25rem 0.25rem 0 var(--shadow)`, border the strong color; "Accept" between two stickers of size 24, `idle: false, sw: 3.4`: `sparkles` (Ranked), `bolt.fill` (Quick Play), `rectangle.stack.fill` (Rule Draft), the second mirrored (`scale: -1 1; --shx: -0.3rem`). Accepted: the same button disabled, "Waiting for <name>…". | style.css:6080-6098; app.js:1255-1258 |
| **Invitation** `.invite-banner` + `.queue-pill.offer.open.invite-pill` | `position: fixed; left: 50%; top: max(0.8rem, env(safe-area-inset-top)); z-index: 95; translate: -50% 0`. The same opened pill in blue; Decline sticker fill `--p1`, outline `--p1-edge`; Accept `border-color: var(--p1)`, with no stickers beside the word. A friend's challenge uses the same pill (Accept / Decline, or Cancel for your own). | style.css:6125-6151; app.js:1409-1448, 1483-1492 |
| **Flag or record news** `.flag-banner` + `.queue-pill.flag-pill` | Same place, `z-index: 96`. Purple, with "the strokes the other way round": the pill in the full `--p4` border, its button in the quieter 45% mix; the reward (or the record's symbol at 44) on the right where Decline would be. `.record-pill` is the same in `--p3`, `.record-pill.lost` in `--p2` (H). | style.css:6152-6192, 10861-10894 |

**Removed in 1.5.0:** `.queue-pill.signin-tip`, the "Sign in to keep your stats" tooltip under the gear (only its comment is left, style.css:3624).

Pill animations (Web Animations API, all skipped under reduced motion):
Pill animations (Web Animations API, all skipped under reduced motion):

| Moment | Keyframes | Duration, easing | Source |
|---|---|---|---|
| Appears | `scale(0.6), opacity 0` to `none, opacity 1` | 400 ms, `cubic-bezier(0.34, 1.5, 0.64, 1)` | app.js:1062-1068 |
| Moves to a new spot (page change) | `translate(dx, dy)` to `none` | 450 ms, `cubic-bezier(0.3, 0.7, 0.25, 1)` | app.js:1070-1077 |
| First page after load | no animation | | app.js:1058-1061 |
| Peek, an invitation, flag or record news drops in | `translateY(calc(-100% - 2rem))` to `none` | 420 ms, `cubic-bezier(0.3, 0.8, 0.25, 1.1)` | app.js:1097-1101, 1447; tabs.js:3339 |
| Peek leaves (after 5000 ms or a swipe) | `none` to `translateY(calc(-100% - 2rem)), opacity 0` (or `translateX(+/- screen width)` when swiped sideways, `translateY(calc(-100% - 4rem))` when swiped up) | 280 ms, `cubic-bezier(0.4, 0, 0.9, 0.6)` | app.js:1104-1125 |
| An invitation leaves | `none` to `translateY(calc(-100% - 2rem)), opacity 0` | 260 ms, `cubic-bezier(0.4, 0, 0.9, 0.6)` | app.js:1423-1431 |
| Peek swipe | follows the finger after 8 px (downward travel divided by 4); leaves past 60 px sideways or 24 px up; otherwise springs back in 300 ms, `cubic-bezier(0.34, 1.4, 0.64, 1)` | | app.js:1126-1163 |
| Opens into an offer (or closes) | width and height from old to new size, contents clipped | 420 ms, `cubic-bezier(0.3, 0.8, 0.25, 1.05)` | app.js:1178-1192 |
| Offer contents | `opacity 0` to `1` | 260 ms, delay 120 ms, `ease-out` | app.js:1194-1197 |
| Accept button | `opacity 0, translateY(-1.6rem) scale(0.92)` to `none` | 380 ms, delay 400 ms, `cubic-bezier(0.34, 1.4, 0.64, 1)` | app.js:1199-1205 |
| Disappears | to `scale(0.6), opacity 0` | 180 ms, `ease-in` | app.js:1207-1221 |

### 5.19 Focus rings and controller cursor

| Rule | Value | Source |
|---|---|---|
| Keyboard focus | `:root.keyboard :focus-visible { outline: 0.3rem solid var(--p1); outline-offset: 0.3rem }` | style.css:778-781 |
| No keyboard | `:root:not(.keyboard) :focus-visible { outline: none }` | style.css:782-784 |
| Fields | `:root.keyboard .field:focus-within { outline: 0.3rem solid var(--p1); outline-offset: 0.2rem }` | style.css:1341-1344 |
| Card slots | `outline-offset: 0.1rem; border-radius: 1.6rem` | style.css:2656-2657 |

Focus rings only exist while the keyboard is in use: any key press (without Cmd/Ctrl/Alt) adds `keyboard` to `<html>`, any pointer press removes it (ui.js:476-490). On a touch screen no focus ring is ever drawn. The controller cursor (`#pad-cursor`, style.css:3763-3788) and controller glyphs (`.pad-key`, `.pad-tag`) belong to Appendix E. `.nav-float` (Back floating with a controller, style.css:3846-3864) is **Dead**: no markup has the class.

### 5.20 Theme picker rows (`.theme-choice`)

Each row wears **its own theme's tokens** (app.js puts every token of that theme on the row as inline style, app.js:2376-2391: every `:root` rule's tokens first, then those of the rules that name the theme), so every color below is the row's theme, not the theme in use. Redrawn in 1.5.0: six swatches and a name pill, where 1.4.0 had a framed preview.

| Part | Properties | Source |
|---|---|---|
| `.theme-list` | column, `gap: 1rem`; `role="radiogroup"` | style.css:4069-4073 |
| `.theme-choice` | `display: flex; align-items: stretch; gap: 0.6rem`; no box of its own; `color: var(--fw-text); font: 700 2rem/1.2 var(--text); text-align: left`; pressed `scale(0.97)`; `transition: transform 0.28s var(--spring)` | style.css:4074-4085, 4086-4088 |
| `.theme-swatches i` (six upright capsules, `gap: 0.4rem`) | `width: 1.9rem; min-height: 6.4rem; border: 0.4rem solid; border-radius: 99rem`. Border / fill, in order: `--p1`/`--p1b`, `--p2`/`--p2b`, `--p3`/`--p3b`, `--p4`/`--p4b`, `--ink`/`--paper`, `--fw`/`--bg` | style.css:4089-4107 |
| `.theme-name` (fills the rest of the row) | `display: flex; align-items: center; gap: 0.6rem; padding: 0.6rem 0.9rem 0.6rem 1.6rem; border: 0.4rem solid var(--fw); border-radius: 2.4rem; background: var(--fw3)`; stickers fill `--fw`, outline `--paper` | style.css:4109-4121 |
| Selected (`aria-checked="true"`) | The name pill gets `box-shadow: 0.3rem 0.3rem 0 var(--shadow)` and a trailing `icon("checkmark.circle.fill", 30, { idle: false })` | style.css:4122-4124; app.js:2402 |
| Locked (`.locked`, `aria-disabled`) | The whole row `opacity: 0.55; filter: grayscale(1)`, no press effect, does nothing when tapped. **Unnamed:** in the name's place `Earn "<flag's name>"` (`700 1.3rem/1.25`), and `icon("lock.fill", 30, { idle: false })` at the right, fill `--paper`, outline `--ink` | style.css:4125-4144; app.js:2392-2404 |

Picking a theme applies it at once, redraws the list, and redraws the table if one is open; the sheet stays open (app.js:2411-2417).

### 5.21 The labeled box (`.boxed`)

`boxed(color, label, body, extra, attrs)` (tabs.js:53-55): the home screen's card. A panel with its name written on its top edge, like a field's label.

| Part | Properties | Source |
|---|---|---|
| `.boxed` | `position: relative; padding: 1.8rem 1.4rem 1.2rem; border: 0.4rem solid var(--c); border-radius: 2rem; background: var(--c2); color: var(--ct)`; stickers `--fill: var(--c2); --stroke: var(--c)`. The dark-theme border softening does not apply. | style.css:7327-7336 |
| `.box-label` | `position: absolute; left: 1.8rem; top: -1.3rem; font: 700 1.5rem/1.4 var(--text); color: var(--c2); -webkit-text-stroke: 0.5rem var(--c); paint-order: stroke fill; white-space: nowrap`; `.right`: `right: 1.8rem` instead; on a bracket match centered | style.css:7337-7347, 7348-7351, 9800-9806 |
| As a card to press (`.watch-card`, `.bk-match`) | `box-shadow: 0.3rem 0.3rem 0 var(--shadow)`; pressed `scale(0.97)` (a Watch card also drops its shadow) | style.css:8081-8089, 8090-8093, 9780-9791 |

The emote editor's boxes are the same idea in paper: `.emote-box` `border: 0.4rem solid var(--ink); border-radius: 2rem; background: var(--paper); box-shadow: 0.3rem 0.3rem 0 var(--shadow)`; `.off` dashed in `--fw`, transparent, no shadow (style.css:8313-8325, 8326-8333, 8334-8343).

### 5.22 A player's row

| Part | Properties | Source |
|---|---|---|
| Avatar fitted to its place | `avatarFit(id, size, wide)`: `min(size, floor(wide * 1000 / glyph width))` | app.js:383 |
| Name marks | Your star and a friend's two figures, text-sized, before the name (4.8) | ui.js:281-283 |
| Online dot | `icon("circle.fill", 16)`, fill `--fw`, outline `--paper` | style.css:7897-7903; tabs.js:2009 |
| In a game | A red dot before the words: `0.8rem`, `--p2`, `live-dot` `1.6s ease-in-out infinite` (at 50%: `opacity: 0.35; scale: 0.8`); binoculars to watch, `--p5b` / `--p5` | style.css:7861-7872, 7879-7886 |
| Offline | The avatar greyed **by color, not by a filter**: fill `--c2`, outline `--c` at 45% over `--c2`, and where the platform can, both with 40% of their chroma at 75%; its shadow at 75% strength | style.css:7810-7814, 7816-7819 |

Lists and their data are H's and I's.

### 5.23 The selector strip (`.aces-tabs`)

One row of two to four (or as many as there are rounds) sticker-over-word buttons that picks a view of the page: Aces (Records, PvP, Solo, Puzzles), You (Profile, Your Deck), Notifications (Preferences, History), a tournament's rounds.

| Part | Properties | Source |
|---|---|---|
| `.aces-tabs.top-tabs` (at the head of a page, scrolling with it) | `display: flex; justify-content: space-around; padding: 0.4rem 0.4rem 0.7rem; border: 0.4rem solid var(--fw); border-radius: 2rem; background: var(--fw3); box-shadow: 0.3rem 0.3rem 0 var(--shadow)` | style.css:8174-8179, 10693-10700 |
| `.aces-tab` | `flex: 1; column; align-items: center; gap: 0.4rem; padding: 0.1rem 0; font: 700 1.8rem/1.1 var(--text)`; `tilted(symbol, 26, { tilt })` in a `3.1rem` slot over the word; stickers `--fw3` / `--fw` at rest | style.css:8180-8193, 8194-8198, 10701-10703 |
| Chosen `.on c-*` | stickers `--c2` / `--c` of its color (Aces and Notifications `c-p2`, You `c-p1`); words `--ct` | style.css:8199-8203, 10705-10708 |
| `.aces-pointer` | One arrow for the strip, `icon("chevron.up", 15, { idle: false, sw: 4.2 })`, half over its bottom edge, under the middle of the chosen tab: `left: calc(0.4rem + (100% - 0.8rem) * (at + 0.5) / n)` (`n` 3 unless given; 2 on You and Notifications) | style.css:8220-8239, 10710-10713, 10455-10457 |
| Changing view | The arrow slides from where it was: 420 ms `cubic-bezier(0.22, 1, 0.36, 1)`, none with reduced motion; the stickers change color at once | tabs.js:2626-2645 |
| Counts | Your Deck's count of new designs, History's unread: the tab badge of 5.24 at `top: -0.3rem; right: calc(50% - 3.6rem)` | style.css:7528-7541 |
| A tournament's rounds | The strip as a `.boxed`, pinned to the foot of the screen (`.round-dock`), its arrow (`chevron.down`) over its **top** edge; a ringed round number (`.round-num`) in each tab's sticker place; words `--black`, `1.5rem` | style.css:9965-9970, 9994-10005, 10107-10110, 9971-9977; tournament.js:524 |

The tab bar at the foot of the home screen (`.tab-bar`) is I's.

### 5.24 Badges, dots and corner pills

| Component | Properties | Source |
|---|---|---|
| Button count `.btn .badge` | Section 5.3 | style.css:1274-1289 |
| Tab count `.tab-btn .badge` (and a strip's) | `top: -0.95rem; right: calc(50% - 2.9rem); min-width: 2.2rem; height: 2.2rem; padding: 0 0.5rem; border-radius: 1.1rem; background: var(--c); color: var(--c2); font: 700 1.3rem/1 var(--text)`; `.left` mirrors it to the icon's other side | style.css:7499-7512, 7514-7517 |
| New-things dot `.badge.new-dot` (no number) | `1.4rem` circle, `background: var(--c)` (`c-p2`, red), `box-shadow: 0.15rem 0.15rem 0 var(--shadow)`; on the gear at `top: 0.6rem; right: 0.4rem`, on a button `top: -0.4rem; right: -0.2rem`, on a strip's tab `top: 0.1rem; right: calc(50% - 3rem)` | style.css:8576-8589, 8590-8593, 8598-8601; app.js:2005-2030 |
| Start a Game's corner | Badges side by side: the green resume mark (`play.fill` sticker), then the queue count | style.css:7623-7629, 7634-7640 |
| NEW pill `.flag-new` | `position: absolute; top: -1.5rem; right: -1rem; padding: 0.25rem 0.9rem 0.15rem; border: 0.3rem solid var(--paper); border-radius: 1.4rem; background: var(--c); color: #fff; font: 700 1.5rem/1.2 var(--round); letter-spacing: 0.06em; box-shadow: 0.2rem 0.2rem 0 var(--shadow); rotate: 8deg` | style.css:8533-8548 |
| Its sizes | `.record-new` `1.3rem`; `.pref-new` (a new setting) `1.2rem`, border `0.25rem`; `.deck-new` (a new design) `1rem`, border `0.2rem` | style.css:6718-6722, 8567-8573, 8551-8560 |
| Limited-time pill `.flag-new.race-limited` | On the button's left corner: `top: -1rem; left: 1.2rem; font-size: 1.15rem; rotate: -4deg; letter-spacing: 0.03em; tabular-nums`; before release a `glyph("lock.fill", 12)` and the time to go | style.css:11545-11552, 11557-11563 |
| Place-change pill `.rank-move` | `top: -1.1rem; right: 0.9rem; padding: 0.2rem 0.7rem 0.1rem; border: 0.25rem solid var(--paper); border-radius: 1.2rem; background: var(--c); color: #fff; font: 700 1.3rem/1.2 var(--round); rotate: 4deg`; `+2` in `c-fw`, `−2` in `c-p2`, `NEW` in `c-s4` | style.css:6697-6712; app.js:4801-4810 |
| Difficulty pill `.pz-diff` | `padding: 0.15rem 0.8rem; border: 0.15rem solid var(--paper); border-radius: 1.2rem; font-size: 1.1rem; line-height: 1.2; letter-spacing: 0.02em; uppercase`. Fill: easy `--p1`, medium `--p8`, hard `--p3` (text `#3d2e08`, on Focus `#fff`), expert `--p5`, impossible `--p4`; other text `#fff` | style.css:3474-3510 |

**How a count changes** (ui.js:599-632), per named count, so a badge redrawn with the number it already had just shows it:

| Change | Animation |
|---|---|
| Appears | `scale: 0.2, opacity: 0` → `scale: 1.2, opacity: 1` at 60% → `scale: 1`; 420 ms `cubic-bezier(0.34, 1.56, 0.64, 1)` |
| Number changes | `scale: 1` → `scale: 1.28, rotate: -6deg` at 35% → `scale: 1`; 380 ms, same curve |
| Goes | `scale: 1` → `1.12` at 30% → `scale: 0.2, opacity: 0`; 260 ms `ease-in`, its old number still on it, then hidden |
| Reduced motion | Shown or hidden at once |

A setting's NEW pill stays up 5 s after its page is opened, then leaves in 260 ms `ease-in` to `scale: 0.4, opacity: 0` (app.js:2036-2053).

---

## 6. Backdrops

### 6.1 Structure

`<div id="backdrop">` is the first element of the body, fixed behind everything (index.html:46; style.css:649-656); right after it, `<div id="caustics">` is Pool's light over everything (index.html:48; section 6.8):

```
#backdrop {
  position: fixed; inset: 0; min-height: 100lvh; z-index: -1;
  background: url(assets/fairway.svg) center / auto min(148vh, max(122vh, 250vw)) no-repeat;
}
```

- The page color (`html { background: var(--bg) }`, style.css:613-615) is "the rough". The fairway image sits centered on top of it.
- **Image size.** Height = `min(148vh, max(122vh, 250vw))`; width follows the image's aspect ratio (760 : 1276, so width = height x 0.5956). In words: 122% of the screen height, or 250% of the screen width if that is larger, but never more than 148% of the screen height. It is centered both ways; it does not scroll with the page.
- **Background color on phones.** For viewports up to 759 px wide, `html` and `#backdrop` use `--edge` instead of `--bg` (style.css:661-666).
- The table uses the same backdrop, so at the table the image is sized by the screen, not by the board.
- The backdrop is hidden while `<html>` has the class `booting` (style.css:913-915).

Resulting image size (points) for full-screen sizes:

| Screen (W x H) | Image height | Image width | Fairway shape (560 x 1076 units) | Overhang past each side / top and bottom |
|---|---|---|---|---|
| 375 x 667 | 937.5 (250vw) | 558.4 | 411.4 x 790.6 | 91.7 / 135.3 |
| 393 x 852 | 1039.4 (122vh) | 619.1 | 456.2 x 876.5 | 113.1 / 93.7 |
| 440 x 956 | 1166.3 (122vh) | 694.7 | 511.9 x 983.5 | 127.4 / 105.2 |
| 744 x 1133 | 1676.8 (148vh) | 998.7 | 735.9 x 1414.0 | 127.4 / 271.9 |
| 820 x 1180 | 1746.4 (148vh) | 1040.2 | 766.4 x 1472.7 | 110.1 / 283.2 |
| 1024 x 1366 | 2021.7 (148vh) | 1204.1 | 887.3 x 1704.8 | 90.1 / 327.8 |

### 6.2 Golf: `assets/fairway.svg`

`viewBox="400 400 760 1276"` (760 x 1276 units). One closed, wavy path (the fairway: two round ends joined by an S-shaped waist, spanning x 500 to 1060 and y 500 to 1576) is drawn four ways, bottom to top:

| Layer | Drawing | Color |
|---|---|---|
| 1. Fairway | The path, filled | `#DBFBCF` |
| 2. Mowing stripes | Five vertical lines, 50 units wide, at x = 535 (y 531 to 1478), 657.75, 780.5, 903.25 (y 475 to 1614) and 1026 (y 580 to 1534); the group at `opacity: 0.4` | `#C3F3A4` |
| 3. Soft inner edge | The path stroked 75 units wide, Gaussian blur `stdDeviation="37.5"`, clipped to the inside of the path: fades the stripes out toward the fairway's edge | `#DBFBCF` |
| 4. First cut | The path stroked 200 units wide, masked to the outside of the path: a 100-unit ring around the fairway | `#CAF3B3` |

Outside the ring the image is transparent, so the page color shows: `--edge` `#cff5bc` on phones, `--bg` `#c4efab` on wider screens. The comment at style.css:642-646 describes the proportions: "the fairway is 1076 of the image's 1276 units; the rest is the first cut around it".

### 6.3 Night Golf: `assets/fairway-night.svg`

Identical geometry. `:root[data-theme="night"] #backdrop { background-image: url(assets/fairway-night.svg) }` (style.css:667-670). Colors: fairway `#1E3B29`; stripes `#264A32` at 0.4; inner edge `#1E3B29`; first cut `#17301F`. Page color `--bg` `#0f2018`, phones `--edge` `#193422`.

### 6.4 Poker: `assets/poker-table.svg`

`:root[data-theme="poker"] #backdrop { background-image: url(assets/poker-table.svg) }` (style.css:739-743). Same viewBox and size, but the shape is a table with **straight sides** between the same two round ends (the path joins the top circle to the bottom one with straight lines). Layers, bottom to top:

| Layer | Drawing | Color |
|---|---|---|
| 1. Room | The table path stroked 1000 units wide, masked to the outside: fills the whole image around the table | `#021B14` |
| 2. Felt | The table path, filled | `#052C1F` |
| 3. Outer band | Stroke 200 wide, masked to the outside: a 100-unit ring around the table | `#021610` |
| 4. Inner band (rail) | Stroke 200 wide, masked to the inside: a 100-unit band inside the table's edge | `#063123` |
| 5. Wordmark | The "Golf" logo shapes (G, o, club, f) laid along the table (clip rect rotated 84 deg), each filled with the felt color and outlined 15 units outside | fill `#052C1F`, outline `#063123` |

The image is opaque: the room color runs to its edges and matches `--bg` `#021b14` beyond them (phones use `--edge` `#032017`).

### 6.5 Focus

`:root[data-theme="focus"] #backdrop { background: none }` (style.css:735-738): nothing but the page color, `#000`.

### 6.6 Browser chrome color (`theme-color`)

`<meta name="theme-color" content="#c4efab">` (index.html:10) is updated by `applyPrefs()` (ui.js:440-441) to the theme's third field: Original `#c4efab`, Poker `#021b14`, Night Golf `#0f2018`, Pool `#a8ecea`, Focus `#000000` (ui.js:375-383). Installed to the Home Screen, the manifest's `background_color` and `theme_color` are both `#c4efab` whatever the theme (manifest.webmanifest:7-8).

### 6.7 Safari-specific measures (not needed natively)

| Measure | Reason given in the source | Source |
|---|---|---|
| `min-height: 100lvh` on the backdrop | "as tall as the screen with Safari's bars put away, so the toolbar never shows its edge" | style.css:647-653 |
| `--edge` as the `html`/`#backdrop` background color on phones | "Safari (iOS 26) never shows the page under its status bar and toolbar: it fills them with one flat color, the page's background or a fixed element's", so the bars continue the course's edge color without a seam | style.css:657-666 |
| The sheet is `position: fixed` and runs `--sheet-tail` below the screen | Safari colors its toolbar from a fixed element at the screen's edge, and its toolbar comes and goes | style.css:5537-5551 |
| Sheet dim on its own `::before` layer; stickers frozen while a sheet rises, and replaced by copies of themselves once it has landed; toast on its own layer with a still close mark | Avoid redrawing blurred or filtered content every frame; icons sometimes left unpainted | style.css:5512-5535, 5895-5900; app.js:647-676 |
| Sticker letters' shadow as a black copy rather than a filter | "Safari draws a filtered element only within its own box, and the thick outline reaching past it was cut off" | style.css:846-863 |
| Offline friends greyed by color, not a filter | Safari can leave a filtered sticker undrawn | style.css:7805-7809 |
| The caustics drift inside a still, clipped sheet | Moving fixed layers larger than the screen left the tab bar "stranded part way up the page after a scroll" | style.css:681-685 |
| `booting` class and the delayed loading line | Avoid a blank frame or a flash on reload | style.css:900-915 |

### 6.8 Pool: `assets/pool.svg` and the caustics

**The water.** `:root[data-theme="pool"] #backdrop { background: var(--edge) url(assets/pool.svg) center top / auto 100% no-repeat }` (style.css:673-675). The image (viewBox `0 0 1903 1231`) is exactly as tall as the screen (`100lvh`), so its width is 1.546 times the height, centered, its sides cut off: an upright phone shows about the middle third. Its edges and the page around it are the same `#a8ecea`.

| Layer | Drawing | Color |
|---|---|---|
| 1. Water | One rectangle, turned -5 degrees | `#A8ECEA` |
| 2. Lane markers | Six "T"s, the whole drawing turned -5 degrees: each a bar of 6 x 2 tiles over a stem 2 tiles wide that runs off the bottom. Tiles are 32 x 32, corner radius 4, on a 40-unit pitch; groups blended `overlay` | black at 0.08 (two lanes), 0.12 (two), 0.16 (two) |
| 3. Lane ropes | Five strips 24 wide between the lanes, of short 24 x 12 floats (radius 4) in runs of one color then the other; each strip at `opacity: 0.2` | `#FFAEAE` and white |
| 4. A clearing | An ellipse of the water's color, 208 x 246 radii, blurred by 100, over the two middle lanes | `#A8ECEA` |
| 5. Wordmark | The "Golf" logo's outline shapes (G, o, club, f) stacked in the clearing, centered near (945, 600), group at `opacity: 0.16`, `overlay` | `#868686` and black |

**The caustics.** Sunlight over the whole screen, above every control (`z-index: 1000`; only native dialogs are over it), never taking a tap. `#caustics` is `display: none` in every other theme. Two layers of one seamless tile, `assets/caustics.svg` (480 x 480: white lines of light on nothing):

| Layer | Tile size | Opacity | Motion |
|---|---|---|---|
| `::before` | 480 px | 0.19 | `caustics` `38s linear infinite`: slides 480 px right and 480 px down, then repeats |
| `::after` | 640 px | 0.13 | `caustics-back` `52s linear infinite`: slides 640 px left and 640 px up |

Each layer runs one tile past the screen on the sides it comes from (`inset: -480px 0 0 -480px`, `0 -640px -640px 0`), so the loop has no seam. Sizes are CSS px and do not scale with `--u`. Reduced motion (device or setting): both layers are still there, held still (style.css:686-734).

The tile's recipe (caustics.svg): turbulence, base frequency 0.0125, 2 octaves, seed 7, stitched; white, with alpha = `(1 - 3 * R) ^ 3.5`; blurred by 2.6. Porting note: pre-render it once to a 480 x 480 image; it needs no live filter.

## 7. Motion

### 7.1 Every `@keyframes` in `style.css` (47 blocks, 46 names)

| # | Name | Line | Keyframes | Applied to (duration, easing, delay, iteration, fill) |
|---|---|---|---|---|
| 1 | `caustics` | 714 | `to` translate 480px 480px | Pool's light, first layer (706): `38s linear infinite` |
| 2 | `caustics-back` | 719 | `to` translate -640px -640px | Second layer (712): `52s linear infinite` |
| 3 | `idle` | 872 | `from` translate(-ix, -iy) rotate(-ir); `to` translate(ix, iy) rotate(ir), all times `--idle-scale` | `.idle` (867): `var(--idle-d, 5s) ease-in-out var(--idle-delay, 0s) infinite alternate`; also chained on the results title (4837, 4909) |
| 4 | `boot-late` | 905 | `from` visibility hidden, opacity 0 | `.loading.boot` (903): `0.25s ease 0.8s both` |
| 5 | `page-in` | 962 | `from` opacity 0, `translateY(1.2rem) scale(0.985)` | `.page` (934): `0.35s var(--spring) both`; the home screen's top bar and stage (7176): `0.35s var(--glide) backwards` |
| 6 | `profile-saved` | 1104 | `10%, 70%` opacity 1 (base opacity 0) | `.profile-status.show` (1102): `1.8s ease-out` |
| 7 | `bob` | 1546 | `to` `translateY(0.4rem)` | `.avatar-pick .pointer` (1544): `1.4s ease-in-out infinite alternate` |
| 8 | `row-in` (**dead**: overridden by 33) | 1755 | `from` opacity 0, `translateX(-1.2rem) scale(0.9)` | nothing |
| 9 | `clock-flash` | 2136 | `50%` color white at 45% alpha | `.clock-low > .turn-label` (2131): `1s steps(1, end) infinite` |
| 10 | `turn-pulse` | 2144 | `to` background `color-mix(in srgb, var(--c) 93%, black)` | `.tag.my-turn` (2142): `0.9s ease-in-out infinite alternate` |
| 11 | `idle-soft` | 2325 | `idle` at 35% amplitude | `.tag-score .odds .idle` (2323): replaces the animation name |
| 12 | `bump` | 2405 | `30%` `scale(1.3) rotate(-4deg)` | `.score.bump .digits` (2403): `0.5s var(--spring)` |
| 13 | `flame-glow` | 2496 | `to` two wider, brighter glow drop-shadows (scaled by `--heat`) | `.streak.hot .flame` (2494): `1.6s ease-in-out infinite alternate` |
| 14 | `tear-top` | 3023 | `from` translate(0.3%, 2.6%) rotate(1.2deg); `45%` translate(-0.5%, -0.9%) rotate(-1.6deg) | ripped five, top half (3017): `0.75s cubic-bezier(0.25, 0.9, 0.3, 1.25) 0.12s backwards` |
| 15 | `tear-bottom` | 3033 | `from` translate(-0.3%, -2.6%) rotate(1.2deg); `45%` translate(0.5%, 0.9%) rotate(-1.4deg) | ripped five, bottom half (3021): same timing |
| 16 | `target-pulse` | 3389 | `to` opacity 0.8 | `.slot.target::before` (3351), `.deck-card.target::before` (10572): `1.6s ease-in-out infinite alternate` |
| 17 | `march` | 3394 | `to` `filter: hue-rotate(12deg)`, opacity 0.82 | `.slot.selected::after` (3332), `.deck-card.selected::after` (10553): `1.6s ease-in-out infinite alternate` |
| 18 | `pop` | 3628 | `from` `scale: 0.6`, opacity 0 | The general "appear" animation. `var(--spring)` everywhere: `.callout.pop` 0.4s (3622); `.side-act` 0.4s (3685; Confirm/Undo 0.16s, 3692); `.board-extra .icon-btn.queue` 0.4s (3751); `.emote-pop` 0.3s (3919); `.emote-remove` 0.25s (4299); `.chip.patch-chip` 0.45s both (4631); `.emote-pop.summary-emotes.dropping` 0.35s both (5014); `.modal` 0.4s (5418); `.debug-bar` 0.4s (5484); `.social-dialog[open]` 0.4s (6245); `.callout.puzzle-tip` 0.35s both (10936) |
| 19 | `tip-out` | 3640 | `to` opacity 0, `translate(-50%, -50%) scale(0.5)` from the foot | `.callout.tip-out` (3638): `0.32s ease-in forwards` |
| 20 | `spectator-in-left` | 4509 | 0%: translate(-100% - 1.6rem), scale 0.85, opacity 0 (segment easing `cubic-bezier(0.22, 1.2, 0.36, 1)`); 14% to 84%: at rest (then `cubic-bezier(0.55, 0, 0.75, 0.2)`); 100%: translate(-60% - 1.6rem), scale 0.92, opacity 0 | `.spectator-emote.from-left` (4413), `.cup-emote` (10791): `4s both` |
| 21 | `spectator-in-right` | 4533 | Mirror of 20 | `.spectator-emote.from-right` (4419): `4s both` |
| 22 | `emote` | 4585 | 0% `scale(0) rotate(-20deg)`; 8% `scale(1.25) rotate(6deg)`; 14% to 88% `scale(1) rotate(0)`, opacity 1; 100% `scale(0.6) translateY(-2rem)`, opacity 0 | `.player-emote` (4341): `4s both` |
| 23 | `pending-breathe` | 4729 | `to` `scale: 0.97`, opacity 0.8 | A results button waiting for the server (4727): `0.7s ease-in-out 0.15s infinite alternate` |
| 24 | `summary-out` / `scrim-out` | 4745 / 4751 | `to` opacity 0 (`summary-out` also `scale: 0.94`) | Results leaving for the next deal (4740, 4743): `0.22s ease-in both` |
| 25 | `summary-in` | 4760 | `from` `translate(-50%, -50%) scale(0.5) rotate(-4deg)`, opacity 0 | `.summary` (4615): `0.5s var(--spring) both`, delay `var(--t, 0s)` |
| 26 | `win-pop` | 4846 | `from` `scale(0) rotate(-24deg)` | results title letters (4837, 4909): `0.55s var(--spring) both`, delay `var(--i) * 60ms`; a puzzle verdict's pieces (4804) |
| 27 | `win-hop` | 4851 | three hops of -0.4rem with `scale: 1.05`, then ease to the idle's end pose | win title letters (4837): `3s ease-in-out`, delay `var(--i) * 70ms + 0.55s` |
| 28 | `lose-drop` / `lose-sag` | 4883 / 4902 | drop in from -1.6rem, fall to 0.8rem and slump by `--sag`; then `to` translate(0, 0.3rem), rotate(`--sag` x 0.5) | lose title letters (4876): `1.4s ease-in-out both`, delay `var(--i) * 80ms`; `2.8s ease-in-out infinite alternate`, delay `var(--i) * 150ms + 1.5s` |
| 29 | `scrim-in` / `fade` | 4945 / 5408 | `from` opacity 0 | `.summary-scrim` (4942): `0.4s ease-out both`, delay `var(--t, 0s)` / `.modal-shade` (5405) and `.sheet-shade::before` (5527): `0.2s both` (default easing `ease`) |
| 30 | `sheet-in` / `sheet-in-center` | 5574 / 6445 | `from` `translateY(60%)` / `translateY(6rem)`, opacity 0 | `.sheet` (5568): `0.45s var(--spring) both`; from 760 px wide the second (6443) |
| 31 | `toast-in` | 5938 | `from` `translateY(3rem) scale(0.8)`, opacity 0 | `.toast` (5894): `0.4s var(--spring)` |
| 32 | `bar-pulse` / `eye-pulse` | 6360 / 6938 | `to` border-color `color-mix(in srgb, var(--p1) 93%, black)` / `to` `scale: 1.14` | `.actionbar.my-turn` (6358), wide layout: `0.9s ease-in-out infinite alternate` / the examples eye until opened (6937): `1.2s ease-in-out infinite alternate` |
| 33 | `row-in` (the one in force) | 7779 | `from` opacity 0, `translateY(0.8rem)` | Rows of every list, `var(--spring) ... both`: rules picker 0.4s, delay `i * 22ms + 80ms` (1752); `.leader-list .board-row` 0.45s, delay `min(i, 12) * 55ms + 180ms` (6588); puzzle hand 0.45s, `i * 45ms` (7671); `.pb-row` 0.4s, `i * 50ms` (7721); `.friend-row` 0.4s, `i * 50ms` (7799); `.mh-row` 0.4s, `i * 60ms` (7950); `.watch-card` 0.45s, `i * 70ms` (8087); `.note-row` 0.4s, `i * 60ms` (8619); profile rows 0.45s, `min(p, 14) * 55ms + 60ms` (9443) |
| 34 | `card-pop` | 7785 | `from` opacity 0, `scale(0.6)` | `.record-slot` (6782): `0.45s var(--spring) both`, delay `min(i, 9) * 45ms + 60ms`; a profile's avatar (9446): `0.5s`, delay 60ms |
| 35 | `live-dot` | 7873 | `50%` opacity 0.35, `scale: 0.8` | The red "in a game" dot (7871): `1.6s ease-in-out infinite` |
| 36 | `welcome-pop`, `welcome-float`, `welcome-drop`, `welcome-rise` | 9175, 9189, 9213, 9243 | see G | The welcome page (9173, 9187, 9199, 9230) |
| 37 | `race-low`, `race-flash` | 11696, 11855 | `50%` `scale: 1.12`; in from `scale: 0.5`, still from 35% to 80%, out at `scale: 0.9` | Puzzle Rush's last seconds (11689): `1s ease-in-out infinite`; points just earned (11853): `0.65s cubic-bezier(0.34, 1.5, 0.64, 1) both` |
| 38 | `draft-in` | 11967 | `from` opacity 0 | `.draft-overlay` (11962): `0.3s ease-out backwards` |

Numbers in parentheses are lines of `style.css`. Rows 9 to 17 and 19 to 29 belong to the game table and are specified in C1; 36 and 38 in G; 37 in F. Home-screen rows play only when their tab is opened by a press (`.tab-pane.entering`), not when it comes in by a swipe or is redrawn (style.css:8952-8959).

### 7.2 Transitions on shared components

| Component | `transition` | Source |
|---|---|---|
| `.btn` | `transform 0.28s var(--spring), box-shadow 0.2s, filter 0.2s`; press-in `0.08s` | style.css:1206-1224 |
| `.chip`, `.list-item` | `transform 0.28s var(--spring), box-shadow 0.2s` | style.css:1444-1446, 1828-1830 |
| `.icon-btn`, `.close-btn`, `button.pill`, `.rule-check`, `.emote-tab` | `transform 0.25s var(--spring)` | style.css:983, 5624, 1528, 5761, 4998 |
| `.dialog-x`, `.toast-close`, `.emote-remove`, `.rank-sticker`, `.theme-choice`, `.side-act` | `transform 0.28s var(--spring)`; press-in `0.08s` where noted in 4.12 | style.css:4674, 5921, 4300, 5443, 4084, 3684 |
| `.rule-eye` | `opacity 0.2s, transform 0.25s var(--spring)` | style.css:6933 |
| `.logo` | `opacity 0.25s` | style.css:1001 |
| `.info-hint` | Section 5.5 | style.css:1386-1400 |
| `.rules-head .chev` | `transform 0.3s var(--spring)` | style.css:1701 |
| `.collapse` | `grid-template-rows 0.45s cubic-bezier(0.3, 1, 0.3, 1), opacity 0.3s` | style.css:1712-1714 |
| `.avatar > .ico path` | `fill 0.18s, stroke 0.18s` | style.css:1636-1640 |
| `.toast` | `translate 0.3s var(--spring), opacity 0.25s`; leaving `translate 0.3s cubic-bezier(0.4, 0, 0.9, 0.6), opacity 0.18s ease-in 0.12s`; dragging `none` | style.css:5905-5907, 5928-5937 |
| `.start-btn` | `filter 0.25s, transform 0.28s var(--spring), box-shadow 0.2s` | style.css:7606-7608 |
| `.tab-btn .tab-ico` / `.tab-ico .tilt` | `transform 0.64s cubic-bezier(0.4, 0, 0.1, 1)` / `transform 0.38s cubic-bezier(0.22, 1, 0.36, 1)` | style.css:7423-7429, 9695-9697 |
| `.aces-tab` | `transform 0.4s var(--glide), color 0.3s ease` | style.css:8180-8193 |
| `.mh-row` | `scale 0.2s var(--glide)` | style.css:7940-7951 |
| `button.deck-card` | `transform 0.25s var(--glide)` | style.css:10624-10629 |
| `.tag`, `.tag > .tag-in` | `background 0.3s` | style.css:2066, 2158 |
| `.callout` | `top 0.45s var(--spring), left 0.45s var(--spring), background 0.3s` | style.css:3440-3443 |
| `#pad-cursor` | `transform, width, height 0.16s cubic-bezier(0.3, 1, 0.4, 1); border-radius 0.16s; opacity 0.15s` | style.css:3776-3781 |

Theme changes, chip selection, checkbox state and the On/Off value pill change instantly (no transition is declared for colors on those components).

### 7.3 Page transition

- **First page after a load or refresh:** no animation. `show()` adds the class `instant` to the first page it draws (`.page.instant { animation: none }`, style.css:916-919; app.js:619-624), and the queue pill also appears without animation on it (app.js:1058-1061).
- **Every later page:** the new page replaces the old one at once (no exit animation, no cross-fade) and plays `page-in`: `0.35s var(--spring) both` from `opacity: 0; transform: translateY(1.2rem) scale(0.985)` to rest. That is: it rises 12 px and grows from 98.5% while fading in, with the spring's slight overshoot (the page ends about 1.2 px above its place and 0.15% larger at the 57% mark, then settles). The window scrolls to the top (app.js:625). The backdrop does not move.
- **The home screen** (and Match history, drawn the same way) does not move as a whole: its top bar and the pane rise with the same keyframes on `--glide` (no overshoot), and the tab bar is simply there (style.css:7171-7173, 7174-7177). Moving between its tabs is I's.
- **The same page redrawn** (a setting changed, a table update): patched in place with no animation; unchanged elements keep their running animations (`morph`, app.js:575-591). A page that arrived `instant` stays `instant` through redraws (app.js:612-613).
- With a controller connected the page's animation uses `animation-fill-mode: backwards` (style.css:3838-3842).

### 7.4 The spring curves

| Curve | Overshoot (peak value, at fraction of duration) | Used for |
|---|---|---|
| `cubic-bezier(0.34, 1.56, 0.64, 1)` (`--spring`) | 1.098 at 0.57 | Nearly everything |
| `cubic-bezier(0.34, 1.5, 0.64, 1)` | 1.080 at 0.59 | Pill appears |
| `cubic-bezier(0.34, 1.4, 0.64, 1)` | 1.053 at 0.63 | Accept slides out, peek springs back |
| `cubic-bezier(0.3, 1.55, 0.5, 1)` | 1.095 at 0.50 | The welcome's logo letters dropping in |
| `cubic-bezier(0.34, 1.45, 0.5, 1)` | 1.066 at 0.55 | The puzzle level bar filling live (`width 0.5s`) |
| `cubic-bezier(0.25, 0.9, 0.3, 1.25)` | 1.079 at 0.64 | Ripped-five tear |
| `cubic-bezier(0.22, 1.2, 0.36, 1)` | 1.013 at 0.61 | Spectator bubble glides in |
| `cubic-bezier(0.3, 0.75, 0.3, 1.12)` | 1.022 at 0.77 | Emotes sliding to new places in the editor |
| `cubic-bezier(0.3, 0.8, 0.25, 1.1)` / `(0.3, 0.8, 0.25, 1.05)` | 1.019 at 0.76 / 1.006 at 0.83 | Banners drop in / pill grows |
| `cubic-bezier(0.22, 1, 0.36, 1)` (`--glide`) | none (fast out) | The home screen: entrance, tab bar, strip pointer; a filled sheet settling |
| `cubic-bezier(0.3, 1, 0.3, 1)`, `(0.3, 1, 0.4, 1)`, `(0.3, 0.7, 0.25, 1)` | none (fast out) | Collapse, controller cursor, pill glide |
| `cubic-bezier(0.4, 0, 0.1, 1)` | none (slow at both ends) | The tab bar's icons and names growing |
| `cubic-bezier(0.4, 0, 0.9, 0.6)`, `(0.55, 0, 0.75, 0.2)`, `(0.5, 0, 0.75, 0)` | none (accelerating exits) | Toast, banners and peek leave; spectator bubble leaves; the welcome leaves |

These are timing curves over a fixed duration, not physical springs: one overshoot, no oscillation. (Card motion uses real spring simulation in `motion.js`; see C1 §4.)

### 7.5 Reduced motion: complete behavior

Two switches with one effect: the device's `prefers-reduced-motion: reduce`, and the player's own **Settings > Reduce motion** (`prefs.reduceMotion`, default off; class `reduce-motion` on `<html>`). Each CSS rule is written twice, once for each, and scripts ask `reducedMotion.matches`, true for either (motion.js:5-10).

| Rule | Effect | Device | Setting |
|---|---|---|---|
| Caustics | Held still (still shown) | style.css:729-734 | style.css:725-728 |
| `.info-hint, .info-hint.open { transition: none }` | Explanations open and close instantly | style.css:1403-1408 | style.css:1409-1412 |
| `.callout.tip-out { animation: none; opacity: 0 }` | A puzzle's hidden-tooltip prompt simply goes | style.css:3646-3651 | **not covered** |
| `.result-title .stk { animation: none !important }` | Results letters do not animate | style.css:6454-6456 | style.css:6476-6478 |
| `.idle, .avatar-pick .pointer, .slot.selected::after, .slot.target::before, .tag.my-turn, .actionbar.my-turn { animation: none }` | No idle drift, no bobbing pointer, no pulsing outlines or turn pulse | style.css:6457-6465 | style.css:6479-6486 |
| `.clock-low > .turn-label { animation: none }` | The last seconds do not flash | style.css:6463-6465 | **not covered** |
| `.page, .modal, .sheet, .toast, .callout.pop, .summary { animation-duration: 0.01s }` | Entrances happen effectively instantly | style.css:6466-6473 | style.css:6487-6494 |
| `.record-slot, .leader-list .board-row { animation: none }` | No leaderboard entrance stagger | style.css:6920-6925 | style.css:6926-6929 |
| `.rule-eye > .ico` | The examples eye does not pulse | style.css:6939 | style.css:6940 |
| `.tab-pane *, .home-dock * { animation: none !important }`; the tab bar's icons, names and arrow `transition: opacity 0.2s ease` | Nothing on the home screen animates in; the bar only fades | style.css:8940-8950 | style.css:8931-8939 |
| `.welcome-page * { animation: none !important }` | The welcome is simply there | style.css:9283-9287 | style.css:9280-9282 |
| `.tab-ico .tilt`, `.dock-extra::after { transition: none }` | | **not covered** | style.css:9706-9709 |
| `.race-clock.low, .race-flash { animation: none }` | Puzzle Rush's number does not beat, its flash does not pop | style.css:11922-11927 | **not covered** |

**Quirk:** the four "not covered" cells are gaps between the two switches, not decisions stated in the source; a native app should treat both switches alike.

Everything else in CSS keeps animating (press scales, hover, `pop` on dialogs and pills, `fade` on scrims, the collapse, the boot line, emotes, the live dot).

JavaScript skips, when `reducedMotion.matches`: all queue, invitation, flag and record pill animations (app.js:1057, 1096, 1115, 1179, 1217, 1416; tabs.js:3336), count badges' pops (ui.js:603), the avatar wheel's smooth scrolling (app.js:2942, 3013), late sheet content sliding in (app.js:692), the split recap's fireworks (app.js:1773), emotes sliding in the editor (app.js:2474), card "kick" impulses (motion.js:63-68), and the table and home-screen animations listed in C1, F and I.

### 7.6 A phone saving its battery

While nothing is moving, the home screen measures the frame rate (24 frames; 1.5 s and 3 s after load, then every 20 s, and when the page is shown again). Two readings in a row with a median gap over 24 ms (about 30 frames a second: Low Power Mode) set `low-fps`: every sticker holds still and rows no longer pop in one by one; two normal readings clear it (tabs.js:207-227; style.css:9617-9633). Porting note: the observable rule is "in Low Power Mode stickers do not drift and lists appear whole".

---

## 8. Theming mechanics

### 8.1 The theme list

`THEMES` (ui.js:375-383), in display order:

| Key | Label | `theme-color` | Unlocked by the flag (H) | `data-theme` |
|---|---|---|---|---|
| `golf` | Original | `#c4efab` | always available; the default | none (attribute removed) |
| `poker` | Poker | `#021b14` | `Let's go gambling!` | `poker` |
| `night` | Night Golf | `#0f2018` | `Just one more game` | `night` |
| `pool` | Pool | `#a8ecea` | `Adult swim` | `pool` |
| `focus` | Focus | `#000000` | `Black out!` | `focus` |

- The four flags are at tabs.js:3159-3162; the list of locked things is `FLAG_LOCKED` (ui.js:392). `flagUnlocked("theme", key)` is true when nothing holds the theme back or it is in `myFlags.themes`, kept on the device in `localStorage["golf-flags"]` so an earned theme shows from the first page on (ui.js:384-399).
- The filter for debug-only themes remains, but no theme is marked `"debug"` any more (ui.js:381-383): Focus is everyone's, once earned.

A saved theme that is not in the list, or is still locked here, falls back to Original for display (the saved preference is left as it is; ui.js:436-439).

### 8.2 Applying a theme

1. Before first paint, an inline script in `index.html` reads `localStorage["golf-prefs"]`, and if `theme` exists and is not `"golf"` sets `document.documentElement.dataset.theme` (index.html:18-24; it does not check the lock). The privacy page does the same (privacy.html:9-15) and never checks it.
2. `applyPrefs()` (ui.js:430-442), run at load and after every preference change: toggles `no-haptics`, `no-tips`, `contrast-cards`, `reduce-motion`; sets or removes `data-theme`; sets the `theme-color` meta.
3. A theme is "almost entirely a set of tokens" (style.css:283-289). The complete list of rules a theme adds beyond tokens:

| Rule | Themes | Source |
|---|---|---|
| Backdrop image | all | style.css:649-743 |
| Caustics over the screen | Pool | style.css:676-734 |
| `.btn`, `.chip` border softened to the 30% mix | dark themes | style.css:488-490 |
| `.icon-btn` outline softened | dark themes | style.css:986-988 |
| `.pill.rule-state.near` colors | light vs dark themes | style.css:232-243 |
| `.c-passplay` | Golf only | style.css:566-572 |
| Privacy header link color | dark themes | style.css:2004-2007 |
| `.tag-avatar`, `.tag-score .score`, `.watch-badge` stickers: pale fill in a colored outline | dark themes | style.css:2425-2430 |
| Card backs, faces, rims, grain strength, the golf club's picture (section 8.4) | all | style.css:2784-2960, 3198-3262 |
| Suit headings and named cards | dark themes, Focus | style.css:10487-10517, 11099-11128 |
| `.pz-diff.hard`, `.callout.graded.hard` text white | Focus | style.css:3507-3510, 3542-3544 |
| Puzzle Rush's last seconds: pale red in a red outline | dark themes | style.css:11691-11695 |
| `.side-act` label color `--on-bg` | dark themes | style.css:3687-3690 |
| `.tally`, `.stat-tiles > div`, `.series-info` wells | dark themes | style.css:5641-5650, 9501-9503 |
| No decorative icons in `.btn` and `.field`; single centered rank and suit on cards (`.corner` scaled 1.6, second corner hidden), larger in the Tutorial | Focus | style.css:6952-6973, 11486-11498 |

There is no transition when the theme changes; `pickTheme()` re-renders the theme list and, at the table, the board (app.js:2411-2417).

### 8.3 Persistence

- Key: `localStorage["golf-prefs"]`, a JSON object of every preference (ui.js:341-372, 447-452). Theme field: `theme` (`"golf"`, `"poker"`, `"night"`, `"pool"`, `"focus"`). Related: `contrastCards`, `reduceMotion` (booleans, default `false`).
- `setPref(key, value)` stores locally, re-applies, and (for non-device prefs) calls `onPrefsSaved` so a signed-in account stores it too (ui.js:453-458). `theme`, `contrastCards` and `reduceMotion` are account prefs: everything is except the eight notification switches in `DEVICE_PREFS` (ui.js:445; ui.js:459-473). The full preference list is E's.
- The picker: Settings > Theme row (`prefsHtml()`, app.js:1897) opens the Theme sheet (app.js:2405-2410) listing `.theme-choice` rows (section 5.20).

### 8.4 Per-theme asset swaps

Card fronts are 361 x 500 px PNGs, card backs 180 x 249, stretched to the card face (`background: center / 100% 100% no-repeat`, style.css:2776-2783). Pool uses Golf's assets for everything but the backdrop.

| Asset role | Golf, Pool | Poker | Night | Focus |
|---|---|---|---|---|
| Backdrop | `fairway.svg`; Pool `pool.svg` + `caustics.svg` | `poker-table.svg` | `fairway-night.svg` | none |
| Card back | `card-back.png` | `card-back-poker.png` | `card-back-night.png` | `card-back-focus.png` |
| Face, black suits | `card-face-black.png` | `card-face-black-dark.png` | `card-face-black-night.png` | as Poker |
| Face, red suits | `card-face-red.png` | `card-face-red-dark.png` | `card-face-red-night.png` | as Poker |
| High contrast: diamonds | `card-face-orange.png` | `card-face-orange-dark.png` | `card-face-orange-night.png` | as Poker |
| High contrast: clubs | `card-face-blue.png` | `card-face-blue-dark.png` | `card-face-blue-night.png` | as Poker |
| Border laid back over the marks | `card-rim-<color>.png` | `card-rim-<color>-dark.png` | `card-rim-<color>-night.png` | as Poker |
| Puzzle card, face and rim | `card-face-<color>-puzzle.png`, `card-rim-<color>-puzzle.png` | `-dark-puzzle` | `-night-puzzle` | as Poker |
| Ripped five (a 5 of diamonds wearing that design) | `card-face-red-ripped.png` | `card-face-red-dark-ripped.png` | `card-face-red-night-ripped.png` | as Poker |
| Ripped five, high contrast | `card-face-orange-ripped.png` | `card-face-orange-dark-ripped.png` | `card-face-orange-night-ripped.png` | as Poker |
| Ace of Clubs' golf club | `card-art-golf-club-black.png` | `-black-dark.png` | `-black-night.png` | as Poker |
| The same, high contrast | `card-art-golf-club-blue.png` | `-blue-dark.png` | `-blue-night.png` | as Poker |
| Geese, raccoons, bucks; grain; ripped-five masks | one file each, in every theme | | | |

`<color>` is `black`, `red`, `orange` or `blue`. Sources: style.css:2784-2799 (backs), 2800-2881 (faces, rims, high contrast), 2882-2907 (ripped), 2908-2961 (puzzle), 3178-3215 (pictures). Hearts with high contrast on stay red; spades stay black. Emote images are the same in every theme.

---

## 9. Icons

### 9.1 `web/icons.js`

The file is four lines: `"use strict";`, two comment lines, and one line `const ICONS = {...};` (150 KB). The header comment reads: "Generated by tools/design/build_icons.py from SF Symbols (bold, rounded, 100pt). b = glyph bounds [x, y, w, h]; d = single path; l = ordered layers [isCutOut, path]." The paths are **smooth**: the rough edge is put on as each is drawn (4.4). The file is a copy of `tools/design/icons-smooth.js`.

Each entry is keyed by the **SF Symbol's own name** and has:

| Field | Meaning |
|---|---|
| `b: [x, y, w, h]` | The glyph's bounding box inside the exported image, in points at a 100 pt font size. The export pads the symbol by 10 pt, so `x` and `y` are usually between 9 and 32. Rounded to 1 decimal. |
| `d: "..."` | Present when the symbol is one layer: an SVG path (absolute commands, 2 decimals). |
| `l: [[isCut, "..."], ...]` | Present when the symbol has inner details: ordered layers; `isCut` 0 = body (painted in the fill color with the outline), 1 = cut-out (painted in the outline color, no stroke). Neighboring layers of the same kind are merged. |

There are 158 symbols, 66 of them layered, in alphabetical order. The 145 of 1.4.0 are all still there, unchanged; the 13 added are marked "(new)" in 9.4.

### 9.2 How the icons were generated (`tools/design`)

1. `export_symbols.swift` (usage: `swift export.swift outDir name1 name2 ...`) renders each symbol with SwiftUI and writes a one-page PDF:

```swift
Image(systemName: name)
    .font(.system(size: 100, weight: .bold, design: .rounded))
    .foregroundStyle(.black)
    .padding(10)
```

2. `build_icons.py <pdf_dir> <out.js>` (needs `mutool`) converts each PDF to SVG, bakes the flip-and-translate matrix into absolute coordinates, and turns every luminance mask (SF Symbols' knocked-out inner details) into a cut-out layer placed after the artwork it masks. Its output is now `tools/design/icons-smooth.js`.
3. `roughen.py` copies that file to `web/icons.js` as it is (tools/design/roughen.py:370-373). Its own `roughen_icons()` is no longer called.

So the mapping the port needs is the identity: **icon name = SF Symbol name; weight `.bold`; design `.rounded`; default (medium) symbol scale; monochrome**, with the web's `size` argument as the font size in Figma px. The path data in `icons.js` is the outline of exactly that symbol configuration at 100 pt.

`UNVERIFIED:` the minimum OS version for each symbol name (the script only checks that the name exists on the machine that ran it). Names that look recent and should be checked in the SF Symbols app: `arrow.trianglehead.2.clockwise.rotate.90`, `checkmark.seal.text.page.fill`, `figure.fishing`, `rectangle.portrait.rotate`, `flag.pattern.checkered`, `pointer.arrow.rays`, `wrench.adjustable.fill`, `binoculars.fill`, the controller glyphs (`l1.rectangle.roundedbottom.fill` and its family, `r.joystick.fill`, `dpad.fill`).

### 9.3 Sizing, tinting and texture (summary)

- Size: `icon(name, size)`; glyph size in Figma px = `b.w * size / 100` by `b.h * size / 100`. Section 4.2 has the full geometry.
- Tint: body layers take `--fill` (default `--c`), outline and cut-out layers take `--stroke` (default `--paper`); section 4.10 lists the contexts. `glyph()` and `textSymbol()` instead paint the whole symbol in the current text color with no outline (`textSymbol` drops cut-out layers).
- Rough edge and shadow: sections 4.4 and 4.5. Plain glyphs have neither.

### 9.4 Every icon

"Box" is the glyph's width x height at 100 pt. "Layers": `1` = single path; otherwise the order of body (b) and cut-out (c) layers. "Referenced from": files where the name appears as a string literal (app = `web/app.js`, board = `web/board.js`, tabs = `web/tabs.js`, pad = `web/gamepad.js`, tourn = `web/tournament.js`, ui = `web/ui.js`, avatars = `avatars.py`, sent to the client by `/api/avatars`). "none found" = no literal reference in those files.

| SF Symbol name (= icon key) | Box (w x h) | Layers | Referenced from |
|---|---|---|---|
| `4.circle` | 103.1 x 103.1 | 1 | none found |
| `4.circle.fill` | 103.1 x 103.1 | b,c | board |
| `5.circle` | 103.1 x 103.1 | 1 | none found |
| `8.circle.fill` | 103.1 x 103.1 | b,c | board |
| `a.circle.fill` | 103.1 x 103.1 | b,c | pad |
| `arrow.clockwise` | 88.8 x 108 | 1 | app, board |
| `arrow.down.right.circle.fill` | 103.1 x 103.1 | b,c | board |
| `arrow.left.arrow.right` | 98.8 x 119.8 | 1 | board |
| `arrow.right.circle.fill` | 103.1 x 103.1 | b,c | board |
| `arrow.trianglehead.2.clockwise.rotate.90` | 123.1 x 103.1 | 1 | board |
| `arrow.turn.down.right` (new) | 93.2 x 79.9 | 1 | app |
| `arrow.up.right` | 77.3 x 77 | 1 | app, tabs |
| `arrow.up.right.circle.fill` | 103.1 x 103.1 | b,c | app, board, tabs |
| `arrow.uturn.backward` | 95.6 x 96.2 | 1 | none found |
| `arrowshape.backward.fill` | 107.8 x 93.1 | 1 | app, board |
| `b.circle.fill` | 103.1 x 103.1 | b,c | pad |
| `bell.fill` | 97.6 x 106 | 1 | app, board |
| `bell.slash.fill` | 100.2 x 106 | b,c,b | board |
| `binoculars.fill` (new) | 129.8 x 95.4 | 1 | app, board, tabs, tourn |
| `bird.fill` | 124.4 x 139.5 | 1 | app, tabs, avatars |
| `bolt.fill` | 75.2 x 120.1 | 1 | app, board, tabs |
| `brain.fill` (new) | 134.9 x 113.6 | 1 | none found |
| `building.columns.fill` | 117.1 x 113.2 | 1 | board |
| `calendar` (new) | 102.5 x 93.4 | 1 | app, tabs |
| `capsule.portrait.fill` | 93 x 118.8 | 1 | pad |
| `cat.fill` | 135.9 x 118.4 | 1 | avatars |
| `character.cursor.ibeam` | 107.2 x 107.7 | 1 | app, tabs, tourn |
| `chart.bar.fill` | 133.1 x 93 | 1 | tabs |
| `checklist` | 116.4 x 101.3 | 1 | app |
| `checkmark` | 90.1 x 86.9 | 1 | none found |
| `checkmark.circle.fill` | 103.1 x 103.1 | b,c | app, board, tabs, tourn |
| `checkmark.seal.fill` (new) | 116.3 x 116.3 | b,c | app, tabs, tourn |
| `checkmark.seal.text.page.fill` | 86.6 x 107.4 | 1 | app, tabs |
| `chevron.down` | 89.4 x 53.1 | 1 | app, board, tabs, tourn |
| `chevron.left` | 53 x 89.4 | 1 | tabs |
| `chevron.right` | 53 x 89.4 | 1 | app, tabs, tourn |
| `chevron.up` | 89.4 x 53.1 | 1 | app, board, tabs, tourn |
| `circle.circle.fill` | 103.1 x 103.1 | b,c | pad |
| `circle.fill` | 103.1 x 103.1 | 1 | app, board, tabs |
| `circle.lefthalf.filled` | 103.1 x 103.1 | 1 | board |
| `clock.arrow.circlepath` | 113 x 103.1 | 1 | app, tabs |
| `cpu.fill` | 101.4 x 101.4 | 1 | app, tabs |
| `crown.fill` | 132.5 x 103.8 | 1 | app, board, tabs |
| `cup.and.heat.waves.fill` | 107.5 x 110 | b,c,b | avatars |
| `delete.left.fill` | 107.8 x 93.4 | b,c | board |
| `desktopcomputer` | 122.2 x 105.2 | 1 | none found |
| `dice.fill` | 110 x 108.9 | b,c,b,c | app, board, tabs |
| `doc.on.doc.fill` | 104.6 x 126.6 | b,c,b | app, tourn |
| `dog.fill` | 138.8 x 116.9 | 1 | app, avatars |
| `dollarsign.circle.fill` (new) | 103.1 x 103.1 | b,c | board |
| `door.left.hand.open` | 82.5 x 106.9 | 1 | none found |
| `dpad.fill` | 112.2 x 112.2 | 1 | pad |
| `drop.fill` | 72.4 x 103.6 | 1 | board |
| `dumbbell.fill` | 139.5 x 79.8 | 1 | app, tabs |
| `eject.fill` | 95.3 x 94.9 | 1 | app |
| `equal.circle.fill` | 103.1 x 103.1 | b,c | board |
| `exclamationmark.triangle.fill` | 104.7 x 95.3 | b,c | none found |
| `eye.fill` | 133.5 x 84.8 | 1 | app, board, tabs, tourn |
| `face.smiling` | 103.1 x 103.1 | 1 | none found |
| `figure.2` | 145.2 x 112.5 | 1 | app, tabs, ui |
| `figure.fishing` | 123.3 x 105.9 | 1 | board |
| `figure.golf` | 74.2 x 137.6 | 1 | app, tabs, avatars |
| `fish.fill` | 147.6 x 121.5 | 1 | avatars |
| `flag.2.crossed.fill` (new) | 179.6 x 103.3 | b,c,b | app, tabs |
| `flag.pattern.checkered` | 89.9 x 98.4 | 1 | app, board, tabs |
| `flame.fill` | 85.7 x 109.4 | 1 | app, board, tabs |
| `fork.knife` | 73.1 x 118.8 | 1 | avatars |
| `gamecontroller.fill` | 146.4 x 92.8 | 1 | app, avatars |
| `gear` | 116.5 x 116.5 | 1 | app, board |
| `hand.raised.fill` | 84.4 x 111 | 1 | board |
| `hand.tap.fill` | 108.3 x 120.7 | 1 | app, tabs |
| `hare.fill` | 152.8 x 108.8 | 1 | avatars |
| `heart.circle.fill` | 103.1 x 103.1 | b,c | board |
| `heart.fill` | 101.6 x 94.3 | 1 | none found |
| `hourglass` | 60.2 x 93 | b,c | app, board, tabs, tourn |
| `house.circle.fill` | 103.1 x 103.1 | b,c | board |
| `house.fill` | 123.9 x 108 | 1 | app, board, tabs |
| `infinity` | 138.3 x 65.5 | 1 | none found |
| `info.circle.fill` | 103.1 x 103.1 | b,c | app |
| `j.circle.fill` | 103.1 x 103.1 | b,c | board |
| `k.circle.fill` | 103.1 x 103.1 | b,c | none found |
| `key.fill` (new) | 66.3 x 124 | 1 | none found |
| `l.rectangle.roundedbottom.fill` | 115.8 x 89.4 | b,c | pad |
| `l1.rectangle.roundedbottom.fill` | 115.8 x 89.4 | b,c | pad |
| `l2.rectangle.roundedtop.fill` | 115.8 x 89.4 | b,c | pad |
| `ladybug.fill` | 116.1 x 122.4 | b,c,b,c,b | tabs, avatars |
| `lb.rectangle.roundedbottom.fill` | 115.8 x 89.4 | b,c | pad |
| `leaf.fill` | 109.7 x 94.2 | 1 | app, tabs |
| `line.3.horizontal.circle.fill` | 103.1 x 103.1 | b,c | pad |
| `link` | 113.9 x 113.8 | 1 | app, tabs, tourn |
| `list.bullet.clipboard.fill` | 86.1 x 121.1 | b,c,b | app, board |
| `lock.fill` | 71.3 x 99.8 | 1 | app, board, tabs |
| `lt.rectangle.roundedtop.fill` | 115.8 x 89.4 | b,c | pad |
| `magnifyingglass` (new) | 98.1 x 99 | 1 | none found |
| `medal` | 100.4 x 116.4 | 1 | tabs |
| `minus.circle.fill` | 103.1 x 103.1 | b,c | board, pad |
| `moon.fill` | 101 x 101.2 | 1 | none found |
| `newspaper.fill` | 113.2 x 107.4 | b,c | app |
| `notequal.circle.fill` | 103.1 x 103.1 | b,c | board |
| `number` | 88.7 x 96.2 | 1 | app |
| `paintpalette.fill` | 124.3 x 103.8 | b,c | app, board |
| `pencil` | 88.5 x 88.3 | 1 | app |
| `person.2.fill` | 134.5 x 89.1 | b,c,b | app, board, tabs |
| `person.3.fill` | 185.8 x 89.1 | b,c,b,c,b | app, tabs |
| `person.badge.plus` (new) | 110.5 x 108.1 | b,c,b,c | none found |
| `person.crop.circle` (new) | 103.1 x 103.1 | 1 | tabs |
| `person.crop.circle.fill` | 103.1 x 103.1 | b,c | app, tabs |
| `person.fill` | 83.1 x 89.1 | 1 | app, tabs, tourn |
| `person.fill.badge.plus` | 108.6 x 106.3 | b,c,b,c | app, tabs, tourn |
| `play.fill` | 80.2 x 89.8 | 1 | app, tabs, tourn |
| `plus` | 83.8 x 83.8 | 1 | none found |
| `plus.circle.fill` | 103.1 x 103.1 | b,c | app, tabs, pad |
| `pointer.arrow.rays` | 113.8 x 107.2 | 1 | app |
| `puzzlepiece.fill` (new) | 147.8 x 97.7 | 1 | app, board, tabs, avatars |
| `q.circle.fill` | 103.1 x 103.1 | b,c | board |
| `questionmark.circle.fill` | 103.1 x 103.1 | b,c | board |
| `r.joystick.fill` | 107.4 x 92.1 | b,c,b,c | pad |
| `r.rectangle.roundedbottom.fill` | 115.8 x 89.4 | b,c | pad |
| `r1.rectangle.roundedbottom.fill` | 115.8 x 89.4 | b,c | pad |
| `r2.rectangle.roundedtop.fill` | 115.8 x 89.4 | b,c | pad |
| `rb.rectangle.roundedbottom.fill` | 115.8 x 89.4 | b,c | pad |
| `rectangle.2.swap` | 139.9 x 121.2 | 1 | board |
| `rectangle.fill.on.rectangle.fill.circle` | 103.1 x 103.1 | b,c,b,c,b | pad |
| `rectangle.portrait.and.arrow.right` | 119.8 x 107.4 | b,c,b | app, board, tabs, tourn |
| `rectangle.portrait.rotate` | 107.9 x 156.5 | 1 | board |
| `rectangle.split.1x2.fill` | 116.5 x 93.4 | 1 | board |
| `rectangle.split.3x1.fill` | 116.5 x 93.4 | 1 | board |
| `rectangle.stack.fill` | 104.7 x 115 | b,c,b,c,b | app, board, tabs |
| `rt.rectangle.roundedtop.fill` | 115.8 x 89.4 | b,c | pad |
| `scissors` | 130.2 x 98 | b,c,b | board |
| `shuffle` | 123.5 x 98.9 | 1 | none found |
| `sparkles` | 94.2 x 113.8 | 1 | app, board, tabs, tourn |
| `square.circle.fill` | 103.1 x 103.1 | b,c | pad |
| `square.grid.2x2.fill` | 93.3 x 93.4 | 1 | board |
| `square.on.square` | 110 x 108.9 | b,c,b | none found |
| `stairs` | 98.2 x 98.2 | 1 | board |
| `star.fill` | 114 x 108.4 | 1 | app, board, tabs, ui |
| `suit.club.fill` | 97.6 x 96.8 | 1 | board |
| `suit.diamond.fill` | 80.1 x 103.6 | 1 | app, board |
| `suit.heart.fill` | 101.6 x 94.3 | 1 | board |
| `suit.spade.fill` | 97.4 x 101.2 | 1 | board |
| `text.bubble.fill` | 112.5 x 106.2 | b,c | app, board, tabs, tourn |
| `tortoise.fill` | 165.5 x 82.3 | 1 | app, tabs, avatars |
| `trash.fill` | 99.3 x 112.7 | 1 | board, tabs |
| `tray.and.arrow.down.fill` | 117.7 x 117.3 | b,c,b | none found |
| `tree.fill` | 128.9 x 129.5 | 1 | avatars |
| `triangle.circle.fill` | 103.1 x 103.1 | b,c | board, pad |
| `trophy.fill` | 101.7 x 111.4 | 1 | app, board, tabs, tourn |
| `v.circle` | 103.1 x 103.1 | 1 | board |
| `wand.and.stars` | 100.8 x 103.2 | 1 | app, tabs |
| `wifi.slash` | 114.4 x 95.9 | b,c,b,c,b,c,b | none found |
| `wrench.adjustable.fill` (new) | 123 x 128 | 1 | tabs |
| `x.circle.fill` | 103.1 x 103.1 | b,c | pad |
| `xmark` | 82.2 x 82.2 | 1 | tourn |
| `xmark.circle.fill` | 103.1 x 103.1 | b,c | app, board, tabs, pad, tourn |
| `y.circle.fill` | 103.1 x 103.1 | b,c | pad |
| `zl.rectangle.roundedtop.fill` | 115.8 x 89.4 | b,c | pad |
| `zr.rectangle.roundedtop.fill` | 115.8 x 89.4 | b,c | pad |

The 21 symbols marked "none found" (`4.circle`, `5.circle`, `arrow.uturn.backward`, `brain.fill`, `checkmark`, `desktopcomputer`, `door.left.hand.open`, `exclamationmark.triangle.fill`, `face.smiling`, `heart.fill`, `infinity`, `k.circle.fill`, `key.fill`, `magnifyingglass`, `moon.fill`, `person.badge.plus`, `plus`, `shuffle`, `square.on.square`, `tray.and.arrow.down.fill`, `wifi.slash`) are **Dead**: unused; no code builds icon names dynamically.

### 9.5 Where icon names come from at run time

| Source | Names |
|---|---|
| Literal calls in `app.js`, `board.js`, `tabs.js`, `tournament.js` | Most UI icons (section 4.11 lists the sizes) |
| `SUIT_ICON` (board.js:6-11) | `suit.spade.fill`, `suit.heart.fill`, `suit.diamond.fill`, `suit.club.fill` |
| `RULE_ICON` (board.js:18-41) | `crown.fill`, `sparkles`, `paintpalette.fill`, `hand.raised.fill`, `v.circle`, `stairs`, `scissors`, `building.columns.fill`, `questionmark.circle.fill`, `square.grid.2x2.fill`, `flag.pattern.checkered`, `rectangle.split.1x2.fill`, `circle.lefthalf.filled`, and for 1.7.0's nine rules `person.2.fill` (Socialism), `dollarsign.circle.fill` (Capitalism), `drop.fill` (Colorblind), `lock.fill` (Interlocking 10s), `eye.fill` (Peeking 9s), `flame.fill` (Burn card), `triangle.circle.fill` (V3), `rectangle.split.3x1.fill` (Royal rows), `chevron.down` (V-Color); fallback `star.fill` (app.js:4674) |
| `RULE_VARIANTS` (board.js:44 onward) | Variant stickers such as `dice.fill`, the numbered and lettered circles |
| Home tabs, Aces, You and Notifications strips (tabs.js:7-19, 2676-2679; app.js:2201-2204) | `flag.2.crossed.fill`, `person.crop.circle`, `figure.golf`, `binoculars.fill`, `medal`; `crown.fill`, `figure.2`, `dumbbell.fill`, `puzzlepiece.fill`; `person.crop.circle.fill`, `rectangle.stack.fill`; `gear`, `clock.arrow.circlepath` |
| Saved matches: rules and kind (tabs.js:56-73) | `house.fill`, `wrench.adjustable.fill`, `checkmark.seal.text.page.fill`; `trophy.fill`, `sparkles`, `rectangle.stack.fill`, `bolt.fill`, `person.2.fill`, `dumbbell.fill`, `figure.2` |
| Avatars (`avatars.py`, served by `/api/avatars`) | `tree.fill`, `bird.fill`, `dog.fill`, `cup.and.heat.waves.fill`, `fork.knife`, `figure.golf`, `cat.fill`, `fish.fill`, `hare.fill`, `tortoise.fill`, `ladybug.fill`, `gamecontroller.fill` (Golfbot) and `puzzlepiece.fill` (PuzzleBot), neither selectable; client fallback `dog.fill` (app.js:376-378) |
| Controller glyph maps (gamepad.js:50-87) | The lettered/shaped circles, shoulder and trigger rectangles, `dpad.fill`, `r.joystick.fill` |

---

## 10. Asset inventory

### 10.1 `web/assets` (87 files)

Served at `static/assets/...`. All PNG sizes are in pixels. Card faces changed in patch 1.6.0 (`31e4301`): they are 361 x 500 now (they were 180 x 249), drawn from a vector card base (10.4).

| File | Size | Bytes | Used for | Referenced at |
|---|---|---|---|---|
| `card-back.png` | 180 x 249 | 58,352 | Card back, Golf and Pool | style.css:2785 |
| `card-back-night.png` | 180 x 249 | 45,077 | Card back, Night | style.css:2790 |
| `card-back-poker.png` | 180 x 249 | 45,656 | Card back, Poker (oxblood) | style.css:2794 |
| `card-back-focus.png` | 180 x 249 | 18,371 | Card back, Focus (grays) | style.css:2798 |
| `card-face-black.png`, `card-rim-black.png` | 361 x 500 each | 12,429, 10,098 | Face and border, black suits, Golf, Pool | style.css:2805-2814 |
| `card-face-black-dark.png`, `card-rim-black-dark.png` | 361 x 500 each | 12,106, 10,538 | Face and border, black suits, Poker, Focus | style.css:2823-2828 |
| `card-face-black-night.png`, `card-rim-black-night.png` | 361 x 500 each | 12,569, 10,643 | Face and border, black suits, Night | style.css:2836-2840 |
| `card-face-red.png`, `card-rim-red.png` | 361 x 500 each | 11,119, 10,696 | Face and border, red suits, Golf, Pool | style.css:2815-2820 |
| `card-face-red-dark.png`, `card-rim-red-dark.png` | 361 x 500 each | 12,048, 10,814 | Face and border, red suits, Poker, Focus | style.css:2829-2834 |
| `card-face-red-night.png`, `card-rim-red-night.png` | 361 x 500 each | 12,479, 10,526 | Face and border, red suits, Night | style.css:2841-2845 |
| `card-face-orange.png`, `card-rim-orange.png` | 361 x 500 each | 11,580, 10,655 | Face and border, high contrast diamonds, Golf, Pool | style.css:2848-2853 |
| `card-face-orange-dark.png`, `card-rim-orange-dark.png` | 361 x 500 each | 11,887, 10,517 | Face and border, high contrast diamonds, Poker, Focus | style.css:2860-2865 |
| `card-face-orange-night.png`, `card-rim-orange-night.png` | 361 x 500 each | 12,696, 11,001 | Face and border, high contrast diamonds, Night | style.css:2872-2876 |
| `card-face-blue.png`, `card-rim-blue.png` | 361 x 500 each | 11,094, 10,853 | Face and border, high contrast clubs, Golf, Pool | style.css:2854-2859 |
| `card-face-blue-dark.png`, `card-rim-blue-dark.png` | 361 x 500 each | 12,022, 10,641 | Face and border, high contrast clubs, Poker, Focus | style.css:2866-2871 |
| `card-face-blue-night.png`, `card-rim-blue-night.png` | 361 x 500 each | 12,601, 10,768 | Face and border, high contrast clubs, Night | style.css:2877-2881 |
| `card-face-<color>[-dark|-night]-puzzle.png` (12 files) | 361 x 500 | 20,341 to 22,690 | The puzzle card's face, one for each of the twelve above | style.css:2908-2964 |
| `card-rim-<color>[-dark|-night]-puzzle.png` (12 files) | 361 x 500 | 17,892 to 18,823 | The puzzle card's border and cuts, one for each of the twelve above | style.css:2908-2964 |
| `card-face-red[-dark|-night]-ripped.png`, `card-face-orange[-dark|-night]-ripped.png` (6 files) | 361 x 500 | 35,794 to 37,963 | Ripped five, ordinary and high contrast | style.css:2887-2907 |
| `card-art-goose.png` | 361 x 500 | 10,368 | Queens, the goose (which suits: H, C1) | style.css:3178-3180 |
| `card-art-canada-goose.png` | 361 x 500 | 14,232 | Queens, the Canada goose (which suits: H, C1) | style.css:3181-3183 |
| `card-art-raccoon.png` | 361 x 500 | 38,699 | Jacks, the raccoon (which suits: H, C1) | style.css:3184-3186 |
| `card-art-cinnamon-raccoon.png` | 361 x 500 | 39,752 | Jacks, the cinnamon raccoon (which suits: H, C1) | style.css:3187-3189 |
| `card-art-melanistic-buck.png` | 361 x 500 | 20,574 | Kings, the melanistic buck (which suits: H, C1) | style.css:3190-3192 |
| `card-art-whitetail-buck.png` | 361 x 500 | 25,035 | Kings, the whitetail buck (which suits: H, C1) | style.css:3193-3195 |
| `card-art-golf-club-{black,blue}[-dark|-night].png` (6 files) | 361 x 500 | 17,047 to 18,037 | The Ace of Clubs' golf club, in the card's own two colors | style.css:3196-3215 |
| `card-grain-dark.png` | 361 x 500 | 42,159 | Grain, darker patches (2.9) | style.css:3242-3246 |
| `card-grain-light.png` | 361 x 500 | 32,815 | Grain, lighter patches | style.css:3247-3251 |
| `ripped-five-top.svg` | viewBox 0 0 88 123, `preserveAspectRatio="none"` | 5,765 | Mask for the ripped five's top half | style.css:2975-2979 |
| `ripped-five-bottom.svg` | viewBox 0 0 88 123, `preserveAspectRatio="none"` | 6,472 | Mask for the bottom half | style.css:2980-2984 |
| `fairway.svg` | viewBox 400 400 760 1276 | 2,790 | Backdrop, Golf | style.css:654; preloaded at index.html:32 |
| `fairway-night.svg` | viewBox 400 400 760 1276 | 2,790 | Backdrop, Night | style.css:669 |
| `poker-table.svg` | viewBox 400 400 760 1276 | 9,215 | Backdrop, Poker | style.css:742 |
| `pool.svg` | viewBox 0 0 1903 1231 | 119,824 | Backdrop, Pool | style.css:674 |
| `caustics.svg` | 480 x 480 tile | 1,045 | Pool's moving light | style.css:704 |
| `icon.png` | 256 x 256 | 31,038 | Favicon, notification icon and badge | index.html:13; privacy.html:8; sw.js:103-104; app.js:1978 |
| `icon-debug.png` | 256 x 256 | 34,747 | The favicon on a debug server | server.py:6081 |
| `apple-touch-icon.png` | 180 x 180, opaque | 17,798 | iPhone Home Screen icon (`?v=2`) | index.html:16 |
| `app-icon-192.png` | 192 x 192, opaque | 21,931 | Installed-app icon | manifest.webmanifest:10 |
| `app-icon-512.png` | 512 x 512, opaque | 65,894 | Installed-app icon: the largest raster of the app icon in the repository | manifest.webmanifest:11 |
| `home-screen-1.png` | 540 x 766 | 58,205 | Notifications page: step 1 of "Add to Home Screen" (web only) | app.js:2165 |
| `home-screen-2.png` | 540 x 886 | 75,362 | Step 2 | app.js:2166 |
| `home-screen-3.png` | 540 x 438 | 27,473 | Step 3 | app.js:2167 |

The card PNGs are 4 px to the design unit for a face box of 9.022 x 12.5rem (the 8.822 x 12.3rem slot with `inset: -0.1rem`, style.css:2650-2659, 2776-2783): 4x at unit scale 1 and 2.7x at the table's 1.5 cap. The backs are still 180 x 249 (2x). Faces, rims, pictures and grain can be redrawn at any size from the SVGs in `tools/design` (10.4); the backs have no vector source in the repository.

### 10.2 `web/fonts` (15 files)

| File | Format | Bytes | Declared as | Referenced at |
|---|---|---|---|---|
| `seurat-pro-b.woff2` | WOFF2, CFF outlines | 151,936 | `"FOT-Seurat Pro"` 700 | style.css:11; preloaded at index.html:26 |
| `sf-pro-rounded-bold.woff2` | WOFF2, CFF outlines | 23,272 | `"SF Pro Rounded"` 700, and `"FOT-Seurat Pro"` for U+2026 only | style.css:24, 110; preloaded at index.html:27 |
| `sf-pro-rounded-heavy.woff2` | WOFF2, CFF outlines | 22,844 | `"SF Pro Rounded"` 800 | style.css:119 |
| `seurat-pro-b-rough-14` / `20` / `28` / `40` / `56` / `80.woff2` | WOFF2, TrueType outlines | 35,924 / 44,648 / 53,952 / 65,856 / 78,592 / 94,780 | `"Golf Rough Seurat <n>"` 600-900 | style.css:33-68; 14 and 56 preloaded at index.html:30-31 |
| `sf-pro-rounded-bold-rough-14` / `20` / `28` / `40` / `56` / `80.woff2` | WOFF2, TrueType outlines | 39,300 / 47,868 / 58,496 / 73,044 / 88,592 / 107,752 | `"Golf Rough Round <n>"` 600-900 | style.css:69-104; 20 and 40 preloaded at index.html:28-29 |

### 10.3 `web/emotes` (52 files)

Square PNGs with transparency, 192 x 192 px except `doyouknow` and `shouldveknown` (480 x 480). The client shows 19 of them:

| Emote id | Name shown | Bytes | Availability |
|---|---|---|---|
| `unamused` | `Unamused` | 33,345 | on every new player's bar |
| `shocked` | `Shocked` | 38,670 | on every new player's bar |
| `laughing` | `Laughing` | 45,210 | on every new player's bar |
| `cackling` | `Cackling` | 41,625 | on every new player's bar |
| `nervous` | `Nervous` | 40,836 | on every new player's bar |
| `pogcat` | `Pog cat` | 39,417 | unlocked by a flag (H) |
| `woah` | `Woah` | 44,736 | hidden: never offered, still shown if received (app.js:118-121) |
| `what` | `What?` | 39,637 | hidden: never offered, still shown if received (app.js:118-121) |
| `giveheart` | `Heart` | 42,820 | unlocked by a flag (H) |
| `crocscreech` | `Croc screech` | 39,092 | unlocked by a flag (H) |
| `poop` | `Poop` | 37,131 | unlocked by a flag (H) |
| `doyouknow` | `Do you know?` | 142,579 | unlocked by a flag (H) |
| `goat` | `GOAT` | 48,131 | unlocked by a flag (H) |
| `shouldveknown` | `I should've known` | 225,813 | unlocked by a flag (H) |
| `study` | `Study` | 49,556 | unlocked by a flag (H) |
| `popcorn` | `Popcorn` | 43,634 | unlocked by a flag (H) |
| `tv` | `TV` | 38,570 | unlocked by a flag (H) |
| `crystalball` | `Crystal ball` | 49,458 | unlocked by a flag (H) |
| `pencil` | `Pencil` | 46,230 | unlocked by a flag (H) |

The other 33 are **Dead**: in the folder, but no code names them (`clock`, `cozy`, `dj`, `eyewash`, `facepalm`, `fish`, `flower`, `gameover`, `gloom`, `guffaw`, `hearteyes`, `hearthands`, `hello`, `hourglass`, `nope`, `octopus`, `peace`, `peeking`, `penguin`, `pin`, `rage`, `shades`, `shrug`, `sobbing`, `tearful`, `thrilled`, `tincan`, `trophy`, `volcano`, `wave`, `wink`, `wizard`, `yoga`).

Loaded as `/static/emotes/${id}.png?v=<content hash>` (app.js:11), fetched and decoded before they are wanted. The default bar order is `unamused, shocked, laughing, cackling, nervous` (ui.js:370); sayings are text, not pictures (names and kinds: app.js:72-124; D1 owns the bar). Shown with `object-fit: contain` at 4.6rem (the bar), 7.2rem (your own reaction), 6.4rem, 5.2rem and 4.6rem in other contexts, with `filter: drop-shadow(0.3rem 0.3rem 0 var(--shadow))` on the large ones (style.css:3941-3945, 4343-4348, 4457-4464, 4567-4571, 5343-5346).

### 10.4 `tools/design` (how the art was produced)

| File | What it does |
|---|---|
| `export_symbols.swift` | SF Symbols to PDF (section 9.2). |
| `build_icons.py` | PDFs to `tools/design/icons-smooth.js` (section 9.2). |
| `icons-smooth.js` | The smooth icons; `web/icons.js` is a copy. |
| `club-smooth.svg` | The logo's club before its edge is roughened. |
| `roughen.py` | `uv run --with fonttools --with brotli python tools/design/roughen.py`: copies the icons, roughens the club into `LOGO_CLUB` in `web/ui.js`, and cuts the twelve rough fonts (4.4). Its grain constants and noise must match `web/ui.js`. |
| `card-base.svg` | Figma's card: an 88.22 x 123 unit rounded rectangle (radius 16) of paper, a 4 unit border just inside it (radius 14), under Figma's texture effect (fractal noise at 0.2, 3 octaves, seed 5511, displacement scale 2: up to 1 unit). |
| `make_card_faces.py` | Draws `card-base.svg` in a browser in the twelve color pairs of 2.7, at 4 px to the unit with 1 unit of room around (`card-face-*.png`), the border alone (`card-rim-*.png`), the two grain images (fractal noise at 0.11, 3 octaves, seed 7: the darkest 20% `#BBB` at 37.2%, the brightest 19.5% white at 16%), and each picture of `card-art/` placed on the card (`card-art-*.png`; the golf club once for each of six color pairs). |
| `card-art/*.svg` | Vector sources: `goose`, `canada-goose`, `raccoon`, `cinnamon-raccoon`, `melanistic-buck`, `whitetail-buck`, `golf-club`, `puzzle-card`. |
| `make_puzzle_card.py` | The puzzle card's 12 faces and 12 rims from `card-art/puzzle-card.svg`. |
| `extract_layers.py <figma.svg> <outdir>` | Pulls every masked raster layer out of a Figma-exported SVG as a PNG named `NN_WxH_at_X_Y.png`, plus a contact sheet. |
| `make_assets.py <extract_root> <repo_root>` | From the extracted "gameboard" layers: saves the opaque background as `web/assets/bg.jpg` (this file is not in the repository now) and layer `04_180x249_at_7_84.png` as `card-back.png`. It no longer makes faces. |
| `make_ripped_five.py` + `ripped-five.svg` | Builds the six `card-face-*-ripped.png` faces (for `red`, `red-dark`, `red-night`, `orange`, `orange-dark`, `orange-night`) by cutting the tear from `ripped-five.svg` (88 x 123 units) out of the ordinary face and bending a copy of that face's own left border (a band 7 units deep) along each torn edge; also writes the two half masks `ripped-five-top.svg` and `ripped-five-bottom.svg`. Must be rerun when the faces change. |

`UNVERIFIED:` how the night, focus and poker card backs, the backdrop SVGs, the app icons and the emote PNGs were produced; no script for them is in `tools/design` (the Figma file linked from Settings, app.js:2304, is the place to check).

---

## 11. Porting notes: CSS techniques and their visual result

This section states what each web technique looks like, so an equivalent can be chosen. It does not prescribe one.

| # | Web technique | Where | Exact visual result |
|---|---|---|---|
| 1 | Roughened paths and fonts | Every sticker (4.4) | Edges of fill, outline and shadow wander by up to 0.5 px with a 1.3 px wave; flat interiors are unchanged; the pattern is static and attached to the sticker. Text keeps about the same grain at every size by choosing one of six cuts; an icon's grain scales with the unit. |
| 2 | `paint-order: stroke fill` with a doubled stroke on SVG paths (`stroke-linejoin: round; stroke-linecap: round`) | Icon stickers (4.2) | An outline of constant thickness (4 or 3 Figma px) that grows only outward from the symbol; outer corners are rounded with a radius equal to the outline thickness; the symbol's own shape is not eroded. Inner details are painted in the outline color. SwiftUI's `Image(systemName:)` has no stroke; `icons.js` holds the same outlines as plain path data. |
| 3 | `-webkit-text-stroke` + `paint-order: stroke fill` | Text stickers and stroked labels (3.4, 4.3) | The same outward-only outline on text, thickness = half the declared width. Letters are separate elements when split, each with its own outline and shadow, overlapping in order. |
| 4 | `filter: drop-shadow(x y 0 color)`, a black copy of a letter at part opacity, and `box-shadow: x y 0 color` | Stickers, cards of UI (4.5) | A copy of the shape's silhouette (including outline) in translucent black, offset down-right by 0.14 to 0.6rem, with a perfectly hard edge. On stickers it is always down-right on screen whatever the sticker's tilt. Where sticker letters overlap, a later letter's shadow falls on the earlier letter. |
| 5 | `color-mix(in srgb, A p%, B)` | Section 2.5 | Plain per-channel linear interpolation of the two sRGB (gamma-encoded) values; `transparent` as B gives A at alpha p. |
| 6 | `backdrop-filter: blur(3px)` under a translucent color | Scrims (5.15) | Everything behind the scrim is blurred with a 3 px radius and tinted with `--scrim` (58% dark green on Golf; 60% or 72% black on dark themes). The blur radius does not scale with the unit. |
| 7 | `grid-template-rows: 0fr` to `1fr` transition | `.info-hint`, `.collapse` (5.5, 5.11) | A block's height animates between 0 and its natural (content) height, clipping its content, and pushes following content smoothly. Combined with opacity and, for the hint, a 6 px slide and a 1rem margin change. |
| 8 | Individual transform properties (`translate`, `rotate`, `scale`) alongside `transform` | Idle drift over static tilt (4.6, 4.7) | Two independent motions compose: the static tilt is applied first (innermost), then the idle rotation about the element's center, then the idle translation in the parent's axes. |
| 9 | Negative `animation-delay` derived from page age | Idle drift (4.7) | Every sticker's drift is a function of a global clock and its seed, so re-creating the element does not restart or jump the motion. |
| 10 | `cubic-bezier` with y above 1 | `--spring` and relatives (7.4) | A single overshoot past the end value (9.8% for `--spring`) and return, in a fixed duration; no oscillation. Opacity overshoot is invisible (clamped at 1). |
| 11 | `filter: saturate(0.35) opacity(0.65)` | Disabled `.btn` | The whole button, border and stickers included, is desaturated to 35% and drawn at 65% opacity (the backdrop shows through). `.field.locked` uses 0.5 / 0.7. |
| 12 | Invisible `<select>` over a styled field | `.field select.cover` (5.4) | The field looks like any other field showing the current value; tapping anywhere on it opens the platform's native picker. |
| 13 | `display: contents` head with a floated title and a `position: sticky` floated Close | Sheets (5.15) | The title scrolls away with the content; the Close sticker stays at the sheet's top right while content scrolls beneath it (it has no background of its own). |
| 14 | Sheet extends `--sheet-tail` below the screen | Sheets (5.15) | The sheet's fill continues past the bottom edge, so the overshooting entrance never reveals the scrim under it and the home-indicator area is the sheet's color. |
| 15 | `box-shadow: 0 0 0 200vmax var(--scrim)` | `.summary` (non-floating) | A way to dim the entire screen around a card with one element. |
| 16 | `background: ... / 100% 100%` | Card faces and backs | The 180 x 249 image is stretched to the card box exactly (non-uniformly if the box's ratio differs). |
| 17 | SVG backdrop as a CSS background, sized by `min()/max()` of viewport units | Backdrops (6) | A vector image scaled by the formula in 6.1, centered, clipped by the screen; the fairway's blurred inner edge is part of the image (Gaussian blur of 37.5 units inside the SVG). |
| 18 | `unicode-range` font override | Ellipsis (3.1) | Every "…" in Seurat text is the SF Pro Rounded Bold glyph, with dots on the baseline. |
| 19 | `text-wrap: balance` | `.sheet-note` | Wrapped lines are of nearly equal length. |
| 20 | `overscroll-behavior: none` on the body, `contain` on sheets | Pages, sheets | The page does not rubber-band or chain scrolling to the browser; a sheet's scroll does not move the page behind it. |
| 21 | `-webkit-tap-highlight-color: transparent`, `touch-action: manipulation`, `user-select: none` at the table | Global | No gray tap flash; no double-tap zoom; no text selection at the table (sheets re-enable selection). |
| 22 | `:hover` styles | 1.5 | On touch devices the hover lift of buttons and chips never appears (it is inside `@media (hover: hover)`); a few controls have unguarded hover scales that stick after a tap in mobile Safari. `UNVERIFIED:` whether that sticking is intended. |
| 23 | `rem` everywhere, root font size from `--u` | Section 1 | One scale factor resizes type, spacing, borders, radii and shadow offsets together. Only the items in 1.7 stay in absolute px. |
| 24 | `mix-blend-mode: overlay` / `color-burn` on layers inside an isolated card face | Card marks' edges and grain (2.9) | Blended with the card beneath only, never with the table behind it. On the light faces the marks' pale edge all but vanishes into the paper and shows over a picture; the grain is two sets of soft patches, barely visible. |
| 25 | A cover element with inverse clipping (`.rim`) | Card border (2.9) | Nothing drawn on a card, nor its shadow, ever shows over the border. |
| 26 | `backdrop-filter: blur(0.8rem)` under a gradient mask | The band between the strip and the tab bar (`.dock-extra::after`, I) | Page content scrolling there blurs progressively, from nothing at half the strip's height to full at 55% of the band. |
| 27 | `oklch(from ...)` | Offline avatars (5.22) | The same lightness and hue with 40% of the chroma, mixed 75% over the box's fill. |
| 28 | `contain`, `content-visibility`, `will-change`, paused idles, re-cloned stickers | Throughout | Browser rendering economies with no visible result; nothing to reproduce. |

### 11.1 Haptics (defined in `ui.js`, shared by every screen)

`haptic(kind)` (ui.js:635-650) is called for taps and table events when `prefs.haptics` is on. On Android it uses the Vibration API with these patterns (milliseconds; arrays alternate vibrate, pause; ui.js:562-573):

| Kind | Pattern | Kind | Pattern |
|---|---|---|---|
| `tap` | 8 | `turn` | 18, 70, 18 |
| `grab` | 12 | `win` | 14, 50, 14, 50, 30 |
| `snap` | 6 | `lose` | 40 |
| `drop` | 14 | `tie` | 16, 90, 16 |
| `flip` | 10 | `point` (a point landing in the puzzle level's bar) | 12 |
| deal flurry | `count` ticks of 7 ms, one every `gap` ms (ui.js:662-675) | | |

On iOS Safari there is no Vibration API: the web client overlays an invisible native switch on every button so the system plays its own tick on each tap (`.haptic-switch`, style.css:5835-5872; ui.js:556-765), and toggles a hidden switch for non-tap events. A button on a page that scrolls goes without the switch and ticks from its click instead (ui.js:676-697). Every button press (`button`, `a.btn`, `summary`) is a `tap`. This workaround has no native counterpart; the list above is the set of distinct haptic moments.

---

## 12. Dead code and cross-references

(The `UNVERIFIED` items that were 12.1 are in section 14.)

### 12.1 Where this appendix stops

| Topic | Lines | Appendix |
|---|---|---|
| Board layout, tags, scores, piles, cards, card motion, callouts, action bar, results, emote display, graph | style.css:2014-3420, 3421-3760, 4311-5391, 6272-6430, 10143-10214; `board.js`, `motion.js` | C1, C2 |
| Emote pop-up and editor, rules picker contents, avatar carousel, notifications | style.css:1534-1807, 3906-4064, 4148-4310, 8305-8382, 8603-8674; `app.js` | D1 |
| Tournaments, match history rows, leaderboard, records, stats tables | style.css:6496-6925, 6975-7142, 7940-8073, 8952-9071, 9764-10308, 10380-10452; `app.js`, `tournament.js` | D2, H |
| Controller cursor and glyphs, preference list, notifications on the device | style.css:3761-3905; `gamepad.js`; ui.js:340-474 | E |
| Puzzles, Puzzle Rush | style.css:3474-3607, 7642-7777, 8796-8899, 10971-11325, 11529-11927 | F |
| Welcome, Tutorial, limited-time sheets, Rule Draft | style.css:9143-9287, 11327-11527, 11535-11543, 11949-12132 | G |
| Friends, flags, claims, split recap, profiles, Your Deck, custom cards | style.css:7792-7939, 8383-8530, 8673-8794, 9289-9632, 10453-10689, 10721-10758, 11929-11939 | H |
| The home screen's pager, tab bar, dock, Watch, Aces | style.css:7159-7641, 8074-8243, 9561-9632, 9678-9760 | I |

### 12.2 CSS that no markup references

**Dead** at this commit (no word match in `web/*.js`, `web/*.html` or any server module, or no markup with the class):

| Rules | Source | Since |
|---|---|---|
| `.btn.round`, `.btn.btn-note`, `.check`, `.form-grid` | style.css:1254-1261, 1233-1240, 1958-1968, 1947-1952 | before 1.4.0 |
| `.btn.tile`, `.row.split`, `.page.centered`, `.page.home > .stack`, `.page-title`, `.row.page-head` | style.css:1241-1253, 1080-1082, 951-957, 943-946, 1047-1052, 1063-1066 | 1.5.0 (home screen and page heads redrawn) |
| `.leader-tabs`, `.list-tabs`, `.section-title`, `.stat-hero`, `.tournament-hero`, `.filter-row` | style.css:6579-6581, 7144-7157, 6978-6981, 6532-6538, 6985-6992, 6518-6528 | 1.5.0 |
| `.watch-scores`, `.watch-player`, `.watch-streak` (the old Spectate list) | style.css:2336-2394 | 1.5.0 |
| `.bracket-match`, `.bracket-meta`, `.bracket-player` (the old bracket; now `.bk-*`) | style.css:7044-7118 | 1.5.0 |
| `.emote-edit`, `.emote-choices.bar`, `.emote-bar-name` (the old emote editor; now `.emote-box`) | style.css:4148-4208, 4243-4255 | 1.5.0 |
| `.nav-float` | style.css:3837-3864 | |
| `.field.hug`, `.field.compact`, `.field.locked` | style.css:1413-1423, 1953-1957 | |
| `.mh-mmr`, `.svg-defs`, `.cols .btn` | style.css:8042-8047, 744-746, 5489-5499 | |
| First `@keyframes row-in` | style.css:1755-1760 | 1.5.0 |
| Tokens `--fw2`, `--red2`, `--felt`; the class `safari-touch` | 2.1, 1.6 | |

`.form-wrap` and `body > header.topbar .brand` (style.css:1982-2011) are used only by `web/privacy.html`.

### 12.3 Tokens other appendices read most

`--home-bar`, `--glide`, `--s4-edge`, `--shadow-alpha`, `--card-1` / `--card-2`, `--flame-edge`, `.c-silver` / `.c-bronze`: all new since 1.4.0, all defined in section 2.

---

## 13. Changes since 1.4.0 (`2b39bc0` → `4b87c8f`)

Commits are named where known. A patch number after them is the first patch released with the change in it: the first change of patch number at or after the commit (1.6.1, a number the game carried for part of 2026-12-15 with no notes of its own, is counted as 1.7.0).

### Added

- **Pool theme**: tokens, tiled-water backdrop, moving caustics over the whole screen; unlocked by the flag "Adult swim" (§2.1, §6.8, §8.1) — its theme row and flag in `5d84b16` (1.5.0), its tokens, backdrop and caustics in `69057b2` (1.5.2).
- **Themes are locked behind flags**: Poker, Night Golf, Pool and Focus each need one; a locked row is gray, unnamed, and says which flag earns it (§5.20, §8.1) — `5d84b16`, `96f7b69`, 1.5.0.
- **Focus is offered to everyone** (once earned), not only on debug servers (§8.1) — `96f7b69`, 1.5.0.
- **Settings > Reduce motion** (`prefs.reduceMotion`), the same effect as the device's setting (§7.5) — `7d97e0a`, 1.5.0.
- Low-frame-rate mode: stickers hold still, rows do not pop in (§7.6) — `7d97e0a`, 1.5.0.
- Twelve rough-cut fonts, and the rule choosing one for each piece of sticker text (§3.1, §4.4) — `7d97e0a`, 1.5.0.
- 13 icons: `arrow.turn.down.right`, `binoculars.fill`, `brain.fill`, `calendar`, `checkmark.seal.fill`, `dollarsign.circle.fill`, `flag.2.crossed.fill`, `key.fill`, `magnifyingglass`, `person.badge.plus`, `person.crop.circle`, `puzzlepiece.fill`, `wrench.adjustable.fill` (§9.4).
- Tokens `--glide`, `--home-bar`, `--shadow-alpha`, `--s4-edge`, `--scroll-thumb`, `--idle-scale`, `--grain-scale`; `data-theme-art` previews (§2.1, §2.8) — `7d97e0a` (1.5.0) for all but `--home-bar` (`216ad55`, 1.5.1) and `--s4-edge` (`5583d5d`, 1.5.4).
- `.c-silver` and `.c-bronze`, for a podium (§2.4) — `daca8fd`, 1.6.0; bronze recolored in `52c6203`.
- Arched sticker titles for pages and sections, replacing plain headings (§5.2) — `7d97e0a`, 1.5.0.
- The labeled box `.boxed`, the selector strip `.aces-tabs` with its sliding arrow (§5.21, §5.23) — `7d97e0a`.
- NEW pills, the limited-time pill, place-change pills, difficulty pills, the red new-things dot, and how a count badge comes, changes and goes (§5.24) — `30c8392`, `6248e92`, `7f05221`, `9a4c3aa`, `57d3aaa`, `ac63522`.
- Queue pills for Quick Play (orange) and Puzzle Rush / Rule Draft (dark blue); flag, record-won and record-lost pills; challenge pills (§5.18) — `037b0b2`, `5583d5d`, `b9f7f89`, `af9c190`, `96f7b69`, `616e468`, `57d3aaa`.
- Friend's two-figure name mark; avatars fitted to a width; offline friends greyed by color (§4.8, §5.22) — `7d97e0a` (1.5.0), `01bc02a` (1.5.2).
- Card surface layers: `--card-1` / `--card-2`, the border laid back over the marks, grain, marks' edges as an overlay, pictures and custom colors, the puzzle card (§2.9, §8.4) — `31e4301`, `4e9c651`, `1c4947d`, `79d1087`, `5212f91`; quieter grain `dad54ce`.
- 55 asset files, 47 emote pictures, new Home Screen and manifest icons (§10) — `6f2ba26`, `1c3aedc`, `8e88737`.
- Pop-ups hold the page behind them still; late sheet content settles in without a jolt (§5.15) — `57e7948`, `5d84b16`.
- `point` haptic (§11.1) — `619ddbe`, 1.6.0.
- Display names cut at 12 counted characters, an emoji as one (§5.4) — `8e88737`.
- PuzzleBot's avatar `puzzlepiece.fill` (§9.5).
- Design tools: `roughen.py`, `make_card_faces.py`, `make_puzzle_card.py`, vector card sources (§10.4).

### Changed

- **The stickers' rough edge** is in the shapes instead of a live filter, and finer: 0.5 px with a 1.3 px wave, where it was about 0.75 px and 2.2 (§4.4) — `7d97e0a`.
- A sticker letter's shadow is a black copy at the theme's strength, not a filter; it looks the same (§4.3) — `7d97e0a`.
- **The wide table layout needs only 760 px of width, not a hovering pointer**: iPads of 760 pt and up, and iPhones on their side, now get it; its design box is 620 x 860, not 620 x 960 (§1.1) — `8a4e759`.
- Wide layout: the actions stand in a column at the table's left, where they were a bar along the foot; results 42.4rem wide (§1.5) — `8a4e759`.
- Poker's lit flame is Night Golf's `#ff8a24` (was `#d67a34`), Night's too (was `#ffa152`), and both edges are 38% mixes (§2.1) — `7f05221`, `1c4947d`, 1.6.0.
- Card faces: new base at 361 x 500, brighter Night borders; ranks `1.94rem` (was `2rem`) with a `0.8rem` edge (was `0.5rem`) (§2.7, §3.2, §3.4) — `31e4301`, `4e9c651`.
- Results letters are closer to normally spaced: `-0.03em` (was `-0.06em`); the line under them is outlined by shadows in `--black`, `0.225rem`, no longer stroked in `--fw-text` (§3.2, §3.4) — the spacing in `a793eea`, 1.5.1.
- Scrollbar pill in a half-strength mix, full color on hover (§5.13) — `7d97e0a`.
- Themes are picked from six swatches and a name pill, not a framed preview (§5.20) — `57e7948`.
- The emote pop-up stacks at 70 (was 40) and its faces scroll in a strip (§1.8).
- Emotes were 540 px squares; now 192 px (two at 480) (§10.3).
- Your own star sits `0.12em` from the name (was `0.3em`) (§4.8).
- The rules picker's rows rise into place instead of sliding from the left, a side effect of a second `row-in` (§5.11) — `7d97e0a`.
- Match history and the leaderboard use the new strip and tab bar in place of chips and small buttons (§5.6).
- The queue pill's second line for an offer names the opponent in full color; Quick Play and Rule Draft have their own stickers beside Accept; an invitation has none (§5.18) — the name's color in `5da0b4b`, 1.5.0.
- Patch notes open in a sheet, not a dialog; the invite dialog is one list that scrolls inside it (§5.16) — `57e7948` (1.5.0), `b116f3f` (1.7.0).
- The home page's color roles: five tabs in purple, blue, yellow, orange, red, instead of seven menu buttons (§2.4).
- A button redrawn under the finger still takes the tap (§5) — `9a4c3aa`, 1.7.0.

### Removed

- The `#texture` SVG filter (§4.4) — `7d97e0a`.
- The 1.4.0 home menu's tiles and page titles in plain type (§5.2, §12.2).
- "Sign in to keep your stats" tooltip under the gear (§5.18) — `7d97e0a`.
- `.patch-dialog` (§5.16) — `57e7948`.
- The theme preview card `.theme-preview` (§5.20) — `57e7948`.
- `.leader-hero` and its entrance (§7.1) — `3ff4d08`, 1.6.0.
- The default stroke on `.summary.floating .result-title small` (§3.4).

---

## 14. Open items

### 14.1 `UNVERIFIED`

| # | Item | How to check |
|---|---|---|
| 1 | Synthetic bolding of Seurat for weight 800 requests | Screenshot of `.cycle-name text` (3.1) |
| 2 | Which join Safari draws on `-webkit-text-stroke` (the design asks for bevel) | Zoomed Safari screenshot of sticker digits (3.4) |
| 3 | Default figure style (proportional or tabular) of the bundled SF Pro Rounded subset | Inspect the woff2 with `fontTools` (3.5) |
| 4 | Glyph coverage of the Seurat subset, and whether Core Text loads `.woff2` | Inspect the font; test registration (3.6) |
| 5 | Whether iOS Safari draws the custom scrollbar pill | Device check (5.13) |
| 6 | Minimum OS version per SF Symbol name | SF Symbols app (9.2) |
| 7 | Origin of the non-scripted art (card backs, backdrops, app icons, emotes) | Figma file linked at app.js:2304 (10.4) |

Settled since 1.4.0: whether an iPad with a trackpad switches layout (it no longer depends on the pointer, 1.1), and the texture filter's units on SVG icons (there is no filter).

### 14.2 Quirks

- **Quirk:** `row-in` is declared twice; the later one silently changes the rules picker and the leaderboard (5.11, 7.1).
- **Quirk:** three reduced-motion rules are written for the device's setting only and one for Settings' only (7.5).
- **Quirk:** `.tutor-label` is a stroked label without the rough edge every other one has (3.4).
- **Quirk:** Focus leaves `--s4-edge` at a computed `#2e2e2e` while its two sisters are `#4a4a4a` (2.1).
- **Quirk:** `--bg-stroke` is read and never defined, so a good puzzle move's mark is the same green on every theme, Focus included (2.7).
- **Quirk:** the inline script that sets the theme before first paint ignores the flag lock, so a locked theme saved earlier shows until `ui.js` runs (8.2); the privacy page keeps it.
- **Quirk:** an icon's grain scales with the unit while text's is chosen for its size on screen, so at the table's larger scales icons are a little rougher than the letters beside them (4.4).

### 14.3 Questions for the owner

- FOT-Seurat Pro and SF Pro Rounded, and now twelve modified copies of them, are served without license files. Which licenses cover bundling them, modified, in an app? (3.6)
- Should an iPhone held sideways be supported? The web gives it the wide layout at a 4.6 pt rem (1.3).
- Are the sticky `:hover` scales after a tap on touch intended? (11, row 22)
- Should the two reduced-motion switches behave identically in the app? (7.5)
