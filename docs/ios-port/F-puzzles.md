# Appendix F — Puzzles: Daily Puzzle, Rule Puzzles, Puzzle Rush, PuzzleBot

Verified against commit `4b87c8f` (patch 1.7.0). None of this existed at `2b39bc0` (patch 1.4.0).

Scope: the three puzzle modes and the opponent they share, server and client: how each puzzle is made, chosen, played, marked, scored and kept; every way in from the home screen; what is different at a puzzle's table; every result screen; the add-on rules; Rule Puzzle points, difficulty and levels; Puzzle Rush's window, queue, race and result; what a puzzle needs offline.

Owned elsewhere and only cited: the table itself (C1), moves and gestures (C2), the table snapshot and WebSocket (A), tokens/stickers/panels/buttons/sheets (B), the home screen's pager, dock and Start a Game shell (I), the queue pill's placement and notifications (D1), flags, challenges, records, profiles and Your Deck (H), the offline engine (J), the Tutorial button that sits under Solve Daily (G).

Sources: `puzzle.py`, `rule_puzzles.py`, `puzzle_race.py`, `offline_table.py`, `game.py`, `server.py`, `web/board.js`, `web/tabs.js`, `web/app.js`, `web/ui.js`, `web/style.css`. Every item cites `file:line` at `4b87c8f`. Strings in backticks are verbatim; `**x**` inside one means `x` is bold, and `{x}` is a value.

Conventions used below

- **margin** = your points − PuzzleBot's points. Lower is better; `-5` means you won by 5. Shown with a sign by `puzzleMargin(n)`: `+3`, `0`, `-5` (an ASCII hyphen, not a minus sign) (`ui.js:796-797`).
- **Daily Puzzle table**: `state.puzzle` exists and has no `kind`. **Rule Puzzle table**: `state.puzzle.kind === "move"`. **Puzzle Rush table**: a Rule Puzzle table whose `state.puzzle.race` is set. No other table has `state.puzzle`.
- **House rules / add-ons**: the Rule Puzzle pool splits into nine House rules (always in) and six add-ons (chosen by the player), §8.2.
- `rem` = 10 × `--u`; tokens (`--p1`, `--fw`, `--paper`, …) and color classes (`c-p1`, `c-s5`, …; they set `--c`, `--c2`, `--ct`) are Appendix B's. `--spring` = `cubic-bezier(0.34, 1.56, 0.64, 1)` (`style.css:190`).
- **reduced motion** = the system setting or Settings > Reduce motion (`motion.js:7-11`).

---

## 0. The three modes at a glance

| | Daily Puzzle | Rule Puzzle ("Play Puzzles") | Puzzle Rush |
|---|---|---|---|
| What | one whole hand, a set number of moves each | one move, one rule | the same rule puzzles raced by 2–8 players for 60 s |
| PuzzleBot | plays, with Golfbot's search | never moves; its hand counts | never moves; its side of the table is replaced by the race |
| Deal | the same for everyone, all day, every try | a new one each time, for your level | the same list for everyone in the race |
| Judged on | actual final margin | **average** margin of the move made, so luck is ruled out | as a Rule Puzzle |
| Replays | unlimited, same deal; best margin counts | each is played once, then the next | next one is dealt automatically |
| Reward | a place on the day's board; flags; a record | 0–10 points toward a level | race points only, nothing kept |
| Accent color | `c-p1` (blue on Original) | `c-p4` (purple on Original) | `c-s5` (dark blue on Original) |
| Symbol | `puzzlepiece.fill` | `puzzlepiece.fill` | `flag.pattern.checkered` |
| Table name (`state.name`) | `Daily Puzzle #{n}` | `Puzzles` | `Puzzle Rush` |
| Offline | no | **yes** | no |
| Source | `puzzle.py`, `server.py:4471-4517` | `rule_puzzles.py`, `server.py:4519-4562` | `puzzle_race.py`, `server.py:4564-4765` |

All three tables are `solo: true`, two seats, `best_of: null`, `score_preview: false`, `show_odds: false`, no move clock (`Room.timed` is false for a puzzle, `server.py:594-601`), no void offer between people, never on the Watch tab (`server.py:5123-5124, 5177-5181`), never in Match history, no solo streak (`server.py:1545`).

### 0.1 Constants

| Constant | Value | Meaning | Source |
|---|---|---|---|
| `FIRST_DAY` | 2026-11-24 | Daily Puzzle #1 | `puzzle.py:34-35` |
| `BOARD_SIZE` | 50 | most rows on a day's board | `puzzle.py:36` |
| `CANDIDATES` | 10 | deals tried for a day | `puzzle.py:37` |
| `PUZZLE_ROWS` / `PUZZLE_MOST` | 8 / 50 | rows fetched per page on the home card / at most | `tabs.js:1513-1514` |
| `RULES` | 15 keys | what a Rule Puzzle may be about | `rule_puzzles.py:42-44` |
| `TOP` | 3 | best moves listed | `rule_puzzles.py:72` |
| `TOLERANCE` | 0.02 | moves this close are equal | `rule_puzzles.py:71` |
| `POINTS_PER_LEVEL`, `LEVEL_STEP`, `LEVELS_PER_STEP` | 10, 2, 10 | the level curve (§9.3) | `rule_puzzles.py:1053-1054` |
| `AHEAD` | 6 | puzzles of each rule the server keeps made | `server.py:1030` |
| `RESULTS_DELAY`, `RESULTS_SETTLE` | 750, 350 ms | last move → result (§7.1) | `board.js:2601-2602` |
| `PUZZLE_TIP_MS`, `PUZZLE_TIP_FADE` | 5000, 320 ms | the prompt shown with tooltips off | `board.js:1973-1974` |
| `PZ_LEVEL` | wait 620, gap 190, flight 620, levelUp 760 ms | points into the level bar | `board.js:3266` |
| `DURATION`, `GATHER`, `AWAY`, `KEEP` | 60, 5, 8, 600 s | Puzzle Rush (§13) | `puzzle_race.py:40-44` |
| `MIN_PLAYERS`, `MAX_PLAYERS` | 2, 8 | racers | `puzzle_race.py:43` |
| `RACE_FLASH` | 650 ms | a race puzzle's points shown before the next | `board.js:2868` |
| `RACE_POINTS` | wait 380, flight 460 ms | points flying to your score | `board.js:3050` |

---

## 1. PuzzleBot

PuzzleBot is Golfbot under another name, avatar and profile (`server.py:4506-4508`, `avatars.py:38-39, 44`).

| | Value | Source |
|---|---|---|
| Seat | 1 (yours is 0) | `server.py:4504-4505` |
| Name | `PuzzleBot` | `server.py:4505, 4551, 4603` |
| Avatar id / symbol | `puzzlebot` / `puzzlepiece.fill`, not selectable by players | `avatars.py:39` |
| Profile id | `bot:puzzlebot` | `server.py:4507` |
| Name on the score tag | breaks between its words when too long: `Puzzle` / `Bot` | `board.js:1856-1857` |

**What it does.** At a Daily Puzzle it plays its seat with the live Golfbot search: one step every 0.45 s, 0.1 s for a Beggars guess (`server.py:2631-2698`). At a Rule Puzzle and in Puzzle Rush it makes no move and takes no bonus swap (`game.py:1081-1082`); its six cards lie face up and count toward the margin, except in Poisoned Card puzzles, where 1 to 4 of them are face down (§8.4).

**What it says.** PuzzleBot has no lines of its own. It only sends the three emotes Golfbot sends, by the same rule (`bot_reaction`, `server.py:1371-1393`, constants `server.py:65-69`):

| Emote id | When |
|---|---|
| `laughing` | the points showing swung toward PuzzleBot by ≥ 8, or by ≥ 5 with the lead changing hands |
| `shocked` | they swung toward you by ≥ 5 and the lead changed hands |
| `nervous` | they swung toward you by ≥ 8 and the lead did not change |

Each qualifying swing has a 40 % chance, at most one per 60 s per table, shown 0.9 s after the move and for 4 s (`server.py:62, 2615-2629`). It applies to your own move too, so a Rule Puzzle's single move can draw a reaction under the result (the check is only `room.solo`, `server.py:1378`; `react_later` accepts a `finished` table, `server.py:2625`). On the result screen the bubble still shows at its place on the table, because a puzzle's result has no player tiles to carry it (`board.js:2250-2256`). How emotes look: C1.

**Its tag and sheets.** Tapping PuzzleBot's score tag opens the player sheet with the puzzle's info block (§6.5, §10.6) above its profile. Its profile (`GET /api/profile?player=bot:puzzlebot`) carries `puzzle: {"attempts": Int, "players": Int, "today": Int}`, the Daily Puzzle attempts made against it (`server.py:3493-3496`, `puzzle.py:343-348`), drawn as three rows (`tabs.js:3563-3566`):

| Color, symbol | Label | Value and unit |
|---|---|---|
| `c-p1`, `puzzlepiece.fill` | `Puzzle Attempts` | attempts, `try` / `tries` |
| `c-p3`, `calendar` | `Attempts Today` | today, `try` / `tries` |
| `c-p2`, `person.2.fill` | `Players Faced` | players, `player` / `players` |

Rule Puzzles and Puzzle Rush are not counted there.

---

## 2. Ways in

| From | Control | Does | Source |
|---|---|---|---|
| Play tab, Daily Puzzle section | `Solve Daily` | intro sheet (§5) or straight to the table | `tabs.js:1354-1356, 1582` |
| Start a Game list | `Play Puzzles` | a Rule Puzzle at once, no sheet | `tabs.js:1384-1387, 2175` |
| Start a Game list | `Puzzle Rush` | intro sheet, queue, leave the queue, or locked sheet (§14.3) | `tabs.js:1367-1378, 2177` |
| A friend's profile → Challenge | `Puzzle Rush` | a private two-player race (H; contract §13.6) | `app.js:1454-1468` |
| Friends card, friend row | binoculars | watch a friend's puzzle (§16.4) | `tabs.js:2002-2007` |
| URL `/puzzle` | — | the Play tab | `app.js:5675` |
| URL `/lobby/{id}` of an offline puzzle | — | home: an offline puzzle is not kept | `app.js:5682` |
| Any Rule Puzzle result | `Next puzzle` | §11 | `board.js:2812` |
| Table menu | `Restart the puzzle` / `Skip to another puzzle` | §6.6, §10.7 | `app.js:2744-2746` |

**Leaving what you are at.** Starting any puzzle while seated elsewhere runs `abandonExisting()` first: a Ranked or tournament table, or a guest's Practice, asks in the leave dialog; everything else, including another puzzle, just leaves with `POST /api/lobbies/{id}/leave` (`app.js:3400-3433`). Leaving a puzzle never asks. The server refuses a start while you still hold another seat: 409 `Leave your current table before starting the puzzle.` / `… before starting a puzzle.` / `… before joining a race.` (`server.py:4299-4304, 4494, 4545, 4728`).

**A queue place is kept.** Starting the Daily Puzzle or a Rule Puzzle does not take you out of the Ranked, Quick Play or Rule Draft queue; a match found is offered over the puzzle and accepting it puts the puzzle away (`server.py:4498-4499, 4549`). Joining Puzzle Rush does leave the queues (`server.py:4736-4737`).

The `Play Puzzles` button in Start a Game: `btn c-p4 start-mode`, `puzzlepiece.fill` at 30 on both sides (the right one mirrored), no sub line (`tabs.js:2156-2161, 2175`); `min-height: 6.4rem; font-size: 2.2rem; box-shadow: 0.3rem 0.3rem 0 var(--shadow)` (`style.css:7596-7600`). It sits below `Play Solo` and above `Rule Draft` / `Puzzle Rush`.

---

## 3. Daily Puzzle: the hand, the day and the score (server)

### 3.1 The hand

A two-player game, seats 0 (you) and 1 (PuzzleBot), one 52-card deck from a fixed seed (`puzzle.py:131-134`, `game.py:178-278`):

- You always go first. There is no opening flip: play starts in phase `choose` with the day's face-up cards already turned, the same slots every try (`game.py:269-278`). `last_move` is `The puzzle is dealt.`
- Each side has `moves` turns (2 to 7). PuzzleBot's last move ends the hand.
- **Turning your last card face up, by a flip or a swap, ends the hand at once**, with no reply from PuzzleBot. PuzzleBot turning up its own last card ends nothing (`game.py:1023-1040`).
- The deck is never reshuffled. If it runs out the hand ends (`game.py:805-806, 1029`).
- At the end every card of both hands is turned up and scored. Unlike a normal game's final reveal, rows completed by that reveal **do** earn their Angel numbers (`game.py:1073-1079`). J-J / Q-Q pairs made by it earn their final bonus swaps as usual, for both sides, each resolved before the hand is over (`game.py:1082-1089`).
- No final turns, and no Socialism, Capitalism, locks, peeks or burns (`game.py:373-375, 632, 651-661`). Their rules are never in a Daily Puzzle's set (`puzzle.py:59-61`).

### 3.2 Days and numbers

A day runs midnight to midnight in the **server's** time zone (`puzzle.py:22, 41-42`). Number = days since 2026-11-24, plus 1 (`puzzle.py:45-46`): 2026-12-18 is #25. `day` travels as ISO `"2026-12-18"`.

Today's and tomorrow's puzzles are made ahead, checked every 30 minutes (`server.py:4432-4441`). Once made, a day's spec is stored and never changes (`puzzle.py:260-264`).

A table keeps the day it was dealt for. Trying again after midnight deals, counts and records **yesterday's** puzzle again (`Room.start_puzzle` reuses `self.puzzle["spec"]` and `["day"]`, `server.py:832-842`); only starting from the home screen gives the new one.

### 3.3 Themes

The thirteen themes come round in a shuffled order, a new order each round, never the same theme two days running (`puzzle.py:98-109`). Every puzzle also has `royal_pairs` on (`puzzle.py:62, 116-117`).

| Key | `name` | `blurb` | Rules in play (with `royal_pairs`) | Moves each may be | Face up each |
|---|---|---|---|---|---|
| `royal_court` | `Royal Court` | `Jacks and Queens earn swaps; Kings and Queens score by color` | royal_pairs, king_queen, all_in_color | 3–6 | 2 |
| `poker_night` | `Poker Night` | `Make a poker hand: a flush, a straight, four of a kind` | royal_pairs, holdem, four_kind, suited_rows | 4–7 | 2 or 3 |
| `angel_numbers` | `Angel Numbers` | `Rows of 6s to 9s, and Vs that divide your score` | royal_pairs, angel_numbers, v10, roman_fives | 3–6 | 2 or 3 |
| `straight_lines` | `Straight Lines` | `Rows that run up, run down, or keep to one suit` | royal_pairs, holdem, tricky_straights, suited_rows | 3–6 | 2 or 3 |
| `beggars_banquet` | `Beggars' Banquet` | `Guess the card before it flips; four of a kind moves into place` | royal_pairs, beggars, four_kind | 3–6 | 2 |
| `seeing_red` | `Seeing Red` | `Colors and suits decide it: red rows hurt, black rows help` | royal_pairs, king_queen, ripped_five, suited_rows, all_in_color | 3–6 | 2 or 3 |
| `high_fives` | `High Fives` | `Fives and Vs: the ripped 5, V2 and the V10 engine` | royal_pairs, v10, tricky_straights, ripped_five, roman_fives | 3–6 | 2 |
| `sprint` | `Sprint` | `Only a few moves each to make count` | royal_pairs, v10, four_kind | 2–3 | 3 |
| `blind_draw` | `Blind Draw` | `House rules, every card face down` | the nine House rules | 4–7 | 0 |
| `open_book` | `Open Book` | `House rules, four cards face up each, and only a few moves` | the nine House rules | 2–4 | 4 |
| `everything` | `Everything Goes` | `Every rule in the book at once` | every rule but socialism, capitalism, interlocking_tens, peeking_nines, burn_card | 3–6 | 2 |
| `pure_golf` | `Pure Golf` | `Nothing but the Jack and Queen swaps: just the lowest hand` | royal_pairs | 3–6 | 2 or 3 |
| `house` | `House Rules` | `The House rules, as you know them` | the nine House rules | 3–6 | 2 |

(`puzzle.py:63-90`.) A spec whose theme key is unknown to the server is named `Daily Puzzle` with an empty blurb (`puzzle.py:141-145`).

### 3.4 How the day's deal is chosen

Ten seeded deals of the theme, each with a face-up count drawn from the theme's, are played out by the bot at every number of moves the theme allows, once "careful" (search) and once "greedy" (best-looking move now) (`puzzle.py:112-128, 157-190`). The kept one has the highest `fun` score (`puzzle.py:193-223`):

`1.2 × clamp(careful − greedy, 0, 25) + 10 × theme rules you set off + 3 × theme rules either set off`, −15 if the theme has rules and you set off none, +10 if 0 < careful ≤ 25, −5 if careful ≤ 0, −8 if greedy > 10, −6 if careful < −10, −8 × unused moves. (Here margins are PuzzleBot's points − yours, squashed to ±40.)

A native app never needs this: the server sends the finished spec. It is listed so nobody re-derives a deal on the device.

### 3.5 Attempts, bests, rank, streak

- **An attempt is counted when dealt**, finished or not (`server.py:841-844`, `puzzle.py:266-271`).
- A finish records your margin if it beats your best for that day. `new_best` is true on your first finish of the day whatever the margin, and on any strictly lower margin after it; equalling your best is not a new best (`puzzle.py:273-289`).
- **Board**: best margins, lowest first; ties go to whoever reached it first (`puzzle.py:291-298`).
- **Rank** = 1 + the number of players with a strictly lower margin, so tied players share a rank (`puzzle.py:350-362`).
- Everyone counts: signed in as `account:{id}`, a guest as `browser:{id}` (`server.py:4443-4444`). Signing in does not move a guest's scores to the account.
- Row names and avatars: an account's are looked up as they are now; a guest's are as they last played (`server.py:1496-1510`). `mmr` and `provisional` appear only for players with a finished Ranked series (`server.py:1513-1517`).
- Day streaks and first places feed the Daily Puzzle streak record, and the `Daily grind` and `Puzzle Master` flags (§16.3; `puzzle.py:300-334`).

---

## 4. Daily Puzzle on the Play tab

The first section of the Play tab, under the patch-notes chip and the notifications slot and above Friends (`tabs.js:1477-1484`; the tab itself is I). Offline, the whole tab is replaced by the offline screen (§15, J).

### 4.1 Data

`GET /api/puzzle?limit={n}` with the tab's other two requests; `limit` = `max(8, rows already loaded)` (`tabs.js:815-821`). The Play tab's 20-second refresh asks only for friends, not the puzzle (`tabs.js:876-889`), so the board updates when the tab is loaded or revisited, not while it sits in front. Shape: §17.1.

### 4.2 Layout

`.puzzle-section`: a column, `gap: 1.6rem` (`style.css:7643-7647`), holding:

1. **Title**: the arched tab title `Daily Puzzle #{number}`, set at `max(1.8, 34 / (length × 0.6))` rem when longer than 15 characters, which it is with any two- or three-digit number (`tabs.js:39-43, 1581`).
2. **Sub line**, in order of precedence:

| Condition | Text |
|---|---|
| you have a best today | `Your best: {margin} · #{rank} · can you do better?` (the ` · #{rank}` part only with a rank) |
| no finish yet today | `In {moves} moves, get the lowest margin vs PuzzleBot` |

(`tabs.js:1576-1578`.)

3. **`.puzzle-row`**: a grid `auto 1fr`, `gap: 1.4rem`, both the same height (`style.css:7648-7654`).
   - Left, your starting hand, 3 × 2 cards of 4.411 × 6.15 rem, `gap: 0.6rem`: face-up cards drawn as faces, the rest as backs (`tabs.js:1571`, `style.css:6942-6944, 7655-7672`). A still picture, not tappable. Each card enters with `row-in 0.45s var(--spring)` delayed `i × 45ms`.
   - Right, the **Best Margins** box: `.boxed c-p1` with `Best Margins` on its top edge, `min-height: 11rem`, no padding of its own; the list scrolls inside it and fills the hand's height (`tabs.js:1574`, `style.css:7676-7709`).
4. **Solve Daily** button (§4.4).
5. The Tutorial's button, until the Tutorial is done (G; `tabs.js:1564-1567`).

Loading (nothing fetched yet): title `Daily Puzzle`, no sub line, and in place of the rest `Dealing today's puzzle…`, or with no connection `You're offline. Today's puzzle needs a connection.` (`tabs.js:1570`, `offline.js:41`).

### 4.3 Best Margins rows

`.pb-list`: column, `gap: 0.8rem`, `padding: 1.6rem 1rem 1rem`. Each row: grid `auto 1fr auto`, `gap: 0.5rem`, `min-height: 2.4rem`, entering with `row-in 0.4s var(--spring)` delayed `min(i, 6) × 50ms` (`style.css:7691-7725`, `tabs.js:1495-1511`).

- Avatar sticker at 19, then the name (`700 1.5rem`, one line, ellipsis), then the margin in sticker numerals (`700 1.7rem`, `--sw: 0.5rem`).
- Before the name: your star on your own row, the friend mark on a friend's. After it, small and gray (`0.8em`): their MMR, with `?` when provisional.
- The first row is gold: avatar `--p3b` inside `--p3`, margin filled `--p3`. The others use the box's blue.
- A row with an `id` (every account and guest) is a button that opens that player's profile, VoiceOver label `{name}'s profile`.
- Nobody yet: `No scores yet.` line break `Be the first!`, centered in the box (`tabs.js:1496`, `style.css:7711-7714, 7764-7769`).
- More to come (`0 < loaded < min(players, 50)`): a last line `Loading…`. When the list is scrolled to within 40 px of its end the next 8 are fetched with `GET /api/puzzle?limit={loaded + 8}` (max 50) and only the new rows are added; a failed fetch is retried at the next scroll to the end; a fetch that brings nothing new removes the line (`tabs.js:1513-1554`).

The rows here show no place numbers and no tries; the result screen's do (§7.4).

### 4.4 Solve Daily

`btn c-p1 solve-btn`, `min-height: 6.4rem; font-size: 2.2rem`, `puzzlepiece.fill` at 30 on both sides, the right one mirrored. Label `Solve Daily`; until your first finish today a second line `No score yet!` (`1.4rem`, `margin-top: 0.4rem`) (`tabs.js:1579-1582`, `style.css:7770-7777`). Having tried without finishing still reads `No score yet!`.

Tap → `startPuzzle()` (`tabs.js:1589-1595`): shows the intro sheet (§5), unless it is hidden for today, then enters.

`enterPuzzle()`: leave the current table if any, `POST /api/puzzle` with `{}`, enter the table (`tabs.js:1676-1681`).

---

## 5. Before the Daily Puzzle: the intro sheet

A sheet (`c-fw`), titled `Daily Puzzle #{number}`, with Close (`tabs.js:1599-1608`).

1. A blue panel (`panel c-p1`), heading `puzzlepiece.fill` + `Today's puzzle` (`app.js:2307-2316`). Paragraphs, `0.8rem` apart (`style.css:10973-10975`):
   - `**{theme name}**: {blurb}.` (bold name; without a blurb just the name and a full stop).
   - `{face_up} of your cards start face up. Everyone plays the same deal, and a new one comes at midnight.` With Blind Draw this reads `0 of your cards start face up. …`.
   - `Turning your last card face up ends the hand at once, however many moves are left.`
   - `Rules in play:` then a disc-bulleted list of the rules' names in bold (`padding-left: 2.4rem`, items `0.2rem` apart, `style.css:10977-10984`). With none: `No optional rules: base scoring only.` (cannot happen today: `royal_pairs` is always on).
   - In the panel's blue, `1rem` below: `Previewing point values before confirming moves is disabled... do the math and figure out the best move!` (`style.css:11309-11312`).
2. A switch row, `eye.fill`, `Don't show again today`, value `On` / `Off` (`tabs.js:1597-1598`). It stores the puzzle's `day` in the preference `puzzleIntroHidden` (or clears it), so it lasts until the next day's puzzle and follows a signed-in account (`tabs.js:1389-1393`, `ui.js:360`).
3. `Play puzzle` (`btn c-p1 solve-btn`, puzzle pieces both sides): closes the sheet and enters (`tabs.js:1406-1410`).

The number of moves is **not** stated on this sheet. The sheet is never shown when trying again from the table.

---

## 6. The Daily Puzzle's table

An ordinary two-player table (C1, C2) with these differences.

### 6.1 No previews

`score_preview` and `show_odds` are off and cannot be turned on: staging a move shows no "New score", the rules tag keeps its current reading, and no rule is ever marked `one move away` (`server.py:517-525, 1677-1678`). `POST …/preview` answers 403 `The host turned off score previews at this table.` (`server.py:4994-4995`); a client must not call it. The score tags still show each hand's points as they stand.

### 6.2 Moves left on the score tags

The band under each score tag says how many moves that side has left whenever it is not that side's turn (`board.js:1815-1832`):

- PuzzleBot: `{n} left`, with `n = game.bot_moves_left`.
- You: `{n} left`, with `n = bot_moves_left`, less 1 while it is PuzzleBot's turn (never below 0).
- On a side's own turn the usual `Your turn` / `Their turn`.

`bot_moves_left` = `puzzle_moves` − moves PuzzleBot has made (`game.py:1062-1067`). (`Up next` belongs to tables of three or more, `board.js:1668-1671`.)

### 6.3 Prompts

The normal prompts (C1). No difficulty and no hint line: those are Rule Puzzles' (§10.1).

### 6.4 Rules sheet

The normal rules sheet with no `Match` block, as at every puzzle (`board.js:4717`).

### 6.5 The name-tag sheet's block

Tapping a name tag opens the player sheet; its series block becomes (`app.js:3714-3726`):

- Heading `Daily Puzzle #{n}`.
- Pills: `{total} moves each`; `All face down` or `{n} face up each`; the rules pill, a button to that player's rules sheet, reading `House rules`, or `{n} rules in play` / `1 rule in play`, or `Vanilla`, with a chevron.
- Lines: the theme's blurb; then for you `You get {total} moves, as PuzzleBot does`, for PuzzleBot `PuzzleBot makes {total} moves, then the hand ends`, for someone you are watching `{name} gets {total} moves, as PuzzleBot does`; then, on the player's side only, `Your last card turned face up ends the hand at once` (`Their last card …` when watching).
- A total line `Moves left` / `{n} moves` (`1 move`), counted as in §6.2.

Your own seat has no profile id at a puzzle table (`player_ids[0]` is null: `participants[0]` is `None`, `server.py:4507`), so your sheet shows this block alone; PuzzleBot's shows it above its profile (`app.js:3759-3784`).

### 6.6 Table menu

Title `Daily Puzzle #{n}`, sub line `Try {n} · Same deal every try` (`app.js:2717-2718`; `state.round` is your attempt count, `server.py:1585-1586`). Besides the usual rows (D1): `How to play the daily puzzle` (§12.1) in place of How to play, no invite link, and `Restart the puzzle` (`arrow.clockwise`, `c-p1`) (`app.js:2746`).

**Trying again**, from the menu or the result: closes any sheet and sends `POST /api/lobbies/{id}/action` `{"action": "retry", "version": v}` (`tabs.js:1349-1353`, `server.py:1991-1994`). The same deal comes back at the same table, the attempt is counted, emotes are cleared, `round` goes up by one and the new deal animates in like a new game (C1). It is allowed mid-hand.

### 6.7 Leaving

`Leave table` and `Quit` leave at once, no question. The table is destroyed (`server.py:5298-5307`); an unfinished try is lost but stays counted.

---

## 7. The Daily Puzzle's result

### 7.1 When it comes up

The last move, the final reveal and any burn play out first: the result waits until 750 ms after the finishing state arrived **and** until every card has come to rest plus 350 ms (`board.js:2692-2708`; `tableSettleIn`, `motion.js:195-204`). Arriving at an already finished puzzle shows it at once. Once up it stays up. Any card still lifted or staged is first set back down (`board.js:2661-2676`).

### 7.2 Layout

A dim scrim over the table (`z-index: 85`, fading in over 0.4 s) and over it the floating result (`z-index: 86`), centered, `width: calc(100vw - 2.4rem)`, `max-width: 50rem` (on screens ≥ 760 px: `42.4rem`), a column with `gap: 1.2rem`, scrolling as a whole if taller than the screen, entering with `summary-in 0.5s var(--spring)`: from scale 0.5, −4°, transparent (`style.css:4602-4616, 4760-4765, 4918-4949, 6274-6279`). Top to bottom: title, leaders card, the panel.

### 7.3 Title

| `last.new_best` | Word | Mood | VoiceOver |
|---|---|---|---|
| true | `New Best!` | win: yellow `--p3`, letters pop in and hop | `New best margin!` |
| false | `Not a Best` | lose: `--sad`, letters drop and slump | `Not a best margin this time` |

Under it, white with a dark outline: `You {score} pts · PuzzleBot {bot} pts`. A `puzzlepiece.fill` at 26 stands either side of the word, tilted −8° and 8°, the right one mirrored, in the word's colors (`board.js:2711-2718, 2733-2735`; `style.css:4775-4907, 5041-5068`). Beating PuzzleBot is not what decides the mood; beating **your best** is. Haptic: `win` or `lose`, once, as it appears (`board.js:2604-2612`).

Letter motion (B has the sticker primitive): win `win-pop 0.55s` from scale 0, −24°, letter `i` delayed 60 ms × i, then three hops over 3 s; lose `lose-drop 1.4s` delayed 80 ms × i, then an endless 2.8 s sag. Reduced motion: no letter animation (`style.css:6453-6494`).

### 7.4 Leaders card

A white card (`.eval-chart .pz-leaders`, border `0.3rem` `--black`, radius `2rem`) captioned `Today's best margins` and, small at the right, `lower is better` (`board.js:2732`). Rows as §4.3 but ranked (`tabs.js:1485-1508`, `style.css:8800-8887`):

- Place number first (gray, `700 1.7rem`), tied margins sharing a place (1, 1, 3).
- Avatar drawn to fit a 4 rem column; name `2.1rem` in `--black`; under it, gray, `{n} try` / `{n} tries`; margin `2.6rem` with a small `pts`.
- Exactly four rows show (`5.2rem` each); the rest, up to 50, scroll inside, always coming to rest on a whole row (scroll snap).
- A tap opens the player's **profile page** (not the in-table sheet), with Back returning to the table (`app.js:5370-5375`).
- With nobody finished (impossible after your own finish unless the save failed): `No scores yet.` / `Be the first!`

### 7.5 Panel

`panel c-fw` (`board.js:2720-2737`):

- `Daily Puzzle #{n} · Same deal every try`, centered, `700 1.4rem`.
- Two tiles: this try's margin in blue over `This try`; your best in yellow over `Best today · #{rank}` (or `Best today` with no rank), with a small yellow trophy before it when this try set it. Values are sticker numerals plus `pts`; a missing best shows `–`.
- Buttons: `Quit` (`rectangle.portrait.and.arrow.right`), the wide blue `Try again` (`arrow.clockwise`), and `View` (`binoculars.fill`, VoiceOver `View the board`).

**View** puts the result away so the finished table can be studied; a small blue `Results` button with an up chevron brings it back (`board.js:2721-2722`, `app.js:5131-5136`). It sits at 43 % of the table's height from the bottom (`style.css:5381-5392`).

A tap anywhere on the dimmed table, or on the result outside its cards and buttons, does the same as View (`app.js:5005-5016`).

There is no emote drawer on a puzzle's result (Puzzle Rush's has one). When the next deal arrives a puzzle's result is simply gone, with none of the 220 ms fade other games' results have: `renderPuzzle` empties the panel itself and never reaches `leaveSummary` (`board.js:2687-2691, 3428, 3607-3621`).

**Quirk**: putting a result away is remembered for as long as you stay at that table. `board.summaryHidden` is cleared when a table is mounted (`board.js:719`) and, in other games, when play resumes (`board.js:3432`), but not at a puzzle's table. So View, then Restart or Skip from the table menu, and the next result comes up as the small `Results` button only.

After a finish the client also refreshes flags 700 ms later and records 900 ms later (`app.js:3569-3576`), so a flag earned may be announced over the result (H).

---

## 8. Rule Puzzles: the move, the rules and the marks (server)

### 8.1 What is played

You are dealt a table mid-hand: your six cards with 2 to 6 face up, a discard, a 39-card go-fish pile and PuzzleBot's hand. **Exactly one rule is on.** You make one ordinary turn; then every card is turned up and scored (`rule_puzzles.py:1000-1004`, `game.py:261-268, 1023-1040`).

"One move" is one turn, which may take several actions: flip then decide, go fish then place, and, for two of the rules, what the turn earns:

| Rule | Extra action after the turn |
|---|---|
| `royal_pairs` | a J-J or Q-Q column you made earns a bonus swap of any two table cards, PuzzleBot's included (phase `bonus`, `swap` with two `refs`); a pair that swap makes earns another. PuzzleBot never gets one (`game.py:1081-1089`) |
| `burn_card` | if your score showing is ≥ 30 once the move is made, you burn one card, in either hand or the top discard, before the reveal (phase `burn`, `pick` with one ref) (`game.py:659-662, 678-681, 722-727`) |

Poisoned Card: a move that turns up your last face-down card goes out and costs you 1 point (`game.py:1028-1037`).

The phases, legal moves and gestures are the normal table's (C2).

### 8.2 Which rules

| Group | Keys, in the order sent | 
|---|---|
| House rules (always in) | `angel_numbers`, `king_queen`, `v10`, `ripped_five`, `roman_fives`, `suited_rows`, `all_in_color`, `poisoned_card`, `royal_pairs` |
| Add-ons (chosen) | `holdem`, `tricky_straights`, `colorblind`, `v3`, `royal_rows`, `burn_card` |

(`rule_puzzles.py:42-54`.) The client sends its chosen add-ons with every request for a puzzle; unknown keys are ignored, more than 40 is a 422 (`server.py:166-169`). Names and descriptions come from the rules catalogue (A).

### 8.3 What a move is worth

A move's value is the **margin it gives on average** over every card that could turn up, told to one decimal (`rule_puzzles.py:686-689`). The cards face down are treated as unknown: neither the marks nor any text gives away a hidden card. The best value is the lowest.

Every decision of the turn is marked before it is played, against the best available at that point (`server.py:2066-2078, 2108-2109`, `rule_puzzles.py:612-648`). The result (`rule_puzzles.py:1037-1050`, `server.py:846-888`):

- `loss` = points given up on average, summed over the decisions.
- `best` (Correct) = `loss ≤ 0.02`.
- `top3` (Almost) = best; or the first decision that left the best line was among the best three there **and** nothing more was given up after it. Going fish as a top-3 move and then putting the drawn card in a poor place is not a top-3 play.
- Equal moves share a place. A flip of a face-down card and the discard put straight on it are told as one move when they come to the same.

**What is told** is the decision where the play first left the best line, or the first decision if it never did: its text, value, place and the best three at that point. If points were given up twice, the play is told as one move, `Go fish then discard draw (K♠)`, its value is the first decision's plus everything given up later, it has **no place**, and no row of the best three is marked as yours (`server.py:862-870`, `rule_puzzles.py:1017-1034`).

### 8.4 How deals look

Useful for test data; the server makes them (§9.4).

- Face up in your hand: 6 for `royal_pairs`, 5 for `poisoned_card`, otherwise 2 to 6 (`rule_puzzles.py:875-877`).
- PuzzleBot's hand is all face up, except `poisoned_card`, where 2 to 5 are face up and 1 to 4 face down (`rule_puzzles.py:895-897`). A face-down card of its is never named in a move.
- Each puzzle has one best first move standing at least 0.4 points clear of the next; two equal best moves are allowed (`rule_puzzles.py:906-917`).

### 8.5 Moves in words

The server sends each move as `text` (plain) and `parts` (a list of strings and cards), so the client never composes one. `parts` items:

| Item | Meaning | Drawn as |
|---|---|---|
| `String` | words, spaces included | as is; every `-` becomes a non-breaking hyphen (U+2011) so `face-down` never breaks |
| `{"card": "7♣"}` | the discard or the drawn card | `7` + a suit sticker (§11.4) |
| `{"owner": 0 or 1, "slot": 0–5, "card": "K♥" or null}` | a card on the table | a little hand with that slot filled, then ` (K♥)`, or ` card` when it is face down |

(`rule_puzzles.py:215-223`, `board.js:2741-2771`.) In `text` the same card reads `top left card (K♥)`; positions are `top left`, `top middle`, `top right`, `bottom left`, `bottom middle`, `bottom right`.

Every sentence (`rule_puzzles.py:220-284`; `X` = a table card as above, `7♣` the discard, `Q♦` the drawn card):

| Situation | Text |
|---|---|
| discard onto a face-up card | `Swap discard (7♣) with X` |
| discard onto a face-down card, where flipping first is not the same | `Swap discard (7♣) with face-down X` |
| discard onto a face-down card otherwise; or a flip always best followed by the swap | `Flip X then swap with discard (7♣)` |
| a flip always best left alone | `Flip X and don't swap` |
| a flip always best followed by a draw | `Flip X then go fish` |
| a flip whose follow-up depends on the card | `Flip X, then decide` |
| draw | `Go fish` |
| holding a draw | `Swap draw (Q♦) with X` · `Discard draw (Q♦)` · `Flip X then swap with draw (Q♦)` · `Flip X and discard draw (Q♦)` · `Flip X, then decide` |
| after a flip (X now names the card) | `Flip X then swap with discard (7♣)` · `Flip X and don't swap` · `Flip X then go fish` |
| after a flip and a draw | `Flip X then swap with draw (Q♦)` · `Flip X and discard draw (Q♦)` |
| burn | `Burn discard` · `Burn X` · `Burn PuzzleBot's X` |
| bonus swap | `Bonus swap: X with PuzzleBot's X` (either side may be `discard` or `top of go-fish pile`) · `Bonus swap: nothing that changes either hand` |
| a Poisoned Card move that goes out | ` (goes out)` added at the end |
| given up twice | `{first} then {second}`, the second starting lower case |

---

## 9. Difficulty, points and levels (server)

### 9.1 Difficulty

A puzzle's **spread** is the average distance, in points, from its best first move to its next three (fewer if there are fewer). The smaller, the harder (`rule_puzzles.py:1089-1099`). Its difficulty is that spread against the **par** of the player's level, so the same puzzle can be `hard` for one player and `easy` for another (`rule_puzzles.py:1065-1115`):

| `difficulty` | Pill | spread ≥ | Best / 2nd / 3rd pays |
|---|---|---|---|
| `easy` | `Easy` | 1.45 × par | 3 / 1 / 1 |
| `medium` | `Medium` | 0.80 × par | 3 / 1 / 1 |
| `hard` | `Hard` | 0.55 × par | 4 / 2 / 1 |
| `expert` | `Expert` | 0.36 × par | 5 / 2 / 1 |
| `impossible` | `Impossible` | less | 10 / 3 / 1 |

Par falls from 5.0 at levels 1–10 to 2.8 from level 141 on, in 14 equal ratios, one step every ten levels (`rule_puzzles.py:1102-1109`). Points are 0 for anything outside the best three (`rule_puzzles.py:1152-1161`).

### 9.2 Which difficulty is dealt

Drawn from odds that move evenly from the first column to the last, a step every ten levels (`rule_puzzles.py:1083-1086, 1125-1128`):

| | Levels 1–10 | 51–60 | 101–110 | 141+ |
|---|---|---|---|---|
| easy | 50 % | 34.3 % | 18.6 % | 6 % |
| medium | 37 % | 31.6 % | 26.3 % | 22 % |
| hard | 13 % | 20.1 % | 27.3 % | 33 % |
| expert | 0 | 8.9 % | 17.9 % | 25 % |
| impossible | 0 | 5 % | 10 % | 14 % |

Within the difficulty drawn, the rule is chosen evenly among those available, and not the rule of the puzzle just played when another will do. If none of that difficulty is ready, the nearest is dealt and labelled with the difficulty it really has (`rule_puzzles.py:1131-1149`, `server.py:1048-1073`).

### 9.3 Levels

Level 1 starts at 0 points. Climbing out of level *L* costs `10 + 2 × floor((L − 1) / 10)` points (`rule_puzzles.py:1168-1189`):

| Level | 1 | 2 | 10 | 11 | 12 | 21 | 31 | 51 | 101 | 141 |
|---|---|---|---|---|---|---|---|---|---|---|
| Points that make it | 0 | 10 | 90 | 100 | 112 | 220 | 360 | 700 | 1900 | 3220 |

The server sends the curve with the points (`per_level: 10, level_step: 2, levels_per_step: 10`) and the client works the level out the same way (`pzLevelAt`, `board.js:3214-3219`); a curve without `level_step` is flat. Points recorded before difficulties existed count as a medium's: 3 or 1 (`rule_puzzles.py:1197-1198`). Levels never reset and never fall.

### 9.4 Supply

The server keeps up to 90 puzzles made ahead (6 of each of 15 rules), making more in a process of its own; with none that fits, one is made while you wait. If five attempts fail: 503 `Could not make a puzzle just now. Try again.` (`server.py:1022-1094`).

### 9.5 Scores

Every finished Rule Puzzle (not Puzzle Rush's) is stored with its rule, marks, points and difficulty (`rule_puzzles.py:1201-1236`). From these, for all time and the last 7 days (`rule_puzzles.py:1296-1312`):

- `best_score` = % of puzzles where the best move was made.
- `top3_score` = % where the move was among the best three, over the puzzles where that is known (`top3_of`).

A puzzle skipped or left unfinished is not recorded.

---

## 10. The Rule Puzzle's table

An ordinary two-player table (C1, C2) with no previews (§6.1) and these differences. There is no `{n} left` band: `bot_moves_left` is null (`game.py:1065-1066`), so PuzzleBot's tag never carries a band and yours carries only `Your turn` (`Up next` exists only at tables of three or more, `board.js:1668-1682, 1818-1832`).

### 10.1 The prompt: difficulty, prompt and hint in one

The usual prompt bubble over your hand, with two additions (`board.js:2055-2061, 2139-2162`):

- **The difficulty leads the text**: `{Difficulty} • {prompt}`, for example `Easy • Your turn`, `Hard • Swap it, draw, or end turn`, `Expert • Bonus swap! Drag any two cards together`, `Medium • Tap any card in a hand to burn it`.
- **A second line names the rule**: `Hint: only "{rule name}" is in play`, `1.2rem / 1.25`.

It shows only on your own prompt, while playing, and not to spectators. Offline puzzles have no difficulty: the bubble is the normal blue with the hint line only.

Graded styling (`style.css:3462-3472, 3511-3600`): the bubble is filled with the difficulty's color, has a `0.25rem` **white ring** that runs on round the tip, and text in the color's own ink; the hint is the same ink at 82 %:

| | Fill | Text |
|---|---|---|
| easy | `--p1` | `#fff` |
| medium | `--p8` | `#fff` |
| hard | `--p3` | `#3d2e08` (`#fff` on Focus) |
| expert | `--p5` | `#fff` |
| impossible | `--p4` | `#fff` |

Without a difficulty the hint is `color-mix(in srgb, var(--c) 30%, #fff)`.

Porting note: the web builds the ringed tip from a rotated square and two clip paths. What must be reproduced is one continuous shape: a rounded rectangle (radius `1.6rem`) with a pointing-down tip about `2rem` wide and `1rem` tall, its point slightly rounded, under a single even `0.25rem` white stroke with no seam where the tip meets the box.

### 10.2 With tooltips off

Settings > hide tooltips removes your own prompts, but a Rule Puzzle's is still shown for its **first 5 seconds**, then fades out over 320 ms while shrinking to half size toward its tip (`tip-out 0.32s ease-in`) (`board.js:1959-1997`, `style.css:3634-3651`). The clock starts when the puzzle is first drawn and runs per puzzle. With reduced motion it just disappears. Bonus-swap and burn prompts stay whatever the setting. Afterwards no prompt shows on your turn.

### 10.3 The rules tag: choosing what puzzles are about

Your rules sheet (from your rules tag, or Rules & scores in the menu) has, under the rule in play, a section (`board.js:4660-4680, 4716`):

- Heading `Puzzle rules`, then `The rules your puzzles can be about, from the next puzzle on. House rules are always in.`
- `Add-ons`: the six, each a rule card with a checkbox (`checkmark.circle.fill` on, an open circle off); off ones are dimmed to 50 % except their checkbox and eye.
- `House rules`: the nine, each with a padlock in the checkbox's place (`lock.fill`; VoiceOver `{rule}: always in`, hover `House rules are always in`).

Ticking one saves the preference `puzzleAddons` (a comma-separated list of keys, default empty), plays the `snap` haptic and redraws the sheet in place, at its scroll (`app.js:5103-5111`, `app.js:3621-3638`). The puzzle on the table does not change. The preference follows a signed-in account. The section is not shown in Puzzle Rush, to spectators, or on PuzzleBot's rules sheet.

### 10.4 Next puzzle

`startRulePuzzle()` (`tabs.js:1775-1785`): `POST /api/rule-puzzle` `{"addons": [...]}`. At a Rule Puzzle's table the next is dealt there (same table id, `version + 1`, `puzzle.count + 1`, `round` = `count`), whether or not this one was finished; from anywhere else the current table is left first and a new one entered. A puzzle can never be played again (`retry` → 409 `Only the Daily Puzzle can be tried again.`, `server.py:1992-1993`).

### 10.5 Skipping

Skipping costs nothing, asks nothing and is not recorded; it does not break a `Called it` run (§16.3).

### 10.6 The name-tag sheet's block

(`app.js:3708-3713`.) Heading `Puzzles`; the difficulty pill (§11.5), `1 move`, `{n} face up`, and the rule's name as a button to the rules sheet; one line: on your own sheet `Find the move that gives the lowest margin on average`, on PuzzleBot's `PuzzleBot makes no move, but its score counts`.

### 10.7 Table menu

Title `Puzzles`, sub line `Puzzle {count} · One move, lowest margin` (`app.js:2715-2716`). Rows: `Rules & scores`, `How puzzles work` (§12.2), `Skip to another puzzle` (`arrow.clockwise`, `c-p1`), `Leave table`, then the preferences (D1) (`app.js:2728-2750`).

---

## 11. The Rule Puzzle's result

Timing, scrim, frame, piece icons, View, Quit and tap-outside are as §7.1–7.2 and §7.5. The mini button that brings it back is `c-p4` (`board.js:2795`).

### 11.1 Title

| Marks | Word | Mood | VoiceOver |
|---|---|---|---|
| `best` | `Correct!` | win | `Correct: you found the best move` |
| `top3`, not best | `Almost!` | lose | `Almost: your move was one of the best three` |
| neither | `Incorrect!` | lose | `Incorrect: there was a better move` |

Sub line `You {score} pts · PuzzleBot {bot} pts`: the **actual** final scores, which luck can make look better or worse than the verdict (`board.js:2785-2790`).

Haptic, the first time a result is shown: `win` on a level up, or when no points are kept and the move was best; otherwise `snap` if points were earned; otherwise `lose` (`board.js:2839-2842`). Arriving at an already finished puzzle plays none and animates nothing.

### 11.2 The moves card

A white card (`.eval-chart .pz-review`), one row per move, best first, up to three, with a plain gray line between rows (`0.2rem`, `--gray` at 40 %) (`board.js:2813-2836`, `style.css:10986-11041`):

| Row | Mark at the left | Small label over the words |
|---|---|---|
| not yours | its place number, gray, `700 2rem`, in a `2.6rem` column | none |
| yours, place 1 | `checkmark.circle.fill` at 26, green | `Best move · Your move` |
| yours, place 2 or 3 | `minus.circle.fill`, gray | `2nd best · Your move` / `3rd best · Your move` |
| yours, outside the three: an extra row at the end | `xmark.circle.fill`, red `--p2` | `Your move · #{place} of {moves}`; with no place (given up twice) just `Your move` |

The words are the move's `parts` (`700 1.5rem / 1.3`). At the right its value, `{margin} pts` to at most one decimal with no trailing zero (`-12.3 pts`, `+4 pts`, `0 pts`), in `700 1.7rem`, over small `on avg`.

Under the rows, centered, gray, `1.1rem`: `Judged on average margin vs PuzzleBot, so luck is ruled out. Lower is better!`

Tied moves carry the same place number, so the marks can read 1, 2, 2. A move tied for the best that is yours reads `Best move · Your move`.

### 11.3 The panel

`panel c-fw` (`board.js:2843-2845`):

1. Line: the difficulty pill, then `Puzzle {count} · {rule name}`.
2. Three equal tiles, numerals `3rem`, labels in `--fw` (`style.css:11129-11155`):

| Tile | Shows | Color |
|---|---|---|
| `Earned` | `+{n}` `pts`, or `0` `pts` with no plus | `c-p4` when > 0, `c-p2` at 0 |
| `Best move` | all-time `best_score`, rounded, `%` | `c-p1` |
| `Top 3 move` | all-time `top3_score`, rounded, `%` | `c-p3` |

   When the state has no `progress` (offline, or the save failed) the first tile is the verdict instead: an icon at 34 over `Correct` (`checkmark.circle.fill`, `c-p4`), `Almost` (`minus.circle.fill`, gray) or `Incorrect` (`xmark.circle.fill`, `c-p2`), and there is no level bar. A score with nothing to go on shows `–`. The last-7-days scores are sent but shown nowhere.
3. The level bar (§11.6), only with `progress`.
4. `Quit`, the wide `Next puzzle` (`c-p4`, `arrowshape.backward.fill` mirrored so it points right, 28), `View`.

### 11.4 Cards and little hands in a move's words

- **Little hand**: 3 × 2 cells of `0.4 × 0.53rem`, `gap 0.1rem`, `padding 0.2rem`, radius `0.35rem`, filled `--c2` inside a `0.12rem` ring of `--c`; each card a `0.2rem` dot, the card meant a solid cell. Yours is `c-p1`, PuzzleBot's its seat color. It sits at capital height and never parts from the card named after it (`board.js:2741-2745`, `style.css:11042-11079`).
- **Suit sticker**: the rank as text, then the suit's symbol at 12 (`board.js:2746-2757`, `style.css:11080-11128`):

| | Outline | Inside |
|---|---|---|
| ♠ ♣ | `--ink` | `#e7e7e7` |
| ♥ ♦ | `--red` | `#fce5e5` |
| ♠ ♣ on Poker, Night Golf, Focus | `--ink` | `#1e211f` |
| ♥ ♦ there | `#f08a86` (`#c25e59` on Focus) | `#2e1c1c` |
| High-contrast cards: ♦ / ♣ | `#e8782a` / `#3f7fd6` | `#fcede2` / `#e5f0fc` |
| the same on dark themes | `#f2a061` / `#7fb0f2` | `#2e2219` / `#1c242e` |

VoiceOver reads the row's plain `text`.

### 11.5 The difficulty pill

Upper-case `700 1.1rem`, `letter-spacing 0.02em`, `padding 0.15rem 0.8rem`, radius `1.2rem`, a `0.15rem` ring of `--paper`, filled and inked as §10.1 (`style.css:3474-3510`). Nothing is drawn for a puzzle with no difficulty.

### 11.6 The level bar

(`board.js:3206-3236`, `style.css:11161-11243`.) A grid: at the left the words over the bar; at the right the level badge.

- Words: `{n} more points to level up!` / `1 more point to level up!`, `700 1.5rem`, centered over the bar.
- Bar: height `1.5rem`, an outline only (`0.35rem`, `--c` 60 % into `--c2`), fully rounded. Its filling is a pill of `--c` in a `0.4rem` `--paper` edge, standing `0.35rem` proud of the bar all round, never narrower than it is tall: at 0 points it is a circle at the bar's start. Width = circle + (points into the level ÷ points the level takes) × the rest.
- Badge, tilted −3°, yellow sticker letters: `level` (`1.7rem`) with the number under and over its foot (`4rem`), each digit a sticker drifting on its own. VoiceOver `Level {n}`; the bar is a progress bar labelled `Rule Puzzle level {n}`.

### 11.7 Points flying in

Only the first time a result is shown, seen from play, with points earned and motion allowed (`board.js:3238-3426`):

1. The bar is wound back to how it stood before these points, words and level number included.
2. At 500 ms the `Earned` number jumps: scale 1.22, −4°, 420 ms.
3. From 620 ms one `+1` pill per point leaves the tile, 190 ms apart (a point after one that levelled up waits 760 ms more). Each flies 620 ms to where the filling will end: across at `cubic-bezier(0.4, 0, 0.6, 1)` while it rises (`max(1.8rem, 28 % of the drop)`) to 115 % size at 38 % of the way and falls to 75 %. The pill: `2.6rem` tall, `700 1.4rem`, `--c` in a `0.3rem` paper edge.
4. On landing: haptic `point`; 5 sparks; the filling grows by a point (`width 0.5s cubic-bezier(0.34, 1.45, 0.5, 1)`); the bar gives and springs back (420 ms); the words count down with a small pulse (260 ms).
5. **Level up**, when a point fills the bar: 240 ms later haptic `win`, words `Level up!`, the filling glows and fades (520 ms) and returns as an empty circle popping in (320 ms); the old number leaves upward (300 ms) as the new one drops in (700 ms, after 140 ms, overshooting to 128 %); `level` hops; a yellow ring opens (620 ms) and 12 sparks burst. Points left over go into the new bar. 760 ms after the level up the words give the new count.

Everything that flies is clipped to the panel. With reduced motion nothing moves: the bar stands at its final state and each point is felt as a tick 190 ms apart after 620 ms.

An `impossible` best move throws 10 points: the sequence then runs about 3 s. `Next puzzle` works at any time during it.

---

## 12. Help

### 12.1 `How to play the daily puzzle`

From the Daily Puzzle's table menu, or the first-puzzle tooltip. A `c-p1` sheet (`app.js:2340-2360`):

| Panel | Text |
|---|---|
| `The goal` (`c-p1`, `puzzlepiece.fill`) | `One hand of Golf against **PuzzleBot**. Finish with the **lowest margin**: your points minus PuzzleBot's. A margin of -5 means you won by 5 points; lower is better.` |
| `How it plays` (`c-p3`, `hand.tap.fill`) | `You go first, then take turns as in any game. Each of you has **{moves} moves**: the hand ends with PuzzleBot's last one (or when the go-fish pile runs out), and every card is turned up and scored.` |
| | `**Turn your last card face up and the hand ends right there**, however many moves are left: PuzzleBot gets no reply. (PuzzleBot turning up its own last card ends nothing.)` |
| | `The deck is the same every attempt, and is never reshuffled, so what you learn about it carries over. Try as often as you like: only your best margin counts.` |
| | `You **can't preview point values** before confirming a move: working out the score is part of the puzzle.` |
| `Today's puzzle` (`c-p2`, `calendar`) | §5's lines without the "Turning your last card" line and without the preview note |
| `Best Margins` (`c-p4`, `trophy.fill`) | `Your best margin today goes on the Best Margins board on the home screen, beside everyone else's. Ties go to whoever got there first.` |
| `Today's rules` (`c-fw`) | a rule card for each rule in play |

### 12.2 `How puzzles work`

From a Rule Puzzle's or Puzzle Rush's table menu, or the tooltip. A `c-p4` sheet (`app.js:2317-2339`):

| Panel | Text |
|---|---|
| `The goal` (`c-p1`) | `Make **one move**; then every card is turned up and scored. Aim for the **lowest margin**: your points minus PuzzleBot's.` · `PuzzleBot doesn't move, but its hand counts.` |
| `Your one move` (`c-p3`) | `Any move a turn allows: swap with the discard, flip first, or go fish. **No score preview**: work it out yourself.` · `**One rule** is in play. It may or may not be active in the best move's final hand.` |
| `Scores` (`c-p2`, `checkmark.seal.fill`) | `Moves are judged on their **average** margin over every card that could turn up, so luck doesn't count.` · `You're shown the **best three moves**: the best is Correct, 2nd or 3rd is Almost, anything else is Incorrect.` · `Puzzles get **harder** as you level up:` then the table below, then `Your **best move score** is how often you made the best move; your **top 3 move score** is how often your move was one of the best three. Both are kept for all time and for the last 7 days.` |
| `This puzzle's rule` (`c-fw`) | that rule's card |

The table: head `Points for the` / `best·2nd·3rd`, then a row per difficulty, its pill and `3·1·1`, `3·1·1`, `4·2·1`, `5·2·1`, `10·3·1`.

### 12.3 The first-puzzle tooltip

A blue bubble to the right of the table menu's gear, its tail pointing back at it: `New to puzzles? Tap here to read how to play` (`board.js:4728-4777`, `style.css:10924-10952`). Placed `12px` from the gear's right edge, level with its middle; up to `24rem` wide; in with `pop 0.35s`.

- Shown at a Daily or Rule Puzzle in play until that **kind's** help has been opened or one puzzle of that kind has finished: two separate per-device flags.
- Not in Puzzle Rush, not to spectators, not with tooltips off, not while a sheet is open, gone when you leave the table.
- Tap → the matching help sheet.

---

## 13. Puzzle Rush: the race (server)

A limited-time mode. 2 to 8 players get the same Rule Puzzles in the same order, each at a table of their own, for 60 seconds. House rules only, no difficulty, nothing kept (`puzzle_race.py:1-46`, `server.py:4571-4579`).

### 13.1 When it is out

From midnight Eastern at the start of 2026-12-14 for 7 days, so until midnight at the start of 2026-12-21 (`puzzle_race.py:22-27`). The window is sent in the session and in every presence update as `race_window`: `{"open": Bool, "opens_in": seconds, "closes_in": seconds, "days": 7}` (`server.py:2308, 4065`). On a debug server it is always open: `opens_in` is always 0, and after the end `closes_in` is 604800 (`puzzle_race.py:30-38`).

As it opens, players with drop notifications on are sent `Puzzle Rush is out now!` / `A limited-time mode: Race others to the most puzzle points in a minute.` (`drops.py:13-31`).

### 13.2 States

| `status` | Meaning | Ends when |
|---|---|---|
| `gathering` | fewer than 2 players | a second joins |
| `countdown` | 2 or more; everyone is seated at their table; `starts_in` seconds to go, from 5 | it runs out, or it is left with fewer than 2 and goes back to `gathering` |
| `running` | `remaining` seconds to go, from 60 | it runs out |
| `over` | places are final; kept 10 minutes | everyone has left their table, or the 10 minutes pass |

More players joining during the countdown do not restart it. Nobody can join once it runs (`puzzle_race.py:49-92, 120-132`). A race left alone during its countdown waits **at its table** for another player, and is open to anyone, even if it began as a friend's challenge (`puzzle_race.py:86-90`).

**The server has no timer for races.** They move on only when somebody asks: `GET /api/race`, a presence update, joining, leaving, or asking for the next puzzle (`server.py:4625-4662, 4680-4711`; every caller of `advance_races` is one of these). A client must therefore ask when its own countdown or clock reaches zero (§14.6).

A player in the queue without a table who is not heard from for 8 seconds is dropped (`puzzle_race.py:99-105`). Asking `GET /api/race`, or a presence update, is being heard from.

### 13.3 Scoring

Marked as a Rule Puzzle (§8.3): best move 3, one of the best three 1, anything else 0. Nothing scores once the time is up (`puzzle_race.py:134-146`). Order: most points, then whoever reached that total first, then join order. `place` = 1 + the players ahead; two with no points share a place (`puzzle_race.py:162-176`).

### 13.4 The race's puzzles

Puzzle *n* is the same for everyone, made the first time anyone reaches it, with 2 to 3 kept ahead (`server.py:4571-4585, 4697-4711`). While the race is not running every action on its tables is refused: 409 `The race has not started yet.` or `The race is over.` (`server.py:5005-5008`).

### 13.5 A debug server

A player joining alone is given a bot at once: `PuzzleBot`, avatar `puzzlebot`. Every 5 to 11 seconds it "plays" a puzzle: 45 % best move, 30 % top three, 25 % nothing (`server.py:4664-4678, 4747-4749`).

### 13.6 As a friend's challenge

Accepting a `race` challenge puts both players straight into a private two-player race at its countdown; the answer carries `{"race": view}` (`server.py:4231-4246`). Sending and answering challenges: H.

---

## 14. Puzzle Rush on screen

### 14.1 The window, on the client

The last `race_window` is counted down from when it arrived (`tabs.js:1799-1814`): `opensIn`, `closesIn`; open when `opensIn ≤ 0` and `closesIn > 0`; over when `closesIn ≤ 0`. Before the server has said anything it is taken to be open with 7 days left.

### 14.2 The pill

On the button's top left corner, red, tilted −4°, white edge (`style.css:8533-8548, 11545-11567`); repainted every second (`tabs.js:1831-1852`):

| When | Text |
|---|---|
| not out yet | `lock.fill` + `05:42:10` (hours:minutes:seconds), under an hour `41:07` |
| out | `{n} days left` / `1 day left`, days rounded up, at least 1, at most 7 |
| over | the whole button is removed |

### 14.3 The button in Start a Game

`btn c-s5 race-mode`, `flag.pattern.checkered` both sides, label `Puzzle Rush`, last in the list (`tabs.js:2177`). Sub line `1 min to race others in puzzles`, or while you wait in its queue `In queue… tap to leave` (`tabs.js:1792, 1903-1904`). A count badge of players waiting at its top right, VoiceOver `{n} players waiting to race` (`1 player …`) (`app.js:952-954`). Locked or offline, everything but the pill and badge is dimmed to 50 % (`style.css:11568-11577`).

A tap (`tabs.js:1367-1378`), first match wins:

1. in its queue → leave the queue;
2. not out yet → the sheet (§14.4), locked;
3. over → toast `Puzzle Rush has ended.`;
4. the sheet not hidden → the sheet;
5. otherwise join.

The number waiting for a race is also part of the counts on Start a Game's corner and the Play tab's icon (`app.js:886-889, 941-946`), and while you wait Start a Game itself reads `In queue… tap to leave` under its name (`tabs.js:2191`).

### 14.4 The sheet before it

A `c-fw` sheet titled `Puzzle Rush` (`tabs.js:1609-1675`): a `c-s5` panel, heading `A limited-time mode`, the lines

- `Race other players through the same puzzles for one minute.`
- `Each puzzle is one move: the best move earns 3 points, the next-best two earn 1. Most points when time runs out wins.`

and the pill in the flow, tilted −2°. Below:

| | Out | Not out yet |
|---|---|---|
| Switch | `Don't show again`, `On` / `Off` (preference `raceIntroHidden`) | none |
| Button | `Play Puzzle Rush!` (`c-s5`): closes and joins | disabled, `lock.fill` both sides, `Unlocks in {4 hrs / 20 mins / a minute}` |

The pill on the open sheet does not tick: it keeps the text it opened with, as only the button's is repainted (`tabs.js:1671, 1839-1841`).

### 14.5 Joining and waiting

`joinRace()` (`tabs.js:1913-1933`): leave the current table (§2) and go home if you were at one; `POST /api/race/join` `{"username", "avatar"}`; an error is a toast. You are out of the other queues at once on screen.

- **Alone** (`gathering`): you wait on the home screen. The queue pill at the top reads `Puzzle Rush` / `In queue` with a `Leave` sticker, in the mode's dark blue: border `--s5`, fill `--s5b`, text `--s5t` (`app.js:1234-1263`, `style.css:11805-11821`). Unlike the other queues it has no icon at a table, because you cannot wait for a race while seated.
- The client asks `GET /api/race` every second while waiting (`tabs.js:1934-1944, 1957-1961`).
- **As soon as a table has been dealt** (`room_id` in the answer, status not `over`) the client goes to it (`tabs.js:1946-1955`). The same check runs on each presence update, so a race is also rejoined after reopening the app, or joined when a friend accepts your challenge (`app.js:1545-1550`).
- **Leave**: gone from the screen at once, then `POST /api/race/leave` (`tabs.js:1964-1978`).

Others on Golf with casual-queue notifications on are told: in the app, a toast `Someone is waiting for a Puzzle Rush. Tap Puzzle Rush to race them.` (`app.js:1580-1591`); otherwise a push `Join a Puzzle Rush!` / `{name} joined a Puzzle Rush. Join now to race them.`, at most one per 10 minutes (`server.py:2463-2498`).

### 14.6 The table

A Rule Puzzle's table whose **top half is the race** (`board.js:2863-2988`, `style.css:11595-11654`). PuzzleBot's cards, rules bar and score tag are hidden but still take their space; your hand, the piles and the controls are unchanged. **So in Puzzle Rush PuzzleBot's hand cannot be seen while you choose**, though it counts in the margin.

| Element | Place and look |
|---|---|
| Mode bar | where the opponent's rules bar is: `flag.pattern.checkered` at 26 + `Puzzle Rush`, `700 2rem`, `c-s5`, square at the top, running up under the notch |
| Clock tag | where the opponent's score tag is: the seconds left as big sticker numerals, `seconds` (`second` at 1) under them, and the band `Time left` (`Time's up` when over), always up, white |
| Standings | centered in the room left, `10.8rem` below the safe area |

On screens ≥ 760 px wide the race is as wide as a hand and the tag beside it (`42.4rem`).

**Clock** (`board.js:2989-3040`): whole seconds, rounded up, from this device's clock against when the race ends. A new telling moves that moment only if it differs by more than 700 ms or the race's state changed. Before the start it stands at `60`. In the last 10 seconds numerals and word turn red (`--p2`; on Poker, Night Golf and Focus a dark fill in a red edge) and the number beats, scale 1 → 1.12 → 1 each second; no beat with reduced motion. The word's band flashes as a move clock's does.

When either clock reaches zero the client calls `GET /api/race`, then `GET /api/lobbies/{id}/state`, at most every 700 ms until the state changes.

**Before the start**: every card lies face down, your hand included, although the state already carries the first puzzle's faces (`board.js:789-799`); piles and hand take no touches; your score tag, the prompt and the action bar are hidden (`style.css:11795-11804`). In place of the standings:

| `status` | Text |
|---|---|
| `countdown` | `Race starts in`, the count (`9rem` sticker numerals, each new number popping from scale 1.35 over 320 ms with the `tap` haptic), then `vs` and each rival's avatar and name in their color |
| `gathering` | `Waiting for another player…` / `The race starts 5 seconds after someone joins` |

**At the start**: the countdown grows to 1.5 and fades (380 ms), the standings spring in (480 ms after 200 ms), the cards turn over to the puzzle, haptic `win`.

**Standings**: the avatar over the name, points under in the player's color (`c-s0`…`c-s7` by join order, the same for everyone in the race), leader first; your star before your own name; a player who has left is at 50 %.

| Players | Layout |
|---|---|
| 2 | side by side, half the width each: avatar 40, name `2.2rem`, points `7.2rem` |
| 3 | three to a row: avatar 22, name `1.45rem`, points `3.8rem` |
| 4–8 | up to three to a row, centered, points `3.2rem` |

When a score changes it pops (scale 1.3, 520 ms) and anyone whose place changed slides there (560 ms, `cubic-bezier(0.22, 1, 0.36, 1)`) (`tabs.js:2402-2460`).

### 14.7 Between puzzles

The prompt has the hint line but no difficulty. When your move is done (`board.js:3152-3183`):

1. A card springs up at 39.5 % of the table's height, `c-p4` with points or `c-p2` without: `+3` `Best move!`, `+1` `Top 3 move`, or `+0` `Missed` (`0.65s`, in and out). Haptic `snap` with points, `tap` without.
2. 650 ms after it appeared the next puzzle is asked for (`POST /api/rule-puzzle`) and dealt at once, the next deal animating in as any other. The final reveal is not waited for.
3. With points and motion allowed, the card flies into your score meanwhile (`board.js:3042-3151`): 380 ms after the move it draws back a little, then shrinks to 16 % along the way (460 ms). Your shown score holds back those points until it lands, and your place with it. On landing: haptic `snap`, sparks (`5 + 2 × points`), your avatar hops, the total pops. If that puts you first: haptic `win`, then after 300 ms a yellow ring and 12 sparks round you.

With reduced motion the points are simply added.

You never see which move was best during a race, and there is no Quit or View between puzzles; the table menu stays available. Its `Skip to another puzzle` row is there too but does nothing in a race: the server deals the next only after the current one is played (`server.py:4697-4711`).

### 14.8 The end

As soon as the state says `over` the result comes up, mid-puzzle or not, with no settling delay; a move under way is lost, and a late one answers 409 `The race is over.` (`board.js:3153-3156, 3184-3205`).

- Title: `{1st/2nd/3rd/4th…} Place`, win mood for 1st, lose for the rest. VoiceOver `1st place of 3`. Under it `{points} pts · {n} puzzles` (`1 puzzle`). No pieces beside the word. Haptic `win` only for 1st with at least a point, otherwise `lose`.
- Panel line: `Puzzle Rush · 1 minute`.
- A row per player, in order: a trophy for the first (its row yellow, even when it is yours), otherwise the place in sticker numerals; avatar and name, `You` for yours (blue row); under it `{n} puzzles · {m} best moves` (`1 best move`), plus ` · left` for one who left; points in big numerals with `pts`.
- `Quit`, the wide `Race again` (`c-s5`, checkered flag), `View`.
- The emote drawer under the panel, as after any game (C1).

The number in the first column is the row's position, so two who tie on no points show different numbers while their titles show the same place.

`Race again` leaves the table and joins the queue without the sheet; if the mode has ended meanwhile, the toast `Puzzle Rush has ended.`

### 14.9 Emotes

Anything a racer sends goes to everyone in the race. The state lists your own as `player: 0` and another racer's as `player: 100 + seat` (`puzzle_race.py:154-160`, `server.py:1568-1574`). During the race your own shows beside your avatar; **others' are not drawn anywhere until the result**, where each shows as a speech bubble beside that player's name for its 4 seconds (`board.js:2248-2269, 3198`). Emote state is cleared with every new puzzle because `round` changes (`app.js:202-207`); one still running is picked up again from the next state.

### 14.10 Leaving a race

Leaving the table leaves the race (`server.py:5302-5306`). Before the start you are simply gone. During it your points stay, marked as left. You cannot come back.

---

## 15. Offline

Only Rule Puzzles can be played with no connection (with Solo and Pass & Play). The engine, what is kept and how a table's requests are answered on the device are Appendix J's; a native app has its own means, and needs to reproduce what follows.

**What a puzzle needs from the engine**: the Rule Puzzle generator, solver, marks and one-move game of §8, run on the device, behind the same calls: a new puzzle (`{username, avatar, addons}`), an action, a state, an emote, leave (`offline.js:213-262`, `offline_table.py:210-246`). One table at a time, ids starting `offline-`, `state.offline: true`.

**When it is used**: at once if the device says it is offline; otherwise when the request does not reach the site (`app.js:501-522`). Playing at an online Rule Puzzle when the connection drops, `Next puzzle` deals an offline one in place. At an offline table the next puzzle is always dealt on the device, connection or not, until you leave (`offline.js:231-232`).

**What differs**:

| | Online | Offline |
|---|---|---|
| Difficulty | for your level | none: no pill, plain blue prompt |
| Rule order | by difficulty, evenly | each allowed rule once in a shuffled order before any repeats (`offline_table.py:169, 215-227`) |
| Points and level | earned | none: no `progress`, so the verdict tile and no level bar (`offline_table.py:319-321`) |
| `Best move` / `Top 3 move` | all time | since the engine started, kept nowhere (`offline_table.py:145-168`) |
| Flags, board, profile | count | nothing reaches the server |
| Kept between launches | the table, while the server has it | no: reopening goes home (`offline_table.py:265-268`, `app.js:5680-5682`) |
| PuzzleBot's emotes | yes | none after your move (only Golfbot's own offline moves are answered with one, `offline_table.py:313-323, 363-389`) |

While the engine starts the first time: toast `Setting up the table on this device…`. If it is not ready on this device: `Offline play isn't set up on this device yet. Open Golf with a connection first.` (`offline.js:22, 219-229`). In Start a Game `Play Puzzles` is dimmed when offline and not set up; `Puzzle Rush` is dimmed whenever offline (`tabs.js:2162-2177`).

**The Daily Puzzle** is not playable offline: the Play tab is replaced by the `You're Offline` screen, whose line reads `Play Puzzles, Solo or Pass & Play matches!` (J).

---

## 16. Where puzzles show up elsewhere

### 16.1 Aces: the Puzzles board

A fourth view of Aces (`/aces/puzzles`, `puzzlepiece.fill`, `Puzzles`): title `Puzzle Levels`, line `The highest levels from Play Puzzles` (`tabs.js:14-19, 2609-2614`). Rows as the other boards' (I, D2) from `boards.puzzles` (`app.js:4732-4831`):

- First row yellow with a trophy; your own blue, unless first; the rest green.
- Under the name: `{n} puzzles` (`1 puzzle`) and `Best move {n}%` (`–` with none).
- At the right the level badge of §11.6, in the row's color; smaller below the first row (`style.css:6682-6690`).
- VoiceOver `{rank}. {name}, puzzle level {level}, {n} puzzles, best move {n}%`.
- Foot: `Ranked by Rule Puzzle level · All time`, plus `. Tap a player for their full record.` when any row is an account.
- Empty: `No puzzle levels yet.` / `Play Puzzles and find the best moves to level up and get on the board.`

Ranked by points, then who got there first. Only players with at least one point. Guests share one row, `Guest`, the furthest along of them (`server.py:3417-3426`, `rule_puzzles.py:1273-1287`). New and moved places are marked as on the other boards (I).

### 16.2 Profiles

A profile carries `puzzle_level: {"level", "points", "per_level", "level_step", "levels_per_step"}`, level 1 with no points (`server.py:3488-3489`); its `Puzzle Level` row is H's.

### 16.3 Records and flags (H)

| What | Earned by |
|---|---|
| Record `Daily Puzzle streak` | the longest run of days in a row with the Daily Puzzle finished |
| Flag `Daily grind` | the Daily Puzzle finished 7 days in a row |
| Flag `Puzzle Master` | first, or tied first, on 3 different days, each counted once the day is over; unlocks the Puzzle card design |
| Flag `Called it` | the best move in 10 Rule Puzzles in a row |
| Flag `Study session` | Rule Puzzle level 10 (90 points) |

(`flags.py:226-233, 355-374`, `server.py:4335-4354`.) Offline puzzles and Puzzle Rush count toward none of them.

### 16.4 Friends

A friend at any puzzle in play has status `puzzle` (`server.py:3872-3880`): `Solving the puzzle` on the Friends card, or, while points show, those points and a binoculars button (`tabs.js:2000-2025`); `solving the puzzle` on their profile and in the wide table's friends panel (`tabs.js:3540`, `board.js:583-584`). This is the only way to watch a puzzle: it is never on Watch.

Watching shows the player's own view with no moves: no prompt of theirs but `{name}'s turn`, no hint or difficulty, no add-on list, no tooltip; results appear as the player's. A spectator never asks for the next puzzle, they are shown it (`board.js:3174-3181`). Rule Puzzle marks stay server-side until the puzzle is finished, so nothing is given away.

Between puzzles (the result on screen) a friend reads as `Online`, because the status needs a table in play.

---

## 17. Server contract

All routes take the browser session (A). `401`/session errors: A.

### 17.1 `GET /api/puzzle?limit=5`

`limit` 1–50, else 422 (`server.py:4471-4481`).

| Field | Type | Meaning |
|---|---|---|
| `number` | Int | §3.2 |
| `day` | `"YYYY-MM-DD"` | |
| `hand` | `[{"visible": Bool, "card": null or {"rank": 1–13, "label": "A"…"K", "suit": "S/H/D/C", "points": Int}}]` × 6 | your starting hand |
| `board` | `[Row]` | at most `limit` |
| `theme` | `{"key", "name", "blurb", "moves": Int, "face_up": Int, "rules": [key], "house_rules": Bool}` | |
| `players` | Int | how many have finished today, at most 50 |
| `moves` | Int | moves each |
| `best` | Int or null | your best margin today |
| `attempts` | Int | yours today |
| `rank` | Int or null | yours |

`Row`: `{"name", "avatar", "score": margin, "attempts": Int, "mine": Bool, "friend": Bool, "id"?: "account:…" or "browser:…", "mmr"?: Int, "provisional"?: Bool}` (`server.py:1496-1521`).

### 17.2 `POST /api/puzzle`

Body `{}`. Deals today's puzzle at a new table and answers its snapshot. Already seated at a Daily Puzzle: deals it again there. Errors: 409 (§2), 503 `The server has too many tables.` (200). Sent while seated at a Rule Puzzle or Puzzle Rush table it fails with a 500 (§23): **leave that table first**, as the web does.

### 17.3 The Daily Puzzle's `state.puzzle`

`{"number", "day", "theme", "last": null or Last, "best", "attempts", "rank", "board": [Row up to 50]}` (`server.py:1575-1586`); `friend` is always false in this board. `Last`: `{"score": Int, "bot": Int, "margin": Int, "won": Bool, "drawn": Bool, "new_best": Bool}` (`server.py:893-904`). `state.round` = `attempts`.

### 17.4 `GET /api/rule-puzzle`

`{"all": Scores, "week": Scores}`, `Scores` = `{"puzzles", "best", "best_score": Double or null, "top3", "top3_of", "top3_score": Double or null}` (`server.py:4519-4524`). The client never calls it (§23).

### 17.5 `POST /api/rule-puzzle`

Body `{"addons": [String]}` (optional, at most 40). Answers a snapshot: the next puzzle at the same table, or a new table. At a race table it deals the race's next puzzle, or answers the table unchanged if this one is not finished or the race is not running. Errors: 409 (§2), 422, 503 (§9.4, and too many tables).

### 17.6 The Rule Puzzle's `state.puzzle`

| Field | Type | Present |
|---|---|---|
| `kind` | `"move"` | always |
| `rule` | rule key | always |
| `face_up` | Int | always: your face-up cards at the deal |
| `difficulty` | §9.1 | online, not in a race |
| `paid` | `[Int, Int, Int]` | with `difficulty` (unused by the client) |
| `count` | Int | always: which puzzle at this table, from 1; also `state.round` |
| `house`, `addons` | `[rule key]` | always |
| `last` | null or Last | once finished |
| `race` | Race | Puzzle Rush only |

`Last` (`server.py:846-888`):

| Field | Type | Meaning |
|---|---|---|
| `score`, `bot`, `margin` | Int | the actual final scores |
| `rule` | key | |
| `loss` | Double, 2 decimals | points given up on average |
| `best`, `top3` | Bool | Correct; Correct or Almost |
| `expected`, `best_expected` | Double | average margin of the play made, and of the best |
| `played`, `played_parts` | String, parts | the move told (§8.3) |
| `better` | String or null | the best move, when yours was not |
| `top` | `[{"text", "parts", "value": Double, "place": Int, "yours": Bool}]` ≤ 3 | |
| `place` | Int or null | null when points were given up twice |
| `moves` | Int | how many moves there were |
| `value` | Double | the told move's average margin |
| `difficulty` | String or null | not in a race |
| `stats` | `{"all", "week"}` | §17.4; not in a race |
| `progress` | `{"total", "earned", "per_level", "level_step", "levels_per_step"}` | not in a race or offline, and absent if the save failed |
| `race_points` | 0, 1 or 3 | race only |

Doubles arrive as JSON numbers (`-29.0`); 0 is never negative.

### 17.7 Actions

`POST /api/lobbies/{id}/action` (A): the normal moves; `pick` with `refs: [[seat, index]]` or `[["discard", null]]` for a burn; `swap` with two `refs` for a bonus swap; `retry` at a Daily Puzzle only.

### 17.8 Puzzle Rush

| Route | Body → answer | Errors |
|---|---|---|
| `GET /api/race` | → Race or `{"status": "off"}`; asking keeps you in the queue | |
| `POST /api/race/join` | `{"username", "avatar"}` → Race | 403 `Puzzle Rush is not out yet.` / `Puzzle Rush has ended.`; 409 (§2); 503 `Too many races are under way. Try again shortly.` (50) |
| `POST /api/race/leave` | → `{"status": "off", "counts": {"queue_size", "quick_queue_size", "draft_queue_size", "race_waiting"}}` | only leaves a queue; a race with a table is left by leaving the table |

(`server.py:4713-4765, 3572-3577`.) Presence updates carry `race`, `race_window`, `race_waiting`.

`Race` (`puzzle_race.py:178-197`): `{"id", "status", "duration": 60, "min_players": 2, "max_players": 8, "players": [{"name", "avatar", "points", "solved", "best", "left", "you", "seat"}] in order of place, "starts_in"? (countdown), "remaining"? (running), "place"? (over), "room_id"? (once seated)}`.

Other racers' score changes reach you as ordinary table broadcasts whose `version` has **not** changed (`server.py:4616-4623`); a client that ignores states with an equal version would freeze the standings.

---

## 18. Client state, storage and timers

| Where | Key | Holds |
|---|---|---|
| Preferences (device and account; E) | `puzzleIntroHidden` | `""` or the day the intro sheet is hidden for |
| | `raceIntroHidden` | Bool |
| | `puzzleAddons` | `""` or `"v3,colorblind"` |
| This device only | `golf-puzzle-help-seen`, `golf-rule-puzzle-help-seen` | `"1"` once the tooltip is done with (`board.js:4734-4747`) |
| Memory | `homeData.puzzle` | the last `GET /api/puzzle` |
| | `raceWin`, `raceLobby` | the window; the race being waited for |
| | `board.puzzleTip`, `summaryHold`, `resultShown`, `raceEarnedKey`, `raceNext` | once-per-puzzle keys, so a redraw replays nothing |

| Timer | Interval |
|---|---|
| race pill | 1 s |
| race queue poll | 1 s |
| race clock at the table | 200 ms |
| presence | 5 s, or 1.5 s with a challenge out or in another queue; waiting for a race does not raise it (`app.js:5770-5778`) |

---

## 19. Edge cases

| Case | What happens |
|---|---|
| Signed out | everything works as a guest: board rows, levels, race; kept under the browser's id |
| Midnight passes at a Daily table | §3.2 |
| The app is reopened at a puzzle table | the table is offered as `Resume your table`, if the server still has it: 15 minutes untouched with nobody connected and it is put away (`server.py:1222-1240`) |
| The server restarted | the table is gone (404 `That lobby is no longer available.`); results already saved stand |
| A move crosses another state change | 409 `The table changed. Please try your action again.`, handled as at any table (C2) |
| Daily Puzzle spec could not be made | the first candidate deal is used for that process, and made properly later (`server.py:1132-1135`) |
| A save fails | the result still shows; without `stats` both scores read `–`, without `progress` there is no bar |
| Fewer than three distinct moves | fewer rows |
| Small screens | results scroll as a whole, title included; nothing in a puzzle's result shrinks to fit (the fitting is for graphs only, `board.js:3657-3675`) |
| Debug server | §13.5; no puzzle-specific tools |
| Keyboard, controller | `Y` presses the main button of each result and the sheets' play buttons with a Y tag (E) |

---

## 20. The automated tests as a checklist

`tests/test_puzzle.py`, `tests/test_rule_puzzles.py`, `tests/test_puzzle_race.py` and `tests/test_offline_table.py` pin the server side. Those a port can break:

- the Daily hand ends with PuzzleBot's last move, at your sixth face-up card, and not at PuzzleBot's (`tests/test_puzzle.py:55-89`)
- retry is the same deal and counts an attempt (`tests/test_puzzle.py:313-379`)
- a queue place survives a puzzle (`tests/test_puzzle.py:285-312`)
- how each move is told (`tests/test_rule_puzzles.py:205-310`)
- a play that slips twice (`tests/test_rule_puzzles.py:533-561, 812-842`)
- the burn and the poisoned move at the table (`tests/test_rule_puzzles.py:325-341, 399-417`)
- the whole state of a played puzzle (`tests/test_rule_puzzles.py:755-796`)
- a race from join to result (`tests/test_puzzle_race.py:157-227`)
- offline marks count toward nothing (`tests/test_offline_table.py:176-195`)

---

## 21. Porting notes

1. **Never compute marks, difficulty or move wording on the device when online.** Draw `parts`; treat `text` as the accessibility label.
2. **Race time is local.** Keep the moment of start and end from the first telling and correct it only past 700 ms; ask the server yourself at zero.
3. **Equal versions matter** in a race (§17.8): accept states whose version is equal, reject only older ones (`app.js:3563-3564`).
4. **Hide the first race puzzle.** The state shows its faces during the countdown; the app must draw every card face down.
5. **One-shot animation keys.** Results are redrawn by every state push (emotes, spectators). The entrance, the points flight, the haptics and the request for the next race puzzle must each fire once per `id` + `count` (or `attempts`).
6. **Results wait for the cards** (§7.1): drive this from your own card animations finishing, not a fixed delay. In a race they do not wait.
7. **Browser-only pieces**: the ringed callout tip (§10.1), outlined text built from 16 shadows under the result word, scroll snapping on the leaders card, `position: sticky` in sheets. Reproduce the look, not the technique.
8. **Sticker letters drift** when idle (B), here in: the level badge, tile numbers, race points and clock. The race clock changes digits in place so that the drift does not restart each second.
9. `U+2011` in move text: use a non-breaking hyphen so `face-down` never splits.

---

## 22. Changes since 1.4.0 (`2b39bc0` → `4b87c8f`)

### Added

Patch 1.5.0

- Daily Puzzle against Golfbot, with its home-screen section and scrolling scores (`7d97e0a`) — §3, §4
- PuzzleBot's name, look and profile; themes; a set number of moves; deals played out to choose from; ranked leaders card; `New Best!` / `Not a Best` (`5d84b16`) — §1, §3, §7
- Watching a friend's puzzle from the Friends card (`d05207b`) — §16.4
- `How to play the daily puzzle` and the first-puzzle tooltip (`a01a306`) — §12

Patch 1.5.1

- Rule Puzzles, `Play Puzzles` in Start a Game, kept results (`a793eea`) — §8, §10, §11
- The sheet before the Daily Puzzle, with `Don't show again today` (`a793eea`) — §5
- The button reads `Solve Daily` (`bf3dfe0`) — §4.4
- Your last card face up ends the Daily Puzzle at once (`52fc309`) — §3.1
- Moves fitted to each deal; tries under each name; `No score yet!` (`e9a6b32`) — §3.4, §4.4, §7.4
- Wide avatars fitted on the leaders card (`01bc02a`) — §7.4
- Best three moves, best move and top 3 scores, little hands and suit stickers, Angel numbers at the final reveal (`068b837`) — §8.5, §11
- Gray dividers between moves (`9560b77`) — §11.2
- The hint naming the rule in play (`575b8df`) — §10.1
- Margins are yours minus PuzzleBot's, lower is better; `Almost!`; queue places kept through a puzzle (`69d5f46`) — conventions, §11.1, §2
- A shorter `How puzzles work` (`2fc301a`) — §12.2
- Look-alike deals mostly thrown back (`1c3aedc`) — §8.4

Patch 1.5.4 (`b15ca41` is its release; the others came after it, still under its number)

- Rule Puzzle levels, 10 points each, and the `Study session` flag (`b15ca41`) — §9.3, §16.3
- Points earned, the level bar, points flying into it (`cd3b649`) — §11.3, §11.6, §11.7
- The Puzzles board in Aces; levels on profiles (`3ff4d08`) — §16.1, §16.2
- Level and tile styling: digits drift separately, stay on one line, labels in the panel's green, nothing small under the tiles (`e14e3d0`, `5d56898`, `b089f6a`, `c85d490`) — §11.3, §11.6

Patch 1.6.0 (built under 1.5.4)

- Puzzle Rush, first as "Puzzle Race" (`6248e92`); its lock counts to the second (`49fb3d2`); renamed, its queue counted on Start a Game and the Play tab (`b9f7f89`) — §13, §14
- `Play Puzzles` has no line under its name (`dad54ce`) — §2
- Rule Puzzles offline (`a7847e2`) — §15
- Challenges to a Puzzle Rush, `Called it`, `Daily grind`, the Daily Puzzle streak record, a tick as each level point lands; a spectator no longer asks for a race's next puzzle (`619ddbe`) — §13.6, §16.3, §11.7, §14.7

Patch 1.7.0

- The sheet before Puzzle Rush, casual-queue notifications, `Puzzle Master` and its card (`79d1087`) — §14.4, §14.5, §16.3
- Levels cost 2 more points every ten levels (`d50faa5`) — §9.3
- Poisoned Card, Colorblind, V3, Royal rows and Burn a card puzzles; add-ons chosen in the rules tag; Puzzle Rush on House rules alone (`1fb799c`) — §8.1, §8.2, §10.3
- Results wait for the table to come to rest (`597cd61`) — §7.1
- Difficulty: dealt for your level, 3 to 10 points, the pill, the graded prompt, the table of what each pays (`9a4c3aa`) — §9, §10.1, §11.5, §12.2
- The rule beside the puzzle's number; the difficulty named first in the prompt; the prompt shown 5 s with tooltips off (`adad8bf`) — §11.3, §10.1, §10.2
- No caption over the moves; lower is better; `on avg`; luck is ruled out (`8a6661c`, `bd367d3`) — §11.2
- Your own row on the Puzzles board is blue (`a7a9344`) — §16.1
- J-J / Q-Q puzzles dealt again; burns into PuzzleBot's hand; its cards face down at the Poisoned Card; harder odds; the rule in quotes in the hint (`64aa802`) — §8.1, §8.4, §9.2, §10.1
- `Ripped 5` renamed (the rule's name in hints and results) (`8c55dae`); points fly into the bar faster (`8c55dae`), then at their old pace again (`948fc0c`): no net change — §11.7
- Where a go-fish draw is put is judged too; a play that slips twice is told as one move (`4b87c8f`) — §8.3, §11.2

### Changed

Nothing at 1.4.0 was a puzzle, so every change above is to something added since.

### Removed

Within these versions, and not to be ported: raw-score Daily boards and "Best Scores" (now margins); accuracy percentages; `Not Quite!` (now `Almost!`); the names "Puzzle Race" and "Learn Rules"; the "This puzzle" line and last-7-days scores under the result's tiles.

---

## 23. Open items

**Quirks** (reproduce unless the owner says otherwise)

1. A result put away with View stays put away for later puzzles at that table (§7.5).
2. The Poisoned Card is listed among a Daily Puzzle's rules on House-rules days and Everything Goes, but can never take effect there: nobody "goes out" in a Daily Puzzle (`game.py:311-312, 373-375, 1034-1035`).
3. Trying again after midnight replays the old day's puzzle, scored to the old day (§3.2).
4. In Puzzle Rush PuzzleBot's hand decides the margin but cannot be seen (§14.6). It matters most in J-J / Q-Q puzzles, which the race deals again since `64aa802`: the best bonus swap may be with one of PuzzleBot's cards, or between two of them. Its hidden cards take no taps (`style.css:11600-11604`), though a drag still finds one by its position (`board.js:4261-4281`), unseen; a swap between two of its cards cannot be started at all.
5. During the Puzzle Rush countdown the state already holds the first puzzle's cards; only the client hides them.
6. `Skip to another puzzle` shows in a race's menu and does nothing (§14.7).
7. In a race result the first column is the row number, so players tied on nothing read 2, 3, 4 while each is told `2nd Place` (§14.8).
8. Other racers' emotes are invisible until the race is over (§14.9).
9. The daily board's `players` stops at 50, so the list never offers more than 50.
10. PuzzleBot may react with an emote over a Rule Puzzle's result (§1).
11. `state.message` for a finished Rule Puzzle says `Incorrect: there was a better move.` even for an Almost (`server.py:1429-1431`). The client does not show it at a puzzle.
12. Patch notes say Puzzle Rush "will be gone on December 20th"; it closes as December 20th ends, Eastern (`patches.py:40`, `puzzle_race.py:24-27`).

**Server fault, not reachable from the web app**: `POST /api/puzzle` while seated at a Rule Puzzle or Puzzle Rush table answers 500, because `start_puzzle()` is called without a deal (`server.py:4488-4493, 824-831`; confirmed against a temporary store). The web always leaves the table first.

**Dead**

- `puzzleBoardSheet()` and its `data-puzzle-board` handler: nothing draws the control that opens it (`tabs.js:1411-1414, 1979-1987`).
- `raceClock()` (`board.js:2870-2874`).
- `GET /api/rule-puzzle`: no client call; `stats.week`, `paid`, `better`, `expected`, `best_expected`, `won`, `drawn`, `Race.min_players`, `Race.max_players` are sent and not drawn.
- Stale comments, not behavior: "two minutes" and "counts down from ten" (`tabs.js:1786-1791`); the code is 60 s and 5 s.

**Questions for the owner**

1. Puzzle Rush closes on 2026-12-21. Should the iOS app ship it, dormant behind `race_window`, for a later return?
2. Should the app copy quirks 1, 2 and 6, or fix them?
3. Offline Rule Puzzles earn no points. Should a native app keep it so?

**UNVERIFIED**

- The exact rendered look of the graded callout's tip and the 16-shadow outline in WebKit: read from `style.css:3548-3600` and `style.css:5037-5068`, not measured on a device. Check against a screenshot of a Rule Puzzle's table and result.
- How long the on-device generator takes per puzzle on a phone: not measured. Check `offline_table.puzzle` on hardware; the web shows no progress while it works beyond the first-start toast.
