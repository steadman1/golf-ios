# Appendix I — The home screen: tabs, pager, navigation bar, Play, Watch, Aces

Verified against `4b87c8f` (patch 1.7.0). New appendix: nothing here existed at `2b39bc0` (patch 1.4.0), whose home screen was a single menu of buttons (§12).

**Scope.** The shell of the home screen (top bar placement, the five pages, how they are kept, swiped and faded), the bottom navigation bar, the strips at the top of Aces and You, the Play tab's composition, its Match History card and Start a Game, the whole Watch tab, the whole Aces tab (boards, records, "what changed" marks). The pager and the bar are also what Match history is built on: what is shared is here, its content is D2 §6.

**Not here** (cited where it appears): pills, banners, patch chip, notifications chip, Settings, emote bar, avatar wheel, match setup (D1); the Daily Puzzle section, Play Puzzles, Puzzle Rush (F); the Tutorial button, the welcome, limited-time intro sheets, Rule Draft (G); the Friends box and sheet, Flags, Your Deck, profiles, split recap, record banners (H); offline engine and kit (J); server routes as a whole (A); tokens, stickers, `.btn`, `.panel`, `.list-item` (B).

**Sources.** `web/tabs.js` (1–1474, 1477–1483, 2069–2672, 2676–2773, 3357–3405), `web/app.js` (presence counts, `show`, `home`, `navigate`, `route`, `leaderboardBody`, `recordCards`), `web/style.css`, `web/ui.js` (`showBadge`), `web/offline.js`, `server.py`, `progression.py`, `records.py`, `splits.py`. Bare file names mean `web/<name>` for client files and the repository root for Python.

**Conventions**

- `rem` = 10 × `--u`; on pages `--u = min(1px, 100vw/402)` (`style.css:140-142`). So at 402 pt and wider 1rem = 10 pt; on a 320 pt screen 1rem = 7.96 pt. A bare number after an icon name is its size in design px (B §9); `sw` is the sticker outline width in design px.
- "Color class" `c-x` sets three tokens: `--c` (strong), `--c2` (pale fill), `--ct` (text) (B §2). Stickers default to fill `--c2`, outline `--c` inside these elements unless said otherwise.
- `--spring` = `cubic-bezier(0.34, 1.56, 0.64, 1)`, `--glide` = `cubic-bezier(0.22, 1, 0.36, 1)` (`style.css:190-192`).
- **Reduced motion** = the system setting **or** the Reduce motion preference (`motion.js:7-11`).
- **Measured** = read off the real page in Chromium at 402 × 874 with no safe-area insets, at this commit.

---

## 1. The shell

### 1.1 The five tabs

Fixed order, left to right (`tabs.js:7-13`). Play is the middle one and the default (`tabs.js:23`).

| # | key | Label | SF Symbol | Color class | Path | Window title |
|---|---|---|---|---|---|---|
| 0 | `flags` | `Flags` | `flag.2.crossed.fill` | `c-p4` (purple) | `/flags` | `Flags · Golf` |
| 1 | `you` | `You` | `person.crop.circle` | `c-p1` (blue) | `/you` | `You · Golf` |
| 2 | `play` | `Play` | `figure.golf` | `c-p3` (yellow) | `/` | `Golf` |
| 3 | `watch` | `Watch` | `binoculars.fill` | `c-s4` (orange) | `/watch` | `Watch · Golf` |
| 4 | `aces` | `Aces` | `medal` | `c-p2` (red) | `/aces`, or `/aces/pvp`, `/aces/solo`, `/aces/puzzles` | `Aces · Golf` |

Path rule: `tabs.js:34`. Title rule: `tabs.js:129`.

### 1.2 Anatomy, top to bottom

1. **Top bar** (`topbar()`, `app.js:785-787`): Settings gear (`gear`, 44, in a 5.9 × 6.5rem button, label `Settings`) on the left; an invisible holder for the queue pill in the middle; the Golf logo on the right. `min-height: 6.5rem`, items centered, spread to both ends (`style.css:968-985`). It **scrolls away with the page**; it is not pinned. It is one element shared by all five tabs: it does not move or redraw when the tab changes. A red dot sits on the gear for anything new in Settings (D1 §9). The logo goes "home": from any tab it goes to Play (`ui.js:793`, `app.js:4976`).
2. **The stage** (`.tab-stage`): the page now showing, with the others kept around it (§2).
3. **The dock** (`.home-dock`): pinned to the bottom of the screen, above everything on the page. On Play it holds the Start a Game button above the navigation bar; on the other four tabs only the bar (`tabs.js:567-574`).
4. **The scrim** (`.start-scrim`): covers the page, under the dock, only while Start a Game is open (§5.4).

Markup: `tabs.js:132-135`.

### 1.3 Page geometry

| Element | Value | Source |
|---|---|---|
| Column | width 100 %, max `48rem`, centered; padding `1.6rem` left and right | `style.css:920-934` |
| Top padding | `max(1.6rem, safe-area top)` | `style.css:926` |
| Gap between top bar and page | `1.6rem` | `style.css:7178-7182` |
| Bottom padding | `11rem + --home-bar`; on Play `20rem + --home-bar` | `style.css:7181, 7183-7185` |
| `--home-bar` | `max(0, safe-area bottom − 2rem)` (34 pt inset → 14 pt) | `style.css:133-139` |
| Space between the parts of a tab | `2rem` | `style.css:7286-7290` |
| Dock | fixed, bottom 0, centered, width `min(100%, 48rem)`, side padding `1.6rem`, `z-index: 30`, `1rem` between the strip and the bar; only its children take touches | `style.css:7354-7372` |

Measured at 402 × 874: bar x 0, y 784, 402 × 90; Start a Game x 16, y 704.7, 370 × 69.3.

### 1.4 Titles

- **Tab title** (`tabTitle`, `tabs.js:39-43`): sticker letters set on a shallow arch, centered, `700 3.6rem/1.1` rounded, fill `--p1b`, outline `--p1` 0.8rem, shadow 0.3/0.35rem (`style.css:7292-7306`). Over 15 characters the size becomes `max(1.8, 34 / (length × 0.6))rem`. The arch: every letter sits on a circle of radius 30em, letters 0.58em apart, the middle one highest: letter at distance `x` em from the middle drops `x²/60` em and leans `x/30` rad (`ui.js:323-338`). Each letter is its own drifting sticker at half the usual drift (`style.css:7307-7317`). Screen readers get the plain text.
- **Line under it** (`.tab-sub`): `700 1.45rem/1.3` text face, `0.4rem` above, `--fw-text` (`style.css:7321-7325`).
- **Section title** (`sectionTitle`): the same at `2.6rem`, outline `0.6rem`, `0.8rem` above (`style.css:9080-9085`).
- **Boxed section** (`boxed`, `tabs.js:53-55`): border `0.4rem` `--c`, radius `2rem`, fill `--c2`, padding `1.8rem 1.4rem 1.2rem`; its name written across its top edge at left `1.8rem`, top `−1.3rem`, `700 1.5rem/1.4`, letters `--c2` with a `0.5rem` `--c` outline; a second label may sit at right `1.8rem` (`style.css:7327-7351`).

### 1.5 Which tab opens

| Situation | Opens on |
|---|---|
| Launch at `/` | Play (or the welcome, for a newcomer: G) |
| `/flags`, `/you`, `/watch`, `/aces`, `/aces/<view>` | that tab, that Aces view; plain `/aces` is Records |
| Old addresses | `/leaderboard` → Aces, `/stats` and `/account` → You, `/spectate` → Watch, `/puzzle` → Play |
| Anything unknown, or leaving a table | Play (leaving a game being watched → Watch, `app.js:5390`) |
| Back from a profile opened on a tab | the tab it was opened from (`tabs.js:1419-1425`, `tabs.js:3668`) |

Source: `app.js:5657-5692`, `app.js:4974-4989`, `app.js:1876-1885`. **The last tab is not stored on the device.** It lives in the address only, always written with `replaceState`, so tab changes never add a Back step (`tabs.js:130`, `tabs.js:1106`). A reload comes back to the same tab and Aces view; a fresh launch from the Home Screen icon starts at `/`, i.e. Play (`manifest.webmanifest:4`).

For the life of the page only: the Aces view last chosen (`acesView`, starts `records`), the You view (`youView`, starts `profile`), and everything fetched (`homeData`, `tabs.js:36`). Coming back to Aces or You shows the view last chosen. Coming back from a table or another page always finds Start a Game closed (`tabs.js:127-128`).

**Porting note.** Launch on Play. Keep the Aces and You views for the session. Deep links must map as above.

### 1.6 What opening the home screen starts

In order (`tabs.js:131-148`): the page is drawn from what is known; arrows placed; queue pill; a presence poll; the new patch's notes sheet (D1 §7), then 400 ms after it resolves the Ranked split recap if due (H); the other tabs' data is fetched (§3); this tab's data is fetched; the other pages start being built after 350 ms, nearest first, one every 120 ms, only while nothing moves (`tabs.js:477-496`); after 500 ms the Flag Complete! sheet if a flag waits to be claimed (H).

Entrance: the top bar and the page fade in from opacity 0, `translateY(1.2rem) scale(0.985)`, over 0.35 s `--glide`; the dock does not animate. The very first page after launch appears with no entrance at all (`style.css:7171-7177`, `style.css:962-967`, `app.js:619-624`).

---

## 2. Moving between tabs

Three ways: a sideways **swipe** (pages follow the finger), a **tap** on a tab icon, a tap on one of the two **arrows** beside the current icon. A swipe slides; a tap or arrow **fades** (it does not slide, whatever the distance).

### 2.1 Swipe

Works anywhere on the home screen, background and dock included (`tabs.js:1129-1180`).

| Step | Rule | Source |
|---|---|---|
| Start | one finger only, and not blocked (§2.2) | `tabs.js:1143` |
| Decide | nothing until the finger has moved 8 px on either axis. Then, if `abs(dx) < 1.2 × abs(dy)`, it is a vertical scroll and the swipe is off for the rest of this touch | `tabs.js:1155-1163` |
| Follow | 1:1 from the point where it was decided (no jump) | `tabs.js:1162-1168` |
| Page pitch | stage width + 32 px (measured 402 at a 402 px screen) | `tabs.js:959` |
| Opacity | each page `1 − d^1.5`, `d` = its distance from rest ÷ pitch, capped at 1 | `tabs.js:979-990` |
| Past half | the moment the offset passes pitch ÷ 2, the incoming page **becomes** the current tab while the finger is still down: bar, colors, tab data and a `snap` haptic follow. Drag back past half and it reverts, with another `snap` | `tabs.js:1039-1040`, `tabs.js:1078-1111` |
| One page a gesture | a further page is never pulled in by the same touch; beyond that, and past Flags or Aces, it resists: 30 % of the movement, at most 56 px | `tabs.js:963-968`, `tabs.js:1026-1043` |
| Let go | speed = last 120 ms of samples (up to 12). If no page has been turned yet: it turns when offset > 30 % of the pitch, **or** speed > 0.25 px/ms that way with offset > 6 px | `tabs.js:1045-1051`, `tabs.js:1122-1128` |
| Settle | critically damped spring, natural frequency 12 /s: `a = −144·x − 24·v`; starting speed clamped to ±(12·abs(x) + 400) px/s; frame step 1–32 ms; done when `abs(x) < 1` px and `abs(v) < 20` px/s. No bounce | `tabs.js:1052-1072` |
| Interrupt | touching again mid-settle takes hold of the pages where they are | `tabs.js:942-962` |
| Touch cancelled | released with speed 0 | `tabs.js:1179` |

**Vertical position.** The incoming page always arrives at its own top, under a top bar in its normal place, however far down the old page was scrolled. At the half-way point the screen's scroll is set to the top and all pages are shifted to match, so nothing jumps; only the top bar glides in from where it had been, 520 ms `--glide` (skipped under reduced motion) (`tabs.js:974-976`, `tabs.js:1007-1018`). If the same gesture is dragged back, the old page's scroll position is restored. After the turn settles it is not remembered.

**Nothing on the incoming page animates in** on a swipe (the entrances of §2.5 are for taps only).

The comment at `tabs.js:891-898` says pages "fade and blur"; the code only fades.

### 2.2 When a swipe is refused

`tabs.js:1112-1120`: Start a Game is open; a sheet or dialog is open; the touch began on the avatar wheel, on a text input, or on a table wider than its card. With a finger, emotes and Your Deck cards do **not** block (they need a hold to be picked up), but once one is being carried the swipe is off (`tabs.js:1160`).

### 2.3 Tap on a tab

`homeClick`, `tabs.js:1311-1328`.

| Tapped | Result |
|---|---|
| Another tab | go there (§2.4) |
| Aces, while on Aces | next Aces view: Records → PvP → Solo → Puzzles → Records (§7.2) |
| You, while on You | the other You view (Profile ↔ Your Deck) |
| Flags or Play, while on it | scroll to the top (smooth; instant under reduced motion) |
| Watch, while on it | scroll to the top and fetch Watch again |
| An arrow | the tab one to the left or right |

### 2.4 What a tap shows

Two things in strict order: **the bar moves first**, on its own (§4.4), then the page (`tabs.js:150-156`, `tabs.js:533-542`). Several quick taps make one change, to the last. The sequence (`revealPage`, `tabs.js:352-456`):

1. The old page stays up, untouched, until the new one is ready. Ready means: its data has been fetched at least once (waits at most 2500 ms), its pictures are decoded (at most 500 ms), and it has been drawn for a few frames.
2. The screen goes to the top. The old page is held where it was seen.
3. The old page **vanishes at once** (no cross-fade) and the new one fades 0 → 1 over **0.26 s ease-out**. On Safari's engine (every iPhone browser) that is all; elsewhere it also comes out of a 6 px blur over the same time (`tabs.js:430-439`). **The iOS behavior is the plain fade.**
4. As the fade starts, the things on the page play their entrances from the beginning (§2.5).

"Fetched at least once" per tab: Play needs the puzzle and matches, Watch its games, Aces and You the leaderboards; Flags is always ready (`tabs.js:332-333`). If the wait runs out the page comes in with its loading text.

Under reduced motion the new page simply replaces the old and the screen goes to the top (`tabs.js:355-363`).

### 2.5 Entrances on a page opened by a tap (or on a fresh home screen)

`row-in`: from opacity 0, `translateY(0.8rem)`. `card-pop`: from opacity 0, `scale(0.6)` (`style.css:7779-7790`). All use `--spring`. `i` = index in its list.

| Element | Animation | Duration | Delay |
|---|---|---|---|
| Daily Puzzle hand cards | row-in | 0.45 s | none (all together: `--i` is never set on them, `app.js:4629-4634`) |
| Best Margins rows | row-in | 0.4 s | `min(i, 6) × 50` ms |
| Friends rows | row-in | 0.4 s | `i × 50` ms |
| Match History rows | row-in | 0.4 s | `min(i, 3) × 60` ms |
| Watch cards | row-in | 0.45 s | `i × 70` ms, counted afresh in each list |
| Aces board rows | row-in | 0.45 s | `min(i, 12) × 55 + 180` ms |
| Record cards, flag cards | card-pop | 0.45 s | `min(i, 9) × 45 + 60` ms |

Sources: `style.css:7670-7672, 7721, 7799, 7950, 8087, 6587-6590, 6778-6785`. Limited to tapped pages by `style.css:8952-8958`. None under reduced motion (`style.css:8931-8950`) or in low-frame-rate mode (§2.7).

### 2.6 Pages are kept, and drawn only when nothing moves

All five pages exist once and are kept. The two beside the current one wait just off the screen's edges, so a swipe finds them ready. Observable rules a port must keep:

- Going back to a tab shows what it last showed **at once**, then brings it up to date (`tabs.js:467-475`).
- **Nothing is redrawn while anything moves.** Data that lands during a swipe, a fade, the bar's flow (660 ms), a finger on the glass, or within 140 ms of a scroll waits until all is still, then is applied one piece at a time, about 34 ms apart (`tabs.js:164-198`).
- Redraws patch only what changed, so scroll position, typing and running animations survive (`tabs.js:773-791`).
- While pages or the bar move, every sticker's idle drift is paused, and resumes after (`style.css:7224-7236`, `tabs.js:523-528`).
- Taps on a page on its way in or out do nothing (`tabs.js:1299-1307`).

### 2.7 Low frame rate

The page measures its own frame rate at 1.5 s, 3 s, every 20 s, and 600 ms after returning to the foreground, only while idle: 24 frame gaps, median over 24 ms twice in a row = slow (`tabs.js:207-231`). While slow: no idle drift on any sticker, no entrances from §2.5 (`style.css:9617-9628`). The fades, the bar and the swipe stay. This exists for iPhones in Low Power Mode (30 fps).

### 2.8 Mouse and trackpad (iPad with a pointer)

| Input | Rule | Source |
|---|---|---|
| Mouse drag | starts after 6 px sideways with `abs(dx) ≥ 1.2 × abs(dy)`; then as a swipe. Text is not selected, the cursor is `grabbing`, and clicks within 300 ms of letting go are dropped. Also refused when it starts on an emote or a Your Deck card | `tabs.js:1183-1229`, `tabs.js:1119` |
| Two fingers on a trackpad | sideways scrolling drags the page; it is let go when the fingers lift (the scroll fades: 3 falling steps to 85 % of the peak, or 5 falling steps, or 3 steps of 2 px or less), when it reaches the one page a gesture may turn, or 100 ms after the last event. Leftover momentum is swallowed; a new push (40 % stronger + 4 px, the other way, or growing twice running) starts a new turn | `tabs.js:1230-1294` |
| One wheel click of 40 px or more | counts as a full flick | `tabs.js:1239` |
| Pinch (ctrl + wheel) | ignored | `tabs.js:1246` |

### 2.9 The same parts on Match history

Match history (D2 §6) is the same stage, pager and bar with three pages (`app.js:4371-4375`): `PvP` (`figure.2`, `c-p2`), `Tournaments` (`trophy.fill`, `c-p3`), `Solo` (`dumbbell.fill`, `c-s4`). Differences: the top bar has Back in place of Settings; the bar's accessibility name is `Show` and its arrows say `Previous list` / `Next list`; there is no strip above the bar; tapping the list already showing scrolls to the top (`app.js:4452-4503`). The list last looked at is kept for the session.

---

## 3. Data and refresh

### 3.1 What each tab fetches

`fetchTab`, `tabs.js:808-858`.

| Tab | Requests | Counts as fresh for |
|---|---|---|
| Play | together: `GET /api/puzzle?limit=N` (N = the scores already scrolled in, at least 8), `GET /api/friends`, `GET /api/history?mine=true&limit=3` | 15 s |
| Watch | together: `GET /api/spectate`, `GET /api/tournaments` (an error there counts as an empty list, `tournament.js:69-75`) | 4 s |
| Aces | `GET /api/leaderboards` | 30 s |
| You | `GET /api/leaderboards` (shared with Aces). **Only when opened by a tap**, or when the home screen opens on it: also `GET /api/flags` and `GET /api/profile?player=<my id>` (your numbers) | 30 s for the first; the others every time |
| Flags | nothing on a swipe; on a tap `GET /api/flags` (also fetched once at launch, `app.js:5748`) | – |

- `/api/flags` and `/api/profile` hang on `afterPane` (`tabs.js:551-559`), which a swipe never calls. So **You reached by a swipe shows no numbers** (MMR, streaks, level) until it has been opened by a tap once (confirmed in the running page; **Quirk**, §13). A port should load them on any arrival.
- Visiting a tab again inside its fresh time sends nothing. A visit while a fetch is running waits on that one (`tabs.js:798-811`).
- If the answer is identical to the last, nothing is redrawn.
- Right after the home screen opens, Play, Watch and Aces are fetched for the tabs not showing (`tabs.js:862-867`).
- **Errors:** a toast with the server's message, only if that tab is in front and the failure is not "offline" (`tabs.js:854-857`). What was on screen stays.
- When your friends change, Aces and You are redrawn too, as friends are marked there (`tabs.js:844-848`).

### 3.2 Keeping itself current

A 1 s tick (`tabs.js:876-889`), only with the app in front, the home screen showing and Start a Game closed:

| In front | Every | Fetches |
|---|---|---|
| Watch | 5 s | `/api/spectate` + `/api/tournaments` |
| Play | 20 s | `/api/friends` only (the puzzle and matches are not re-fetched) |
| Others | never | – |

Presence (every 5 s; 1.5 s while queued, in a tournament, or with a challenge out, `app.js:5768-5777`) drives the badges (§4.5) and the queue texts.

### 3.3 Signed out, offline, coming back

- **Signed out**: every tab works. Friends and account areas show a Sign in button (H, D1).
- **Offline** = the device has no connection, or the last request did not reach the site (`offline.js:25-27`). When that changes, the tab showing and Start a Game are redrawn at once, and on return the tab is fetched again (`offline.js:48-58`).

| Place | Offline |
|---|---|
| Play | the whole pane becomes a title `You're Offline` and one line: `Play Puzzles, Solo or Pass & Play matches!` if the offline kit is on the device, else `Open Golf with a connection once, and it can be played offline.` (`offline.js:43-46`) |
| Start a Game | §5.5 |
| Aces, nothing fetched yet | `You're offline.` in place of `Loading…` (`tabs.js:2616`) |
| Aces, Watch, with data | what was last fetched stays |
| Watch, nothing fetched yet | still says `Finding games…` (**Quirk**, §13) |
| You, nothing fetched yet | still says `Loading your records…` (**Quirk**, §13) |

- **Signing in or out** redraws and re-fetches the tab showing (`app.js:4116-4123`, `app.js:5316-5327`).

---

## 4. The navigation bar

### 4.1 Look

A green card running off the bottom of the screen: border `0.4rem` `--fw` with no bottom edge, radius `2.4rem 2.4rem 0 0`, fill `--fw3`, shadow `0.3rem 0.3rem 0 --shadow`, padding `0.4rem 0.6rem (0.2rem + --home-bar)` (`style.css:7375-7386`). Up to 560 px wide it spans the full screen; wider, it is `2.8rem` wider on each side than the strip above it (504 px, measured at 1024) (`style.css:9563-9575`). Height: 9rem + `--home-bar` (measured 90).

### 4.2 Items

Each item is an icon (34, `sw` 3.6) over an area kept for its name. Item padding `0.4rem 0 3.2rem`, icon row `4.4rem` high (`style.css:7390-7429`).

- **Widths are not equal.** Each item is as wide as its icon, and leftover room is shared equally. The current item has `3.5rem` extra on each side for the arrows; Flags has none on its left when current, Aces none on its right (`style.css:7404-7421`).
- **Current item**: icon scaled **1.2**, name shown under it (`700 1.8rem/1`, the item's `--ct`). Other items show **no name**. On Flags and Aces the name is shifted `1.75rem` to stay under the icon.
- **Lean**: each icon is rotated `(its index − current index) × 6°`: upright when current, further items lean outward, up to ±24° (`tabs.js:20-22`). Shadows still fall down-right.
- Icons drift as all stickers do.

Measured left edge and width of each item (bar 402 wide), showing how the room moves:

| Current | Flags | You | Play | Watch | Aces |
|---|---|---|---|---|---|
| Flags | 10 / 125.5 | 135.5 / 64.5 | 200.1 / 54.7 | 254.8 / 73.6 | 328.4 / 63.6 |
| You | 10 / 83.5 | 93.5 / 127.5 | 221.1 / 47.7 | 268.8 / 66.6 | 335.4 / 56.6 |
| Play | 10 / 83.5 | 93.5 / 57.5 | 151.1 / 117.7 | 268.8 / 66.6 | 335.4 / 56.6 |
| Watch | 10 / 83.5 | 93.5 / 57.5 | 151.1 / 47.7 | 198.8 / 136.6 | 335.4 / 56.6 |
| Aces | 10 / 90.5 | 100.5 / 64.5 | 165.1 / 54.7 | 219.8 / 73.6 | 293.4 / 98.6 |

### 4.3 Arrows

One pair for the whole bar: `chevron.left`, `chevron.right` (20, `sw` 4), in the current tab's colors, no drift, hit area `3.4 × 4.4rem`. Their centers sit level with the current icon, at `0.6 × the icon's unscaled width + 1.9rem` either side of its center (`tabs.js:601-616`, `style.css:7467-7479`). On Flags the left one, and on Aces the right one, is faded out and shrunk to 0.5 and cannot be pressed (`style.css:7480-7484`).

### 4.4 Motion when the tab changes

The bar takes its new layout at once and everything flows there from where it is seen to be, mid-flow included (`flowNavBar`, `tabs.js:632-710`).

| Part | Motion |
|---|---|
| Items (icon, name, badge as one) | slide 640 ms `cubic-bezier(0.4, 0, 0.1, 1)` |
| Icon size 1 ↔ 1.2 | 0.64 s, same curve (`style.css:7428`) |
| Icon lean | 0.38 s `--glide` (`style.css:9694-9697`) |
| Arrows | travel 340 ms `--glide` (they arrive well before the icons) |
| Arrow color | the old colors cross-fade away over 420 ms `ease-in-out` |
| Arrow appearing or leaving | opacity 0.25 s ease, scale 0.34 s `--glide` |
| Name in | opacity 0.45 s ease after 0.14 s; drops 0.4rem into place over 0.64 s after 0.06 s |
| Name out | opacity 0.2 s ease, lifts 0.4rem over 0.35 s |
| Pressed | icon 0.95 (current: 1.14), arrow 0.88, 0.15 s / 0.12 s |

Reduced motion: no sliding, growing or turning; only 0.2 s opacity fades (`style.css:8935-8939`, `tabs.js:680`).

In a swipe the bar changes at the half-way point, one frame after the pages swap. It does not track the finger.

### 4.5 Badges

On an icon's top corner, part of the icon (so it scales with it): height and min-width `2.2rem`, radius `1.1rem`, padding `0 0.5rem`, top `−0.95rem`, its right edge `2.9rem` right of the icon's center, fill `--c`, number `--c2` `700 1.3rem/1` (`style.css:7497-7520`). Hidden at zero.

| On | Count | Accessibility label | Source |
|---|---|---|---|
| Play, right corner | everyone waiting: Ranked + Quick Play + Rule Draft + Puzzle Rush | `3 players in queue` / `1 player in queue` | `app.js:887-889, 946` |
| Play, **left** corner | incoming friend requests | `1 friend request` / `2 friend requests` | `tabs.js:869-872` |
| You | card designs unlocked and not yet looked at (H) | `1 new card skin` / `2 new card skins` | `tabs.js:2716-2721` |
| Watch | `spectatable_games` from presence | `1 game to watch` / `6 games to watch` | `app.js:950-951` |
| Aces | changes on all four views since last looked at (§7.6) | `1 change since you last looked` / `4 changes since you last looked` | `tabs.js:2548, 2565` |
| Flags | none | | |

When Play shows friend requests, and neither Play nor You is current, You's badge moves to You's left corner to make room (`style.css:7521-7526`).

Badge motion (`showBadge`, `ui.js:599-632`), used for every count on this screen: **appears** scale 0.2 → 1.2 (at 60 %) → 1 with opacity, 420 ms `--spring`; **number changes** scale 1 → 1.28 with −6° (at 35 %) → 1, 380 ms `--spring`; **goes** 1 → 1.12 (at 30 %) → 0.2 and opacity 0, 260 ms ease-in, keeping its old number as it goes. A badge merely redrawn with the same number does not animate. Reduced motion: no animation.

### 4.6 Accessibility

The bar is a navigation landmark named `Golf`. Items are buttons named by their label, the current one marked as the current page. Arrows: `Previous tab`, `Next tab`; at an end the arrow is disabled (`tabs.js:582-598`).

---

## 5. The Play tab

### 5.1 Order of its parts

`playPaneHtml`, `tabs.js:1477-1483`.

| # | Part | Shown when | Owner |
|---|---|---|---|
| 1 | Patch chip `Updated to 1.7: see what's new` | a newer patch than last seen | D1 §7 |
| 2 | Notifications chip `3 new notifications` | any unread; sits `1.2rem` closer to the chip above | D1 §8 (`app.js:2105-2118`, `style.css:8661-8671`) |
| 3 | Daily Puzzle: title, hand, Best Margins, Solve Daily | always (loading text `Dealing today's puzzle…`) | F |
| 4 | Tutorial button | until the Tutorial is finished | G |
| 5 | Friends box | always | H |
| 6 | Match History card | always | §5.2 |
| 7 | Credit | always | below |

**Credit**: `Designed by Spencer↗ & Alex↗`, each name a link out of the app (`https://spencersteadman.com`, `https://sleptsov.dev`) with a small `arrow.up.right` after it. `700 1.6rem/1` rounded, centered, `--accent`; names `--on-bg2` (`tabs.js:1480, 1706-1709`, `style.css:1169-1181`).

Offline, all seven are replaced (§3.3).

### 5.2 The Match History card

`matchesHtml`, `tabs.js:2069-2106`. A green (`c-fw`) box labelled `Match History`.

| State | Content |
|---|---|
| Not fetched | `Loading…` (offline: `You're offline.`) |
| None | `Finish a game and it shows up here.` |
| Matches | a row each, newest first, a `0.2rem` rule between them (45 % of `--c`) |
| More exist | `Loading more…` at the foot |

Starts with 3; the next **6** are fetched when the foot of the card is within 240 px of the screen (`GET /api/history?mine=true&limit=6&offset=<next_offset>`), until `next_offset` is null. A failure is silent and tried again the next time the foot comes into view (`tabs.js:2112-2142`). A refresh keeps what was loaded if the newest three are unchanged (`tabs.js:822-826`).

**A row**, three columns: kind, players, when.

1. **Kind** (3.2rem wide). First match wins (`tabs.js:65-73`):

| Match | Symbol | Name |
|---|---|---|
| `tournament` | `trophy.fill` | `Tournament` |
| `rated` | `sparkles` | `Ranked` |
| `rule_draft` | `rectangle.stack.fill` | `Rule Draft` |
| `quick` | `bolt.fill` | `Quick Play` |
| `local` | `person.2.fill` | `Pass & Play` |
| `solo` | (streak, below) | `Solo` |
| otherwise | `figure.2` | `With friends` |

   Symbol at 21. Its color says how you did: won → fill `--p3`, outline paper; lost → fill `--sad`, outline paper; neither → the box's own green (`style.css:7969-7986`). Read out as, for example, `Ranked, you won`.

   A **Solo** match shows instead a flame (24) over the longest win streak of that session (`2.2rem` number): lit (`--flame`) at 1 or more, gray at 55 % opacity at 0. It is the highest `streak` saved in its games, or for older matches the longest run of games won (`tabs.js:78-85`, `style.css:7987-8007`). Read out as `Solo, best streak 4, you won`.

2. **Players**, one line each, in seat order: avatar (20; `person.fill` at 18 if none is known), star before your own name or two figures before a friend's, name `700 1.7rem/1.2` cut with an ellipsis, and for a Ranked series what it did to their MMR: `+12 MMR` in `--fw` or `−9 MMR` in `--p2`, `1.3rem`, 80 % opacity, nothing at zero (`tabs.js:2108-2111`). The winner has a `trophy.fill` (20) in place of the avatar: yellow with a paper outline if it is you, otherwise in the avatars' green. Golfbot is always called `Golfbot`.

   "Winner" (`matchLeader`, `tabs.js:92-105`): the saved winner, else whoever leads: most games won, then fewest points; by fewest points alone when the series has a set length and is played for points; nobody if tied.

3. **When**: `just now` (under a minute), `5m ago`, `3h ago`, `2d ago` since its last game ended (`tabs.js:107-114`). `700 1.3rem/1.2`, `--fw`.

Tapping a row (pressed: scale 0.98) opens **the match sheet**: the table's name as title, the match's details and full score table (D2 §6), and a button `All match history` (`clock.arrow.circlepath`) to Match history (`tabs.js:2145-2154`).

The endpoint also returns `mmr` per seat (`server.py:3320-3324`); the client no longer shows it.

### 5.3 Start a Game, closed

A yellow (`c-p3`) button pinned above the bar, visible however far the page is scrolled: `figure.golf` (30), `Start a Game`, `figure.golf` mirrored. `min-height 6.4rem`, `2.2rem` text, shadow `0.3rem` (`tabs.js:2180`, `style.css:7596-7604`).

- **Line under the name**, only while you are in a queue (`tabs.js:2191`, `app.js:861-885`): `Ranked · In queue… tap to leave`, `Quick Play · In queue… tap to leave`, `Rule Draft · In queue… tap to leave`, or `<name> · Match found!` when an offer waits for you (with Auto-accept on it goes on saying In queue, `app.js:1317-1319`). For Puzzle Rush it is `In queue… tap to leave` with no name. Tapping the button only opens the list; leaving is done there or on the pill.
- **Right corner**, side by side (`tabs.js:2185-2189`, `style.css:7622-7640`): a green `play.fill` (30) if you have a table to go back to (label `You have a table to resume`), then the count of everyone queued (label `3 players in queue`). Badge size here: `2.8rem`, `700 1.6rem` (`style.css:1274-1289`).
- **Blur band**: from half-way down this button to just under the bar's top edge, across the full screen width, the page scrolling behind is blurred 0.8rem, fading in from nothing over its first 55 % (`style.css:9576-9600`).

Arriving on Play, the button rises `1rem` with opacity over 420 ms `--glide`; leaving, it sinks `0.8rem` and fades over 170 ms ease-in. The blur band fades with it. Reduced motion: at once (`tabs.js:719-760`).

### 5.4 Start a Game, open

Tapping it lifts the list of ways to play above it. The button turns into `Close`, no icons, saturation 0.3 and opacity 0.75 (`style.css:7609-7611`).

- **Scrim**: over the page and top bar, under the dock: `--ink` at 35 %, 2 px blur. Fades in over 220 ms; disappears at once (`tabs.js:2221-2225`, `style.css:7612-7618`).
- **The list**: `1rem` gaps. If it does not fit, it scrolls by itself between the top of the screen (safe area + 1.2rem) and the button, starting at its top; the button and bar stay put (`style.css:7560-7595`). With all rows shown it needs 626 px (measured), so it scrolls on a 568 or 768 pt tall screen and not at 874.
- **Motion**: the button pops 0.94 → 1.03 → 1 in 320 ms ease-out, both ways. Opening: each row from `2.4rem` lower, scale 0.86, opacity 0, over 420 ms `cubic-bezier(0.22, 1.35, 0.36, 1)`, **the bottom row first**, 45 ms apart. `snap` haptic. Closing: the rows are simply gone (`tabs.js:2232-2239`). Reduced motion: none.
- **Closes** on `Close`, a tap on the scrim, a tab change, or going anywhere else. Not on Escape. Joining or leaving a queue leaves it **open**, with the row's line changing in place.
- While open: no swiping between tabs, and the Play and Watch refreshes of §3.2 stop.

Rows, top to bottom (`tabs.js:2155-2182`). Each has its symbol (30) on the left and mirrored on the right.

| Row | Line under it | Symbol | Color | Corner badge (accessibility label) | Shown |
|---|---|---|---|---|---|
| `Resume your table` | `Pick up where you left off` | `play.fill` | `c-fw` | – | you have a table |
| `Play with Friends` | `or Pass & Play` | `figure.2` | `c-p1` | open tables (`2 open tables`) | online |
| `Pass & Play` | – | `person.2.fill` | `c-p1` | – | offline, in its place |
| `Play Ranked` | `Play a series, gain MMR!` | `sparkles` | `c-p3` | waiting (`2 players in the Ranked queue`) | always |
| `Quick Play` | `Nothing at stake!` | `bolt.fill` | `c-s4` | waiting (`1 player waiting for Quick Play`) | always |
| `Play Solo` | – | `dumbbell.fill` | `c-p2` | – | always |
| `Play Puzzles` | – | `puzzlepiece.fill` | `c-p4` | – | always |
| `Rule Draft` | `Draft your rules, then play` | `rectangle.stack.fill` | `c-s5` | waiting (`1 player waiting for Rule Draft`) + pill | see below |
| `Puzzle Rush` | `1 min to race others in puzzles` | `flag.pattern.checkered` | `c-s5` | waiting (`2 players waiting to race`) + pill | until its week is over |
| `Debug Table` | `You and seven bots` | `ladybug.fill` | `c-fw` | – | debug servers only |

While you are in a row's queue its line reads `In queue… tap to leave`, or `Match found!`.

**What a tap does**

| Row | Action |
|---|---|
| Resume | back to the table (D2 §4) |
| Play with Friends | the lobbies page (D2 §3) |
| Pass & Play | D1 §14 |
| Ranked, Quick Play | in that queue: leaves it (shown at once, then `POST /api/queue/leave`). With an offer: shows the offer. Otherwise `POST /api/queue/join` `{username, avatar, mode: "ranked" or "quick"}`, leaving any other queue (`app.js:5166-5185`, `app.js:1265-1277`; D1 §5) |
| Solo | `POST /api/solo` (D1 §12) |
| Puzzles | `POST /api/rule-puzzle` (F) |
| Rule Draft | as Ranked with mode `draft`; before it opens, its intro sheet with the time to go; after, toast `Rule Draft has ended.`; the first time, its intro sheet (G) |
| Puzzle Rush | in its queue: leaves it. Not open yet: its intro sheet. Over: toast `Puzzle Rush has ended.` First time: its intro sheet. Else joins (F) (`tabs.js:1367-1383`) |
| Debug Table | `POST /api/debug/bot-table` |

**Limited-time pill**: a red (`c-p2`) pill over the row's left corner: left `1.2rem`, top `−1rem`, tilted −4°, white `1.15rem` text, paper border `0.3rem`, tabular digits (`style.css:8533-8548, 11545-11567`). It says `3 days left` / `1 day left`; before release a small lock and a countdown, `05:42:10`, then `41:07` in the last hour. Updated once a second; before release everything in the row but the pill is at 50 % opacity; when the time is over the row is removed on the spot (`tabs.js:1832-1852, 1879-1898`, `style.css:11575-11577`).

When they are out: the presence answer's `race_window` and `draft_window`: `{open, opens_in, closes_in, days}` in seconds, plus `released` for Rule Draft (`puzzle_race.py:30-38`, `rule_draft.py:40-49`). Puzzle Rush: 14 to 21 December 2026, midnight Eastern (`puzzle_race.py:24-27`). Rule Draft is **not released**: ordinary servers send `released: false` and the row never shows; debug servers always have both (`rule_draft.py:21`). Until told, the client assumes Puzzle Rush is open and Rule Draft is not.

### 5.5 Start a Game offline

`tabs.js:2162-2177`. Rows that need the site (Ranked, Quick Play, Rule Draft, Puzzle Rush, Debug Table) are drawn at 50 % opacity, pills and badges excepted. Solo, Puzzles and Pass & Play are at full strength if the offline kit is on the device, else dimmed too. **Dimmed rows are not disabled**: a tap tries, fails, and toasts `You're offline.` or `Can't reach Golf. Check your connection.` (`offline.js:34-39`), or for a game dealt here without the kit, `Offline play isn't set up on this device yet. Open Golf with a connection first.` (`offline.js:22`; J).

---

## 6. The Watch tab

Games in play that anyone can watch, and tournaments under way. The tab lists and opens them; watching itself is A8 (server) and C1 (the table).

### 6.1 Sections

`watchPaneHtml`, `tabs.js:2243-2270`. Each is a tab title, its line, and its cards `2.4rem` apart (`style.css:8075-8080`). Your own games are left out; a tournament's matches are only in its card, never in the lists.

| Title | Line under it | Holds | When empty |
|---|---|---|---|
| `Tournaments` | `Golf tournaments being played right now!` | tournaments with status `live` | the whole section is absent |
| `Ranked PvP` | `Watch golfers battle it out for MMR!` | not solo, `rated` | `No Ranked games right now.` |
| `Casual PvP` | `Quick Play and friendly tables, nothing at stake!` | not solo, not `rated` | `No casual games between players right now.` |
| `Solo Games` | `Play until they leave against Golfbot!` | `solo` | `Nobody is playing Golfbot right now.` |

With **neither** Ranked nor casual games, those two become one: `PvP Games`, `Watch golfers battle it out live!`, `No games between players right now.`

Before the first answer: `PvP Games`, its line, and `Finding games…` alone.

An empty note: dashed `0.3rem` border (`--fw` at 70 %), radius `1.8rem`, padding `1.4rem`, centered `700 1.5rem/1.35` in `--fw` (`style.css:8156-8164, 9136-9141`).

### 6.2 A game's card

`watchCardHtml`, `tabs.js:2293-2325`. A whole-width button: the boxed shape (§1.4) in orange (`c-s4`), shadow `0.3rem`, padding `1.8rem 1.2rem 1rem`; pressed, scale 0.97 and no shadow (`style.css:8081-8093`). Read out as `Watch Ann vs Bob`.

**Top edge, left**: `Game 2 of 5 · Best of`, `Game 2 of 5 · Total pts` (a set-length series played for points), or `Game 4` alone for an endless one.
**Top edge, right**: `Live` while the last move or deal is 90 s old or less, then `1m ago`, `3h ago`…; `Final` once over (`tabs.js:2280-2283`). It is worked out when the card is drawn, so it changes with the 5 s refresh.

**Players**, best placed first: most wins, then fewest points, then seat; in a series by points, fewest points only (`tabs.js:2303`). Points = the series' points + the score showing now. Each player, in their **seat's** color (`SEAT_COLORS`, `c-s0` to `c-s7`, repeating, `board.js:16`):

- avatar (20) in the seat color, the friend mark for a friend, name `700 1.45rem`, and under it their MMR as `1,172MMR` (`700 1.1rem`, `--s4`) if known;
- the score in sticker numerals, seat color with a paper outline: endless series, wins and points side by side (`3 wins` `41 pts`, `3.2rem`); played for points, `pts`; best-of, `wins` (`3.8rem`, unit `1.5rem`).

| Players | Layout |
|---|---|
| 2 | side by side, half each |
| 2, endless, with any points total of 4+ digits, or 6+ digits between one player's wins and points | one row each, centered, `1.2rem` apart (`tabs.js:2317-2321`, `style.css:8918-8926`) |
| 3 or more | three to a row, later rows centered (`style.css:9678-9687`) |

**Foot**: `binoculars.fill` (24) and `3 spectating now`, or `Tap to spectate!` with nobody watching; on the right the rules as an icon (24): `house.fill` House rules, `wrench.adjustable.fill` Custom rules, `checkmark.seal.text.page.fill` Vanilla (no rules on) (`tabs.js:60-63`).

**A finished series** stays for **60 s** (`server.py:5172-5184`): corner `Final`; foot `trophy.fill` and `Ann won!` or `A draw!`; the winner's avatar becomes a yellow `trophy.fill` (20) with a paper outline, everyone else is grayscale at 50 % opacity. In a draw nobody is greyed (`style.css:9711-9721`).

**Tap**: `POST /api/spectate/{id}`, then the table as a spectator (`app.js:3120-3134`). Refusals are toasted: `You're playing at this table.`, `That game has ended.` (`server.py:5212-5222`). Leaving comes back to Watch.

### 6.3 A tournament's card

`cupCardHtml`, `tabs.js:2284-2292`. The same orange card.

- Top edge: `Single Elim · 8-players`, `Double Elim · …`, `Round Robin · …`; right corner as above, from the last thing to happen in any of its matches.
- `trophy.fill` (40) in yellow with a paper outline, then the name (`700 2.4rem`, cut with an ellipsis), then one line (`700 1.5rem`): `figure.2` `2 friends entered` / `1 friend entered` if any are in it, else `figure.golf` `3 matches in play` / `1 match in play`.
- Foot: `3 spectating now` (all its matches together) or `Tap to follow!`, and the rules icon.
- Tap: the tournament's page (D2 §13); Back returns to Watch (`tournament.js:806-819`).

### 6.4 Order

The server's, as the tab is first drawn: games with a friend in them first, then by most recent move (`server.py:5139-5142`); tournaments newest created first. **A refresh never reorders cards on screen.** A new game goes in at the place the server gives it (`tabs.js:2365-2381`).

### 6.5 Refresh in place

Every 5 s (§3.2), and on tapping Watch while on it. Cards are matched by game; only what changed moves (`tabs.js:2327-2460`).

| Change | Motion |
|---|---|
| A score | the number pops 1 → 1.3 → 1, 520 ms `--spring` |
| Players change places | each slides to its new place, 560 ms `--glide` |
| Series ends | the card hops 1 → 1.035 → 1, 520 ms `--spring`; the trophy drops in after 200 ms over 700 ms `--glide` (scale 0 and −40° → 1.25 and 8° at 60 % → 1 and 0°); the others grey over 700 ms ease-out |
| New game | pops in from scale 0.92, opacity 0, 420 ms `--spring` |
| Game gone | fades to 0 at scale 0.94, 420 ms ease-in, then its space folds shut in 300 ms ease-in-out; takes no taps meanwhile |
| Corner, foot, round | replaced at once |
| A section appears or disappears, or a list empties | the whole page is patched, with no such motion (`tabs.js:2337-2339`) |

Only while Watch is the page in view; otherwise, and under reduced motion, it just takes the new state.

---

## 7. The Aces tab

Records and leaderboards. All of it comes from one request, `GET /api/leaderboards` (§9.1).

### 7.1 The strip

At the top of the page, scrolling with it: a green card (border `0.4rem` `--fw`, radius `2rem`, fill `--fw3`, shadow `0.3rem`, padding `0.4rem 0.4rem 0.7rem`), four equal buttons, each an icon (26, tilted −6°, 0°, 6°, −6°) over its name (`700 1.8rem/1.1`) (`tabs.js:2602-2606`, `style.css:8174-8203, 10691-10713`).

| View | Label | Symbol | Address |
|---|---|---|---|
| `records` | `Records` | `crown.fill` | `/aces` |
| `pvp` | `PvP` | `figure.2` | `/aces/pvp` |
| `solo` | `Solo` | `dumbbell.fill` | `/aces/solo` |
| `puzzles` | `Puzzles` | `puzzlepiece.fill` | `/aces/puzzles` |

The current one is in red (`c-p2`), icon and name; the rest green. A small `chevron.up` (15, `sw` 4.2) in red straddles the strip's lower edge under the current one. Badge on each button's corner: §7.6. Pressed: scale 0.96; under a pointer, the others lift to 1.06.

Measured: 370 × 75.8 at 402 wide.

### 7.2 Changing view

By the strip, or by tapping Aces on the bar again (next in the order above, and round). **Never by a swipe**: a swipe from any view goes to Watch (`tabs.js:899-904`).

The strip stays put; the arrow slides across in 420 ms `--glide`; the old content goes at once, the screen jumps to the top, and the new content comes in `2.4rem` from the side it lies on, with opacity, 360 ms `--glide` (`tabs.js:2626-2672`). Reduced motion: at once.

### 7.3 Titles

| View | Title | Line |
|---|---|---|
| Records | `All Time Records` | `Check out what the Aces have achieved!` |
| PvP | `PvP Rankings` | `Split 2 · ends in 10 days`; with a day or less left, `Split 2 · ends tonight` (`tabs.js:2621-2624`). With no split told: `Ranked by MMR from Ranked series` |
| Solo | `Solo Streaks` | `All time best win streaks against GolfBot` (capital B as written) |
| Puzzles | `Puzzle Levels` | `The highest levels from Play Puzzles` |

Days left = the time to `split.ends_at`, rounded up. Not fetched yet: strip, title, `Loading…` (offline: `You're offline.`).

### 7.4 The boards (PvP, Solo, Puzzles)

`leaderboardBody`, `app.js:4736-4831`. A list of cards, one per player, in the server's order, no limit and no paging.

**A row**: place · avatar and name, with one or two small lines under · the big number · `chevron.right` (16) if it opens.

| | PvP | Solo | Puzzles |
|---|---|---|---|
| Under the name | `Series 19W–6L–1D` then `Games 61W–25L–2D` (`Games —` if unknown) | `40W–12L–3D` | `31 puzzles` (`1 puzzle`) then `Best move 64%` (`–` if unknown) |
| Big number | MMR, with `MMR` overlapping its foot | `flame.fill` and the best streak, in flame orange for everyone | `level` over the level, tilted −3° |
| Under the big number | – | `now: 🔥 3`, the run they are on: a small `flame.fill` (13), lit only if above 0 **and** not after a draw, else gray (`app.js:4796-4799`) | – |

W, L, D use an en dash between them, in the order wins, losses, draws. The MMR, streak and level are printed without a thousands separator; the W/L/D counts with one.

| Row | Color | Place | Number size |
|---|---|---|---|
| First | yellow (`c-p3`), always, even when it is you | `trophy.fill` (30), yellow with a paper outline | `3.8rem`, flame 30 |
| You, below first | **blue** (`c-p1`) | number | `2.9rem`, flame 26 |
| Everyone else | green (`c-fw`) | number `3rem`, the row's color, paper outline | `2.9rem`, flame 26 |

Avatar 16 (`person.fill` with none). Star before your name, two figures before a friend's. Long names are cut with an ellipsis. Sizes: `style.css:6497-6511, 6605-6690`; level badge `style.css:11214-11236`.

**Tap**: only rows of signed-in players (ids starting `account:`, or `demo:` on a debug server) are buttons; they open the profile page (H), whose Back comes back here. All guests share **one** `Guest` row on each board, which opens nothing and is never marked as you, even for a guest (`progression.py:600-625`, `server.py:3417-3426`).

Read out as, for example, `2. Birdie, 1172 MMR, series 12–9–0, games 44–37–1, up 1 place`; Solo `1. Ann, best streak 9, currently 3, 40–12–3`; Puzzles `1. Ann, puzzle level 4, 31 puzzles, best move 64%`. Then `, new on the board`, `, up 2 places`, `, down 1 place` (`app.js:4771-4774, 4804-4810`).

**Empty board**: a green card with a 52 pt symbol, two lines, and a note under the card:

| | PvP | Solo | Puzzles |
|---|---|---|---|
| Symbol | `trophy.fill` | `flame.fill` | `puzzlepiece.fill` |
| Line 1 | `No rated results yet.` | `No solo streaks yet.` | `No puzzle levels yet.` |
| Line 2 | `Finish a Ranked series to get on the board.` | `Win games in a row against Golfbot to get on the board.` | `Play Puzzles and find the best moves to level up and get on the board.` |
| Note | `Ranked by MMR, the rating from Ranked series` | `Ranked by best solo streak against Golfbot · All time` | `Ranked by Rule Puzzle level · All time` |

The note is shown **only** when the board is empty.

### 7.5 Records

`recordCards`, `app.js:4848-4922`. Twenty-two cards in a fixed order, in two columns `1.6rem` apart, cards `2.2rem` apart down each. They alternate left, right by number, and each card is only as tall as its content, so the columns do not line up. (The balancing that other card grids get stops at 16 cards, so it never applies here: `tabs.js:3362-3376`.)

**A card** (its own color class; `style.css:6778-6841, 8400-8408, 10305-10336`): padding `1.6rem`, centered; symbol (40) hanging over the top-left corner, −10° on top of its own −6° tilt; title `700 1.9rem/1.15`; the number in `4.4rem` stickers with its unit at `1.8rem` (below it if it does not fit beside); the holder's avatar (22) and name `1.5rem`; then a line saying what they did, `1.35rem`. If a player holds it, the card is a button to their profile (pressed: 0.97).

**Your own best** (`record-pr`): a smaller box `0.8rem` under the card, same color, softer border: your number (`3.2rem`) over a caption (`1.25rem`). If the record is yours: `★ You hold this record` and no number. If you equal it without holding it: `Ties the record`. No box if you have none.

In "what they did", `{date}` is `5 mins ago`, `3 hours ago` within a day, else `Dec 4, 2026` (`ui.js:8-15`), with ` · ` before it, left out if unknown.

| # | Title | Symbol, color | Unit | What they did | Nobody yet | Your caption |
|---|---|---|---|---|---|---|
| 0 | `Highest MMR` | `crown.fill` `c-p3` | `MMR` | ` · {date}` | `No Ranked series finished yet. MMR started with patch 1.4.0.` | `Your highest` |
| 1 | `Best PvP win streak` | `flame.fill` `c-s4` | `win(s)` | `won 5 1v1 games in a row against other players · {date}` | `No 1v1 games won against another player yet.` | `Your best streak` |
| 2 | `Biggest comeback` | `arrow.up.right` `c-p2` | `pts` | `was 40 pts behind Bob and won 12–30 · {date}` (several opponents: `3 players`) | `No comebacks yet. The winner has to have been behind at some point.` | `Your biggest` |
| 3 | `Most games today` | `clock.arrow.circlepath` `c-s7` | `game(s)` | `has finished the most games since midnight` | `No games finished today yet.` | `Yours today` |
| 4 | `Most common rule` | `star.fill` `c-p1` | `time(s)` | **`{rule}`** ` has come into play 120 times, the most of any rule`; small note `Leaves out Poisoned Card, which comes into play every game it's on.` | `No rules have come into play yet.` | `Yours: {rule}` |
| 5 | `Least common rule` | `wand.and.stars` `c-p4` | – (a percent) | **`{rule}`** ` came into play in 3 of 250 games it was on` | `Not enough games with rules yet.` | `Yours: {rule}` |
| 6 | `Comeback rule` | `bolt.fill` `c-s5` | `win(s)` | **`{rule}`** ` was in play for the winner in the most comeback wins`; note `Leaves out Poisoned Card.` | `No comeback wins with a rule yet.` | `Yours: {rule}` |
| 7 | `Most rules in play on one hand` | `sparkles` `c-s6` | `rule(s)` | `had 5 in play in one game: A, B, C, D, E · {date}` | `No games with rules in play yet.` | `Your most` |
| 8 | `Biggest yapper` | `text.bubble.fill` `c-p2` | `emote(s)` | `has sent the most emotes at the table` | `No emotes counted yet. Counting started with this update.` | `Yours` |
| 9 | `Longest 1v1 game` | `clock.arrow.circlepath` `c-s7` | `turn(s)` | `finished 12 to 30 after 64 turns · {date}`; after a draw (no holder line) **`Ann vs Bob`** in front | `No 1v1 games between players yet.` | `Your longest` |
| 10 | `Bogey monster` | `tortoise.fill` `c-p1` | `pts` | `finished a game on 90 pts, the most ever (scores: 90, 12) · {date}` | `No games finished yet.` | `Your highest` |
| 11 | `Lowest score` | `bird.fill` `c-s5` | `pts` | `finished a game on -20 pts, the fewest ever (scores: -20, 12) · {date}` | `No games finished yet.` | `Your lowest` |
| 12 | `It's a party` | `person.3.fill` `c-s4` | `signed in` | **`Ann, Bob, Cy`** ` all played in one game` + ` of 4` if there were more seats ` · {date}` | `No game with two signed-in players yet.` | `Your biggest` |
| 13 | `Most hours played` | `hourglass` `c-s2` | `hrs`/`hr`, or `mins`/`min` under an hour | `has spent 12.5 hrs in games` | `No games played yet.` | `Yours` |
| 14 | `CPU vs. all players` | `cpu.fill` `c-s6` | `pts` | `is ahead of` / `is behind` / `is level with` + ` everyone put together: 900 pts to the players' 1,100 over 60 games of solo play (lowest wins)` | `No solo games against Golfbot yet.` | `You're ahead of Golfbot` / `You're behind Golfbot` / `You're level with Golfbot` |
| 15 | `Luck of the draw` | `dice.fill` `c-p1` | – (a percent) | `gets to go first 62% of the time (31 of 50 games)… because of course they do!` | `Nobody has played 20 games with a random first turn yet. Counting started with patch 1.4.0.` | `Yours` |
| 16 | `Spreading the gospel` | `link` `c-s7` | `player(s)` | `has brought the most people to Golf through invite links` | `Nobody has signed up through an invite link yet. Share yours from the Friends sheet!` | `Yours` |
| 17 | `Quite the spectacle` | `binoculars.fill` `c-p4` | `spectator(s)` | `finished 12 to 30 in front of the biggest crowd · {date}`; after a draw **`Ann vs Bob`** in front | `No game has had a spectator yet. Counting started with patch 1.4.0.` | `Your biggest crowd` |
| 18 | `Newest recruit` | `leaf.fill` `c-s5` | `day ago`/`days ago` (number `Today` on the day, `New` if unknown) | `is the newest Golf account · joined {date}` | `No accounts yet.` | `You joined` |
| 19 | `David vs. Goliath` | `arrow.up.right.circle.fill` `c-p2` | `pts apart` | `(980) won a series against Bob (1,240), 60 to 75: the biggest upset by rating · {date}` | `No rated series has gone to the lower-rated player yet.` | `Your biggest` |
| 20 | `Well connected` | `person.2.fill` `c-p1` | `friend(s)` | `has added the most friends` | `Nobody has added a friend yet.` | `Yours` |
| 21 | `Daily Puzzle streak` | `calendar` `c-p2` | `day(s)` | `finished the Daily Puzzle the most days in a row · {date}` | `Nobody has finished a Daily Puzzle yet.` | `Your longest` |

`unit(s)`: singular at exactly 1. Every sentence is written with a bold name in front; where the card has a holder line, that first bold name is cut off, as it is already above (`app.js:4879`). Cards 4, 5, 6 and 12 have no holder, so theirs stays, and those cards are not buttons. On cards 9 and 17 the holder is the game's **winner**, so `Ann vs Bob` is lost and the opponent is not named (**Quirk**, §13). Card 0's sentence, its holder named above, is therefore just ` · {date}` (**Quirk**, §13). Golfbot can hold card 14 only; its card opens Golfbot's profile.

Exact wording and punctuation: `app.js:4894-4919`. How each record is worked out: `records.py:590-626` (A11).

### 7.6 What has changed since you last looked

`tabs.js:2462-2601`. The device remembers, for each view, what it showed when last in front: each board's player ids in order, and each record's holder.

**Counts** (red, `c-p2`): on each strip button, and their sum on the Aces tab.

- A board: players now higher than they were, plus players new to it. Those who fell are not counted.
- Records: records whose holder is different.
- The view in front counts as seen at once: no count on it.
- A device with nothing stored starts from the boards as they are: nothing is new.

Badge place on the strip: top `−0.3rem`, its right edge `3.6rem` right of the button's center (`style.css:7528-7541`).

**Pills**, while you look at the view:

- On a board row, on the card's top-right corner, tilted 4°: `+2` green up, `−1` red down, `NEW` orange for someone new to it. White `700 1.3rem` (`1.1rem` for NEW) with a `0.25rem` paper border (`style.css:6692-6716`). The minus is a true minus sign. They stay as long as the view stays in front, and are gone the next time.
- On a record with a new holder: `NEW`, orange, tilted 8°, at the top-right corner, `1.3rem` (`style.css:8533-8548, 6717-6722`). It shrinks away (to 0.4, 260 ms ease-in) once it has been **on screen for 5 s** with Records in front; scrolled out of sight it waits. Checked twice a second (`tabs.js:2515-2539`).

Kept as `golf-aces-seen`: `{"records": {"highest_mmr": "account:…", …}, "pvp": ["account:…", …], "solo": […], "puzzles": […]}`.

---

## 8. The You and Flags tabs: what the shell adds

Their content is H's (Flags, Your Deck, profile numbers, personal records) and D1's (avatar wheel, name, emote bar). Only their frames are here.

**You** has a strip like Aces' with two halves: `Profile` (`person.crop.circle.fill`) and `Your Deck` (`rectangle.stack.fill`), icons tilted −6° and 6°, the current one blue (`c-p1`), its arrow blue. `Your Deck` carries the same new-designs badge as the tab. Changing view slides the arrow 420 ms `--glide` and fades the new view in from `0.8rem` below, 300 ms `--glide`; the screen does not scroll (`tabs.js:2674-2684, 2746-2773`). A card picked up in Your Deck is put down.

Profile view, in order (`tabs.js:3047-3066`): avatar wheel; `Your Display Name` field; account button (signed in: `@name` over `Your account`, or `Choose your unique name` over `Your games are kept under it`; signed out: `Sign in` over `Keep your stats and add friends`); emote bar editor; your numbers; `Personal Records`; `Your Stats`.

**Flags**, in order (`tabs.js:3470-3472`): title `Your Flags`, line `Complete flags to unlock new items... and bragging rights!`; the flag cards; the note `A flag that names a rule only counts games with that rule active.`

---

## 9. Server contract used here

The full index is A2. These are the shapes this screen reads.

### 9.1 `GET /api/leaderboards`

`server.py:3379-3426`, `progression.py:652-676`.

| Field | Type | Notes |
|---|---|---|
| `pvp[]` | `id, label, avatar, mmr, rd, provisional, wins, draws, losses, win_rate, game_rating, games{wins, draws, losses}` | Ranked players of this split, highest MMR first. `wins`… count series, `games` the games in them |
| `solo[]` | `id, label, avatar, best_streak, current_streak, draws_in_row, best_at, wins, draws, losses, win_rate` | all time, best streak first |
| `puzzles[]` | `id, label, avatar, level, points, puzzles, best_score, top3_score, at` | most points first; `best_score` a percent or null |
| `split` | `number` Int, `starts_at`, `ends_at` unix seconds | two weeks, turning at midnight Eastern between Sunday and Monday (`splits.py`) |
| `records` | one object or null per record, plus `always_in_play[]` of rule names | keys `highest_mmr, pvp_streak, comeback, games_today, most_modifier, least_modifier, comeback_modifier, modifiers_in_game, yapper, longest_pvp, bogey, lowest, party, most_time, ai_vs_players, luck, gospel, spectacle, recruit, upset, connected, daily_streak`; each with `id`, `label`, `at`, `avatar` where it has a holder (`records.py:600-626`) |
| `personal` | your own bests: `id` and the same keys, with `vs_cpu` for `ai_vs_players` | `records.py:575-597` |
| `patch` | String | |

A guest row has `id: "guests"`, `label: "Guest"`, `guests: n`.

### 9.2 `GET /api/spectate`

An array (`server.py:5131-5156`), each the public room (A4) with: `round` Int; `scores` `[Int]` or null between games; `wins`, `points` `[Int]` per seat; `finished` Bool; `champion` seat or null; `ended_at`, `started_at`, `active_at`, `moved_at` unix seconds or null; `watchers` Int; `mmr` `[Int or null]`; `friends` `[Bool]`; `streak` `{current, draws}` or null; `turns` Int; `mine` Bool. From the public room the cards use `id, names, avatars, best_of, series_mode, solo, rated, rules, house_rules, tournament`.

Listed: games in play, tables between two games of a series, and series finished under 60 s ago; never puzzles or the Tutorial while it is played.

### 9.3 `GET /api/tournaments`

An array (`server.py:5572-5606`): `id, name, status` (`open` or `live`), `format` (`single`, `double`, `round_robin`), `format_name, ranked, entrants, host, champion, live` (matches in play), `settings` (with `rules`, `house_rules`), `started_at, active_at, created_at, watchers, mine, friends` (how many of yours are in it).

### 9.4 Presence fields used

From `POST /api/presence` (A7, D1 §5): `queue_size, quick_queue_size, draft_queue_size, race_waiting, available_lobbies, spectatable_games, queue, race, race_window, draft_window, notifications_unread` (`server.py:4044-4075`). Joining or leaving a queue answers with the four counts too, so badges move at once (`app.js:892-906`).

---

## 10. Storage, timers, haptics

### 10.1 On the device

| Key | Holds | Owner |
|---|---|---|
| `golf-aces-seen` | §7.6 | here |
| `golf-deck-seen` | ids of card designs already looked at, an array | H |
| `golf-flags` | the last `/api/flags` answer, so Flags draws at once | H |
| `golf-record-holders` | who held each record, to announce changes | H |

Nothing else of this screen is stored: not the tab, the Aces or You view, or any fetched data.

### 10.2 Timers

| What | Every / after | Source |
|---|---|---|
| Refresh check | 1 s (Watch 5 s, Play 20 s) | `tabs.js:877-889` |
| Limited-time pills | 1 s | `tabs.js:1852, 1898` |
| Record NEW pills | 0.5 s, gone after 5 s seen | `tabs.js:2519, 2539` |
| Frame rate | §2.7 | `tabs.js:228-231` |
| Waiting work | looked at every 60 ms, 34 ms between pieces | `tabs.js:175-198` |

### 10.3 Haptics

`snap` when a swipe passes half-way, either way (`tabs.js:1096`), and when Start a Game opens (`tabs.js:2239`). Every button press has the ordinary tap tick (E §2). Nothing on changing tab by a tap beyond that, nor on Aces' and You's strips.

---

## 11. Porting notes

1. **Use the web's swipe numbers, not a stock paging view.** The differences a player feels: the tab changes at half-way *during* the drag, with a haptic, and can change back; 30 % or a 0.25 px/ms flick turns it; pages fade by distance; a critically damped spring with no bounce; 56 px of give at the ends; one page a gesture.
2. **A tap fades, a swipe slides.** Never slide several pages across for a far tap.
3. **The bar is laid out, not evenly spaced.** Icon centers shift as the current tab changes (§4.2). Copy the rule, and check against the measured table.
4. **The top bar scrolls with the page; the dock does not.** The top bar is one element common to all tabs, so in a swipe it stays while pages move under it.
5. **Each arrival is at the top.** Tabs do not remember their scroll position.
6. **Thresholds in px are CSS px**, the same as points, and do not scale with `--u`. The 32 px page gap is also px.
7. `:has()`, `backdrop-filter`, masks and `content-visibility` here are only means. What must be seen: the fading blur band above the bar (§5.3), the scrolling list inside a short screen (§5.4), badges changing corner (§4.5).
8. **Blur on reveal is not part of the iPhone look** (§2.4).
9. The dead space under the last item (11 or 20rem) must grow with the safe area, by `--home-bar`, not by the whole inset.
10. Ages (`5m ago`, `Live`) and countdowns are worked out from the device's clock against server times. Windows (`opens_in`, `closes_in`) are relative seconds and are counted down on a monotonic clock.
11. The low-frame-rate mode maps to Low Power Mode: pause idle drift and entrances, keep the rest.
12. Pages are kept alive off screen. A port may build them lazily, but a swipe must never show an unfilled page that was already fetched.

---

## 12. Changes since 1.4.0 (`2b39bc0` → `4b87c8f`)

The patch given is the first version number set at or after the commit that shipped (1.6.1 was renamed 1.7.0 before release, `4fb6b71`).

### Added

- Five-tab home screen on one page, with swipe paging, fade on tap, kept and prefetched pages (§1, §2, §3): 1.5.0, `7d97e0a`
- Bottom navigation bar with flowing icons, leaning icons and a pair of arrows (§4): 1.5.0, `7d97e0a`; shared with Match history (§2.9): 1.5.0, `5d84b16`
- Mouse dragging and trackpad swiping between tabs (§2.8): 1.5.0, `7d97e0a`
- Low-frame-rate mode (§2.7) and the home screen's reduced-motion behavior: 1.5.0, `7d97e0a`
- Arched sticker titles and labelled boxes (§1.4): 1.5.0, `7d97e0a`
- Start a Game: one button above the bar opening the ways to play, with a scrim (§5.3, §5.4): 1.5.0, `7d97e0a`; the resume mark on its corner: 1.5.0, `5d84b16`
- Play tab, with a Match History card that loads more as it is scrolled, what a Ranked series did to each MMR, and the match sheet (§5.1, §5.2): 1.5.0, `7d97e0a`
- Watch tab: cards with live scores, refresh every 5 s, finished series kept a minute, tournament cards (§6): 1.5.0, `7d97e0a`
- Watch: friends' games first, then the latest move; refreshes never reorder; players sorted best first and sliding (§6.2, §6.4): 1.5.0, `8a4e759`
- You's strip, Profile and Your Deck (§8); Aces' strip moved into the page, its views changing in place, and tapping Aces again cycling them (§7.1, §7.2); avatars on the boards: 1.5.0, `5d84b16`
- Friends entered, on a tournament's Watch card (§6.3): 1.5.1, `616e468`
- Your own best under **every** record (§7.5): 1.5.2, `52fc309`
- Record `Well connected` (§7.5): 1.5.2, `69d5f46`
- Watch corner says `Live`, or how long since the last move, not since the start (§6.2): 1.5.2, `1c3aedc`
- Watch: a row each for two players with long scores (§6.2): 1.5.2, `6c379ed`
- PvP board says which split is on and when it ends (§7.3); the leader's row opens their profile: 1.5.2, `841b1e5`
- Quick Play in Start a Game (§5.4): 1.5.3, `037b0b2`
- Watch split into Ranked PvP and Casual PvP (§6.1): 1.5.4, `5583d5d`
- New-card-design badge on You and Your Deck (§4.5): 1.6.0, `4e9c651`
- Aces: Puzzles board; leaders as rows with big numbers (§7.4): 1.6.0, `3ff4d08`
- Aces: counts and pills for what changed since last looked at; the streak on now (§7.4, §7.6): 1.6.0, `7f05221`
- Puzzle Rush in Start a Game as a limited-time mode with a countdown pill (§5.4): 1.6.0, `6248e92`, `49fb3d2`; its queue in the counts: `b9f7f89`
- Everything the home screen shows offline, and Start a Game's dimmed rows (§3.3, §5.5): 1.6.0, `a7847e2`
- Record `Daily Puzzle streak` (§7.5); challenge rows elsewhere (H): 1.6.0, `619ddbe`
- Match History: an icon for each way to play, colored by how you did, and the trophy on whoever is ahead (§5.2): 1.6.0, `331a4c9`
- A record's NEW pill goes after it has been seen for 5 s (§7.6): 1.6.0, `5d2d1a9`
- Rule Draft in Start a Game, on debug servers only (§5.4): 1.7.0, `af9c190`; intro sheets before limited-time modes (G): 1.7.0, `79d1087`
- Badges pop in, bump and shrink out, and drop at once on leaving a queue (§4.5): 1.7.0, `ac63522`
- Notifications chip on Play (§5.1); a Solo session's longest streak in Match History (§5.2): 1.7.0, `57d3aaa`

### Changed

- Spectate is now Watch: `/spectate` opens it, and games are cards in lists rather than rows (§6): 1.5.0, `7d97e0a`
- Leaderboard is now Aces: `/leaderboard` opens it; Records first instead of PVP; `AI vs. all players` is `CPU vs. all players` (§7): 1.5.0, `7d97e0a`
- A record names its holder with their avatar on a line of its own, and the card opens their profile (§7.5): 1.5.0, `76cd22d`
- Wins, losses, draws now in that order everywhere (was wins, draws, losses): 1.5.1, `616e468`; with letters, `12W–4L–1D` (§7.4): 1.6.0, `a43ef31`
- `Ranked` is `Play Ranked`, and the debug servers' `Debug: 8-bot table` is `Debug Table` (§5.4): 1.5.0, `7d97e0a`
- Play Solo and Play Puzzles have no line under them; Quick Play's is `Nothing at stake!` (§5.4): 1.6.0, `dad54ce`
- Aces' order is Records, PvP, Solo, Puzzles (was Records, Solo, PvP) (§7.1): 1.6.0, `3ff4d08`
- `MMR` drawn over the foot of its rating (§7.4): 1.6.0, `870a270`
- Your own row on a board is blue (the leader's stays yellow) (§7.4): 1.7.0, `a7a9344`

### Removed

- The old home menu and its buttons `Leaderboard`, `Spectate`, `Rules`, and the debug card gallery button; How to Play and the gallery are in Settings (D1): 1.5.0, `7d97e0a`
- The controller button hints on those buttons (E §5): 1.5.0, `7d97e0a`
- The Leaderboard page's `Advanced stats` tab: its numbers are on You and on profiles (H): 1.5.0, `7d97e0a`
- The leader's large card with tiles, and the `?` on an unsettled rating, on the boards (§7.4): 1.6.0, `3ff4d08`
- The `Ranked by …` note under a board that has rows (§7.4): 1.5.0, `76cd22d`; each row's win rate: 1.5.1, `616e468`
- Refresh button on Watch; tapping Watch again does it (§2.3): 1.5.0, `76cd22d`
- A Solo player's win-streak flame on the list of games to watch: 1.5.0, `7d97e0a` (the server still sends `streak`)

---

## 13. Open items

**Quirks** (looks accidental; decide whether to copy)

1. **Aces can show the word `undefined` for about 0.6 s.** Look at Aces, swipe to Watch, wait, then tap Aces: the strip has nothing lit, and under it stand `undefined` and `No rated results yet.` until the page is redrawn. The kept page is redrawn without its view (`tabs.js:509-518` splits a key that no longer carries one, `tabs.js:239`), and a tap uses it as it is (`tabs.js:371`). Confirmed in the running page. **Do not port.**
2. You reached by a swipe has no numbers until opened by a tap (§3.1). Confirmed in the running page. **Do not port.**
3. Offline with nothing fetched, Watch says `Finding games…` and You `Loading your records…` for good (§3.3). Confirmed in the running page.
4. A failed fetch still counts as fresh: for 15 s (Play), 4 s (Watch) or 30 s (Aces), going back to the tab does not try again (`tabs.js:811-812`).
5. The Watch badge and the Watch list count differently. The badge counts live tournaments (yours too) and games in mid-play; the list also has tables between games and series just finished, and leaves out your own (`server.py:4047-4051`, `server.py:5177-5184`).
6. On `Longest 1v1 game` and `Quite the spectacle`, the card's holder is the winner and the two players' names are cut from the sentence, so nobody sees who the opponent was; only a drawn game names both (`app.js:4879, 4904, 4914`, `records.py:256-259`, `records.py:381-384`). `Highest MMR`'s detail line is only ` · {date}` with its separator still in front (§7.5), for the same reason (`app.js:4895`).
7. `1 wins` on a Watch card: `wins` is never singular (`tabs.js:2310`). `1-players` is possible on a tournament's card (`tabs.js:2287`).
8. Golfbot is spelled `GolfBot` in the Solo board's line only (`tabs.js:2611`).
9. Changing You's view fades in even under reduced motion (`tabs.js:2772`); changing Aces' does not.
10. Puzzle Rush's queue line on Start a Game has no name in front, unlike the others (§5.3).
11. Start a Game's list, when it must scroll, opens at its top, so the rows nearest the button are out of sight on a short screen.
12. The fourth icon on Aces' strip tilts −6° only because its tilt is missing from the list of three (`tabs.js:2605`, `ui.js:299-300`).
13. **A finished Tutorial is on Watch for its last minute.** While it is played a Tutorial's table is left off the list (`server.py:5123-5124`), but a finished table is listed for 60 s with no such test (`server.py:5173-5184`), and a Tutorial won or lost is `finished` after its one game (`server.py:733-734, 983-986`, `tests/test_tutorial.py:205-210`). Confirmed against an in-memory server: after the game `GET /api/spectate` returns the table to another session as `name` `Tutorial`, `tutorial` true, `solo` true, `finished` true, and `POST /api/spectate/{id}` opens it (200). The learner's own row is `mine` and is not drawn (`tabs.js:2248`); anyone else sees it among the solo games (`tabs.js:2251`). The only test looks at the list at the Tutorial's start (`tests/test_tutorial.py:131-132`). The web draws the row. **Do not port**: leave out rows with `tutorial` true, as A27.2 (quirk 6) advises; whether the server should send it at all is A27.5's question 3 for the owner.

**Dead code**

- `homeStep` (`tabs.js:769-771`), `data-home-refresh` and the Refresh arrow it turns (`tabs.js:1458-1462, 2273-2275`), `data-puzzle-board` and its sheet (`tabs.js:1411-1414, 1979-1987`): nothing on screen calls them.
- `matches[].mmr` from `/api/history?mine=true`, and `.mh-mmr` (`style.css:8042-8047`).
- The ending `. Tap a player for their full record.` on a board's note (`app.js:4749`): the note shows only when there are no rows.
- `.streak-now` inside board rows on Aces (still used on profiles), `.records` as a grid on Aces (`style.css:6771-6776, 8240-8242`).

**UNVERIFIED**

- UNVERIFIED: whether the page behind the scrim can be scrolled by a finger while Start a Game is open. Nothing in the code stops it; check on an iPhone, dragging on the dimmed area.
- UNVERIFIED: the safe-area sizes were read from the CSS, not seen on a phone with a home bar. Check the bar's height (9rem + inset − 20 pt) on one.

**Questions for the owner**

1. Should the app remember the last tab across launches? The web does not.
2. Should Rule Draft's row exist in the app before release? Ordinary servers hide it; its planned week is 21 to 28 December 2026 (`rule_draft.py:21-27`).
