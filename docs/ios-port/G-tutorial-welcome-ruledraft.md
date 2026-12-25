# Appendix G — Tutorial, welcome, limited-time-mode intro sheets, Rule Draft

Verified against commit `4b87c8f` (patch 1.7.0). New appendix: none of these features existed at `2b39bc0` (patch 1.4.0).

Scope: the Tutorial (its table, its coach, its 15 steps, the house-rule lessons after it), the newcomer's welcome screen, the sheet shown before a limited-time mode (LTM), and Rule Draft (its release window, queue, draft and games). Owned elsewhere and only pointed at here: the table itself, its cards and its motion (C1), pointer input, taps, drags and the confirm step (C2), the snapshot and the queue protocol in general (A), what's-new (D1 §7), Settings and Notifications (D1), the Daily Puzzle section that holds the Tutorial button and everything about Puzzle Rush except its intro sheet (F), flags (H), the Play tab and Start a Game list (I), connection loss (J).

Sources: `web/board.js` 1082–1271 (draft) and 4779–5405 (coach), `web/tabs.js` 1555–1770 (button, LTM sheet, welcome) and 1854–1898 (draft window), `web/style.css` 9143–9287, 11327–11576, 11949–12132, `server.py`, `rule_draft.py`, `drops.py`. Every item cites `file:line` at `4b87c8f`.

Conventions

- Strings in backticks are verbatim, including `’`/`'`, `…` (one character, U+2026) and `−` (minus, U+2212). `${…}` marks a substituted value.
- Card index 0–5 is row-major: 0 1 2 on top, 3 4 5 below; the column partner of `i` is `i ± 3`. Cards are written rank + suit (`10C`, `6S`).
- **ref**, **slot**, `me`, `g`, `legal` and **busy** are as defined at the top of C2. `slotFor([1 - me, i])` is Golfbot's card `i`.
- `1rem` = 10 design px (B §1). Numbers given in `px` in this file are real CSS pixels and do **not** scale with `--u`.
- "Reduced motion" is `reducedMotion.matches`: the system setting **or** Settings' Reduce motion (`motion.js:7-11`).
- Icon names are SF Symbols. `tilted(name, size)` is a sticker icon with a tilt, `mirror` flips it left to right, `idle: false` switches its idle drift off (B §4, B §9).

---

## 1. Availability at a glance

| Feature | Who sees it at 1.7.0 | Needs a connection | Shown how often |
|---|---|---|---|
| Tutorial | everyone, signed in or not | yes (it is a server table, §3) | the home button until `tutorial` reaches 100; always on How to Play |
| House-rule lessons | anyone who has just played the Tutorial's game out | yes | each time the Tutorial's game ends |
| Welcome | a device that has never held any Golf data, signed out, at `/`, online | yes | once (§8.1) |
| Puzzle Rush intro sheet | everyone, while the mode's button is there | yes | every time, until `raceIntroHidden` |
| Rule Draft and its intro sheet | **debug servers only**: `RELEASED = False` (`rule_draft.py:21`) | yes | every time, until `draftIntroHidden` |

Rule Draft is built in full but unreleased. A client of a normal 1.7.0 server must show **no** trace of it: the server answers `draft_window.released: false` (`rule_draft.py:44-45`) and the client then draws no button (`tabs.js:1872`, `tabs.js:2176`). Its only public mention is in the 1.7.0 patch notes, under `Coming Soon`: `Rule Draft: a limited-time mode where you draft the rules` (`patches.py:24-26`). Ship the feature behind that server answer, not behind a client flag.

---

## 2. The Tutorial: ways in

### 2.1 The button under Solve Daily

Last element of the Daily Puzzle section on the Play tab, directly after `Solve Daily`, and also there while the puzzle is still loading or unavailable offline (`tabs.js:1570`, `tabs.js:1582`). Markup: `tabs.js:1564-1567`.

| Part | Value |
|---|---|
| Color, size | `btn c-p4 solve-btn tutorial-btn`: `min-height: 6.4rem`, `font-size: 2.2rem` (`style.css:7770-7773`), otherwise a standard button (B §5) |
| Icons | `hand.tap.fill` 30 at both ends; the **left** one is mirrored, so both fingers point in at the text |
| Title | `Tutorial` |
| Sub line | not started (rounded progress is 0): `Learn the basics in a few turns`; otherwise `${n}% Completed` (`tabs.js:1563`). `.solve-btn .sub`: `1.4rem`, `margin-top: 0.4rem` (`style.css:7774-7777`) |
| Gone | when `prefs.tutorial >= 100` (`tabs.js:1561`, `tabs.js:1565`): no button, no gap |

### 2.2 On How to Play

Under the `Card points` panel, before the rules (`app.js:4966-4968`), always there: `btn c-s4`, `hand.tap.fill` 26 and the label `Play tutorial` while progress is 0, `Replay tutorial` once it is above 0 (`app.js:4956-4957`). The page itself is D2 §10's.

### 2.3 From the welcome

`Learn to Play!` (§8.4).

### 2.4 What a tap does

`tabs.js:1358-1362` closes any open sheet, then `startTutorial()` (`tabs.js:1762-1770`):

1. If a name field is on screen, its value is saved as the display name.
2. If the player is seated at another table (and not at the Tutorial's own), `abandonExisting()` leaves it first. That asks for confirmation only at a Ranked or tournament table still undecided, and at a guest's Practice table (`app.js:3400-3433`; dialog in C2 §10). Staying put cancels the start.
3. `POST /api/tutorial` (§3.1).
4. If no other table was entered meanwhile, the answered snapshot is opened as any table is (`enterRoom`, `app.js:3597-3605`): address `/lobby/${id}`, WebSocket connected, and the current patch marked as played (`app.js:3599`).

Errors are shown as a toast with the server's message.

---

## 3. The Tutorial's table (server)

### 3.1 `POST /api/tutorial`

`server.py:4810-4842`. Body: `{"username": String, "avatar": String?}` (`username` 1–32 characters, required; `avatar` optional, at most 32: `server.py:249-253`). Answer: the table snapshot (A §A4).

- From the Tutorial's own table (still seated): no new table. Wins, history, champion and results are cleared, a new `match_id` is made, `tutorial_hold` goes false, any lesson, offer and paused lesson is dropped, and a fresh game is dealt. The other sockets are told; the snapshot is answered (`server.py:4817-4828`).
- Otherwise a new table is made.

| Status | `detail` | When |
|---|---|---|
| 409 | `Leave your current table before starting the tutorial.` | still seated at another table (`server.py:4299-4304`, `server.py:4829`) |
| 409 | `Your Classic match is starting. Please wait a moment.` | a queue match is being seated (`server.py:4300-4301`) |
| 503 | `The server has too many tables.` | 200 tables or more (`server.py:4831-4832`) |

### 3.2 What the table is

`server.py:4835-4837`: name `Tutorial`; `best_of` 1; first player `host` (you); `solo` true; names `[you, "Golfbot"]`; **no rules at all** (`Rules()`), `house_rules` false; `tutorial` true. It is not Practice, not rated, has no streak (`streak` is null, `server.py:1545`) and no move clock.

- Never saved: not in Match history, stats or records (`match_history.py:131-133`). The only thing kept is flags (§3.6).
- Nobody can watch it (`server.py:5123-5124`).
- Golfbot never reacts with an emote here (`server.py:1378-1379`).
- The friends panel beside the table on wide screens is not drawn (`board.js:578-579`).
- It counts as a game against Golfbot: the player can still join queues and be invited away (`server.py:3541-3545`, `server.py:3824-3827`).
- Idle with nobody connected for 15 minutes it is put away, as any table is (`server.py:1222-1234`, `server.py:1240`).

### 3.3 The deal, the same every time

`server.py:1767-1789`.

| | Cards |
|---|---|
| Your hand (0–5) | `6S 3H AC` / `4D 5S 2H` |
| Golfbot's hand (0–5) | `QS JD 10C` / `9S 8D 7C` |
| First discard | `6D`, replaced as below |
| Go-fish pile, top first | `7H KS QD KH 6C KC 9C KD 4C AD 8H 2C`, then the other 27 cards in one fixed shuffled order |

- All twelve cards start face down. Golfbot turns its two up at the moment you turn up your second (`game.py:435-437`); the fixed random seed makes them always index 1 (`JD`) and 2 (`10C`) (checked by running all 15 pairs of opening flips).
- **The first discard is chosen after your flips** (`server.py:1822-1839`, called from `server.py:2041-2042`). Of your face-up cards whose column partner is still face down, the lowest index first, the discard is made the same rank: the dealt `6D` stays if it matches; otherwise the first card of that rank from the bottom of the pile takes its place and `6D` goes to the bottom. If both your flips are in one column, the lower index of the two is matched (and no pair is left to make: see step 7, §6). Results by flips: any pair with index 0 → `6D`; else with 1 → `3D`; else with 2 → `AH`; else with 3 → `4S`; 4 and 5 → `5C`.
- While the phase is `setup` the snapshot hides this: `discard` is null and `draw_count` is one higher than it will be (`server.py:1637`, `server.py:1664-1667`). When the second flip lands, the client sees the discard appear with nothing held and flies a card from the go-fish pile to the discard pile, turning face up (`board.js:1405-1408`).

### 3.4 Golfbot's play

Not the search bot. `server.py:1792-1819`, one step at a time, **1.1 s** before each step (`server.py:2636`), so a turn takes about 2.2 s:

1. It always draws from the go-fish pile; it never takes the discard.
2. It keeps the card only if
   - it has a face-up card of that rank whose column partner is not already face up with the same rank: the card goes onto that partner; else
   - its highest face-up card is worth more than the drawn one: the card replaces that (the first of equals).
3. Otherwise it discards. It never replaces a card it has not seen.

With the scripted pile its first turn is always: draws `7H`, swaps it for the `JD` at index 1. If you draw and keep or throw your `KS`, its second turn is: draws `QD`, throws it away (checked by running it).

### 3.5 Holding Golfbot

`POST /api/lobbies/{id}/tutorial-hold` with `{"hold": Bool}` → `{"ok": true}` (`server.py:4844-4857`). While held, Golfbot makes no move (`server.py:2610-2611`, `server.py:2642-2643`); `hold: false` starts it again at once (with the usual 1.1 s before its step). No table version is needed and nothing is broadcast. 403 `Only the Tutorial's own table can hold Golfbot.` at any other table or for a watcher; 422 for a value that is not a Bool; 404 `That lobby is no longer available.` A fresh deal from `POST /api/tutorial` lets go; a fresh deal from `rematch` does not touch the flag.

### 3.6 The end of the game

`server.py:918-1001`. `best_of` is 1, so the status becomes `finished`, and `tutorial_offer` turns true (`server.py:991`). Flag milestones are saved for the seated player, guest or account: `Tutorial complete` always, and `Golfbot knows best` as well when Golfbot won outright (`server.py:997-1001`; a draw gives only the first). What those flags are and their claim popup: H. They have nothing to do with the coach: a player who ignored every step still earns them, and one who tapped to the end but left early does not.

### 3.7 Snapshot fields

Added to every table's snapshot (`server.py:1404-1409`), null or false at other tables:

| Field | Type | Meaning |
|---|---|---|
| `tutorial` | Bool | this is the Tutorial's table |
| `tutorial_offer` | Bool | its game is over and the house rules are to be offered before the results; false while a lesson is in play |
| `tutorial_lesson` | object or null | the lesson in play: `{"index": Int, "count": Int, "rule": String, "move": Int or null, "setup": [Int]}` (`server.py:1945-1953`). `move`: the card of yours the discard must go onto; `setup`: your cards to point at first |
| `tutorial_paused` | Int or null | index of a lesson left part-way, to go back to |

---

## 4. The coach: what is drawn

One layer over the whole table, part of the board and hidden when the coach has nothing to say (`board.js:700`): a shade with holes cut in it, a dotted line, and a bubble.

### 4.1 The shade

- Covers the whole window, `z-index: 60` (`style.css:11329-11333`), so over the table's gear, emote and rules buttons too. The results, emote pictures, sheets, pills and toasts (`z-index` 85 and up) are over it.
- Fill `rgb(0 0 0 / 0.6)` (`style.css:11355-11357`), except in the **holes**: one rounded rectangle for each thing the step points at, its on-screen box grown by **10 px** on every side and rounded to whole pixels, corner radius **14 px** (`board.js:5348`, `board.js:5360-5366`).
- For a card slot the box is that of the **card as drawn**, not of its slot: the piles' cards lie on their side, so their holes do too (`board.js:5359-5360`). Elements with no size are left out.
- Holes follow what they point at every frame (§4.4). With nothing to point at the shade is whole.
- A step that asks for a move, or waits for Golfbot, lets every touch through to the table (`pointer-events: none`, `style.css:11346-11348`, `board.js:5265`), **including touches outside the holes**: the holes are a picture, not a gate. A step that is read, and the offer (§7.1), take every touch.
- While the coach shows, the table's own prompt (the callout) is hidden (`style.css:11525-11527`).
- Cards in flight and a burning card are drawn **under** the shade, at 59, so they are lit only as they cross a hole (`style.css:11341-11344`, `motion.js:273-276`, `board.js:936-937`). Everywhere else a flying card is over everything.

### 4.2 The line

A path from the bubble to the nearest pointed-at box that is wholly above or below it: white `#fff`, `3` px wide, round caps, dashes `2 9` (dots), over the shade and the holes (`style.css:11358-11364`). It is vertical: `x` is the box's middle, held at least 24 px in from the bubble's sides; it runs from the bubble's edge to the box's (already grown) edge (`board.js:5393-5402`). No line when no box is clear of the bubble.

### 4.3 The bubble

A green panel, `panel c-fw` (border `0.4rem solid var(--fw)`, fill `--fw3`, text `--fw-text`, radius `2.4rem`: `style.css:1456-1465`, `style.css:203-207`) with (`style.css:11367-11393`):

| Property | Value |
|---|---|
| Width | `min(36rem, 100% − 2.4rem)`, centered on the **table** (not the window: a narrow window scrolls the table) (`board.js:5381-5383`) |
| Padding | `1.4rem 1.4rem 1.2rem` |
| Text | `700 1.6rem/1.35 var(--text)`, centered |
| Shadow | `0.4rem 0.4rem 0 var(--shadow)` |
| Title (`h3`) | `700 2.1rem/1.2`, `margin-bottom: 0.5rem` |
| Foot (`small`) | on its own line, `1.3rem`, `margin-top: 0.8rem`, `opacity: 0.85` |

Order inside (`board.js:5272`): label (§7.2), door (§7.2), title, the card values (step 2 only, §6.2), the text, the offer's buttons (§7.1), the foot. The bubble is announced politely to screen readers (`role="status"`, `aria-live="polite"`, `board.js:700`).

**Foot text** (`board.js:5264`), unless a step names its own:

| Step kind | Foot |
|---|---|
| read ("tap") | `Tap anywhere to continue` |
| the last step | `Tap anywhere to play on` |
| wait for Golfbot | `Golfbot is thinking…` |
| do something, or a choice | none |

**Vertical place** (`tutorBubbleTop`, `board.js:5314-5337`). Edge margin 12 px, gap 34 px between the bubble and any hole. `H` is the window's height, `h` the bubble's.

1. Nothing pointed at: centered, `max(12, (H − h) / 2)`.
2. Otherwise find the vertical gaps between the boxes (from 12 px under the top to 12 px above the bottom, each box keeping 34 px clear on both sides) that are at least `h` tall. The **first** box in the step's list decides the wanted side: under it if its middle is in the top half of the window, over it otherwise. In each gap the bubble is put against the end nearest that first box (or, in a gap alongside it, level with its middle). Of those, one on the wanted side wins, then the nearest.
3. No gap fits: under all the boxes (wanted side under), at most `H − h − 12`, or over them all, at least 12.

Checks from the tests, for `h` 100 and `H` 874: no boxes → 387; one box 518–810 → 384; one box 100–300 → 334; boxes 64–346, 372–502, 377–507 → 541; a 115 px bubble with boxes 722–884, 64–346 → 573; a 400 px bubble with box 100–800 → 12 (`frontend.test.cjs`, test `The Tutorial's coach keeps clear of what it points at…`).

### 4.4 Motion

- A new thing said: the bubble is put in place at once and fades in, from `opacity 0`, `0.8rem` low, over **220 ms** `ease-out`; the line fades in with it. Not with reduced motion (`board.js:5384-5388`).
- The same thing said again (the table only updated): the bubble stays. For **700 ms** after it was first shown, while no card is being carried, it may still move if its right place is more than **16 px** off, gliding `top` over `0.25s ease-out` (`board.js:5295-5307`, `board.js:5376-5380`, `style.css:11378-11380`). After that it stays put until something new is said.
- The holes and the line are laid out again on every frame for **900 ms** after each table update and each press on the table, and for as long as a card is carried (`board.js:5297-5307`, `board.js:732`).
- A change of window size puts everything in place with no fade (`board.js:5405`).
- "The same thing" means the same step with the same label, title, text, foot and buttons (`board.js:5275`, `board.js:5281`).

---

## 5. The coach: how it steps

### 5.1 Step kinds

| Kind | Moves on when | Touches |
|---|---|---|
| tap (the default) | the player taps anywhere, at least **350 ms** after it came up (`TUTOR_TAP_GUARD_MS`, `board.js:5203-5219`), so the second tap of a double-tap never skips one unread | all taken by the coach |
| do | its `done` condition is true of the table | go to the table |
| wait | its `done` condition is true (Golfbot has played) | go to the table |
| choice | one of its buttons is pressed (same 350 ms guard) | all taken by the coach |

On every table update the coach skips past each step whose condition already holds (`board.js:5195-5199`). Two conditions recur:

- **turn passed**: the game's `turns` differs from what it was when the step came up, or the decision is no longer yours (`board.js:4813`).
- **my turn**: the decision is yours and the phase is `choose` (`board.js:4814`).

### 5.2 Straying

A "do" step lists the phases it belongs to. If the phase is another (the player flipped where a swap was asked, say), the coach hides completely, the table's own callout says what can be done, and the coach is back when the step is done or its phase returns (`board.js:5249-5260`). It also hides while a step's choice is made in a dialog of the table's own (`modal`).

### 5.3 The one move a step takes

A step may have a **must**: the only move it accepts, while the phase is one of its phases (`tutorTakes`, `board.js:5134-5138`). Any other move, by tap, drag, button or keyboard, is refused before anything is sent or starts to turn:

- at the send (`app.js:3851`), at a flip or draw (`board.js:3782`) and where a move would be staged for Confirm (`board.js:3972-3976`);
- a dragged card lights and snaps to only the allowed place (`board.js:4254-4256`); let go elsewhere, it goes back (`board.js:4387-4392`).

A refusal plays haptic `lose` (E §2) and shakes the bubble: `translate` x `0, −0.7rem, 0.6rem, −0.4rem, 0` over **360 ms** `ease-out` (`board.js:5139-5145`). The shake is not suppressed by reduced motion.

Steps without a `must` take any legal move.

### 5.4 With Confirm on

With Settings' Confirm moves on (the default), a swap or discard waits for Confirm (C2 §6). Then:

- every instruction that asks for a swap or discard ends with ` Then tap Confirm.` (`board.js:4815`);
- while a move waits, in a "do" step, the bubble's text becomes `That's the move. Tap Confirm to play it, or anything else to take it back.` (or, for a step with a wanted move when this is not it, `Tap Confirm to play it, or anything else to take it back.`), it points at the Confirm button alone, and so moves there (`board.js:5239-5243`, `board.js:5261-5278`). A step that has no wanted move always says `That's the move. …`.

### 5.5 Progress and where it is kept

| Key | Where | What |
|---|---|---|
| `prefs.tutorial` (in `golf-prefs`) | device, and the account when signed in | Int percent, furthest ever reached. `min(100, round(step / 15 × 100))`: 7, 13, 20, 27, 33, 40, 47, 53, 60, 67, 73, 80, 87, 93, 100 as each of the 15 steps is passed. Never goes down (`board.js:5151-5164`) |
| `golf-tutor` | `sessionStorage` (this tab only) | `{"key": String, "step": Int}`: the last step reached. `key` is the table id, or `${id}\|lesson:${index}` in a house-rule lesson |

- 100 is also set when the table's game is over, or its status is anything but `playing`, however far the coach got (`board.js:5183`). Lessons do not count towards it.
- Settings adopted from an account never lower it: the larger of the two is kept (`ui.js:466-471`). It is saved to the account with the other settings (A §A10).
- **Coming back** to the same table (a reload, the app reopened): the coach resumes at the kept step of that key (`board.js:5166-5173`, `board.js:5189-5192`). But on a fresh deal (phase `setup`, none of your cards up) a kept or current step past index 2 starts over from the first (`board.js:5186`, `board.js:5192-5193`). `Play again` and a second `POST /api/tutorial` start over this way; the percentage stays.
- Leaving and starting the Tutorial again deals a new table and starts from the first step: progress is never resumed across tables.

### 5.6 When it shows

Only to the seated player at a Tutorial table, while its status is `playing` and the game is not over (`board.js:5103-5114`), plus the offer and the lessons (§7). Once the last step is tapped away the coach is gone and the game goes on as any game against Golfbot.

---

## 6. The 15 steps

`TUTOR_STEPS`, `board.js:4841-4906`. "Points at" lists the boxes in order; the first decides the bubble's side.

| # | Kind (phases) | Points at | Title and text | Passed when |
|---|---|---|---|---|
| 1 | tap | nothing | `Welcome to Golf!` — `In Golf, the lowest score wins. You and Golfbot each start with six cards, face down.` | tap |
| 2 | tap | nothing | `What the cards are worth` — card values (§6.2) — `Two of the same card in a column cancel out to 0.` | tap |
| 3 | do (`setup`) | your hand | `To start, double-tap any two of your cards to flip them over.` | the phase leaves `setup` |
| 4 | tap | your score tag, Golfbot's hand | `Golfbot flipped two of its cards too. This tag shows whose turn it is, and you're up first.` | tap |
| 5 | tap | go-fish pile | `On your turn you take one card. You can draw from the go-fish pile, which is face down…` | tap |
| 6 | tap | discard pile | `…or take the top of the discard pile, which is face up. Right now that's ${a card}.` | tap |
| 7 | do (`choose`), **must** | discard pile, the pair's face-up card, the face-down card beside it in its column (no pair: discard pile, your hand) | below | turn passed |
| 8 | tap | your hand | a column of yours is two matching face-up cards: `Nice! Your two ${rank}s cancel out, so that column is worth 0.`; otherwise `That's your turn done.` | tap |
| 9 | wait | Golfbot's hand, go-fish pile, discard pile | `Now it's Golfbot's turn.` | my turn |
| 10 | do (`choose`) | go-fish pile | `You're up again. This time, draw a card: double-tap the go-fish pile.` | the phase leaves `choose`, or turn passed |
| 11 | do (`drawn`, `drawn_revealed`) | the drawn card; your hand, or the card just flipped; discard pile | below | turn passed |
| 12 | wait | as 9 | `Golfbot's turn.` | my turn |
| 13 | do (`choose`, `revealed`) | `choose`: your hand. `revealed`: the usable action buttons, the one card that may be swapped, go-fish pile, discard pile | `choose`: `There's one more thing you can do: instead of taking a card, double-tap one of your face-down cards to flip it.` `revealed`: `Now pick one: swap it with the discard, draw from the go-fish pile, or end your turn. Use the buttons, or just drag the cards.` | turn passed |
| 14 | wait | as 9 | `Golfbot's turn.` | my turn |
| 15 | tap, last | nothing | `That's the game` — `The game ends once someone has all six cards face up. Everyone else gets one more turn, then every card is revealed and the lowest score wins. Finish this one. Good luck!` (foot `Tap anywhere to play on`) | tap |

**Step 7.** The *pair* is the first index whose face-up card has the discard's rank and whose column partner is face down (`board.js:4796-4804`). The scripted deal makes one, **except** when you turned up both cards of one column (three of the fifteen ways to flip): then there is no pair to make, and the other text shows.

- Pair: `The discard is ${a card}, and you already have ${a card}. Pair them up: drag the discard onto the face-down card ${above|below} your ${rank label}. (You can also tap the discard, then that card.)` `above` when the face-down card is in the top row. The only move taken is the discard swapped onto that card.
- No pair: `The discard is ${a card}, worth ${n points}. Take it: drag it onto any of your face-down cards. (You can also tap the discard, then the card.)` Any move is taken.
- Golfbot is asked to wait as the step comes up (hold `true`), and let go when step 8 is tapped away (hold `false`) (`board.js:4853`, `board.js:4880`). So Golfbot never moves until `Nice! …` has been read.

**Step 11.** Nothing flipped yet: `You drew ${a card}, worth ${n points}. Drag it onto one of your cards to keep it, or onto the discard pile if you don't want it. You can also flip a face-down card first.` After a flip while holding the draw (phase `drawn_revealed`): `You flipped ${a card}, worth ${n points}. Drag the ${drawn rank} onto it to replace it, or onto the discard pile to keep the ${flipped rank}.`

Steps 7 and 11 carry the ` Then tap Confirm.` ending with Confirm on (§5.4).

**"Usable action buttons"** are those beside the piles that are showing, and on a wide screen the action bar's that are not disabled (`board.js:4830`).

### 6.1 How a card is said

`board.js:4789-4794`. `${a card}`: `an Ace`, `a Jack`, `a Queen`, `a King`, `an 8`, else `a ${label}`. `${rank}` is the same without the article (`Ace`, `8`, `King`). Points: A 1, 2 −2, J and Q 10, K 0, others face value; written `1 point`, `-2 points` (an ordinary hyphen here), `0 points`.

### 6.2 "What the cards are worth"

A row of cards with their points under them (`board.js:5225-5238`, `style.css:11447-11523`):

| Cards | Points under | Read out as |
|---|---|---|
| `A` | `1` | `Ace: 1` |
| `2` | `−2` | `2: −2` |
| `3` `…` `10` | `face` over `value` | `3 to 10: their number` |
| `J` | `10` | `Jack: 10` |
| `Q` | `10` | `Queen: 10` |
| `K` | `0` | `King: 0` |

- Row: centered, columns `0.5rem` apart, margin `0.8rem 0 1.2rem`. In a column: cards over points, `0.7rem` apart; cards within one `0.3rem` apart.
- Cards: the table's own plain front (border, edge and noise: C1 §2), black rank only, **no suit**, in a `3.97rem × 5.535rem` box: the `8.822rem × 12.3rem` card scaled by `0.45` from its top left. The rank is in two corners, top left and bottom right, set at `3rem` (before the scaling) with `letter-spacing: -0.12rem`, its outline `1.2rem`, padding `1.75rem 1.3rem`. In Focus the corners are centered and the rank `2.8rem`.
- The dots between 3 and 10: `…` in `700 2rem/1 var(--round)`, `letter-spacing: 0.05rem`.
- Points: still sticker text in the bubble's colors, `700 2.6rem/1 var(--round)` in a `2.6rem` high row, outline `--sw: 0.6rem`, shadow `0.2rem 0.2rem`. `face value`: two lines `0.25rem` apart, `1.7rem`, outline `0.45rem`, `margin-top: -0.3rem`.

---

## 7. The house-rule lessons

After the Tutorial's game, before its results, the coach offers one short lesson for each House rule: a small table dealt so that the rule is one move away. Nine lessons at 1.7.0.

### 7.1 The offer

Shown when the snapshot says `tutorial_offer` (§3.7). The results are held back: they are not drawn while the offer stands (`board.js:3459-3464`). It comes up when the results would have: **750 ms** after the last move, or **350 ms** after the table's cards come to rest if that is later (`board.js:2601-2602`, `board.js:3439-3458`, `board.js:5112`); at once when arriving at a finished Tutorial table.

It is a bubble in the middle of the screen, over the whole shade, no line, no foot (`board.js:4914-4923`):

- Title `Learn the house rules?`
- Text `Most games are played with house rules: extra ways to score, swap and steal. Learn all ${n} with one quick move each.` `n` is the number of House rules in `/api/match-options`, or 9 if that is not known (`board.js:4925`): **9** at 1.7.0.
- A row, `1.2rem` above it, gap `1.2rem` (`style.css:11408-11428`):
  - left: `rectangle.portrait.and.arrow.right` 30 as a sticker over the word `Quit` (`close-btn c-fw`). Leaves the table and goes home, as the results' Quit does; no confirmation (`board.js:5266`, `app.js:5396-5402`).
  - right, filling the rest: full button `c-p1`, `list.bullet.clipboard.fill` 28, `Learn 'em!` → the first lesson (§7.5, `lesson: 0`).

A tap beside the two does nothing. There is no way from the offer straight to the results.

### 7.2 A lesson's card

Every step of a lesson wears, on the bubble's top edge:

- **Label**, top left: `House Rule ${i} of ${n}` (`board.js:5062`). At `left: 2rem; top: -1.25rem`, `700 1.6rem/1.4 var(--text)`, filled in the panel's fill color with a `0.5rem` outline in its border color behind the fill, on one line (`style.css:11397-11407`), like a field's label.
- **Door**, top right: `xmark.circle.fill` 30 as a sticker at `top: -1.6rem; right: -1.2rem`, read as `Leave the house rules for now`; pressed, `scale(0.88)` (`style.css:11431-11444`, `board.js:5271`). It takes touches even when the rest of the bubble lets them through. It leaves to the results and keeps the lesson (§7.4). The 350 ms guard applies.

### 7.3 The steps of a lesson

`lessonSteps`, `board.js:5059-5097`:

1. **The rule** (tap): title and intro; points at the cards in `setup`, then the discard pile.
2. **The move** (do, phase `choose`, with a `must`): points at the discard pile and the card `move`. The only move taken is the discard swapped onto that card. Ends with ` Then tap Confirm.` with Confirm on.
3. Anything more the rule takes (only the first lesson, at 1.7.0).
4. **What it did** (tap): no title. Foot `Tap anywhere for the next rule`; on the last lesson `That's every house rule! Tap anywhere for your results`. The tap asks the server for the next lesson (or, on the last, to leave them); the bubble stays as it is until the new table arrives (`board.js:5213-5218`).

Golfbot never moves in these lessons: it is held from the deal (`server.py:1932`) and nothing lets it go.

Deals (`server.py:1849-1878`). Golfbot's hand is always `KC 8S QD` / `4H 10S 3D` with indexes 0 and 4 up; you move first. **Bold** cards start face up.

| # | `rule` | Your hand | Discard | `move` | `setup` |
|---|---|---|---|---|---|
| 1 | `royal_pairs` | **JS** **4D** 9C / 3H **7C** 2S | `JH` | 3 | 0, 3 |
| 2 | `angel_numbers` | **6S** **6D** KH / **2C** 9H AD | `6H` | 2 | 0, 1, 2 |
| 3 | `king_queen` | **KS** **3C** 7D / 9S **AH** 5C | `QS` | 3 | 0, 3 |
| 4 | `v10` | **10D** **4C** 3S / AH **JC** 6D | `QH` | 2 | 0, 4, 2 |
| 5 | `ripped_five` | 9C **2D** **KH** / **AS** **5C** 8D | `5D` | 0 | 0, 4 |
| 6 | `roman_fives` | **8C** **KH** JD / 7H **4S** 9S | `2D` | 2 | 0, 4, 2 |
| 7 | `poisoned_card` | **AS** **2D** **3C** / **AH** **KS** 9D | `2C` | 5 | 5 |
| 8 | `suited_rows` | **3H** QC **9H** / **KS** 6C 2D | `8H` | 1 | 0, 1, 2 |
| 9 | `all_in_color` | **AS** **4C** **KS** / **2C** **7S** JD | `3S` | 5 | 0–5 |

The order and the choice are the server's (`server.py:1880`: the lessons whose rule is a House rule, `match_settings.py:5-9`). Take `index`, `count`, `rule`, `move` and `setup` from the snapshot; keep only the words on the client, by `rule`.

Words (`board.js:4935-5057`):

| `rule` | Title | Intro | Move | What it did (points at) |
|---|---|---|---|---|
| `royal_pairs` | `J-J / Q-Q bonus swap` | `Make a face-up pair of Jacks or Queens in a column, and you earn a bonus swap: any two cards on the table trade places.` | `The discard is a Jack, like the one in your top row. Drag it onto the card below your Jack to make the pair.` | `Each Jack or Queen earns a swap once a game, and a pair of Queens works the same way.` (your hand, Golfbot's hand) |
| `angel_numbers` | `Angel numbers` | `A face-up row of three 6s, 7s, 8s or 9s earns its number for the rest of the game. You have two 6s in your top row.` | `Drag the 6 from the discard onto the face-down card in your top row.` | `666! Golfbot's final score will be multiplied by 6. 888 multiplies it by 8, and 777 or 999 divide your own by 7 or 9.` (your 0, 1, 2; Golfbot's score tag) |
| `king_queen` | `King-Queen column` | `A King and a Queen in one column score by color: 5 points if they match, 15 if they don't. (Otherwise they'd be 10.)` | `The discard is the Queen of spades, black like your King. Drag it onto the card below your King.` | `Two black cards: that column is worth 5. A red Queen would have made it 15.` (your 0, 3; your score tag) |
| `v10` | `V10 engine` | `A V is both top corners and the bottom middle (or the other way up). A 10, a Jack and a Queen on a V divide your final score by 5.` | `Drag the Queen onto your face-down top-right card to finish the V.` | `10, Jack and Queen on a V: your final score will be divided by 5, rounded up.` (your 0, 4, 2; your score tag) |
| `ripped_five` | `Ripped 5` | `The 5 of diamonds cancels out itself and a 5 in your other row, in any column.` | `Drag the 5 of diamonds onto your face-down top-left card. Your 5 of clubs is in the row below.` | `Both 5s are worth 0 now, though they're not in the same column.` (your 0, 4; your score tag) |
| `roman_fives` | `V2` | `A V whose cards add up to exactly 10 halves your final score. Your 8 and 4 are on a V already.` | `Drag the 2 onto your face-down top-right card: 8 + 4 − 2 makes 10.` | `That V adds up to 10, so your final score will be halved. Both Vs at 10 divide it by 4.` (your 0, 4, 2; your score tag) |
| `poisoned_card` | `Poisoned card` | `The first player to get all six cards face up takes 1 extra point. You have one card left face down.` | `Drag the 2 onto your last face-down card.` | `All six are up, so you took the poisoned point: +1. Going out first still ends the game, so it's often worth it.` (your hand; your score tag) |
| `suited_rows` | `Suited rows` | `A row of one suit moves its middle card's points. Hearts or diamonds: added to Golfbot's score. Clubs or spades: taken off yours.` | `Drag the 8 of hearts into the middle of your top row.` | `A row of hearts: its middle 8 is added to Golfbot's score. A row of spades would have taken 8 off yours.` (your 0, 1, 2; Golfbot's score tag) |
| `all_in_color` | `All in red/black` | `End the game with all six cards one color. All black halves your final score; all red doubles Golfbot's. Five of yours are black.` | `Drag the 3 of spades onto your last face-down card.` | `All six black: your final score will be halved.` (your hand; your score tag) |

**The extra step of `royal_pairs`** (do, phase `bonus`; done when the phase leaves `bonus`; `board.js:4940-4949`): `Your Jacks earned a bonus swap! Tap any two cards on the table, yours or Golfbot's, to swap them. Try your 7 and Golfbot's King.` Points at, in this order: Golfbot's 0 (its King, first so the bubble goes under it), your 4, your 0 and 3, the usable action buttons. Any bonus swap is taken.

### 7.4 Leaving a lesson, and going back

- The door sends `{"lesson": null, "pause": true}`. The server puts the finished game back and keeps the lesson's table; the snapshot has `tutorial_paused: ${index}`, `tutorial_lesson: null`, `tutorial_offer: false`, and the Tutorial's results come up at once (C1 §10).
- On those results, **View** does not show the board: while `tutorial_paused` is not null it sends `{"lesson": null, "resume": true}` and the lesson is back exactly as it was left, at the step the coach had reached (`app.js:5131-5133`, §5.5).
- `Play again` on the results deals a new Tutorial game (`rematch`, `server.py:2003-2029`) with the coach from its first step; the house rules are offered again at its end.
- After the last lesson's last tap the results come up, with nothing paused.

### 7.5 `POST /api/lobbies/{id}/tutorial-lesson`

`server.py:4859-4882`, `server.py:172-176`. Body: `{"lesson": Int or null, "pause": Bool = false, "resume": Bool = false}`, no other keys. Answers the snapshot and tells the table's sockets.

| Body | Effect |
|---|---|
| `lesson: i` | deals lesson `i` (from the offer, or from another lesson). Status `playing`, its one rule in play, Golfbot held |
| `lesson: null` | out of the lessons (or the offer turned down): the finished game and its results are back |
| `lesson: null, pause: true` | the same, with the lesson kept |
| `resume: true` | back into the kept lesson; `lesson` is ignored |

| Status | `detail` |
|---|---|
| 403 | `Only the Tutorial's own table has its lessons.` |
| 404 | `That lobby is no longer available.` |
| 409 | `The house rules are taught once the Tutorial's game is over.` (a lesson asked for with no offer standing and none in play) |
| 409 | `There is no lesson to go back to.` |
| 422 | `There is no such lesson.`, or a malformed body |

The client sends one at a time and ignores presses while one is on its way; an error is a toast (`board.js:5120-5127`). A lesson's table is never recorded, and reaching its end changes nothing about the Tutorial's result (`server.py:919-920`).

### 7.6 Four more lessons, not offered at 1.7.0

The server keeps deals, and the client words, for four rules that are not House rules now; they would be offered again, in the rules' own order, if they became so (`server.py:1842-1848`, `server.py:1880`).

| `rule` | Your hand | Discard | `move` | `setup` |
|---|---|---|---|---|
| `holdem` | **2H** **5H** **9H** / 8C **JH** 4S | `7H` | 3 | 0, 1, 2, 4 |
| `tricky_straights` | **3C** **4D** KS / **9H** 2S QC | `5H` | 2 | 0, 1, 2 |
| `beggars` | **QS** 9C 6D / AH **3H** 7S | `10C` | null | 0 |
| `four_kind` | **9S** **9D** 3C / AH **KH** **9C** | `9H` | 2 | 0, 1, 5 |

In `beggars` Golfbot moves first, with the hand `5C 8S KD` / `2S 4H JD`, indexes 0 and 3 up, and makes only the moves scripted for it: it flips its index 2, and then ends its turn (`server.py:1867-1869`, `server.py:2644-2651`).

| `rule` | Title | Intro | Move | What it did (points at) |
|---|---|---|---|---|
| `holdem` | `Hold 'em` | `Five of your cards that make a poker hand (a flush, a straight, a full house or four of a kind) take 5 points off your score. You have four hearts showing.` | `Drag the 7 of hearts onto your face-down card below the 2.` | `Five hearts make a flush: 5 points off. It counts once per hand.` (your hand; your score tag) |
| `tricky_straights` | `Tricky straights` | `Three ranks in order across a row move the last card's points. Going up, they're added to Golfbot's score. Going down, they come off yours.` | `Drag the 5 onto your face-down top-right card to make 3-4-5.` | `3-4-5 goes up, so the 5's points are added to Golfbot's score. 5-4-3 would have taken 3 off yours.` (your 0, 1, 2; Golfbot's score tag) |
| `beggars` | `Beggars Will be Choosers` | `Before a card is flipped, whoever shows the highest card has to guess its rank. Your Queen is the highest card showing.` | none | guessed right: `Your Queen went to Golfbot, and its 2 came to you. A wrong guess just lets the card flip.`; wrong: `Not this time: it was a King. A right guess trades your highest card for Golfbot's lowest.` (your hand, Golfbot's hand) |
| `four_kind` | `Fantastic 4` | `Get four of a kind face up, and you can move them into two columns, where they cancel out. You have three 9s showing.` | `Drag the 9 onto your face-down top-right card.` | two columns of 9s: `Your four 9s fill two columns now, so they're all worth 0.`; else `You kept your layout. In two columns, all four 9s would have been worth 0.` (your hand; your score tag) |

Extra steps of `beggars` (`board.js:5005-5018`):

1. tap, at Golfbot's 2: `It's Golfbot's turn, and it's about to flip this card. We peeked: it's a King.` Tapped away, Golfbot is let go (§3.5).
2. wait, at Golfbot's hand: `Golfbot's turn.` until the decision is yours.
3. the table's own guess dialog; the coach is hidden until the phase leaves `guess`.
4. do (`guess_trade`), at your 0, Golfbot's 3, the action buttons: `Right! Now your highest card trades places with Golfbot's lowest: tap your Queen and Golfbot's 2.` (skipped after a wrong guess).
5. wait, at Golfbot's hand and the piles: `Golfbot's turn goes on.` until it is your turn.

`four_kind` has one: the table's own arrange dialog, the coach hidden until the phase leaves `arrange`.

---

## 8. The welcome

A full page a newcomer sees instead of the home screen (`tabs.js:1682-1760`, `style.css:9143-9287`).

### 8.1 Who sees it

Asked when the app routes to `/` (`app.js:5657-5660`). All must hold (`tabs.js:1700-1704`):

- it has not been answered since the page loaded;
- there is a session, and the site is in reach (`offlineNow()` false);
- **new here**: when the page was loaded, the device held none of `golf-welcomed`, `golf-name`, `golf-avatar`, `golf-prefs`, `golf-played-patch`, `golf-flags`, `golf-deck` (`tabs.js:1691-1697`); if storage cannot be read, never;
- not signed in, not at a table, and `prefs.tutorial` is 0.

`/?welcome` shows it to anyone online, whatever the rest. Any other address (an invite link, `/lobby/…`, `/puzzle`) goes where it says and is not preceded by it.

**Quirk: it is really shown for one load only.** The start of the page also fetches the player's flags and stores them in `golf-flags` (`app.js:5748`, `tabs.js:3222-3230`), so a newcomer who reloads without choosing is no longer "new here" and gets the home screen.

### 8.2 What is on it

Page title `Welcome · Golf`. No top bar, no tabs. The page is at least the window's height, at most `48rem` wide, padding `1.6rem` or the safe area if larger (`style.css:920-935`), clipped at its edges, with no slide-in of its own (`style.css:9151-9156`). From the top, centered in the space over the foot and pushed down by `padding-top: 12vh`, `0.2rem` apart (`style.css:9157-9167`):

1. `Welcome to`, the arched sticker title (B §4; `tab-title` at `4.4rem`, colors `--p1b` in `--p1`), drifting at half the usual (`style.css:7297-7313`, `style.css:9168-9171`). Read as `Welcome to Golf`.
2. The wordmark, as on the home screen, centered, margin `0.2rem 0 1.2rem`; not a link here (`tabs.js:1714`).
3. `A custom version of the classic card game, designed by Spencer and Alex.` At most `34rem` wide, `700 1.5rem/1.3 var(--text)`, color `--p1t` (`style.css:9225-9231`). `Spencer` and `Alex` are links in the text's color that open outside the app, `https://spencersteadman.com` and `https://sleptsov.dev`, each followed by an `arrow.up.right` symbol in the text's color (`0.62em` wide, margins `0.2em` before and `0.12em` after: `style.css:831-835`); a name and its arrow never break across lines (`tabs.js:1706-1709`, `style.css:9233-9237`).

Foot (`style.css:9250-9255`): a row, gap `1.4rem`, padding `0 0.4rem 0.4rem 0.8rem`.

- left: `rectangle.portrait.and.arrow.right` 30 as a sticker over `Skip` (`close-btn c-fw`), read as `Skip the tutorial`;
- the rest: full button `c-p3`, `Learn to Play!` between two `figure.golf` 30, the right one mirrored.

The foot's stickers have no idle drift: nothing in the foot ever moves.

### 8.3 Coming in

All delays from when the page is shown. The foot is simply there.

| What | From | Duration, easing | Delay |
|---|---|---|---|
| Each letter of `Welcome to` (n = 0…8, the space not counted) | `opacity 0`, `scale 0.2`, `1.6rem` low, turned `−20deg` | 600 ms, `cubic-bezier(0.34, 1.56, 0.64, 1)` | 200 + 55·n ms |
| The wordmark's 4 letters | `opacity 0`, `5rem` high, `scale 0.6 × 1.3`, turned `14deg`; at 55 %: `opacity 1`, `scale 1.12 × 0.88`; then at rest | 750 ms, `cubic-bezier(0.3, 1.55, 0.5, 1)` applied to each part | 850, 970, 1090, 1210 ms |
| The line about the game | `opacity 0`, `1.2rem` low | 600 ms, `cubic-bezier(0.22, 1, 0.36, 1)` | 1700 ms |
| The wordmark, floating, for ever, there and back | rest ↔ `0.5rem` up, turned `−1.5deg` | 4500 ms each way, `ease-in-out` | 2200 ms |

In the letters' drop, position and turn run across the whole 750 ms while scale and opacity have the stop at 55 % (`style.css:9213-9224`). These movements add to each sticker's own tilt and drift. Reduced motion: no animation at all, everything in place (`style.css:9279-9287`).

### 8.4 Going on

Both buttons end it (`tabs.js:1740-1760`): `golf-welcomed` = `"1"` is stored, further taps do nothing, the page leaves over **380 ms** (skipped with reduced motion), the address becomes `/`, then:

- `Learn to Play!`: the Tutorial (§2.4). If it cannot start: the home screen and a toast with the error.
- `Skip`: the home screen.

Leaving (`style.css:9257-9278`): the middle fades (`opacity` 0 over 300 ms `ease-in` after 60 ms) and moves over 380 ms `cubic-bezier(0.5, 0, 0.75, 0)`: towards the table, up `5rem` and to `scale 1.12`; towards home, to `scale 0.94`. The foot only fades, the same way. If something else took the player away meanwhile (an invitation accepted), nothing more happens.

A debug server's Settings has `Show the welcome screen` (`figure.golf` 26, `c-p1`) to see it again (`app.js:2367`, `tabs.js:1734-1737`).

What's-new never competes with it: a device that has never played has no patch to catch up on (D1 §7), and it belongs to the home screen, which is not up yet.

---

## 9. The sheet before a limited-time mode

`tabs.js:1609-1675`. Two modes have one: Puzzle Rush (`race`) and Rule Draft (`draft`). Puzzle Rush's button, window, queue and game are F's; this section owns the sheet for both.

### 9.1 When it comes up

Pressing the mode's button in Start a Game:

| State | Puzzle Rush (`tabs.js:1367-1378`) | Rule Draft (`app.js:5166-5185`) |
|---|---|---|
| already in its queue | leaves the queue | leaves the queue; with a match found, shows the offer |
| not out yet | the sheet, **locked** (always, whatever the switch) | the same |
| over | toast `Puzzle Rush has ended.` | toast `Rule Draft has ended.` |
| out, `…IntroHidden` false | the sheet | the sheet |
| out, `…IntroHidden` true | straight into the queue | the same |

`Race again` on a race's results never shows it.

### 9.2 What is on it

A sheet (B §5, rising from the bottom) `c-fw`:

- Head: the mode's name, and `xmark.circle.fill` 44 over `Close`.
- A panel in the limited-time modes' dark blue (`c-s5`): heading with the mode's symbol 26 and `A limited-time mode`, two paragraphs, then the pill with the time left.
- Out: the switch, then Play. Locked: only a disabled button.

| | Puzzle Rush | Rule Draft |
|---|---|---|
| Symbol | `flag.pattern.checkered` | `rectangle.stack.fill` |
| First line | `Race other players through the same puzzles for one minute.` | `Casual games against another player, with the rules drafted before each one.` |
| Second line | `Each puzzle is one move: the best move earns 3 points, the next-best two earn 1. Most points when time runs out wins.` | `You're shown eight rules, two at a time: keep one of each two. Every rule either of you keeps is in play. You have 60 seconds to draft.` |
| Switch | `eye.fill` 26, `Don't show again`, `On`/`Off` → `prefs.raceIntroHidden` | the same → `prefs.draftIntroHidden` |
| Play | `Play Puzzle Rush!` | `Play Rule Draft!` |
| Locked | `Unlocks in ${…}` between two `lock.fill` 30 | the same |

- Play is `btn c-s5`, `min-height: 6.4rem`, `2.2rem`, the mode's symbol 30 at both ends, the right one mirrored. It closes the sheet and joins the queue (`tabs.js:1400-1405`).
- The switch is a setting like any other (kept with the account). Turning it on leaves the sheet up; it only matters next time (`tabs.js:1394-1399`). There is nowhere else to turn it back off: with the sheet hidden, it is never seen again for that mode while the mode is out.
- `Unlocks in`: whole hours, `1 hr`, `4 hrs`; under an hour, minutes rounded up, `20 mins`; 1 or less, `a minute` (`tabs.js:1646-1652`). Hours are rounded **down** (2 h 59 m is `2 hrs`), and the last minute before an hour reads `60 mins`. It is worked out when the sheet opens and does not count.

**The pill** (`style.css:11537-11563`, over `style.css:8533-8549`): `c-p2` fill, white text, border `0.3rem solid var(--paper)`, radius `1.4rem`, shadow `0.2rem 0.2rem`, padding `0.2rem 0.8rem 0.1rem`, `700 1.15rem/1.2 var(--round)`, `letter-spacing: 0.03em`, figures of equal width, turned `−2deg`, in the panel's flow (`0.8rem` under the second line: the shared `.panel p + p` rule wins over this sheet's own `1rem`). Out: `${n} days left` (`1 day left`), the days rounded up, at least 1 and at most the mode's length. Not out: `lock.fill` 12 and the exact time, `05:42:10` with an hour or more to go, else `41:07`. On the button in Start a Game the same pill repaints every second; **in the sheet it stands still** at what it said when the sheet opened.

---

## 10. Rule Draft: the mode and its window

Casual games against one other player, one after another, as in Quick Play; but each game is dealt with **no rules**, and before a card is turned up each player drafts four, keeping one of two, four times. All eight are in play for both.

### 10.1 Constants

| | Value | Source |
|---|---|---|
| Released | **false** | `rule_draft.py:21` |
| Opens | 2026-12-21 00:00 America/New_York (1797829200) | `rule_draft.py:24`, `rule_draft.py:26` |
| Closes | 7 days later, 2026-12-28 00:00 (1798434000) | `rule_draft.py:25`, `rule_draft.py:27` |
| Rules shown to each player | 8, in 4 pairs | `rule_draft.py:35` |
| Rules each keeps | 4 | `rule_draft.py:36` |
| Time for the whole draft | 60 s | `rule_draft.py:37` |

### 10.2 `draft_window`

In the session (`server.py:2309`, so also in the page's boot data) and in every presence answer (`server.py:4067`):

`{"released": Bool, "open": Bool, "opens_in": seconds, "closes_in": seconds, "days": 7}` (`rule_draft.py:40-50`).

- Not released, on an ordinary server: `released` and `open` false, both times 0.
- Released: `open` between the two dates; `opens_in`, `closes_in` count down to 0, to a tenth of a second.
- A debug server: `released` and `open` true whatever the date, `opens_in` 0, `closes_in` the true time left, or 604800 once the dates have passed.

The client counts on from when it was told, by its own steady clock (`tabs.js:1863-1877`): *over* when `closes_in` has run out, when `released` is false, or when it has never been told; *open* when `opens_in` has run out and it is not over.

### 10.3 Its button in Start a Game

Eighth in the list, after `Play Puzzles` and before `Puzzle Rush` (`tabs.js:2176`; the list is I's). Absent when over; if it runs out while the list is up, the button is removed within a second (`tabs.js:1885-1898`).

- `btn c-s5`, dark blue; `rectangle.stack.fill` 30 at both ends, the right one mirrored; title `Rule Draft`; `min-height: 6.4rem`, `2.2rem`.
- Sub line: `Draft your rules, then play`. In its queue: `In queue… tap to leave`; with a match found: `Match found!` (`app.js:861-866`, `app.js:935-936`).
- The time pill of §9.2 on its top left corner: `top: -1rem; left: 1.2rem`, turned `−4deg` (`style.css:11545-11552`), repainted every second.
- A count badge on its top right: how many wait, hidden at 0; read as `1 player waiting for Rule Draft` / `${n} players waiting for Rule Draft` (`app.js:937-938`). They also count in Start a Game's badge (`app.js:887-889`).
- Not out yet: everything but the pill at `opacity 0.5` (`style.css:11575-11577`), still pressable (§9.1). With no connection: the same dimming (`style.css:11572-11574`; J).

### 10.4 Told about it

Only if it were released: a push, and an entry in the notification History, to those who asked for new modes: title `Rule Draft is out now!`, body `A limited-time mode: Draft your rules before every game, two at a time.` (`drops.py:13-31`, `server.py:2558-2579`).

When someone joins its queue, players who asked for casual alerts get the push `Join a Rule Draft match!` / `${name} joined the Rule Draft queue. Join now to play them.` (at most one per queue every 10 minutes, `server.py:2463-2498`), or with Golf in front of them the toast `Someone joined Rule Draft. Tap Rule Draft to play them.` (`app.js:1580-1591`). Switches: D1 §8.

---

## 11. Rule Draft: queue and table

### 11.1 The queue

The same queue, offers and timings as Quick Play with `mode: "draft"` (A §A7, D1 §5). Only Rule Draft players are paired with each other (`server.py:3618-3628`). What is its own:

- `POST /api/queue/join` with `{"mode": "draft", …}` while the mode is not open: 409 `Rule Draft is not out right now.` (`server.py:3667-3668`).
- If the window closes while players wait, they are taken out of the queue. **Quirk:** someone simply waiting is told nothing (the pill just goes); only where a match was on offer does one of the two get the notice `Rule Draft has ended.`, shown as a toast (`server.py:3595-3601`, `server.py:3583-3593`, `app.js:1553-1554`).
- The offer's `lobby`: `{"name": "Rule Draft", "best_of": null, "series_mode": "points", "first": "random", "house_rules": false, "rules": {}}` (`server.py:3630-3645`).
- The pill on top: Puzzle Rush's dark blue (`c-s5`), name `Rule Draft`, status `In queue`. With a match: `Match found!`, `vs ${name}`, `Casual games · rules drafted`, and Accept between two `rectangle.stack.fill` 24 (`app.js:1234-1263`). Its short form at the table is the dark blue icon button (`board.js:2171`).
- Entering the match: toast `Rule Draft · draft your rules before each game.` (`app.js:1344`).
- It cannot be chosen when challenging a friend (`app.js:1454-1458`).
- A **debug server** with nobody else waiting seats the player against Golfbot at once (`matched`), which drafts at random, one pick every 0.6 s, and then plays quick legal moves. Nothing is saved (`server.py:3689-3722`, `server.py:2810-2828`).

### 11.2 The table

`server.py:3739-3745`: name `Rule Draft`, no series (`best_of` null), running total of points, random first player each game, `quick: true`, `rule_draft: true`, not rated. Because `quick` is true, everything Quick Play does holds (leaving costs nothing; a player away 180 s is taken to have left, `server.py:5434-5442`; a `rematch` is refused, `server.py:1962-1964`). Told apart by `rule_draft`:

| Where | What |
|---|---|
| Results' top line | `Rule Draft · ${n} games played` (`1 game`) (`board.js:3636`) |
| Results' button | `Rematch`; once the other has asked, `Accept rematch`; once you have, `Waiting…` (as Quick Play: `board.js:3566-3578`). Both ready → the next game, with a **new draft** |
| The other player left | `Lobby closed`, `Your opponent left. Play again against someone else, or exit to the menu.`, `Exit`, and `Play again` (`rectangle.stack.fill`) → straight back into the Rule Draft queue (`board.js:3508-3509`, `app.js:5186-5199`) |
| Match history | icon `rectangle.stack.fill`, `Rule Draft` (`tabs.js:68`) |
| A saved match | `rule_draft: true`, and each game has `drafted: [[key × 4], [key × 4]]`, by seat, and its `rules` (`match_history.py:149-151`, `server.py:932-935`). The web client never shows `drafted` |

Between games nothing carries over: the rules go back to none when the next game is dealt (`server.py:784-789`).

---

## 12. Rule Draft: the draft itself

### 12.1 What is dealt

23 draft keys: every rule, with J-J / Q-Q split in two, `royal_jacks` and `royal_queens` (`rule_draft.py:29-33`). They are shuffled and the first eight go to seat 0, the next eight to seat 1, so **no rule is ever offered to both**; seven are left out. Each eight is shown in its dealt order as four pairs (`rule_draft.py:56-72`). `royal_jacks` and `royal_queens` may land with different players, or with nobody.

### 12.2 What is played

When the last pick is in, at once (`server.py:617-625`, `rule_draft.py:105-114`): all eight rules go on for both players. One royal pair drafted: `royal_pairs` on, with `royal_only` `"J"` or `"Q"` in `state.rules`, and only that pair earns a swap. Both: `royal_pairs` on as everywhere else, no `royal_only` key. Then the opening flips begin.

With `royal_only` set the client names and draws the rule as its one pair, everywhere the table shows it (`board.js:1085-1103`, `board.js:1617`, `board.js:4653-4655`, `app.js:1352`):

| Key | Icon | Name | Description |
|---|---|---|---|
| `royal_jacks` | `j.circle.fill` | `J-J: bonus swap` | `A face-up pair of Jacks in a column swaps any two table cards (hands or pile tops), at turn end or the final reveal. Each Jack counts once per game, so a pair needs two unused ones.` |
| `royal_queens` | `q.circle.fill` | `Q-Q: bonus swap` | `A face-up pair of Queens in a column swaps any two table cards (hands or pile tops), at turn end or the final reveal. Each Queen counts once per game, so a pair needs two unused ones.` |

Every other rule's name and description come from `/api/rules` (A §A11), its icon from the client's table (`board.js:18-41`): `angel_numbers` `sparkles`, `king_queen` `paintpalette.fill`, `holdem` `hand.raised.fill`, `v10` `v.circle`, `tricky_straights` `stairs`, `ripped_five` `scissors`, `roman_fives` `building.columns.fill`, `beggars` `questionmark.circle.fill`, `four_kind` `square.grid.2x2.fill`, `poisoned_card` `flag.pattern.checkered`, `suited_rows` `rectangle.split.1x2.fill`, `all_in_color` `circle.lefthalf.filled`, `socialism` `person.2.fill`, `capitalism` `dollarsign.circle.fill`, `colorblind` `drop.fill`, `interlocking_tens` `lock.fill`, `peeking_nines` `eye.fill`, `burn_card` `flame.fill`, `v3` `triangle.circle.fill`, `royal_rows` `rectangle.split.3x1.fill`, `v_color` `chevron.down`; a key it does not know, `star.fill` with the key as its name (`board.js:1112-1113`).

### 12.3 `state.draft`

Null at any other table (`server.py:1598-1601`). Else (`rule_draft.py:116-121`):

| Field | Type | Meaning |
|---|---|---|
| `pair` | [String, String] or null | the two you choose between now; null once you have your four |
| `step` | Int 0–4 | how many you have kept |
| `steps` | Int, 4 | how many there are |
| `picks` | [[String]] by seat | what each player has kept so far: you see the other's as they make them |
| `done` | Bool | both have finished, or the game has gone past it. Stays in the snapshot, true, for the rest of the game |

The table's `message` meanwhile: `Draft your rules: keep one of the two.`, then `Waiting for your opponent to draft their rules.` (`server.py:1438-1440`); the client does not show it under the draft.

### 12.4 Picking

`POST /api/lobbies/{id}/action` with `{"action": "draft_pick", "rule": key, "version": v}` → the snapshot.

| Status | `detail` | When |
|---|---|---|
| 409 | `The table changed. Please try your action again.` | `version` is behind (`server.py:1968-1969`) |
| 409 | `There is no rule draft right now.` | `server.py:1986-1987` |
| 409 | `You have drafted all your rules.` | `rule_draft.py:77-78` |
| 409 | `Pick one of the two rules in front of you.` | `rule_draft.py:79-80` |
| 422 | `Choose a rule to keep.` | no `rule` (`server.py:1988-1989`) |
| 409 | `Draft your rules first: the cards are turned up once both of you have.` | a `flip` sent during the draft (`server.py:2037-2038`) |

**Quirk: two picks at the same moment.** Each pick moves the table's version on, and both players pick at once. A pick sent just before the other's arrives is refused with `The table changed…`; unlike a flip it is not sent again by itself: the client reads the table, shows that message as a toast, and puts the two cards back to be tapped again (`app.js:3870-3880`, `app.js:5433`).

### 12.5 The clock

- One clock of 60 s for the whole draft, started as the game is dealt and not restarted by a pick (`server.py:653-658`). It stands for everyone still drafting: `state.clock.seats` are those with picks to make.
- It runs only while it keeps someone else waiting: with the other player not at the table there is no clock, and it starts afresh when they come (`server.py:645-652`).
- Out of time, each pick still missing is made at random, one of each pair; the draft is done and the opening flips have their own 90 s (`rule_draft.py:83-86`, `server.py:671-675`). The player it was done for sees the toast `Out of time: your move was made for you` (`board.js:1757-1763`).

---

## 13. Rule Draft: the draft on screen

`board.js:1104-1271`, `style.css:11949-12132`. A layer over the whole table while `draft` is there and not done, the status is `playing` and the phase `setup` (`board.js:1127`). The cards are dealt under it.

### 13.1 Layout

- Layer: the whole window, `z-index: 60`, `rgb(0 0 0 / 0.6)`, contents centered both ways, padding `1.6rem` (top and bottom the safe area if larger), scrolling if too tall (`style.css:11953-11963`). It takes every touch: the cards, the gear, the emote button and the rules tags under it cannot be reached. The table's callout is hidden; cards in flight pass under it (`style.css:11972-11974`, `style.css:11341-11344`). Emote pictures show over it.
- Column: `min(52rem, 100%)` wide, `2rem` between its three parts.

| Part | What it holds |
|---|---|
| Theirs, on top | label `${opponent}'s rules`, then a row of 4 places. The whole part at `opacity 0.7` and `scale 0.88` |
| The choice | title, clock, the two cards (or the waiting note), `1rem` apart |
| Yours, at the bottom | label `Your rules`, then a row of 4 places |

- Labels: `700 1.5rem/1.2 var(--text)`, white; `0.6rem` over their row. Rows: centered, `0.8rem` apart.
- Title: `Pick a rule`, and beside it `${i} of 4` (i from 1), smaller and paler. `700 2.2rem/1.2`, white; the count `1.5rem`, `opacity 0.8`, `margin-left: 0.4rem`. Once you have your four: `Rules drafted`.
- Clock: `${seconds}s`, rounded up, `700 1.5rem/1`, white, figures of equal width; `--p2` (red) at 5 or under. Shown only while it runs for you and you still have picks to make (`board.js:1260-1271`); checked every 250 ms.

**A choice card** (`board.js:1111-1117`): a button, `panel c-p1` (at the table `--p1` is *your seat's* color: `board.js:705-706`), the two sharing the width equally, at most `24rem` each, with a white `or` (`700 1.5rem/1`) between them, `0.8rem` apart, both as tall as the taller. Padding `1.4rem 1.1rem`, contents centered in a column, `0.6rem` apart, shadow `0.4rem 0.4rem 0 var(--shadow)`:

1. the rule's icon, 34, a still sticker;
2. its name, `700 1.7rem/1.15`;
3. its description in full, `600 1.3rem/1.3`.

Read as `Keep ${name}: ${description}`. Pressed: `scale(0.96)`, springing back over `0.25s cubic-bezier(0.34, 1.56, 0.64, 1)`; under a mouse, up `0.3rem` and turned `−1deg`.

**A drafted card**: the same panel, small: about `11rem` wide, shrinking to fit four, at least `7.4rem` tall, padding `0.8rem 0.6rem`, radius `1.6rem`, shadow `0.3rem 0.3rem`, icon 22 over the name at `1.25rem`, `0.3rem` apart, no description (a tooltip has it under a mouse; touching it does nothing). In the seat's color: yours `c-p1`, theirs their seat's. **A place not yet filled**: the same size, `0.3rem` dashed border `rgb(255 255 255 / 0.55)`, no fill, no shadow.

**The waiting note**, where the two were once you are done: `Waiting for ${opponent} to finish drafting…`, a `panel c-fw` at most `34rem` wide, `700 1.6rem/1.35`, centered, shadow `0.4rem 0.4rem`.

From 900 px wide (`style.css:12118-12132`): column `min(64rem, 100%)`; choice cards at most `28rem`, padding `1.8rem 1.4rem`, name `2rem`, description `1.5rem`. (The name rule is for every `.draft-name`, but the small cards keep `1.25rem`.)

### 13.2 Motion

Everything below is off with reduced motion: it is simply drawn (`board.js:1199`, `board.js:1221`, `board.js:1134`).

| When | What moves | How |
|---|---|---|
| The draft opens | the shade | fades in, 300 ms `ease-out` (this one is CSS alone: `style.css:11962`) |
| | theirs, title, first card, `or`, second card, yours, one after another | each from `2.4rem` low, `scale 0.86`, `opacity 0`; 420 ms `cubic-bezier(0.22, 1.35, 0.36, 1)`; delays 120 + 55·i ms |
| You keep a card | a copy of it flies from its place to your first empty place, arcing: at 45 % of the time it is 45 % of the way and 24 px higher, halfway to its final size, turned `−5deg`; it ends at the size that fits the place, `opacity 0.4` | 480 ms `cubic-bezier(0.45, 0, 0.25, 1)` |
| | the card itself is hidden at once; the other one and `or` sink `1.2rem`, to `scale 0.9`, and fade | 260 ms `ease-in` |
| | haptic `snap` | at the tap |
| The answer is in | the kept card in its place pops: `scale 0.6`, `opacity 0` → `1.12` at 60 % → `1` | 420 ms `cubic-bezier(0.34, 1.56, 0.64, 1)`, starting 60 ms before the flight lands |
| | the next two (and `or`) rise as on opening | starting 160 ms in, 45 ms apart (0 if no flight is under way) |
| | the count bumps: `scale 1.3`, turned `−4deg`, at 30 % | 500 ms, same spring, as the flight lands |
| You have your four | the waiting note rises the same way | 160 ms in |
| The other keeps a card | it pops into their row, at once; nothing of yours is redrawn | 420 ms as above |
| Both are done | the layer fades away, then the opening flips | 320 ms `ease-in` |

The flight is laid beside the draft, not in it, so it goes on while the answer redraws what is under it (`board.js:1147-1153`, `board.js:1216-1251`).

### 13.3 Input

A tap on a choice card (`app.js:5429-5435`): ignored while a move is on its way or a card is still flying, so one pick at a time. Otherwise the flight starts at once, haptic `snap`, and the pick is sent. Refused: the flight is removed and the two are drawn again as they were (`board.js:1252-1258`), with the server's message as a toast.

There is no undo and no Confirm, whatever the Confirm moves setting.

### 13.4 Watching

A spectator sees the first seat's side at the bottom as `${name}'s rules`, the other's on top, and in the middle the note `${name} and ${name} are drafting their rules…`; no cards to choose, no clock (`board.js:1155-1166`). **Quirk:** the title over it says `Rules drafted` all along.

### 13.5 After the draft

The eight rules show on the table's rule tags and in the rules sheet, as in any game (C1 §6, C2 §9). Opening flips and play are C1's and C2's. The draft's layer is not seen again until the next game, when it opens over the new deal.

---

## 14. Edge cases

| Case | Tutorial | Welcome | LTM sheet | Rule Draft |
|---|---|---|---|---|
| No connection | the button still shows; starting fails with the toast `You're offline.`, or `Can't reach Golf. Check your connection.` when the device thinks it is online (`offline.js:35-39`). It is never dealt on the device (J) | never shown | opens; Play fails as joining any queue does | as any online table (D2 §4, J) |
| Lost mid-way | the table is the server's: reconnecting brings back the same cards; the coach keeps its place (§5.5) | – | – | the clock stops for a player left alone; a player gone 180 s has left |
| Signed out | the whole of it works; progress is on the device, flags go to the guest | shown to the signed out only | works | works |
| Returning player, new device | signed in: the account's percentage (100 hides the button). Not signed in: a newcomer | not shown once signed in | the switches follow the account | – |
| Server restarted | the table is gone (404); start again from step 1 | – | – | the table is gone |
| Leaving part-way | no warning, nothing lost; the button says how far | – | – | – |
| Table left open | `Resume your table` in Start a Game brings it back | – | – | the same |
| Short or narrow screen | the bubble takes whichever side has room, else the edge (§4.3) | clipped, never scrolls | the sheet scrolls | the layer scrolls |
| Reduced motion | no fades; holes and line still follow; the refusal still shakes | all still | the sheet's own rule (B §7) | all still but the shade's fade-in |
| Show tooltips off | no effect on the coach | – | – | no effect |
| Debug server | lessons can be reached the same way | `Show the welcome screen` in Settings | – | the only place it exists today; alone, against Golfbot |

---

## 15. Porting notes

1. **Holes and touches are separate.** On the web the shade never blocks a touch during "do" and "wait" steps, inside or outside a hole, and always does during "tap" steps. The single-move restriction is made by refusing moves (§5.3), not by where one can touch.
2. **Geometry is the window's.** Holes, bubble and line are laid out in window coordinates from the drawn frames of cards (the rotated card, not its slot), in real pixels: 10, 14, 34, 12, 16 and 24 do not scale. Recompute every frame while anything moves.
3. **The shade is inside the table**, over its resting cards, its buttons and cards in flight, under the results, emote pictures, sheets and toasts. Cards in flight must change layer while the coach or the draft is up.
4. **Two clocks of persistence.** `prefs.tutorial` is a setting (device and account, never lowered). `golf-tutor` is per tab and dies with it; natively, keep `{key, step}` at least for as long as the app keeps the table, and throw it away with the table.
5. **The hold is fire-and-forget on the web**: a failed `hold: false` leaves Golfbot waiting for ever (§17). A native client should send it again until it is answered.
6. **The server owns the script**: the cards, the discard made to match, Golfbot's moves, the order of lessons. Do not hard-code the 9 lessons' order or count; do ship words for all 13 rules (§17), so a server that offers others still has its lessons.
7. **"New here" on iOS** means: nothing of Golf stored on this device when the app was opened. Decide it before anything is written, and keep the answer until the player chooses (which the web fails to do: §8.1).
8. The welcome's entrances are `translate`, `scale` and `rotate` laid **over** each sticker's own tilt and drift; the drop's easing overshoots on each of its two parts.
9. Text is sized in `rem`; the table's `rem` differs from the pages' (B §1): the coach, the lessons and the draft use the table's, the welcome and the LTM sheet the pages'.
10. Hover styles (the choice cards' lift, tooltips) have no native equivalent on touch.

---

## 16. Changes since 1.4.0 (`2b39bc0` → `4b87c8f`)

Patch numbers are the release each commit first shipped in (`patches.py`). The commit titled "Patch 1.6.1" was released as 1.7.0 (`4fb6b71`).

### Added

**Tutorial**

- The Tutorial: button under Solve Daily, a table of its own, the coach (1.5.3, `cf7c3d3`) — §2–§6
- `POST /api/tutorial`, the `tutorial` field of the snapshot (1.5.3, `cf7c3d3`) — §3.1, §3.7
- The fixed deal, the discard made to match your flips, a Golfbot that sends no emotes; a staged move points at Confirm; the action buttons pointed out (1.5.3, `f329987`) — §3.3, §3.4, §5.4
- The coach steps aside when the player strays; holes follow the drawn card (1.5.3, `a91ea89`) — §5.2, §4.1
- Golfbot's turn played a step at a time, 1.1 s each; the Tutorial never saved to Match history (1.5.3, `dea1e88`) — §3.4, §3.2
- The drawn-card step covers flipping a card first (1.5.3, `4772d33`) — §6 step 11
- Progress kept as a percentage with the settings, shown on the button, the button gone at 100; a reload resumes the step; the 350 ms tap guard; holes and line followed every frame; the first discard turned over from the go-fish pile (1.5.4, `7b45096`) — §5.5, §5.1, §4.4, §3.3
- What the cards are worth, shown as cards with sticker points (1.5.4, `139128e`) — §6.2
- The button says `Learn the basics in a few turns` until started (1.5.4, `6f2ba26`) — §2.1
- Flags `Tutorial complete` and `Golfbot knows best` (1.5.4, `b15ca41`) — §3.6, H
- The pair step takes only the pair move, with the shake; `Nice! …` waits for a tap; `tutorial-hold`; Golfbot keeps good cards; the green panel; cards in flight under the shade (1.6.0, `5d2d1a9`) — §5.3, §3.5, §3.4, §4
- `Play tutorial` / `Replay tutorial` (1.6.0 in Settings, `31e4301`; on How to Play from 1.7.0, `79d1087`) — §2.2
- The house-rule lessons: the offer before the results, nine lessons, the door and coming back; `tutorial-lesson` and the fields `tutorial_offer`, `tutorial_lesson`, `tutorial_paused` (1.7.0, `79d1087`) — §7
- A burning card is drawn under the coach's and the draft's shade (1.7.0, `5212f91`) — §4.1

**Welcome**

- The newcomer's welcome page, `golf-welcomed`, `/?welcome`, and Settings' `Show the welcome screen` on debug servers (1.6.0, `5d2d1a9`) — §8

**Limited-time modes**

- The intro sheet before Puzzle Rush and Rule Draft, its locked form, `raceIntroHidden` and `draftIntroHidden` (1.7.0, `79d1087`) — §9

**Rule Draft** (in the code from 1.7.0; unreleased, debug servers only)

- The mode, its window, queue, table, draft and screen; `draft_window`, `draft_queue_size`, queue mode `draft`, action `draft_pick`, `state.draft`, `state.rule_draft`, `royal_only` (`af9c190`) — §10–§13
- Its dark blue queue pill and table icon, and the casual queue alerts that name it (`79d1087`) — §11.1, §10.4
- Four picks from eight each (was three from six); the rise, flight, pop and fade; the deal dimmed under it; a debug server seats you against Golfbot (`1fb799c`) — §12, §13.2, §11.1

### Changed

Within the span, so a port from any earlier build must not keep the old form:

- The coach's words were rewritten twice (1.6.0, `331a4c9` and `5d2d1a9`); only §6's are current. `Nice! …` was part of the wait for Golfbot before `5d2d1a9` and is now a step of its own.
- The value cards' ranks stand further in from the card's edge (1.6.0, `331a4c9`), and their marks are drawn in two layers like the table's (1.6.0, `4e9c651`) — §6.2
- With no connection the puzzle's loading line above the Tutorial button says so (1.6.0, `a7847e2`) — §2.1, J
- The welcome's `skip` became `Skip` (1.7.0, `57d3aaa`) — §8.2

### Removed

- The Tutorial button in Settings (there in 1.6.0): removed in 1.7.0, now on How to Play (`79d1087`) — §2.2

---

## 17. Open items

**UNVERIFIED**: none. Everything above was read in the code; the deal, Golfbot's opening flips, the discard chosen for each pair of flips, the nine lesson deals, the draft's keys and the release dates were also checked by running the functions.

**Quirks** (what the web does; reproduce unless the owner says otherwise)

- **Quirk:** the welcome is shown for one page load only, because the flags are stored at start-up (§8.1).
- **Quirk:** if `hold: false` fails, nothing sends it again: the coach goes on to `Now it's Golfbot's turn.` / `Golfbot is thinking…` and Golfbot never moves (`board.js:4832-4835`). A reload does not free it.
- **Quirk:** the holes do not limit touches: in "do" steps the whole table, gear included, is live (§4.1).
- **Quirk:** a step with no wanted move says `That's the move.` of any staged move, so on step 11 throwing away a King is praised too (§5.4).
- **Quirk:** turning up both cards of one column leaves no pair to make, so the lesson on pairs says only to take the discard (§6, step 7), and step 8 says `That's your turn done.`
- **Quirk:** any status but `playing` marks the Tutorial done, so a Tutorial table closed under the player mid-game (left in another tab, say) counts as 100 % (`board.js:5183`).
- **Quirk:** the refusal's shake ignores Reduce motion (§5.3).
- **Quirk:** the offer may come up as early as 750 ms after the last move if the table is redrawn meanwhile, though its results would wait for the cards to settle (`board.js:5112` looks only at the first of the two times).
- **Quirk:** controllers and the keyboard cannot tap a coach's step away: `gamepad.js` has no notion of the coach and the steps have no button to focus. Only the offer's buttons and the door can be reached.
- **Quirk:** the LTM sheet's pill and `Unlocks in …` stand still while it is open; `ltmUnlockShort` can say `60 mins`; and once `Don't show again` is on there is no way to see the sheet again (§9.2).
- **Quirk:** two Rule Draft picks at the same moment: one is refused and must be tapped again (§12.4).
- **Quirk:** the draft covers the gear, so a player cannot leave, send an emote or open the menu until it is over; only the browser's Back does (§13.1). A native app has no Back here: ask the owner whether to leave a way out.
- **Quirk:** a spectator of a draft reads `Rules drafted` over "are drafting their rules…", and the snapshot sends them the first seat's `pair`, though it is not drawn (`server.py:1529`, `rule_draft.py:116-121`).
- **Quirk:** when Rule Draft's week ends, players waiting in its queue are dropped without a word (§11.1).

**Dead**

- **Dead:** the lessons for `holdem`, `tricky_straights`, `beggars` and `four_kind` (§7.6), unless those become House rules again.
- **Dead:** `lessonGo(null)` from a button other than the door (`board.js:5211`): the offer has no button that sends it. The comment that a lesson has "Skip the house rules" (`board.js:4912-4913`) describes an earlier form.
- **Dead:** the comment that the Tutorial is in Settings (`tabs.js:1359`).
- **Dead:** `.ltm-left`'s `margin-top: 1rem`, overruled by `.panel p + p` (§9.2).
- **Dead:** `drafted` in saved games: written, never shown (§11.2).

**For the owner**

1. Will Rule Draft be released on 2026-12-21 as `rule_draft.py:24` says? `RELEASED` is still false at this commit and the date is days away. The port should include it behind `draft_window`.
2. The results of the Tutorial's first game can be seen only by starting a lesson (and leaving it) or finishing all nine: the offer's other way out leaves the table. Intended?
3. Should the Tutorial be playable with no connection on iOS? On the web it is not.
4. Should an app newcomer who reopens the app without choosing be welcomed again?
