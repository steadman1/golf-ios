# Appendix D2 — Screens & flows: lobbies, live connection, account, history, stats, leaderboards, tournaments, routing

Verified against commit `4b87c8f` (patch 1.7.0). First written at `2b39bc0` (patch 1.4.0); §16 lists every difference.

Scope, in `web/`: Play with Friends, joining and the waiting room, and the live table connection (`app.js:3434-3620`); the account (`app.js:3988-4166`, `4705-4729`, `5457-5497`, and the account part of the You tab, `tabs.js:3047-3067`); Match history (`app.js:4167-4504`, `tabs.js:2145-2154`); what the leaderboards, records and stats tables draw (`app.js:4506-4595`, `4732-4924`, `3785-3841`, `tabs.js:3132-3152`); patch notes and How to Play (`app.js:4926-4971`); `navigate()` and the page-wide listeners (`app.js:4973-5572`); routing and boot (`app.js:5655-5793`); all of `tournament.js`; plus the CSS those screens use and the server strings and payloads they render.

Owned by siblings, cross-referenced only:

| Where | What |
|---|---|
| A | Endpoint contracts, the WebSocket's server side, the snapshot schema, tournaments on the server |
| B | Design tokens, sticker text and icons, buttons, fields, sheets, toasts |
| C1, C2 | The board and the results (C1); `move()`, the leave prompt, void offers, the rules sheets, `ruleHelpCard`/`RULE_EXAMPLES`, the sheet behind a name tag at the table (C2) |
| D1 | The emote bar and its editor, presence/queue/invite pills, Notifications, Settings, match setup, the avatar wheel, Pass & Play |
| E | Preferences storage, push, gamepad |
| F, G | Puzzles; the Tutorial, the welcome screen, Rule Draft |
| H | Friends, challenges, invite links, Flags, Your Deck, profiles, splits |
| I | The home screen: its pager, tab bar, and the Play, Watch and Aces tabs around what §7 describes |
| J | Playing with no connection |

Conventions used below

- All citations are `file:line` at `4b87c8f`. `app.js`, `tabs.js`, `tournament.js`, `ui.js`, `board.js`, `offline.js`, `style.css`, `index.html` live in `web/`; `server.py`, `tournament.py`, `records.py`, `player_stats.py`, `progression.py`, `accounts.py`, `match_history.py`, `patches.py` are at the repo root.
- Lengths are CSS `rem`. `1rem = 10 × --u`, `--u = min(1px, 100vw / 402)` (`style.css:141-142`), i.e. 1rem = 10pt on a 402pt-wide screen and scales down below that.
- Colour classes `c-p1`…`c-p4`, `c-s0`…`c-s7`, `c-fw` set `--c` (border/ink), `--c2` (fill), `--ct` (text) (`style.css:203, 491-526, 573-588`); see Appendix B.
- `icon(name, size)` / `tilted(name, size)` / `glyph(name, size)` take SF Symbol names and a size where `size 10 ≈ 1rem` (`ui.js:231-254, 299-303`). `tilted` rotates −6° unless stated; `mirror` flips it and turns it the other way.
- `--spring` = `cubic-bezier(0.34, 1.56, 0.64, 1)`, `--glide` = `cubic-bezier(0.22, 1, 0.36, 1)` (`style.css:190-192`).
- `youStar()` is the small `star.fill` glyph before the viewer's own name, accessibility label `you`; `friendMark()` is `figure.2` set the same way before a friend's name, label `friend` (`ui.js:273-275`; width 0.86em, margin-right 0.12em, `style.css:825-828`). `nameMark(id, self)` gives the star when `self`, else the friend mark when that player id is on the viewer's friends list, else nothing (`ui.js:277-283`).
- `padTag("x")` inserts a controller-button badge inside a label (only drawn when a gamepad is in use; Appendix E). Listed here only so labels can be matched to their pad key.
- Every string in backticks is verbatim user-visible copy. `·` is U+00B7, `–` is U+2013 (en dash), `—` is U+2014, `−` is U+2212, `…` is U+2026, `’` is U+2019.

---

## 1. Screen inventory

| # | Screen / sheet | Function (source) | Entry points | Endpoints | Web URL after it draws | `document.title` |
|---|---|---|---|---|---|---|
| 1 | Play with Friends ("Open Tables") | `friendsPage` (`app.js:3434`) | Start a Game's friends entry (I); Back from join/setup/tournament lobby; `Refresh`; after leaving a tournament; tournament fetch error | `GET /api/lobbies`, `GET /api/tournaments` | unchanged (but a `/lobby/…` or `/tournament/…` URL is replaced by `/`) | `Play with Friends · Golf` |
| 2 | Review & join a table | `publicLobby` (`app.js:3460`) | Tap a table row; deep link `/lobby/{id}` | `GET /api/lobbies/{id}`; `POST /api/lobbies/{id}/join` | `/lobby/{id}` (replace) | `{table name} · Golf` |
| 3 | Waiting room | `waitingRoom` (`app.js:3482`) via `renderRoom` | Any table snapshot with `game == null` | WebSocket `/ws/{id}`; `POST …/action {action:"start"}`; `POST …/emote`; `POST …/invite`, `/invite-friend`; `POST …/leave` | `/lobby/{id}` (push, from `enterRoom`) | `{table name} · Golf` |
| 4 | Lobby rules sheet | `lobbyRulesSheet` / `openLobbyRules` (`app.js:345-375`) | Rules chip on screens 2, 3, 12, 13 | none | — | — |
| 5 | Invite-a-player dialog (owned by D1, opened here) | `renderSocial` (`app.js:1355`) | `Invite a Player` on screens 3 and 12 | `POST /api/presence`, `GET /api/friends`; `POST /api/lobbies/{id}/invite`, `/invite-friend` or `POST /api/tournaments/{id}/invite` | — | — |
| 6 | Table (board) | `renderRoom` → `renderBoard` (C1) | Snapshot with `game != null` | WebSocket; C2 actions | `/lobby/{id}` (watching: `/spectate`) | `{table name} · Golf` |
| 7 | Account: part of the You tab | `youProfileHtml` (`tabs.js:3047`) | You tab; `/account`, `/stats`, `/you` | `POST /api/auth/google`, `POST /api/name`, `POST /api/account/preferences`, `GET /api/stats` | `/you` (replace) | `You · Golf` |
| 8 | Unique name sheet; account sheet | `uniqueNameSheet`, `accountSheet` (`app.js:4125, 4133`) | After a first Google sign-in, `Choose your unique name`; `@{name}` button | `POST /api/account/name`; `POST /api/auth/logout` | — | — |
| 9 | Match history | `historyPage` (`app.js:4452`) | Settings `Match history`; `All match history` in a match sheet; deep link `/history` | `GET /api/history?kind=&limit=12&offset=`, `GET /api/tournament-history` | `/history` (replace) | `Match history · Golf` |
| 10 | Boards and records (in the Aces tab, I) | `leaderboardBody`, `recordsBody` (`app.js:4736, 4844`) | Aces tab; `/aces…`, `/leaderboard` | `GET /api/leaderboards` | `/aces` or `/aces/{view}` (replace) | `Aces · Golf` |
| 11 | Player sheet at a table | `playerSheet` (`app.js:3789`) | Tapping a player in a match table or a held record in a sheet over a table | `GET /api/player-card?player=`, `GET /api/stats?…` | — | — |
| 12 | Tournament lobby | `tournamentLobby` (`tournament.js:170`) | After `Create Tournament`; tournament row or card; deep link `/tournament/{id}`; accepting a tournament invitation | `GET /api/tournaments/{id}` (poll), `POST …/join`, `/invite`, `/remove`, `/start`, `/leave`, `/emote` | `/tournament/{id}` (replace) | `Tournament · Golf` then `{name} · Golf` |
| 13 | Tournament dashboard (live / finished) | `tournamentDashboard` (`tournament.js:458`) | Same as 12 once started; `Return` / `Back to the bracket` on a tournament table (C1); Back on a profile opened from it | `GET /api/tournaments/{id}` (poll), `POST …/matches/{m}/award`, `POST …/leave`, `POST …/emote`, `POST /api/spectate/{room}` | `/tournament/{id}` | `{name} · Golf` |
| 14 | Patch notes | `patchesPage` (`app.js:4927`) | Settings `Patch notes`; home patch chip; deep link `/patch-notes` | `GET /api/patch-notes` | `/patch-notes` (replace) | `Patch notes · Golf` |
| 15 | How to Play | `rulesPage` (`app.js:4958`) | Settings and game menu `How to play` | none (uses boot `catalog`, `matchOptions`) | unchanged | `How to Play · Golf` |
| 16 | Card gallery (debug servers only) | `cardGallery` (`app.js:3922`) | none: no control opens it any more (§17) | none | unchanged | `Card gallery · Golf` |

On a debug server every title is prefixed `DEBUG · ` (`app.js:561-568`).

Removed in 1.5.0: the pages of their own for Profile (`/account`), Leaderboard (`/leaderboard`), Advanced stats (`/stats`) and Spectate (`/spectate`). Their addresses still work and open the You, Aces, You and Watch tabs (§12.1).

---

## 2. Shared page chrome used by these screens

(Defined in the D1/B/I range; summarised because every screen below is built from it.)

| Helper | Output | Source |
|---|---|---|
| `tabTitle(text, sub, key)` | A page's name: centred sticker letters on an arch (`arcText`), 700 3.6rem/1.1 rounded, fill `--p1b`, outline `--p1` 0.8rem, shadow 0.3/0.35rem, 0.6rem below; every letter is its own drifting sticker (drift halved). Letter `i` sits at `x = (i − middle) × 0.58em`, dropped `x²/60 em` and turned `x/30 rad` (one circle, radius 30em). Titles over 15 characters are set at `max(1.8, 34 ÷ (length × 0.6))` rem. Optional line under it (`sub`): 700 1.45rem/1.3, 0.4rem above. Read out as one heading. | `tabs.js:39-43`; `ui.js:323-339`; `style.css:7292-7325, 9077-9079` |
| `sectionTitle(text)` | The same a size down: 2.6rem, outline 0.6rem, `margin-top: 0.8rem`. | `tabs.js:49-51`; `style.css:9080-9085` |
| `pageHead(backAttrs, title, extra, sub)` | Top bar: Back sticker (left), queue-pill slot (middle), Golf logo (right); `min-height: 6.5rem`. Under it, when there is a title, `tabTitle(title, sub)`; `extra` (Refresh, Leave) then hangs at the right edge, 1.2rem down, without moving the title off centre. `extra` with no title is a centred row of its own. | `app.js:793-798`; `tabs.js:45-47`; `style.css:968-974, 9092-9115` |
| `backSticker` | Stacked sticker button: icon `arrowshape.backward.fill` 40 over label `Back`; accessibility label `Back`; classes `close-btn c-fw back-btn`; pad key `b`. | `app.js:824-826` |
| `subHeader(title, back, sub)` | `pageHead` whose Back does `navigate(back)`; **default `back` = `resume` when `session.room_id` is set, else `home`**. | `app.js:799-801` |
| `refreshButton(target)` | Stacked sticker: icon `arrow.clockwise` 30 over `Refresh` (1.4rem in a page head); accessibility label `Refresh`; `data-nav=target` (re-runs the page function); pad key `x`. | `app.js:831-833`; `style.css:9112-9115` |
| `emptyNote(...lines)` | `.empty-fill` (fills the free height, centred both ways) containing one `.hint` paragraph, one sentence per line. | `app.js:828-830`; `style.css:1054-1062` |
| `boxed(color, label, body)` | A box with its name on its top edge: border 0.4rem `--c`, radius 2rem, fill `--c2`, padding 1.8rem 1.4rem 1.2rem; the name 700 1.5rem/1.4 in `--c2` edged 0.5rem `--c`, 1.8rem in, 1.3rem above the edge. | `tabs.js:53-55`; `style.css:7327-7351` |
| `.page` | `max-width: 48rem`, centred, `min-height: 100dvh`, padding 1.6rem (top/bottom at least the safe-area inset), column flex, `gap: 2.4rem`. The **last child is pinned to the bottom** (`margin-top:auto`) unless the page is `.scroll` or `.top`. Enters with `page-in` 0.35s spring: from opacity 0, `translateY(1.2rem) scale(0.985)`. | `style.css:920-967` |
| `.page.scroll` | `max-width: 76rem`; nothing pinned. | `style.css:958-961` |
| `.stack` / `.stack.wide` | column, gap 1rem / 2.4rem. | `style.css:1067-1074` |
| `.row` | row flex, gap 0.8rem, `align-items: stretch`; `.grow` = `flex: 1 1 0`. | `style.css:1075-1086` |
| `.hint` / `.hint.dark` | 1.6rem/1.4; colour `--accent` / `--on-bg2`. | `style.css:1087-1091, 1110-1112` |
| `.loading`, `.empty` | padding 4rem 1.6rem, centred, colour `--on-bg2`. | `style.css:894-899` |
| `.pill` | inline-flex, gap 0.5rem, padding 0.2rem 1rem, radius 1.4rem, background `--c`, white text, 1.3rem, nowrap. `.meta` = wrapping row of pills, gap 0.6rem; `.meta.center` centres them. | `style.css:1509-1519, 1844-1848, 9098-9100` |
| `.list` / `.list-item` | column gap 1rem / row flex, gap 1.2rem, padding 1.2rem 1.4rem, border 0.4rem `--c`, radius 2.4rem, fill `--c2`; `strong` 2rem/1.2 (wraps anywhere), `small` 1.3rem/1.4 at 75% opacity. | `style.css:1810-1843` |
| `.avatar-badge` | 4.4rem × 4.4rem, centred avatar icon size 24, no box. | `style.css:1651-1660`; `app.js:387-388` |
| `.panel` | border 0.4rem `--c`, radius 2.4rem, fill `--c2`, padding 1.6rem 1.4rem; `h2`,`h3` 700 2rem/1.2 with 0.8rem below; `p + p` 0.8rem apart. | `style.css:1456-1478` |
| `.btn` / `.btn.small` | min-height 7.2rem, padding 1rem, border 0.4rem, radius 2.4rem, 700 2.4rem / min-height 4.8rem, padding 0.6rem 1.4rem, radius 1.8rem, 1.6rem. | `style.css:1189-1210, 1262-1267` |
| `.close-btn` | stacked sticker: column, gap 0.5rem, label 1.6rem/1.2; pressed scale 0.88. | `style.css:5613-5634` |
| `.table-wrap`, `table` | horizontal scroll wrapper; table 100% wide, 1.4rem; cells padding 0.7rem 0.8rem, left-aligned, nowrap, bottom rule 0.2rem `--c` (none on the last row); body row headers may wrap. In a panel or a sheet the scroller runs out to the card's or sheet's own edges (1.4rem / 1.6rem of its padding moves inside it), so columns slide under the edge. | `style.css:1849-1894, 10918-10925` |
| `details > summary` | 1.6rem, prefixed `▸ ` closed / `▾ ` open, no native marker. | `style.css:1926-1940` |
| `show(name, html)` | Sets `page = name`, closes any sheet, removes in-game mode, marks the home-style pager on for `home` and `history`. Same page name redrawn → DOM is patched in place (no slide, scroll kept; an emote bubble is never turned into another, and a match table already filled in is left alone). New page → replaced, scrolled to top, slides in. The very first page after load has no slide-in. | `app.js:575-628` |
| `matchLength(match)` | `best_of === null` → `Play until you leave`; `1` → `Single game`; `series_mode === "points"` → `{n} games · total pts`; else `Best of {n}`. | `app.js:325-332` |
| `starter[first]` | `host` → `Host first`; `guest` → `Guest first`; `alternate` → `Alternate each game`; `random` → `Random each game`; `winner` → `Previous winner first`; `loser` → `Previous loser first`. | `app.js:29-36` |
| `rulesChip(match)` | A tappable pill (`c-p1`), accessibility label `Show the rules`; glyph `house.fill` 14 + `House rules` when `match.house_rules`, else glyph `list.bullet.clipboard.fill` 14 + `{n} rule` / `{n} rules` (n = enabled rules in `catalog`). Tap opens the lobby rules sheet (§3.5). Press scale 0.92. | `app.js:338-341`; `style.css:1522-1532` |
| `dateLabel(at, options)` | See §6.4. | `ui.js:8-15` |
| `statNumber`, `statPercent`, `statSeconds`, `recordText` | See §7.1. | `app.js:4507-4528` |

Display-name fields (`data-max-chars="12"`) hold at most **12 characters as a person counts them** (an emoji is one, however many code points it has); typing past that is cut as it is typed (`ui.js:798-812`). The server cuts to the same 12 (`server.py:1301, 1321-1324`).

---

## 3. Play with Friends

### 3.1 The page — `friendsPage` (`app.js:3434-3459`)

Purpose: list joinable tables and tournaments; entry to hosting. Opened from Start a Game's `Play with Friends` (sub line `or Pass & Play`; `tabs.js:2171`, Appendix I). With no connection that entry is replaced by `Pass & Play`, so this page is not reachable offline from there (J).

Behaviour on entry

1. `document.title = "Play with Friends · Golf"` (`app.js:3435`).
2. Stops the tournament poll (`stopTournament`, `app.js:3436`).
3. If the current path contains `/tournament/` or `/lobby/`, the URL is replaced with the app root (`app.js:3438`). Otherwise the URL is left alone — **this page has no route of its own** (reloading it lands on whatever URL was last set, normally home).
4. Fetches in parallel `GET /api/lobbies` and `GET /api/tournaments` (`app.js:3439`). A failed tournaments call yields `[]` silently (`tournament.js:69-75`); a failed lobbies call throws to the click handler, which toasts the error message and leaves the previous screen up (`app.js:5441-5443`).
5. **No loading state**: nothing is drawn until both calls return.
6. No polling. `Refresh` (or re-entering) re-runs the function; the redraw is patched in place.

Layout (`.page`, not scrolling, so the button stack is pinned to the bottom)

1. `pageHead`: Back → `home`; title `Open Tables`; `Refresh` sticker (`data-nav="friends"`) at the title's right (`app.js:3445`).
2. Either
   - a `.stack.wide > .stack > .list` holding **tournament rows first, then table rows** (`app.js:3447-3452`), or
   - when there are no tables and no tournament rows: `emptyNote` with the two lines `No open tables yet.` / `Host one and invite a friend!` (`app.js:3453`).
3. Bottom `.stack` of three full-width buttons (`app.js:3455-3457`):

| Order | Class | Icon | Label | Action |
|---|---|---|---|---|
| 1 | `btn c-p1` | `house.fill` 34, tilted −6° (one icon, on the left only) | `Host a Table` (pad `y`) | `navigate("host")` → `startSetup("host")` (D1) |
| 2 | `btn c-p4` | `trophy.fill` 33 | `Host a Tournament` | `navigate("tournament")` → `startSetup("tournament")` (D1 + §13.1) |
| 3 | `btn c-s7 c-passplay` | `person.2.fill` 33 | `Pass & Play` | `navigate("passplay")` → `passPlayPage(0)` (D1) |

Before `host`/`tournament`, if a `#username` input is on screen its value is saved as the display name (`app.js:4997-5000`).

Which tournaments are listed: those with `status === "open"`, plus those with `status === "live"` that the viewer is in (`mine`) (`app.js:3441`). Row format: §13.2.

Which tables are listed (server): every table that is not solo, not pass-and-play (`local`), not a tournament match, and not `closed` (`server.py:3531-3535`) — so tables already playing are listed too, Ranked and Quick Play ones among them.

Table row (`app.js:3449-3450`) — a `button.list-item`, `data-lobby="{id}"`:

| Part | Content |
|---|---|
| `open` | `lobby.status === "waiting" && lobby.players < lobby.capacity` |
| Colour | `c-p1` when open, else `c-fw` (row and avatar badge) |
| Leading | `avatarBadge(lobby.avatars[0])` — the host's avatar |
| Title (`strong`) | `lobby.name` |
| Subtitle (`small`) | `{lobby.names[0]} · {players}/{capacity} players · {matchLength(lobby)}` and, when not open, ` · {status}` where the first `_` of the status is replaced by a space (`playing`, `round over`, `finished`, or `waiting` for a full waiting table) |
| Trailing | `chevron.right` glyph 20 |

The list row shows **no** rule chips or House-rules marker; those appear only on the review screen (§3.2). `capacity` is 2 for `1v1`, **32** for `many` (`server.py:701-703`; it was 30 before 1.5.0).

Tap a row → `publicLobby(id)` (`app.js:5376`). Tap a tournament row → §13.5.

### 3.2 Review rules, then join — `publicLobby(id)` (`app.js:3460-3481`)

Entry: tapping a table row, or opening `/lobby/{id}` (§12.1).

1. `GET /api/lobbies/{id}` → the public table object (`server.py:1396-1413, 4938-4940`): `id, name, names[], status, best_of, first, rules{key:bool}, players, solo, house_rules, house_version, series_mode, game_type, capacity, score_preview, show_odds, patch, avatars[], practice, rated, quick, rule_draft, tutorial, tutorial_offer, tutorial_lesson, tutorial_paused, rematch_votes, tournament, ai_match` (A owns the schema). Unknown id → 404 `That lobby is no longer available.` (`server.py:2340-2344`), surfaced as a toast; from a deep link the app then goes home (§12.1).
2. If `session.room_id === id` (the viewer already sits there) → `resume(id)` instead (§4.6) and nothing below happens (`app.js:3462-3465`).
3. URL replaced with `/lobby/{id}`; title `{info.name} · Golf`; `chipMatch = info` (the rules sheet's subject) (`app.js:3466-3468`).
4. `full = info.players >= info.capacity || info.status !== "waiting"` (`app.js:3469`).

Layout (`.page`; the Join row is pinned to the bottom) (`app.js:3473-3478`)

1. `pageHead`: Back → `friends`; no title row.
2. `.stack.wide`:
   1. `.stack`: the table's name as a `tabTitle` (arched, set smaller past 15 characters, §2); `.meta.center` pills in order: `Hosted by {names[0]}`, `{matchLength(info)}`, `{players}/{capacity} players`, then the rules chip.
   2. Only when the device has **not** chosen a profile (`profileChosen()` false = `golf-name` or `golf-avatar` missing from storage, `app.js:407-413`): the avatar wheel `avatarPicker(info.players)` (wearing seat colour `c-s{players % 8}`; D1) followed by a field labelled `Your Display Name` — text input `#username`, at most 12 characters (§2), prefilled with `session.username`, accessibility label `Your display name`, leading icon `character.cursor.ibeam`.
   3. When `full`: `<p class="hint dark">` `This table is full or already playing.`
3. Bottom `.row`: `btn c-p1 grow`, `data-join="{id}"`, **disabled when `full`**: `figure.2` 33 tilted, label `Join Table` (pad `y`), mirrored `figure.2` 33.

After drawing, the avatar wheel is centred on the current avatar without animation (`app.js:3480`).

No polling: the screen is a one-time snapshot. If the table filled meanwhile, Join fails with the server's 409 (below).

Unlike the waiting room, this screen has **no** "who goes first" pill.

### 3.3 Join — the `data-join` action (`app.js:5377-5389`)

1. `saveName(name())` — `name()` is the trimmed `#username` value if that input exists, else `session.username`, else `Player` (`app.js:389-401`).
2. Guard: `abandonExisting()` (C2). If the viewer is at another table this may prompt; a "stay" answer aborts the join.
3. `POST /api/lobbies/{id}/join` with `{ "username": session.username, "avatar": session.avatar }` plus `"via": "link"` **only when `linkedLobby === id`**.
4. If no other table entry happened meanwhile (`tableEpoch` unchanged) → `enterRoom(response)` (§4.6).

`linkedLobby` (`app.js:5656, 5683`) is set to the id **only by `route()`**, i.e. when the app was opened (or popped back) at the address `/lobby/{id}`. Tapping a row in the list does not set it, even though it rewrites the URL to the same address. It is never cleared. **Since 1.5.2 the server accepts `via` but does nothing with it**: "Spreading the gospel" counts sign-ups through a player's invite link instead (`server.py:4948-4951`; H).

Server behaviour (`server.py:4948-4980`): already seated → returns the snapshot; in `1v1` the joiner takes seat 1 and **the first game is dealt immediately** (the response already has `game`, so the joiner goes straight to the board); in `many` the joiner is appended and the table stays `waiting`. Joining leaves any queue. Everyone at the table is sent a new snapshot.

Errors (all shown as a toast via `app.js:5441-5443`):

| Status | Message | Source |
|---|---|---|
| 404 | `That lobby is no longer available.` | `server.py:2343` |
| 409 | `This lobby is full or already playing.` | `server.py:4957` |
| 409 | `Leave your current table before creating or joining another.` | `server.py:4304` |
| 409 | `Your Classic match is starting. Please wait a moment.` | `server.py:4301` |
| 409 | `Choose your unique name before joining a game.` (signed in, no unique name yet) | `accounts.py:187`, `server.py:2322-2326` |
| 422 | `Please enter a name without control characters.` | `server.py:1294-1298` |
| 422 (schema) | `Check the form fields and try again.` (client's generic text for non-string `detail`) | `app.js:531-534` |

### 3.4 Waiting room — `waitingRoom()` (`app.js:3482-3505`)

Shown by `renderRoom` whenever the current table snapshot has `game == null` (`app.js:3616`): a hosted table before its first deal, a `many` table gathering players, or a table reset to `waiting` (e.g. rematch with an empty seat, `server.py:2021-2029`).

Inputs: the table snapshot `state` (`server.py:1524-1558`): `name, names[], avatars[], connected[], viewer, players, capacity, first, game_type, rules, house_rules, best_of, series_mode, id, emotes[]`.

- `many = state.game_type === "many"`.
- Invite URL = `{location.origin}{basePath}/lobby/{state.id}` (`app.js:3484`).
- Seat colour = `c-s{seat % 8}` (`app.js:3485`).
- `chipMatch = state`.

Layout (`.page`; bottom `.stack` pinned) (`app.js:3497-3502`)

1. `pageHead("data-leave")`: Back **leaves the table** (§3.6); no title row.
2. `.stack.wide`:
   1. `.stack`: `state.name` as a `tabTitle`; `.meta.center` pills: `{matchLength(state)}`, `{players}/{capacity} players`, `{starter[state.first]}`, rules chip.
   2. `.share` row (flex, centred, gap 1.2rem; `style.css:1969-1981`): a read-only field labelled `Invite Link` (icon `link`; input accessibility label `Lobby invite link`; value = invite URL; field 1.5rem, min-height 5.6rem) and a stacked sticker `close-btn c-fw share-copy` — icon `doc.on.doc.fill` 30 over `Copy`, accessibility label `Copy the invite link`, `data-copy="{url}"`.
   3. `.list`, one `.list-item c-s{seat}` per entry of `state.names`:
      - Leading badge: in a 1v1 table with seat 1 still empty (`!many && seat === 1 && state.players < 2`) a placeholder badge with icon `person.fill` 24; otherwise the seat's avatar.
      - `strong`: `youStar()` when `seat === state.viewer`, then the seat name (the empty 1v1 seat's name is the server's `Waiting...`, `server.py:4317`).
      - `small`: `Host` for seat 0, otherwise `Player {seat + 1}`; then ` · ` and `connected` when `state.connected[seat]`, else `seat open` for the empty 1v1 seat (`!many && seat === 1`), else `offline`.
      - Your own row ends with the chat button; anyone's emote floats over their row (§3.7).
   4. `<p class="hint dark">`: `The host starts once at least three players have joined.` (many) or `The game starts automatically when a friend joins.` (1v1).
3. Bottom `.stack`:
   - Host only (`state.viewer === 0`): `btn c-p3`, `data-invite-open`: `person.fill.badge.plus` 32, `Invite a Player` (pad `x`).
   - `many` only, a `.row`:
     - host: `btn c-p1 grow`, `data-action="start"`, **disabled while `state.players < 3`**: `play.fill` 32, `Start Game` (pad `y`);
     - others: a non-interactive `btn c-fw grow` at font-size 1.8rem, status role, text `Waiting for players…`.
   - 1v1: no Start control at all (the game starts when the second player joins).

Controls

| Control | Effect | Source |
|---|---|---|
| `Copy` | Writes the URL to the clipboard → toast `Invite link copied.`; if the clipboard API throws → toast `Copy the lobby link from the address bar.` | `app.js:5403-5411` |
| `Invite a Player` | `socialMode = "players"`; a presence poll and, signed in, `GET /api/friends` run together; then the invite dialog opens (below). | `app.js:5296-5303` |
| `Start Game` | `move("start")` (C2) → `POST /api/lobbies/{id}/action {action:"start", version}`. Server needs ≥ 3 seats in `many` and the caller in seat 0; otherwise 409 `The host can start when the guest is ready.` | `app.js:5436-5440`; `server.py:1980-1984` |
| Rules chip | Opens the lobby rules sheet (§3.5). | `app.js:5073` |
| Chat button, an emote, the bell | §3.7 | `app.js:5141-5165` |
| Back | Leave (§3.6). | `app.js:5396-5402` |

Live updates: every snapshot from the socket redraws the waiting room in place. If the lobby rules sheet was open it is reopened exactly as it was — same scroll offset, same expanded examples, without the slide-in (`app.js:3493-3494, 3504`; `app.js:354-375`).

Server status line (not rendered by the waiting room, but present in `state.message`): `The host starts with at least three players.` / `Waiting for a second player. The game starts when they join.` (`server.py:1428`).

Invite dialog (D1 owns `renderSocial`; strings repeated because both the waiting room and the tournament lobby open it) (`app.js:1355-1400`; `style.css:6193-6243`). Its contents scroll inside it under the fixed heading; the close sticker sits on the corner.

- Close `x` (accessibility label `Close`), heading `Invite a player`, hint `Players online right now who aren't at a table with someone or in a tournament.`
- One row per `presenceState.players` entry: a blue card (avatar, `display_name`, subtitle `@{unique_name}` or `Guest`, plus ` · playing Golfbot` when `solo`) and beside it a stacked sticker `Invite` (icon `person.fill.badge.plus` 30; accessibility label `Invite {name}`) which becomes disabled `Invited` (icon `checkmark.circle.fill`; label `Invited {name}`) once the player id is in `presenceState.invited`.
- Empty: `No one else is online right now. Share the invite link instead.`
- **Your friends who are not on** (a table only, never a tournament; only when there are any): heading `Your friends`, hint `Not on Golf right now: they get a notification on their phone to join you.`, then a green row each — avatar, name, `@{unique_name}` — with the sticker `Notify` (`bell.fill` 30; label `Notify {name}`), which becomes disabled `Notified` (`checkmark.circle.fill`; label `Notified {name}`) for the rest of this visit. Left out: friends in the list above, and friends whose status is `in_game`.
- Tap `Invite` → `POST /api/lobbies/{state.id}/invite {player_id}` (or the tournament endpoint when a hosted tournament lobby is on screen, `hostedLobby()`), then a presence poll (`app.js:5251-5259`). Invitations expire after 90 s (`server.py:4265`).
- Tap `Notify` → `POST /api/lobbies/{state.id}/invite-friend {unique_name}` → toast `Notification sent.` (`app.js:5304-5315`).
- The dialog closes itself when the table is no longer `waiting` and no hosted tournament lobby is showing (`app.js:1359`).

| Status | Message (toast) | From | Source |
|---|---|---|---|
| 403 | `Only the host of an open lobby can invite players.` | invite, invite-friend | `server.py:4081-4082, 4091-4092` |
| 409 | `That player is no longer available.` | invite (table, tournament) | `server.py:4253-4255` |
| 429 | `Please wait before sending more invitations.` (10 per 60 s, both kinds together) | all | `server.py:4100-4102, 4260-4262` |
| 403 | `Sign in to invite your friends.` | invite-friend | `server.py:4094` |
| 404 | `You can only invite your friends this way.` | invite-friend | `server.py:4095-4097` |
| 409 | `{name} hasn't turned on notifications. They'll see your invite when they next open Golf.` (it is still kept in their notification history) | invite-friend | `server.py:4108-4109` |
| 409 | `This tournament is not taking players.` | tournament invite | `server.py:5716-5717` |
| 403 | `Only the host can do that.` | tournament invite | `server.py:5751-5755` |

### 3.5 Lobby rules sheet — `lobbyRulesSheet(match)` (`app.js:345-352`)

A bottom sheet (`sheet rules-sheet c-p1`, dialog, accessibility label `Rules in play`) for `chipMatch` (the table on the join page, the waiting room's table, or a tournament's settings with the tournament's name):

1. Head: `h2` = `match.name`; Close sticker (`xmark.circle.fill` 44 over `Close`, pad `b`).
2. `h3`: `{n} rule in play` / `{n} rules in play`, plus ` · House rules` when `match.house_rules`.
3. One `ruleHelpCard(rule)` (C2) per enabled rule in catalog order, or — when none — the paragraph `Base scoring only — no optional rules.`

Closes on Close, on a tap on the dimmed area behind it (`app.js:5004`), or Escape (`app.js:5531`). While it (or any sheet or dialog) is up, the page behind does not scroll (`app.js:708-759`). Once it has finished rising (450 ms + 60 ms) it is drawn once more in place; that is a Safari paint workaround with nothing to port (`app.js:361, 660-676`).

### 3.6 Leaving, and guards when starting/joining something while seated

`abandonExisting()` / `leavePrompt()` are specified in C2. What matters for the flows in this appendix:

| Trigger (this appendix) | Guard |
|---|---|
| `Join Table` (`data-join`) | `abandonExisting()` first; abort on "stay" (`app.js:5380`) |
| `Join Tournament` | `abandonExisting()` first (`tournament.js:899`) |
| Accepting a table/tournament invitation while `session.room_id` is set | `abandonExisting()` first; on "stay" the button is re-enabled and nothing is sent (`app.js:5264-5267`) |
| `Create Tournament` / `Let’s Play!` (D1 `submitSetup`) | `abandonExisting()` first (`app.js:3308`) |
| Quick Play or Rule Draft's `Play again` after the opponent left (`data-quick-requeue`, C1) | `abandonExisting()`, home, then straight back into that queue (`app.js:5186-5199`) |
| Debug 8-bot table | `abandonExisting()` first (`app.js:5339`) |
| Back in the waiting room / `Quit` / `Exit` / `Back to menu` (`data-leave`) | spectator → the Watch tab (or the bracket for a tournament match, `tournament.js:821-827`); otherwise `abandonExisting()`, then `state = null` and `home()` (`app.js:5390, 5396-5402`) |
| Opening a tournament page | **No guard and no leave**: `tournamentPage` only closes the socket and clears `state` (`tournament.js:118-119`); the seat is kept. Exception: coming from a decided tournament table, the seat is given up silently (§13.5). |
| Being taken to a tournament match / a queue match | No client guard; the server stands the player up from any other table (`server.py:5835-5840`). `tableEpoch` is incremented so any in-flight join/host result is discarded (`tournament.js:99`, `app.js:1339`). |
| Google sign-in while seated | Refused in the UI (with a reason) unless the table is a guest's Play Solo run (§5.2). |
| Sign out while seated | Not guarded client-side; server answers 409 `Leave your current table before changing sign-in.` (`server.py:3277, 4299-4304`), shown as a toast. |

Stale-result rule used throughout: a flow captures `epoch = tableEpoch` before awaiting the network and drops its result if `tableEpoch` changed meanwhile (`app.js:3609-3611, 5378-5387, 5397-5399`).

The server's backstop for every create/join endpoint is 409 `Leave your current table before creating or joining another.` (`server.py:4299-4304`).

### 3.7 Emotes in a lobby (`app.js:277-322, 3487-3500`; `style.css:10808-10859`)

Added in 1.5.1, the same in a table's waiting room and a tournament's lobby (§13.4). What is on the bar, and its editor, are D1's.

- **Chat button**: at the end of your own row, icon `text.bubble.fill` 30, accessibility label `Quick emotes`, expanded state reported; 4.8rem square, reaching 0.4rem into the card's padding.
- **Menu**: a tap floats the quick emotes up from the button — right edge 0.4rem past it, bottom 0.2rem above it, growing from its bottom-right corner (`pop` 0.3 s spring): the table's own menu (C1: the faces, the bell that mutes others, the sayings in two rows). A tap anywhere outside the menu and the button closes it (`app.js:5455`), as does sending one, or the game starting (`app.js:3617`).
- **Sending** (waiting room): `POST /api/lobbies/{id}/emote {emote}`; the response is a snapshot. Unlike at a table, your own emote shows only once the server has answered (`app.js:246-250`). 403 `You do not have a seat in this lobby.`; 403 `Earn the flag “{flag}” to use this emote.`; 409 `Emotes are available in the lobby and at the game table.` (`server.py:5063-5084`).
- **The bubble**: floats over the sender's row, never moving it, as near after the name as the row has room for: 1.4rem past the name's end; when the row is too narrow it covers the end of the name rather than leave the row. A spectator's bubble (C1) in the seat's colour, tail pointing left at the name: a picture 4.6rem, or the saying 700 1.5rem/1.1. It shows for **4000 ms**: in from the left over the first 14%, still until 84%, then drifting back left and fading (`style.css:4509-4532`).
- A redraw of the page never restarts or skips a bubble that is up; a new emote from the same player is a new bubble (`app.js:312-322, 579-580`).
- In a waiting room the bubbles are exactly what the snapshot's `emotes` lists: when someone leaves, the seats after theirs move up and their emotes with them (`app.js:208-218`; `server.py:5311-5317`).

---

## 4. Live table connection (protocol & client state machine)

### 4.1 Client state

| Variable | Meaning | Source |
|---|---|---|
| `session.room_id` | The table this player is seated at (server truth at boot; kept in step by `accept`). | `app.js:17, 3591` |
| `state` | Latest accepted snapshot of the table on screen (seated or watched); `null` when none. | `app.js:18` |
| `socket`, `heartbeat`, `retry` | The one live WebSocket, its ping interval, and its pending reconnect timeout. | `app.js:19-21` |
| `page` | Current screen name; `"room"` while the table (or waiting room) is showing. | `app.js:23` |
| `SIDE_PAGES` | `history, stats, account, patches, notifications, rules, leaderboard, cards, spectate, passplay, tournament` — screens that can sit over an open table without the table redrawing over them (`stats`, `account`, `leaderboard` and `spectate` name pages that no longer exist). A player's profile page (`profile`) is **not** among them: see §17. | `app.js:27` |
| `tableEpoch` | Bumped when the app is moved to a table by the server (queue match, tournament match). | `app.js:24, 1339`; `tournament.js:99` |
| `watching`, `watchSeat` | Spectating: the watched table id and whose seat is at the bottom (D1). | `app.js:3117-3119` |
| `busy` | A `move()` is in flight (C2). | `app.js:22` |

### 4.2 Opening the socket — `connectRoom(id)` (`app.js:3515-3548`)

1. `closeSocket()` first: clears the heartbeat interval and the retry timeout, sets `socket = null`, then closes the previous socket (`app.js:3508-3514`). Because `socket` is nulled before closing, the old socket's `onclose` is ignored — **a deliberate close never reconnects**. A table played on the device with no connection (id starting `offline-`) has no socket at all: the function stops here, and that table's engine pushes its snapshots itself (`app.js:3517-3518`; J).
2. URL: `{wss if the page is https, else ws}://{location.host}{basePath}/ws/{id}` (`app.js:3519-3521`). `basePath` is the path of the document's base URL without a trailing slash (`""` at the root, `/golf` on the public deployment; `app.js:5-6`, `server.py:6155-6156`).
3. Authentication is the session cookie `golf_session` sent with the upgrade request (`server.py:60, 6021`). The server closes with **code 4403** before accepting when: an `Origin` header is present and its host differs from the `Host` header; the cookie is not a known session; the room does not exist; or the session neither holds a seat there nor is registered as watching it (`server.py:6017-6029`).
4. `onopen` (ignored if this socket is no longer current):
   - send the text frame `hidden` if the app is "away", else `visible` (§4.4);
   - when spectating this table, send `seat:{watchSeat}`;
   - start the heartbeat: every **20000 ms** send the text frame `ping` (only while the socket is open).
5. `onmessage`: every frame is a complete JSON snapshot of the table as this viewer sees it → `accept(JSON.parse(data))` (§4.5). There are no other message types.
6. `onclose` (ignored if not current): §4.3.

Client → server frames (all plain text):

| Frame | When | Server effect (seated player) | Source |
|---|---|---|---|
| `visible` / `hidden` | on open; on every visibility/focus change | Marks this socket in front / away. Turn push notifications are sent only when no socket of the player is in front; switching away mid-turn drops that turn from move-time stats. | `server.py:6041-6046, 2457-2458` |
| `ping` | every 20 s | Keeps the session and table fresh, wakes a stalled bot. (A table with nobody connected and nothing happening for 15 minutes is put away, `server.py:1222-1235`.) | `server.py:6050-6054` |
| `seat:{n}` | spectators: on open and when turning the table (D1/C2) | Records the watched seat and re-broadcasts to everyone. | `server.py:5264-5269` |

**Every text frame from a seated player is answered with a fresh snapshot** to that socket (`server.py:6055`); for a spectator, every frame other than a valid `seat:N` is answered with a snapshot (`server.py:5270`). So `ping` doubles as a 20 s state refresh.

Server → client: a snapshot on connect (the server broadcasts to the whole table when a socket joins, `server.py:6036-6037`), after every accepted action or table change (`broadcast`, `server.py:2346-2378`), and in answer to every frame. A send that takes longer than 3 s is abandoned and that socket gets no further broadcasts (`server.py:2362-2371`). Spectators get a second push a moment later when the win chances have been worked out (`server.py:2373-2378`).

Server-side consequences of the socket's lifetime (the iOS networking layer must respect these):

- While at least one socket of a seat is connected, `connected[seat]` is true. When the last one closes, the seat's `disconnected` time is stamped and everyone is re-broadcast (`server.py:6058-6069`).
- **Rated tables and tournament matches** (`playing` or `round_over`, not AI-vs-AI): a seat with no socket for **180 s** (`RATED_GRACE`) forfeits; in a tournament the entrant is also withdrawn (`server.py:1241, 5420-5433, 5814-5820`). The clock also starts at the deal for any seat that has no socket at that moment (`server.py:772-773`).
- **Quick Play and Rule Draft tables**: the same 180 s without a socket closes the table as if that player had left; nobody loses anything by it (`server.py:5434-5442`). If that player returns they read `You were away a while, so this table closed. Nothing is lost by it.`; the one who stayed reads `Your opponent left. Play again against someone else, or exit to the menu.` (`server.py:1421-1425`).
- Being connected does not stop the **90 s move clock** at tables between people (A, C1): a suspended app still has its moves made for it.
- A Play Solo (practice) table is saved and its bot paused when the player's last socket closes (`server.py:6066-6068`).
- If a session's seat is taken away while connected, the next frame it sends gets close code 4403 (`server.py:6047-6049`).

### 4.3 Reconnection (`app.js:3538-3547, 3553-3559`)

On an unexpected close:

1. Stop the heartbeat.
2. If the socket had opened at least once **and** `page === "room"` **and** the document is visible → toast `Reconnecting to the table…`. (A close while in the background, or a failure before ever opening, is silent.)
3. After a fixed **1800 ms**: if still spectating this id → `followWatched()` (D1); else if `session.room_id === id` → `connectRoom(id)` again; otherwise nothing.

There is **no backoff, no attempt limit, and no inspection of the close code** — 4403 is retried like any other close, every 1.8 s, for as long as `session.room_id` still equals that id. There is no `onerror` handler. The loop ends only when something calls `closeSocket()` (going home, leaving, opening a tournament page, opening another table) or `session.room_id` changes.

Immediate reconnect on return: `reportPresenceToTable` (below) cancels the pending retry and reconnects at once when the app comes back to the front with `page === "room"`, a seat (`session.room_id`), and a socket that is neither open nor connecting. (Not done for spectating.)

### 4.4 Foreground/background reporting (`app.js:3549-3562`)

- "Away" = `document.visibilityState === "hidden"` **or** the window does not have focus.
- `reportPresenceToTable` runs on `visibilitychange`, window `focus`, and window `blur`:
  1. if the socket is open, send `hidden` or `visible`;
  2. if not away, seated, on the table screen, and the socket is closed/closing → clear `retry` and `connectRoom(session.room_id)` now.
- Separately, every presence poll (`POST /api/presence`, D1) carries `visible: document.visibilityState === "visible"` (`app.js:1517-1522`).

### 4.5 Accepting a snapshot — `accept(next)` (`app.js:3563-3596`)

Applied to every snapshot, whatever its origin (socket, action response, state fetch, join/host response):

1. **Stale rejection**: drop it when `state` exists, `state.id === next.id`, and `next.version < state.version`. Equal versions are accepted (the same version can carry new emotes/odds).
2. `syncEmotes(next)` (D1).
3. `changed` = the game phase or `decision_player` differs from the previous snapshot. `finished` = the same table went from `playing` to `round_over` or `finished`, the viewer is not a spectator, and it is not a Puzzle Rush puzzle.
4. `state = next`. When `finished`: after **700 ms** `loadMyFlags()` (a flag just earned is announced; H), and after **900 ms** `GET /api/leaderboards`, whose records are compared with the ones last seen (a record won or lost is announced; H) and which becomes the cached boards. Failures are silent.
5. `renderVoidOffer()` (C2).
6. Pass & play (`next.local`): `holdForPass(next)` (D1). Any other table: a "pass it on" card still up from an earlier Pass & Play table is taken away.
7. Spectator snapshot (`next.spectator`): `next.viewer = min(watchSeat, names.length − 1)`; if `next.status === "closed"` → `followWatched()`. Otherwise (seated): `session.room_id = next.id`.
8. If the current page is one of `SIDE_PAGES` → stop here (state is kept current, nothing is drawn).
9. `page = "room"`; if `changed`, clear the card selection; `renderRoom()`.

`renderRoom()` (`app.js:3613-3620`): no `state` → nothing; title `{state.name} · Golf`; **`state.game == null` → waiting room (§3.4)**; otherwise close a lobby's emote menu, refresh an open in-game rules sheet in place (`closeSheetIfStale`, C2; `app.js:3621-3638`) and `renderBoard()` (C1). The board itself distinguishes play, between-games, series-over and closed states from `state.status` (`waiting`, `playing`, `round_over`, `finished`, `closed`; `server.py:382, 792, 980-989, 5335`) and `state.game.phase`.

### 4.6 Entering and resuming a table

`enterRoom(next)` (`app.js:3597-3605`) — the single way into a seated table (a watched one goes through `enterWatch`, D1, which replaces the URL with `/spectate` instead):

1. `page = "room"`.
2. `markPatchSeen()` (D1): playing on this patch counts as having seen its notes.
3. **`history.pushState`** to `/lobby/{next.id}` (the only push in the app).
4. Clear the card selection; `accept(next)`.
5. If `next.resume_notice` is set → toast it. The only server value is `Your saved game was reset for this update. Your solo streak is preserved.` (`server.py:4774, 4799`).
6. `connectRoom(next.id)`.

`resume(id = session.room_id)` (`app.js:3606-3612`): clears `leaveAfterSignIn`; no id → `home()`; else `GET /api/lobbies/{id}/state` and, if `tableEpoch` is unchanged, `enterRoom(snapshot)`. Errors: 404 `That lobby is no longer available.`; 403 `You do not have a seat in this lobby.` (`server.py:1526-1527`).

`navigate("resume")` (`app.js:4991-4995`) — used by Back on every side page while seated, by Back on a profile opened from a table, and by `Resume your table` (Start a Game, Settings): close any sheet, `page = "room"`, `resume()`. Note that each resume pushes another history entry.

Callers of `enterRoom`: join (§3.3), invitation accept (`app.js:5285`), host/solo setup and Play Solo (D1), queue match (D1), puzzles, Puzzle Rush and challenges (F, H), the Tutorial (G), debug table, `resume`, and `enterTournamentMatch` (§13.6).

### 4.7 Entering a tournament match

See §13.6. In short: each presence poll (every 1.5 s while in a tournament) and each tournament-page poll checks for "your match's room id"; when there is one that has not been entered yet, the app fetches its state, bumps `tableEpoch`, calls `enterRoom`, and toasts `{tournament name} · {match label}`.

### 4.8 Actions over HTTP

Moves are **not** sent over the socket: `move()` posts to `/api/lobbies/{id}/action` with the snapshot `version` and feeds the response to `accept` (C2; `app.js:3848-3888`). A version mismatch is 409 `The table changed. Please try your action again.` — except for `next_round` and `rematch`, which are taken whatever version they were sent for, so the other player readying up never turns yours away (`server.py:1965-1969`).

### 4.9 Every request: `api()` (`app.js:499-558`)

The one function all screens use. It decides what a failed request looks like, so it matters to every flow here.

- Same-origin, cookies sent, JSON body. Success → the parsed body. A body that is not JSON counts as `{detail: "The server could not complete the request."}`.
- Not OK → an error whose message is `detail` when that is text, else `Check the form fields and try again.` (the server's validation errors are lists), with the HTTP status attached.
- **The server has forgotten this session** (it keeps sessions in memory, so a restart loses them): when the message begins `Open the home page to create a session.` or `Refresh the page and try again.`, the client once does `GET /api/session`, adopts the new session (keeping this device's avatar, and its name unless the account has one), lays Google's sign-in button out again for the new nonce, and **repeats the request once** with the new `csrf_token`. The player sees nothing. (Added 1.5.2.)
- The server was never reached → error `You're offline.` (the device says it has no connection) or `Can't reach Golf. Check your connection.` — unless the request is one that can be answered on the device (J), which it then is (`app.js:504-522`; `offline.js:35-39`).

---

## 5. Account & profile

The Profile page of 1.4.0 was removed in 1.5.0. Its parts are on the home screen's **You tab**, in the `Profile` view (Appendix I owns the tab and its strip). `/account` and `/stats` open that tab.

### 5.1 The Profile view of the You tab — `youProfileHtml()` (`tabs.js:3047-3067`)

Top to bottom:

| # | Part | Owner |
|---|---|---|
| 1 | Profile form: avatar wheel, name field, `Saved` | §5.3 (the wheel itself: D1) |
| 2 | Account button | below |
| 3 | The emote bar's editor | D1 |
| 4 | Your own numbers (MMR, last split, streaks, puzzle level, flags, time played), as rows; filled in when `GET /api/profile?player={you}` answers, nothing before that, and silently absent if it fails (`tabs.js:3502-3510`) | H |
| 5 | Title `Personal Records`, then your bests as cards | H |
| 6 | Title `Your Stats`, then your full stats on request | §8.2 |

The account button (`.btn.small.c-p1.you-signin`: left-aligned, `person.crop.circle.fill` 22 tilted, gap 1rem, left padding 1.6rem; second line 1.3rem in the button's border colour; `style.css:8290-8298`):

| State | Label / second line | Tap |
|---|---|---|
| Guest | `Sign in` / `Keep your stats and add friends` | Google sign-in (§5.2) |
| Signed in, no unique name yet | `Choose your unique name` / `Your games are kept under it` | the unique-name sheet (§5.4) |
| Signed in | `@{unique_name}` / `Your account` | the account sheet (§5.4) |

### 5.2 Google sign-in (`app.js:3988-4123`)

On the web, Google's own button must be what is pressed, so every Sign in button of ours has Google's laid invisibly over it, stretched to its size (`signInButton`, `mountGoogleSignIn`; `style.css:8266-8288`). **What a player sees is one button of ours; a tap opens Google's sign-in.** It is mounted whenever a tab with such a button is drawn, on the leave prompt, on an invite link's sheet, and again when the session is reopened (§4.9).

Where a Sign in button appears: the You tab; the leave prompt for a guest's Play Solo run (C2); an invite link's welcome sheet (H).

`canSignIn(say)` — first reason that applies; with `say` it is toasted (`app.js:4000-4013`):

| Condition | Toast |
|---|---|
| Already signed in | none (nothing happens) |
| The server has no `google_client_id` | `Google sign-in is not available on this server yet. You can keep playing as a guest.` |
| The page is inside another app's own browser (Messenger, Facebook, Instagram, Snapchat, TikTok, LINE, X, LinkedIn, Pinterest, or an unnamed one: `this app`) | `Google doesn't allow signing in from inside {app}. Open Golf in Safari or Chrome to sign in.` |
| Seated at a table, unless it is a guest's own Play Solo run | `Leave your current table before signing in.` |

```
canSignInDuringPractice() = session.room_id && state?.id === session.room_id && state.practice && !session.account     (app.js:3385-3387)
```

When the tap reaches our button instead of Google's (Google's has not loaded, or the browser blocked it), `signIn()`: the reason above if there is one; else load Google's script and ask it to prompt; if that cannot load, toast `Google sign-in could not load. You can keep playing as a guest.`; if Google declines to prompt, toast `Tap Sign in once more to continue with Google.` (`app.js:4079-4087`). From the leave prompt the same `signIn()` runs and the prompt counts as "stay" for now (`app.js:3414-3419`).

Google is configured with `{ client_id: session.google_client_id, nonce: session.google_nonce }` and its button with `theme: "outline", size: "large", text: "signin_with", shape: "pill"` (`app.js:4057, 4070`).

`googleSignedIn({ credential })` — Google's ID token arrives (`app.js:4089-4115`):

1. Remember `keep = { username, avatar }` from the current session, `epoch = tableEpoch`, `roomId = session.room_id`.
2. `POST /api/auth/google` `{ credential, csrf_token: session.csrf_token }` → a new session view (`server.py:2303-2315`: `username, room_id, avatar, account{id, unique_name, display_name} | null, google_client_id, csrf_token, google_nonce, patch, race_window, draft_window, player_id, preferences`).
3. `session = { ...response, ...keep }` (the device's current name and avatar win over the response), then if `response.account.display_name` exists → `saveName(it)` (the account's saved name wins after all).
4. `syncPrefs()` (§5.5).
5. If the leave prompt is up, it is answered `signedin`: the leave it was asking about stops here, and step 8 finishes it.
6. If the table changed during the call: restore `session.room_id` to the live value and stop.
7. If the account has no `unique_name` → open the unique-name sheet (§5.4). The sign-in itself is complete.
8. Else `finishPracticeSignIn()`; if that returns false → `signedIn()`: toast `Signed in as @{unique_name}` and, on the home screen, redraw and refetch the tab showing.
9. Then, if this device was brought here by a friend's invite link that is not the player's own: 1500 ms later become friends with them (`acceptInvite`, H); otherwise forget the stored inviter.
10. Any error → toast its message.

Server contract for the token (`accounts.py:15-26`, `server.py:3131-3179`): the ID token's audience must equal the server's `google_client_id`, the issuer must be Google, and its `nonce` claim must equal `session.google_nonce`. The nonce belongs to the session and **does not expire by time** (it lived 600 s in 1.4.0): it is spent by a successful sign-in, and the next `GET /api/session` or a sign-out issues a new one (`server.py:3124-3125, 3154, 3280`). On success the server sets the HttpOnly cookie `golf_account` for 30 days (`server.py:3177-3178`, `accounts.py:9-10`).

Errors (toasts):

| Status | Message | Source |
|---|---|---|
| 403 | `Refresh the page and try again.` (CSRF token mismatch; the client first reopens the session and retries once, §4.9) | `server.py:2318-2320` |
| 503 | `Google sign-in is not available yet. You can play as a guest.` | `server.py:3137` |
| 429 | `Please wait a minute before trying again.` (8 attempts per 60 s) | `server.py:3138-3140` |
| 401 | `Refresh the page to sign in again.` (nonce already spent or replaced) | `server.py:3142-3143, 3149-3150` |
| 401 | `Google sign-in could not be verified. Please try again.` | `server.py:3147-3148` |
| 409 | `Your table changed. Please try signing in again.` | `server.py:3152-3153` |
| 409 | `Leave your current table before changing sign-in.` | `server.py:4296, 4304` |
| 409 | `Your Classic match is starting. Please wait a moment.` | `server.py:4300-4301` |

Signing in mid Play Solo (guest): the server moves the running game and streak onto the account (`server.py:3161-3168`). `finishPracticeSignIn()` (`app.js:3388-3399`) then completes a leave that was interrupted to sign in: if `leaveAfterSignIn` (set when the leave prompt for a guest's run opens, `app.js:3378-3382, 3414-3419`) is set and the account has a unique name, it leaves that table without asking (`abandonExisting({confirmed:true})`), clears `state`, goes `home()` and toasts `Your solo game and streak are saved.` With a brand-new account this waits until the unique name is saved (§5.4). `leaveAfterSignIn` is cleared by any other answer to the prompt, by every `navigate()` (`app.js:4975`), by `home()` and by `resume()`.

### 5.3 Profile form (`tabs.js:3056-3060`)

A `form#display-name-form.stack.profile-form.you-profile` (gap 0.8rem), in order:

1. `avatarPicker()` (D1), in seat-0 colour.
2. Field `Your Display Name` (icon `character.cursor.ibeam`, colour `c-p1`): input `#account-display-name`, required, at most 12 characters (§2), value `session.username`, accessibility label `Display name`, autocomplete `nickname`.
3. Status line (`.profile-status`, polite live region): empty until a save, then `Saved`, 1.3rem, under the field's right corner (0.6rem in), taking no room of its own (`style.css:8254-8262`).

Saving — `saveProfile()` (`app.js:5457-5488`)

| Trigger | Timing | Source |
|---|---|---|
| Typing in the name field | 700 ms after the last keystroke (debounced) | `app.js:5489-5493` |
| The field commits (blur / return) | immediately | `app.js:5506` |
| Form submit (return key) | immediately | `app.js:5496` |
| An avatar is picked — tapped, or the wheel comes to rest on it (90 ms after scrolling stops) | immediately | `app.js:2962-2972, 2982-2991` |

Logic: trim the name; **empty → nothing is saved** (the last name stays). Compare with what is stored on the device (`golf-name`, `golf-avatar`); store both; if neither changed → stop. Signed in → `POST /api/name` `{ username, avatar }`, then adopt `response.username`; an error is toasted and no `Saved` appears. (The server applies only `username` from this call and renames the player's seat at their current table at once — `server.py:3973-3996`; the avatar reaches it with the next presence poll, `server.py:3998-4008`.) Guest → trigger a presence poll (the server learns the name from it). Finally set the status text to `Saved` and restart its animation `profile-saved`: 1.8 s ease-out, opacity 1 from 10% to 70% of the run, 0 at both ends (`style.css:1101-1109`).

Removed in 1.5.0: the two explanatory lines under the field (`Used at every table you join…`, `The table you're at keeps the name…`) and `Guests are grouped by display name…`. Removed later in 1.5.0: the `Previously: …` names line. `GET /api/account/display-names` still exists but nothing calls it (`server.py:3253-3271`).

### 5.4 Unique name, account sheet, sign out

**Unique-name sheet** — `uniqueNameSheet()` (`app.js:4125-4131`): bottom sheet `c-p1`, accessibility label `Choose your unique name`; heading `Choose your unique name`, Close sticker; paragraph `This identifies you in Aces across all your display names. Pick once; your display name can change whenever you play.`; a form (2rem below): field `Unique Name` (icon `character.cursor.ibeam`; accessibility label `Unique name`; required; 3–**12** characters; pattern `[a-zA-Z0-9_]{3,12}`; autocomplete `username`; no auto-capitals or spell check); hint in `--p1`: `3–12 letters, numbers or underscores (no emoji). Names are lowercase and unique.`; button `btn c-p1`: `Save unique name`. It can be closed without choosing; the account then has no name, and joining a table answers 409 `Choose your unique name before joining a game.`

Submit (`app.js:4142-4166`): `POST /api/account/name` `{ unique_name: <as typed>, invited_by?: <stored inviter>, csrf_token }` (the server trims and lowercases) → a session view plus `invited_by: {unique_name, display_name} | null`. On success: adopt it (keeping this device's avatar); forget the stored inviter; **the display name becomes the unique name** (`server.py:3192-3193`) and is stored on the device; close the sheet; if `invited_by` came back, 1800 ms later toast `You and @{name} are now friends!`; then `finishPracticeSignIn()` or, if that does nothing, `signedIn()` (§5.2 step 8). The name is permanent.

| Status | Message | Source |
|---|---|---|
| 422 | `Use 3–12 letters, numbers or underscores for your unique name.` | `accounts.py:80-81` |
| 422 | `That unique name is already taken.` | `accounts.py:91` |
| 422 | `Your unique name is permanent. Your display name can change each game.` | `accounts.py:87` |
| 422 | `Please sign in again.` | `accounts.py:85` |
| 401 | `Sign in with Google first.` | `server.py:3186` |
| 403 | `Refresh the page and try again.` | `server.py:2320` |
| 422 (schema: under 3 or over 12 characters) | `Check the form fields and try again.` | `server.py:319-323`; `app.js:531-534` |

On the web the browser's own required/min-length/pattern validation blocks an invalid submit before any request (native messages). The server's rule is `[a-z0-9_]{3,12}` after trimming and lowercasing (`accounts.py:11, 78-79`). Accounts made under 1.4.0 may hold a name of up to 24.

**Account sheet** — `accountSheet()` (`app.js:4133-4141`): bottom sheet `c-p1`, accessibility label `Your account`; heading `@{unique_name}` (or `Your account`), Close; `Your games are kept under this unique name in Aces, on every device you sign in on. Your display name at the table can change whenever you like.`; red button `btn c-p2` `Sign out` (`rectangle.portrait.and.arrow.right` 26).

**Sign out** (`data-signout`, `app.js:5316-5327`): no confirmation. `POST /api/auth/logout` `{ csrf_token }` → new session view; the device's current `username` and `avatar` are kept; the sheet closes; on the home screen the tab showing is redrawn and refetched in place, elsewhere `home()`. Device settings are untouched. Error while seated: toast `Leave your current table before changing sign-in.`

### 5.5 Settings that follow the account — `pushPrefs` / `syncPrefs` (`app.js:4705-4730`; `ui.js:341-474`)

(The settings themselves, their defaults and storage are Appendix E's.)

| Aspect | Behaviour |
|---|---|
| What syncs | Every key of `prefs` except the device-only ones `alerts`, `turnAlerts`, `queueAlerts`, `casualAlerts`, `recordAlerts`, `inviteAlerts`, `challengeAlerts`, `dropAlerts`: i.e. `confirm`, `padDrag`, `haptics`, `hideTips`, `autoQueue` (and its marker `autoQueueChosen`), `autoAccept`, `tutorial`, `theme`, `contrastCards`, `reduceMotion`, `puzzleIntroHidden`, `raceIntroHidden`, `draftIntroHidden`, `deck`, `puzzleAddons`, `showOdds`, `patchSeen`, `emoteFaces`, `emoteWords` (`ui.js:341-372, 445, 460-462`). |
| Push | `pushPrefs()` — signed-in only; **debounced 400 ms** (each call restarts the timer); `POST /api/account/preferences` `{ preferences: accountPrefs() }` (the whole object every time). Success → `session.preferences = preferences`. Failure is ignored (the device copy stands). |
| When pushed | After every `setPref(key, …)` for a non-device key (`onPrefsSaved = pushPrefs`, `app.js:4730`; `ui.js:453-458`) — including `patchSeen` when a signed-in player sees a patch (`app.js:1630`). |
| Pull | `syncPrefs()` — signed-in only; runs at boot (`app.js:5747`) and right after a Google sign-in (`app.js:4098`). |
| Conflict rule | If the account has saved settings (`session.preferences` non-null) they **replace** the device's for every known, non-device, non-object key (`adoptPrefs`, `ui.js:464-473`), are written to local storage and applied; nothing is pushed back. If the account has none, the device's settings are pushed to it. After that, last write wins (each change pushes the full set). **Exception:** `tutorial` takes the larger of the two, so it never goes backwards. |
| Your Deck | After the pull, the deck the settings hold is loaded and, when not empty, told to the server (`POST /api/deck`); an account whose saved settings have another deck than the device's is pushed the one now in use (`app.js:4725-4728`; H). |
| Safety rule | After adopting, `autoQueue` is forced off unless `autoQueueChosen` is set; a saved `emoteWords` of exactly `luck,thanks,oops,wow,save` is discarded in favour of the default (`ui.js:405-408, 469`). |
| Server limits | Values must be string/number/boolean; JSON ≤ **6000** characters (2000 before 1.7.0). 422 `Settings must be simple values.` / `Too many settings to save.`; 401 `Sign in to save your settings to your account.` (`accounts.py:105-113`, `server.py:3961-3971`). |

Also account-bound: the display name. At boot a signed-in account's saved `display_name` replaces the device's (`app.js:5741`); every presence poll adopts `presenceState.username` when it differs (`app.js:1537-1538`).

---

## 6. Match history

Rebuilt in 1.5.0 on the home screen's own parts: three lists side by side, swiped or tapped between, with a bar at the foot of the screen that looks and moves like the home screen's tab bar. The pager, the bar's metrics and its motion are Appendix I's; what differs here is said below.

### 6.1 The three lists — `LIST_TABS` (`app.js:4371-4377`)

In this order, left to right:

| Key | Bar label | Icon | Colour | Title of the page |
|---|---|---|---|---|
| `pvp` | `PvP` | `figure.2` | `c-p2` | `PvP History` |
| `tournament` | `Tournaments` | `trophy.fill` | `c-p3` | `Tournament History` |
| `solo` | `Solo` | `dumbbell.fill` | `c-s4` | `Solo History` |

The bar (accessibility label `Show`) has the two arrows of the home screen's tab bar, labelled `Previous list` / `Next list` (`tabs.js:582-592`), and no strip above it (no blur band either, `style.css:9602-9604`). The list showing (`historyTab`) starts as `pvp` and is remembered in memory for the app session (not in the URL, not persisted).

- Tap another list on the bar, or an arrow → `historyGo(tab)`: the bar flows first, then that page fades in (`app.js:4478-4488`). Tap the list already showing → the page scrolls smoothly to its top.
- Swipe sideways → the next list is carried in alongside, as on the home screen; `haptic("snap")` when it becomes the one showing (`app.js:4490-4504`).

### 6.2 Page — `historyPage()` (`app.js:4452-4469`)

Entry: `navigate("history")` (Settings `Match history`; `All match history` at the foot of a match sheet, §6.6), Back on a profile opened from here, deep link `/history`.

1. Title `Match history · Golf`; URL replaced with `/history`. Already showing → nothing more.
2. Everything fetched before is forgotten; the page is drawn at once with the current list loading.
3. Top bar: Back → `resume` when seated, else `home`; queue pill slot; logo.
4. The current list is fetched. The other two are built ahead but **fetched only when turned to**.

`loadHistoryList(tab, more)` (`app.js:4402-4423`): `GET /api/history?kind={tab}&limit=12&offset={0 or next offset}`; and, on the Tournaments list's first page only, `GET /api/tournament-history` (failure → `[]`), together. Response `{ matches: [≤ 12], next_offset: number | null }` (`server.py:3310-3325`; `limit` may be 1–50). A late response is dropped if the same list was asked for again meanwhile. Drawing waits until the pages are at rest.

**The list is every saved match on the server of that kind**, newest first by last game ended (`match_history.py:193-227`), not just the viewer's. The viewer's seat (`viewer`) is the one this browser sat in or, since 1.6.0, the one their signed-in account played, on whatever device; else `null`. A series voided before any game finished is not listed. Never saved at all: the Tutorial, the debug bot table (`match_history.py:131-133`).

A list's page (`historyPaneHtml`, `app.js:4384-4400`), a column with gap 2rem:

1. `tabTitle` with the title above and, once loaded, the intro under it.
2. Only while seated: `<p class="hint dark">` `Your table is still open — head back any time.`
3. `.stack.wide`:
   - Tournaments, when there are finished tournaments: a `.list` of tournament rows (§13.2), then — if there are also match entries — the section title `Tournament Matches`.
   - One card per match (§6.3); or, when there are none, the empty text as `<p class="hint">`.
   - While `next_offset !== null`: a centred line `Loading older matches…`. There is no button: the next 12 are fetched as that line comes within **400px** of the screen (`app.js:4426-4450`), one fetch at a time.

| List | Intro | Empty text |
|---|---|---|
| `pvp` | `Completed games between players, newest first.` | `No games between players yet.` |
| `solo` | `Completed games against Golfbot, newest first.` | `No games against Golfbot yet. Finish one to see it here.` |
| `tournament` | `Finished tournaments, newest first. Tap one for its bracket.` | `No tournament has finished yet.` (nothing when there are finished tournaments but no matches) |

States: loading → title and `Loading match history…`. Error (first page, or older ones) → title, `<p class="empty">{error message}</p>` **in place of everything already loaded**, and `btn small c-fw` `Try again`, which starts that list over (`app.js:4391, 5037-5041`).

No polling; leaving and coming back reloads from the start.

**Quirk (seen running at `4b87c8f`)**: only a *tap* loads a list for the first time. A list first reached by a **swipe** stays on `Loading match history…` for good, and so does any list first reached by a tap while **reduced motion** is on; tapping another list and back (without reduced motion) loads it. `adoptHistoryList` never fetches, and `revealPage` returns before its fetch under reduced motion (`app.js:4490-4504`; `tabs.js:355-365, 382-385`). See §17.

### 6.3 Match card — `matchArticleHtml(saved)` (`app.js:4167-4226`)

Saved match fields used (`match_history.py:138-165`): `id, lobby_name, names[], avatars[], participants[{id,…}], solo, local, rated, quick, rule_draft, voided, tournament, best_of, series_mode, patch, status, winner, wins[], points[], rounds[{round, scores[], winner, ended_at, streak?, mmr?}], last_game_ended_at, updated_at, viewer`.

Preparation: when `solo`, seat 1's name is shown as `Golfbot` whatever was saved.

`<article class="panel c-fw">`, in order:

1. `h2`: `lobby_name` (a tournament match is named `{tournament name}: {match label}`, `server.py:5854`).
2. `.meta` pills, in order:
   1. `dateLabel(ended)` where `ended = last_game_ended_at`, else the latest `rounds[].ended_at`, else `updated_at`;
   2. `Vs Golfbot` (solo only);
   3. `matchLength(match)`;
   4. status: `Voided` when `voided`; otherwise `finished` → `Completed`; `in_progress` → `In progress`; `abandoned` → `Abandoned`; `interrupted` → `Interrupted by server restart`; anything else → the raw value (the server can also save `ended`, an open-ended table everyone has left: `match_history.py:159`);
   5. `match.patch`, or `Earlier patches` when the match has none.
   The card does not say Ranked, Quick Play, Rule Draft or Pass & Play; the Play tab's rows do, by icon (I).
3. The winner line (1rem above, wrapping row, gap 0.2rem 0.6rem): `trophy.fill` 22 tilted (fill `--p3`, stroke `--paper`), `Overall winner:`, then the winner as a player chip — or the words `No overall winner`.
4. The table (`.match-table`, 1.3rem, scrolls sideways; `style.css:8983-8998`):
   - Head: `Game`, one column per player (a player chip), `Winner`.
   - Body: one row per game — row header `{round}`, each player's points, then the winner as a player chip, or `Draw`.
   - Foot: row `Total` with `points[]` and an empty last cell; row `Wins` with `wins[]` (plain numbers) and an empty last cell.
   - Row lines 0.2rem in 45% of `--c`; cell sides 0.3rem, 1.4rem between columns.

**Player chip** (`matchPlayer`, `app.js:4170-4177`): the avatar they played with, icon 17, in their seat's colour `c-s{seat % 8}` (`golfbot` for Golfbot; your current avatar where an older match saved none; otherwise `person.fill` 15), the star or the friend mark, the name. It is a button to their profile (accessibility label `{name}'s profile`; H) whenever the seat has an id that is not a Pass & Play one (`local:…`); pressed scale 0.96.

**Points** (`ptsInline`, `app.js:4179-4180`; `style.css:8961-8978`): the number 700 2rem as one sticker in the seat's colour with a paper edge, then `pts` at 1.3rem; read out as `{n} points`.

### 6.4 Relative dates — `dateLabel(at, options)` (`ui.js:4-15`)

`at` is unix seconds. `ago = max(1, floor(now − at))` seconds.

| Condition | Output |
|---|---|
| `ago < 60` | `{ago} second ago` / `{ago} seconds ago` |
| `ago < 3600` | `{floor(ago/60)} min ago` / `… mins ago` |
| `ago ≤ 86400` | `{floor(ago/3600)} hour ago` / `… hours ago` (so exactly 24 h reads `24 hours ago`) |
| otherwise | `new Date(at × 1000).toLocaleDateString(undefined, options)` — device locale; with no options the locale's default numeric date (en-US: `11/23/2026`); Records pass `{ month: "short", day: "numeric", year: "numeric" }` (en-US: `Nov 23, 2026`) |

Singular when the number is exactly 1. (The home screen's `5m ago` style is another function, `agoShort`, `tabs.js:107-114`; I.)

### 6.5 Long match tables (`app.js:4281-4365`)

A Solo match can hold hundreds of games. On this page the first two cards are drawn whole when they have 10 games or fewer; every other card holds an empty space the height its table will take (`(games + 2) rows + head`; 38px and 36px until the first real table has been measured), with `Loading games…` in it, and its table is drawn when the card comes within **700px** of the screen, 20 games at a time, at most 4 ms of work per frame, pausing while pages are sliding. A table once drawn stays when its page is redrawn. In the match sheet (§6.6) a table of up to 20 games is drawn at once, a longer one in the same steps straight away.

Porting note: the observable result is that cards never change height as their tables arrive, scrolling never stalls, and the columns of one match line up from its first row to its totals. A lazy list does this natively.

### 6.6 Match sheet — `matchSheet(match)` (`tabs.js:2145-2154`)

Opened by tapping a row of the Play tab's `Match History` card (the viewer's own matches, `GET /api/history?mine=true`; I). A bottom sheet `c-fw` (accessibility label `Match details`): heading `{lobby_name}` (2.4rem/1.1) with the pills of §6.3 under it, Close; then the winner line and the table of §6.3; then a full-width `btn small c-fw` `All match history` (`clock.arrow.circlepath` 22) → this page.

The same winner-and-table block is the "games so far" of a live table, on the sheet behind a name tag: with no winner line until the series is decided (`tableSoFar`, `app.js:3739-3755`; C2).

---

## 7. Leaderboard

Since 1.5.0 the boards and the records are the home screen's **Aces tab**: the tab, its strip of views (`Records`, `PvP`, `Solo`, `Puzzles`), titles, addresses, counts of what is new and how the tab is fetched and refreshed are Appendix I's. This section is what the tab draws under the title: the number formats, `leaderboardBody` (three boards) and `recordsBody` (the records). The record cards are also used on player sheets and profiles (§9, H).

### 7.1 Number formats (`app.js:4507-4528`)

| Helper | Rule |
|---|---|
| `statNumber(v)` | `null` → `—`; else locale number with at most 2 fraction digits (grouping separators included, e.g. `1,024`, `3.67`). |
| `statPercent(v)` | `null` → `—`; else locale percent with at most 1 fraction digit (`0.6667` → `66.7%`, `0.5` → `50%`). |
| `statSeconds(v)` | `null` → `—`; `< 60` → `{at most 1 fraction digit} s` (`8.4 s`); else `{floor(v/60)} min {round(v mod 60)} s` (`1 min 12 s`). |
| `recordText(w, l, d)` | `{w}W-{l}L-{d}D` with hyphens, each through `statNumber`, missing counts as 0 (`12W-7L-1D`). |

Every record in the game is now in the order **W, L, D** (it was W, D, L on the boards in 1.4.0).

### 7.2 What feeds it

`GET /api/leaderboards` → `{ pvp[], solo[], puzzles[], patch, split: {number, starts_at, ends_at}, records{}, personal{} }` (`server.py:3379-3415`, `progression.py:652-676`). Cached in memory (`leaderboardCache`, `homeData.boards`); also fetched at boot and 900 ms after each finished game (§4.5) to announce records that changed hands (H).

Row shapes:

- `pvp[]`: `id, label, avatar, mmr, rd, provisional, wins, draws, losses, win_rate, game_rating, games{wins, draws, losses}` — everyone who has finished a Ranked series **in the split under way**; sorted by `mmr` descending.
- `solo[]`: `id, label, avatar, best_streak, current_streak, draws_in_row, best_at, wins, draws, losses, win_rate` — all time, every patch; sorted by `best_streak` descending, earlier `best_at` first.
- `puzzles[]`: `id, label, avatar, points, level, puzzles, best_score, top3_score, at` — everyone with Rule Puzzle points; sorted by `points` descending, earlier first (`server.py:3417-3428`, `rule_puzzles.py:1273-1287`).
- `label` and `avatar` are the player's **current** display name and avatar, not those of the game that earned the place (`server.py:3402-3412`).
- All guests are folded into one row `id: "guests"`, `label: "Guest"` on each board: results added together; MMR their average; best streak and puzzle level the best any one guest holds (`progression.py:599-625`; `server.py:3417-3428`). It has no avatar of its own.
- `provisional` = rating deviation above 110 (`glicko.py:17`). The boards no longer mark it.

### 7.3 `leaderboardPage` — removed

Removed in 1.5.0: the Leaderboard page with its `Records / Solo / PVP / Advanced stats` buttons and the leader's large card with three tiles. `/leaderboard` opens Aces (§12.1).

### 7.4 PvP, Solo and Puzzles boards — `leaderboardBody(view, result, moves)` (`app.js:4732-4831`)

One list, `.list.leader-list`, one `list-item board-row` per entry. The leader is a row like the others, with a trophy in place of `1` and bigger numbers.

| | Leader | You (not leading) | Everyone else |
|---|---|---|---|
| Colour | `c-p3` (yellow), even when it is you | `c-p1` (blue) | `c-fw` (green) |
| Place (`.rank`, 700 3rem rounded sticker, only as wide as its number, at least 2.4rem) | `trophy.fill` 30 tilted | the number | the number |

Parts of a row, left to right (`app.js:4811-4820`):

1. Place.
2. Name line: the avatar (icon 16; `person.fill` when there is none), then the star or friend mark and the label — one line, cut with an ellipsis. Under it, `small` lines (1.3rem, 75%):

   | Board | Line(s) |
   |---|---|
   | PvP | `Series {W}W–{L}L–{D}D` and `Games {W}W–{L}L–{D}D` (`Games —` without game results) |
   | Solo | `{W}W–{L}L–{D}D` |
   | Puzzles | `{n} puzzle` / `{n} puzzles` and `Best move {round(best_score)}%` (`Best move –` with none) |

   These are en dashes, unlike `recordText`'s hyphens.
3. What the board is ranked by, big sticker numerals (one sticker per digit) in the row's own colour with a paper edge (`style.css:6607-6690`):

   | Board | Number | With it |
   |---|---|---|
   | PvP | `mmr`, 3.8rem (leader) / 2.9rem | `MMR` 1.4rem / 1.2rem stacked under its right end, overlapping its foot by 0.45 / 0.35rem, drawn over it. The number is not grouped (`1024`), and a rating still settling has **no** `?` here (profiles show it). |
   | Solo | `best_streak`, same sizes, always in the flame's orange | `flame.fill` 30 (leader) / 26 before it. Under both, right-aligned, 700 1.2rem: `now:` + `flame.fill` 13 + `{current_streak}`. That small flame is lit only while the run is alive: `current_streak > 0` **and** `draws_in_row` is not 1; otherwise it is gray. |
   | Puzzles | `level` | the word `level` over it, turned −3° (the badge of a puzzle's result, F): leader 1.7rem word, others 1.35rem word and 3.1rem number |

4. `chevron.right` glyph 16 when tappable.
5. **How far they have moved** since you last looked at this board (`moves`; the bookkeeping is I's): a small pill on the card's top right corner, over its border, turned 4° (`.rank-move`: 700 1.3rem rounded white on `--c`, 0.25rem paper edge, radius 1.2rem; `style.css:6692-6716`): `+{n}` in `c-fw` up, `−{n}` in `c-p2` down, `NEW` (1.1rem) in `c-s4` for someone not on it before. It stays while the board is in front and is gone the next time.

Tappable (a button, `data-stats-player="{id}"` → the player's profile page, H; your own → the You tab) only when the id starts with `account:` (or `demo:` on a debug server); the `Guest` row is static.

Accessibility label: PvP `{rank}. {label}, {mmr} MMR, series {W}–{L}–{D}, games {W}–{L}–{D}`; Solo `{rank}. {label}, best streak {n}, currently {m}, {W}–{L}–{D}`; Puzzles `{rank}. {label}, puzzle level {level}, {n} puzzles, best move {p}%`; then `, new on the board` or `, up {n} place(s)` / `, down {n} place(s)` (`place` at 1).

Entrance, only on a tab opened by a press: `row-in` 0.45 s spring (from opacity 0, 0.8rem below; `style.css:7779-7784`), delay `min(i, 12) × 55 ms + 180 ms` (`style.css:6587-6590, 8951-8958`). None under reduced motion or in low-frame-rate mode.

Empty board: `section.panel.c-fw.leader-empty` (column, centred, gap 0.8rem, padding 2.8rem 1.6rem; `style.css:6890-6897`): icon 52; first paragraph 700 2rem/1.2; hint; then, centred under the card (2.4rem above), what the board is ranked by:

| Board | Icon | First paragraph | Hint | Under it |
|---|---|---|---|---|
| PvP | `trophy.fill` | `No rated results yet.` | `Finish a Ranked series to get on the board.` | `Ranked by MMR, the rating from Ranked series` |
| Solo | `flame.fill` | `No solo streaks yet.` | `Win games in a row against Golfbot to get on the board.` | `Ranked by best solo streak against Golfbot · All time` |
| Puzzles | `puzzlepiece.fill` | `No puzzle levels yet.` | `Play Puzzles and find the best moves to level up and get on the board.` | `Ranked by Rule Puzzle level · All time` |

The "ranked by" line shows **only** on an empty board; one with rows ends with its last row.

### 7.5 Records — `recordsBody`, `recordCards` (`app.js:4843-4922`)

Layout: 22 record slots in the order below, in **two columns** whose cards each keep their own height (`hugColumns`, `tabs.js:3357-3407`; `style.css:8386-8408`): column gap 1.6rem, 2.2rem between cards. They alternate left, right, left… in order. (A grid of 3 to 16 cards, such as a player's held records, is then evened out: the fewest cards move across so that the columns end within half a typical card of each other. 22 is past that limit, so the Records view is never evened out.)

Record slot (`.record-slot`, column, gap 0.8rem; pops in 0.45 s spring from scale 0.6, delay `min(index, 9) × 45 ms + 60 ms`, only on a tab opened by a press):

1. Card — `panel {colour} record-card` (column, centred, gap 0.6rem, padding 1.6rem):
   - Icon, tilted, size 40, pinned over the top-left corner (`top: -2.2rem; left: -1.4rem; rotate: -10deg`).
   - `h3` title (700 1.9rem/1.15).
   - If the record exists: the value (`.record-value`: 700 4.4rem rounded, 0.7rem outline, one sticker per character) and its unit (1.8rem, 0.5rem after; on a line of its own under the number when the two do not fit); then, when one player holds it, **their own line** — avatar icon 22 and name in bold, 1.5rem — and the detail paragraph (1.35rem/1.35), which then leaves the holder's name out.
   - If nobody holds it: the empty text in the card's own text colour.
   - Optional note paragraph (1.15rem, 70%).
   - A `NEW` pill on its top right corner (`.flag-new.record-new`, `c-s4`, turned 8°) when the record has a new holder since Records was last looked at; it shrinks away 5 s after it has been on screen (I).
   - When one player holds it the whole card is a button to their profile (accessibility label `{title}: {name}'s profile`), pressed scale 0.97.
2. Under the card, the viewer's own best for records that have one (below).

(`style.css:6777-6841, 10304-10337`.)

Helpers: `who(r)` = `nameMark` (star or friend mark) then `r.label`; `when(at)` = `dateLabel(at, {month:"short", day:"numeric", year:"numeric"})` (relative within 24 h); `games(n)` = `{statNumber(n)} game` / `… games`; a unit written `a`/`b` below is `a` when the count is exactly 1, else `b`. Optional detail parts are shown in `[ ]` with their condition. A bold **{who}** at the start of a detail is what moves to the holder's line; records held by several players together (9, 12, 17), and rules (4–6), have no such line except as noted.

| # | Colour | Icon | Title | Value · unit | Detail (when held) | Empty text |
|---|---|---|---|---|---|---|
| 0 | `c-p3` | `crown.fill` | `Highest MMR` | `mmr` · `MMR` | **{who}** [` · {when}` if `at`] | `No Ranked series finished yet. MMR started with patch 1.4.0.` |
| 1 | `c-s4` | `flame.fill` | `Best PvP win streak` | `streak` · `win`/`wins` | **{who}**` won {streak} 1v1 game[s] in a row against other players` [` · {when}`] | `No 1v1 games won against another player yet.` |
| 2 | `c-p2` | `arrow.up.right` | `Biggest comeback` | `points` · `pts` | **{who}**` was {points} pts behind` [` {opponent}` if one opponent, ` {n} players` if several] ` and won` [` {scores joined with –}`] [` · {when}`] | `No comebacks yet. The winner has to have been behind at some point.` |
| 3 | `c-s7` | `clock.arrow.circlepath` | `Most games today` | `games` · `game`/`games` | **{who}**` has finished the most games since midnight` | `No games finished today yet.` |
| 4 | `c-p1` | `star.fill` | `Most common rule` | `statNumber(activations)` · `time`/`times` | **{rule name}**` has come into play {statNumber(activations)} time[s], the most of any rule` | `No rules have come into play yet.` |
| 5 | `c-p4` | `wand.and.stars` | `Least common rule` | `statPercent(rate)` · (none) | **{rule name}**` came into play in {statNumber(active)} of {games(games)} it was on` | `Not enough games with rules yet.` |
| 6 | `c-s5` | `bolt.fill` | `Comeback rule` | `wins` · `win`/`wins` | **{rule name}**` was in play for the winner in the most comeback wins` | `No comeback wins with a rule yet.` |
| 7 | `c-s6` | `sparkles` | `Most rules in play on one hand` | `count` · `rule`/`rules` | **{who}**` had {count} in play in one game: {rule names joined with ", "}` [` · {when}`] | `No games with rules in play yet.` |
| 8 | `c-p2` | `text.bubble.fill` | `Biggest yapper` | `statNumber(emotes)` · `emote`/`emotes` | **{who}**` has sent the most emotes at the table` | `No emotes counted yet. Counting started with this update.` |
| 9 | `c-s7` | `clock.arrow.circlepath` | `Longest 1v1 game` | `statNumber(turns)` · `turn`/`turns` | **{players joined with " vs "}** [` finished {scores joined with " to "}`] ` after {statNumber(turns)} turns` [` · {when}`] | `No 1v1 games between players yet.` |
| 10 | `c-p1` | `tortoise.fill` | `Bogey monster` | `points` · `pts` | **{who}**` finished a game on {points} pts, the most ever` [` (scores: {scores joined with ", "})`] [` · {when}`] | `No games finished yet.` |
| 11 | `c-s5` | `bird.fill` | `Lowest score` | `points` · `pts` | **{who}**` finished a game on {points} pts, the fewest ever` [` (scores: {…})`] [` · {when}`] | `No games finished yet.` |
| 12 | `c-s4` | `person.3.fill` | `It's a party` | `count` · `signed in` | **{players joined with ", "}**` all played in one game` [` of {seats}` if `seats > count`] [` · {when}`] | `No game with two signed-in players yet.` |
| 13 | `c-s2` | `hourglass` | `Most hours played` | `timeParts(seconds)` (below) | **{who}**` has spent {number} {unit} in games` | `No games played yet.` |
| 14 | `c-s6` | `cpu.fill` | `CPU vs. all players` | `statNumber(abs(player_points − bot_points))` · `pts` | **{who}** then ` is ahead of` (player_points > bot_points) / ` is behind` (less) / ` is level with` (equal), then ` everyone put together: {statNumber(bot_points)} pts to the players' {statNumber(player_points)} over {games(games)} of solo play (lowest wins)` | `No solo games against Golfbot yet.` |
| 15 | `c-p1` | `dice.fill` | `Luck of the draw` | `statPercent(rate)` · (none) | **{who}**` gets to go first {statPercent(rate)} of the time ({statNumber(first)} of {games(games)})… because of course they do!` | `Nobody has played 20 games with a random first turn yet. Counting started with patch 1.4.0.` |
| 16 | `c-s7` | `link` | `Spreading the gospel` | `count` · `player`/`players` | **{who}**` has brought the most people to Golf through invite links` | `Nobody has signed up through an invite link yet. Share yours from the Friends sheet!` |
| 17 | `c-p4` | `binoculars.fill` | `Quite the spectacle` | `count` · `spectator`/`spectators` | **{players joined with " vs "}** [` finished {scores joined with " to "}`] ` in front of the biggest crowd` [` · {when}`] | `No game has had a spectator yet. Counting started with patch 1.4.0.` |
| 18 | `c-s5` | `leaf.fill` | `Newest recruit` | see below | **{who}**` is the newest Golf account` [` · joined {when}`] | `No accounts yet.` |
| 19 | `c-p2` | `arrow.up.right.circle.fill` | `David vs. Goliath` | `statNumber(gap)` · `pts apart` | **{who}**` ({statNumber(ratings[0])}) won a series against {opponent} ({statNumber(ratings[1])})` [`, {winner's points} to {loser's points}` if `points`] `: the biggest upset by rating` [` · {when}`] | `No rated series has gone to the lower-rated player yet.` |
| 20 | `c-p1` | `person.2.fill` | `Well connected` | `statNumber(count)` · `friend`/`friends` | **{who}**` has added the most friends` | `Nobody has added a friend yet.` |
| 21 | `c-p2` | `calendar` | `Daily Puzzle streak` | `statNumber(count)` · `day`/`days` | **{who}**` finished the Daily Puzzle the most days in a row` [` · {when}`] | `Nobody has finished a Daily Puzzle yet.` |

Record keys in the payload, by card: 0 `highest_mmr`, 1 `pvp_streak`, 2 `comeback`, 3 `games_today`, 4 `most_modifier`, 5 `least_modifier`, 6 `comeback_modifier`, 7 `modifiers_in_game`, 8 `yapper`, 9 `longest_pvp`, 10 `bogey`, 11 `lowest`, 12 `party`, 13 `most_time`, 14 `ai_vs_players`, 15 `luck`, 16 `gospel`, 17 `spectacle`, 18 `recruit`, 19 `upset`, 20 `connected`, 21 `daily_streak`; plus `always_in_play: [rule names]` (currently `["Poisoned Card"]`) (`records.py:10, 605-626`; `app.js:4884-4887, 4920`). Quick Play's games never count towards any of them (`records.py:19-22, 608`).

Special cases

- Card 4 note (always shown): `Leaves out {always_in_play joined with " and "}, which comes into play every game it's on.`
- Card 6 note (when `always_in_play` is non-empty): `Leaves out {always_in_play joined with " and "}.`
- Card 13 `timeParts(seconds)` (`app.js:4833-4841`): `null` → `0` `hrs`; `≥ 3600` → hours rounded to one decimal, unit `hr` when exactly 1 else `hrs`; otherwise whole minutes, unit `min` when exactly 1 else `mins`. The detail uses the same number and unit joined by a space.
- Card 18 value: `days = max(0, floor((now − at) / 86400))`. No `at` → value `New`, no unit; `days === 0` → `Today`, no unit; `days === 1` → `1` · `day ago`; else `{days}` · `days ago`.
- Card 14: Golfbot's id is `bot:golfbot`, label `Golfbot` (avatar `golfbot`); the card opens Golfbot's profile.
- Cards 9 and 17 carry the *winner's* id and label when there was one: that player then has the avatar line, the card opens their profile, and the detail loses its opening names (`finished … after {n} turns · {when}`). With a drawn game the names stay and the card is not a button.

Personal best box under a card (`pr`, `app.js:4863-4869`; `.record-pr`: column, centred, gap 0.2rem, padding 0.5rem 1.2rem, radius 2.4rem, fill `--c2`, border **0.4rem** of 45% `--c`; value 700 3.2rem rounded with 0.55rem outline, unit 1.4rem; text 700 1.25rem/1.2 at 80%; `style.css:6847-6889`). `personal` comes from the same response (`records.py:575-602`); since 1.5.1 **every** record has one when the viewer has anything to show.

Rule:

1. No personal entry for that record → no box.
2. The record is the viewer's (`record.id === personal.id`, or `record.ids` contains it) → a box with only `youStar()` + `You hold this record`.
3. Otherwise → the viewer's value and unit, and under it `Ties the record` when the viewer's displayed value equals the record's displayed value, else the card's own text. Cards 4, 5, 6 and 14 are compared with nothing: never "held", never "ties".

| Card | Personal key | Value · unit | Text |
|---|---|---|---|
| 0 | `highest_mmr` | `mmr` · `MMR` | `Your highest` |
| 1 | `pvp_streak` | `streak` · `win`/`wins` | `Your best streak` |
| 2 | `comeback` | `points` · `pts` | `Your biggest` |
| 3 | `games_today` | `games` · `game`/`games` | `Yours today` |
| 4 | `most_modifier` | `statNumber(activations)` · `time`/`times` | `Yours: ` + **{rule name}** |
| 5 | `least_modifier` | `statPercent(rate)` · (none) | `Yours: ` + **{rule name}** |
| 6 | `comeback_modifier` | `wins` · `win`/`wins` | `Yours: ` + **{rule name}** |
| 7 | `modifiers_in_game` | `count` · `rule`/`rules` | `Your most` |
| 8 | `yapper` | `statNumber(emotes)` · `emote`/`emotes` | `Yours` |
| 9 | `longest_pvp` | `statNumber(turns)` · `turn`/`turns` | `Your longest` |
| 10 | `bogey` | `points` · `pts` | `Your highest` |
| 11 | `lowest` | `points` · `pts` | `Your lowest` |
| 12 | `party` | `count` · `signed in` | `Your biggest` |
| 13 | `most_time` | `timeParts(seconds)` | `Yours` |
| 14 | `vs_cpu` | `statNumber(abs(bot_points − player_points))` · `pts` | `You're ahead of Golfbot` (fewer points than it) / `You're behind Golfbot` / `You're level with Golfbot` |
| 15 | `luck` (after 20 games) | `statPercent(rate)` · (none) | `Yours` |
| 16 | `gospel` | `count` · `player`/`players` | `Yours` |
| 17 | `spectacle` | `count` · `spectator`/`spectators` | `Your biggest crowd` |
| 18 | `recruit` | `Today`, or `{days}` · `day ago`/`days ago` | `You joined` |
| 19 | `upset` | `statNumber(gap)` · `pts apart` | `Your biggest` |
| 20 | `connected` | `statNumber(count)` · `friend`/`friends` | `Yours` |
| 21 | `daily_streak` | `statNumber(count)` · `day`/`days` | `Your longest` |

Held-record cards elsewhere — `heldRecordCards(records, {link})` (`app.js:4536-4540`): the same cards, filtered to the ones present in the given object, with no personal boxes; `link: false` (on the holder's own sheet) makes them plain cards. The server sends only records the player holds or took part in (`records.py:497-506`).

---

## 8. Advanced stats / player stats

Removed in 1.5.0: the Advanced stats page (`/stats`) with its filter box (House / Any rules, per-rule required/excluded, patch), its `Compare With` picker and URL parameters, the ranking by win rate, the headline card, and the `How stats are counted` text. Player stats now appear as a **table opened on request**:

| Where | Entries | Title of the table | Section |
|---|---|---|---|
| You tab, `Your Stats` | you | `Every game you've played` | §8.2 |
| The player sheet at a table | them; and head to head with you | `Every game`; `Head to head with you` | §9 |
| The sheet behind a name tag, and nothing else on a profile page | that player | `Every game you've played` / `Every game {name} has played` | H |

(A profile page also sets two players side by side in a table of its own, `Compare Players`; H.)

### 8.1 The request

All three use `GET /api/stats?player={id}&opponent={id or empty}&house_rules=false` (`server.py:3327-3377`) → `{ players[], leaderboard[], player, comparison, patches[], filters }` (`player_stats.py:241-297`); only `player` and `comparison` are read. `house_rules=false` = every saved game, whatever rules were on.

- **Always send `opponent`, empty for nobody.** Leaving it out still means "compare with Golfbot".
- The viewer's id — `myPlayerId()` (`app.js:4532-4533`): `session.player_id` (`account:{id}` or `browser:{hash}`), with fallbacks.
- With a player asked for by id, each guest is themselves, not the one merged Guest (`server.py:3349-3351`).
- A comparison player with no saved games is dropped rather than refused: `comparison` is then null (`server.py:3356-3363`).
- Entry: `{ profile, overall, head_to_head, ratings?, records? }`. `profile` (`player_stats.py:34-58`): `id, username, unique_name, is_bot, display_names[], is_guest, label`, where `label` = `Golfbot (solo CPU)`, `@{unique_name}`, `{name} (guest)`, or `Guest`. `ratings` only for accounts.

Server messages still reachable: 422 `That player has no saved results.`; 422 `Choose two different players to compare.`; 409 `Choose your unique name before joining a game.` (a signed-in viewer without one).

The filters (`house_rules=true`, `enabled`, `disabled`, `patch`) still work on the server but nothing in the client sends them any more.

### 8.2 Your Stats on the You tab (`tabs.js:3131-3152`)

Title `Your Stats`, sub line `Win rates, points and the rules you trigger`, then one of:

1. `btn small c-fw` `Show my stats` (`chart.bar.fill` 22). A tap fetches; **nothing shows that it is working** until the table (or the error) replaces the button.
2. The table (§8.3) titled `Every game you've played`, colour `c-fw`, then `btn small c-fw` `Hide stats` (`chevron.up` 22), which forgets the result.
3. `<p class="hint dark">` with the error, or `No saved games yet. Finish a game to see your stats.`

### 8.3 Stats table — `statsTable(entries, scope, title, color)` (`app.js:4548-4596`)

Two cards, one after the other, both `section.panel.{color}.stats-card` (`style.css:10403-10451`: heading centred 1.7rem; table 1.3rem, fixed columns, cells padding 0.45rem 0.3rem, centred, words may wrap; row names in `--c`; 30% lines between rows, a full one under the heading; first column 44% wide, 40% in the second card).

**First card**: `h2` title; if every column has zero games in this scope, `<p>` `No games match this selection.`; then a table with head `Statistic` + `Value` — or, with two entries, each one's `profile.label` — and these rows in order (`s` = that entry's stats for the scope; fields from `player_stats.py:198-238`):

| # | Row label | Cell |
|---|---|---|
| a | `MMR (series rating)` | `{statNumber(rating)}` + `?` if provisional, then small `±{statNumber(rd)} · {recordText}`; `—` if the entry has no ratings (guests, Golfbot) |
| b | `Game rating` | same, from the game rating |
| 1 | `Games played` | `statNumber(s.rounds)` |
| 2 | `Game record` | `recordText(round_wins, round_losses, round_draws)` |
| 3 | `Game win rate` | `statPercent(s.round_win_rate)` |
| 4 | `Series record · win rate` | `{recordText(match_wins, match_losses, match_draws)} · {statPercent(match_win_rate)}` |
| 5 | `Average points per game` | `statNumber(average_points)` |
| 6 | `Average opponent points` | `statNumber(average_opponent_points)` |
| 7 | `Went first` | `{statPercent(first_rate)}` + small `({statNumber(first_games)} of {statNumber(known_first_games)})`; `—` when `known_first_games` is 0 |
| 8 | `Win rate going first` | `{statPercent(first_win_rate)}` + small `({statNumber(first_wins)} of {statNumber(first_games)})`; `—` when `first_games` is 0 |
| 9 | `Win rate not going first` | `{statPercent(later_win_rate)}` + small `({statNumber(later_wins)} of {statNumber(later_games)})`; `—` when `later_games` is 0 |
| 10 | `Average turns per game` | `statNumber(average_turns)` |
| 11 | `Average time spent on move` | `statSeconds(average_move_seconds)` |
| 12 | `Average rules in play per game` | `statNumber(average_rules_in_play)` |
| 13 | `Average point advantage` | `—` if null, else exactly two decimals (`toFixed(2)`, e.g. `-1.50`) |
| 14 | `Total points` | `statNumber(total_points)` |
| 15 | `Best / worst game` | `{statNumber(best_round)} / {statNumber(worst_round)}` |

Rows a and b appear only in the **overall** table and only when at least one column has `ratings` (signed-in accounts; `server.py:3368-3371`, `progression.py:433-443`). They are this split's.

Under the table, each only when it applies to some column (centred, 1.2rem):

- `Average turns excludes older games without turn records.` (`known_turn_games < rounds`)
- `Games where the selected player holds more than one seat are excluded because those seats cannot be told apart.` (`ambiguous_matches > 0`)

**Second card** — `h2` `Rule Activations`, plus ` · {known_activation_games} games` with a single entry. One block per entry — `ruleActivationsHtml` (`app.js:4541-4547`):

- payload without an activation list: `<p>` `Restart the game server to load rule activation stats.`
- with two entries only: `h3` the player's label; for accounts `Display names: {display_names joined with ", "}`; `{known_activation_games} games`.
- a table with head `Rule`, `Games activated`, `Win rate` and one row per rule in catalog order: name; `{statPercent(rate)}` + small `({games})`; `{statPercent(win_rate)}`.
- **under a rule, its parts** (added 1.5.0), each a smaller row (1.25rem, name at 85% opacity, indented 2rem past the rule's own, led by a small `arrow.turn.down.right`; thin lines between, the full line after the last; `style.css:1895-1925`). A part's rate is over the games that recorded parts, not all games:

| Rule | Parts |
|---|---|
| J-J / Q-Q | `Queen-Queen`, `Jack-Jack` |
| Angel numbers | `666`, `777`, `888`, `999` |
| King-Queen | `Same color`, `Different colors` |
| Hold 'em | `Flush`, `Straight`, `Full house`, `Four of a kind` |
| Tricky straights | `Ascending`, `Descending` |
| Beggars | `Guessed right`, `Guessed wrong`, `Passed` |
| Fantastic 4 | `Moved into columns`, `Left in place` |
| Suited rows | `Red row`, `Black row` |
| All in red/black | `All red`, `All black` |
| V-Color | `Red V`, `Black V` |

Names come from the payload (`game.py:83-126`). It is always shown; in 1.4.0 it was behind a `View rule activation` disclosure.

---

## 9. Player card sheet

There are now three ways a player is shown; only the second is this appendix's.

| What opens it | What it is | Owner |
|---|---|---|
| A name tag at the table (`data-stats-for`) | `playerStatsSheet(seat)`: the series so far, then their whole profile, in a sheet in their seat's colour (`app.js:3756-3784`) | C2 (the sheet, the series part), H (the profile) |
| A player tapped **inside a sheet over a table** (their chip in the games so far; `data-stats-player` while `page === "room"`) | `playerSheet(id)`, below | here |
| A player tapped anywhere else — a board, a record, a saved match, the standings; or a row of a finished puzzle's best margins at its table | the profile page, `/player/{id}`; your own opens the You tab | H |

The choice is made in one place (`app.js:5370-5375`): any open sheet closes first, then sheet or page.

### 9.1 `playerSheet(id)` (`app.js:3785-3812`)

Bottom sheet `c-p3` (accessibility label `Player stats`): heading `Player`, replaced by `profile.label` when the stats arrive; Close sticker (pad `b`). Two parts, each with its own loading line and each filled independently once the sheet has finished rising (`fillSheet`, B: the new content fades in over 220 ms and the sheet grows upward smoothly):

1. `Loading…` → the card (§9.2).
2. `Loading stats…` → from `GET /api/stats` with you as the opponent (§8.1): when the two of you have games together, the table `Head to head with you` (two columns, them and you); then `Every game` (one column), both `c-fw`. No player in the answer → `No saved games yet.`; an error → its message.

### 9.2 The card — `loadPlayerCard(id)` (`app.js:3813-3841`)

`GET /api/player-card?player={id}` → `{ id, mmr, provisional, pvp_streak, current_pvp_streak, seconds_played, records{} }` (`records.py:509-519`).

- Three rows like a board's (none for a bot):

| Colour | Icon | Label | Value |
|---|---|---|---|
| `c-p3` | `crown.fill` | `MMR` | `{statNumber(mmr)}` + `?` if provisional, small `MMR`; or `—` |
| `c-s4` | `flame.fill` | `Best PvP win streak` | `flame.fill` 22 + `{pvp_streak}` in flame colours |
| `c-s2` | `hourglass` | `Time played` | `timeParts(seconds_played)` |

- Then `Records held` (1.6rem) over the held-record cards (§7.5), or `<p class="hint dark">` `No records held yet.`
- Failure: `Stats aren't available right now.`

---

## 10. Patch notes and Rules pages

### 10.1 Patch notes — `patchesPage()` (`app.js:4927-4954`)

1. `markPatchSeen()` (D1) — opening the page counts as having seen the current patch.
2. Title `Patch notes · Golf`; URL replaced with `/patch-notes`.
3. Loading state: `subHeader("Patch Notes")` + `.loading`: `Loading patch notes…`.
4. `GET /api/patch-notes` → `{ current, patches: [...] }` (`server.py:3306-3308`), newest first (12 of them, 1.7.0 back to 1.1.1); each patch `{ version, intro?, rules: { revisions[], additions[] }, changes[], sections?: [{ title, notes[] }], labels?: { revisions, additions, changes } }` (`patches.py:4-268`).
5. Layout (`.page.scroll`, `.stack.wide`): one `article.panel` per patch — `c-p4` for the current version, `c-fw` for the rest:
   - a pill: `Latest update` (current) or `Previous update`;
   - `h2` (`margin-top: 0.8rem`): `Patch {version}`;
   - the notes — `patchNotesHtml(patch)` (`app.js:1633-1642`): the patch's own opening line when it has one (`intro`, 700 1.8rem/1.3; `style.css:10715-10719`), then up to four groups, **each omitted when its list is empty**, in this order: rule revisions (heading `labels.revisions` or `Rule revisions`), rule additions (`labels.additions` or `Rule additions`), each custom section (its `title`), general changes (`labels.changes` or `Play and interface`). A group is an `h3` (`margin-top: 1.2rem`) followed by one paragraph per note, each prefixed `• `.
6. Error: `subHeader` + `<p class="empty">{message}</p>` (no retry button).

All note text comes from the server; nothing is hard-coded in the client. The same notes open as a sheet over the home screen the first time a new patch is met (D1).

### 10.2 How to Play — `rulesPage()` (`app.js:4955-4971`)

Called `Rules` in 1.4.0. Static page; no request, **no URL change, no route** (a reload returns to whatever URL was current). Title `How to Play · Golf`. `.page.scroll` with `subHeader("How to Play")` and a `.stack.wide` of five panels and, between the third and fourth, a button:

| # | Panel | Heading (icon size 26, tilted) | Body |
|---|---|---|---|
| 1 | `c-p1` | `flag.pattern.checkered` + `The goal` | `Everyone gets six face-down cards in two rows of three. Flip, draw and swap to build the lowest score. When a player has all six cards face up, everyone else gets one final turn.` — the word `lowest` is bold |
| 2 | `c-p3` | `hand.tap.fill` + `Your turn` | Three paragraphs: (1) `Double-tap a face-down card to flip it, or the go-fish pile to draw.` — `Double-tap` bold; (2) `Drag any card to move it. While you drag, every legal move lights up: swap with the discards, swap with your go-fish card, or discard.` — `Drag` bold; (3) `After flipping a card you can swap it away, go fish, or end your turn.` |
| 3 | `c-p2` | `number` + `Card points` | A two-column table (below) |
| — | `btn c-s4` | `hand.tap.fill` + `Play tutorial`, or `Replay tutorial` once any of it has been done (`prefs.tutorial > 0`) | starts the Tutorial (G) |
| 4 | `c-p4` | `House rules` (no icon) | `ruleHelpCard(rule)` (C2) for every catalog rule that is on in `matchOptions.house_rules`, catalog order |
| 5 | `c-fw` | `Optional rules` (no icon) | `ruleHelpCard(rule)` for every other catalog rule |

Card points table:

| Row header | Value |
|---|---|
| `Ace` | `1` |
| `2` | `−2` |
| `3–10` | `Face value` |
| `Jack, Queen` | `10` |
| `King` | `0` |
| `Matching column` | `0 for both` |

Rule names and descriptions come from `GET /api/rules` / boot data (`[{ key, name, title, description }]`, `server.py:3284-3286`); the examples behind each card's eye button are C2's `RULE_EXAMPLES`.

---

## 11. Event handling: `navigate()`, the action table, and every global listener

### 11.1 `navigate(target)` (`app.js:4974-5001`)

First: **any** target clears `leaveAfterSignIn` (§5.2).

| Target | Does | Owner |
|---|---|---|
| `home` | `home()`: the Play tab | I |
| `play`, `flags`, `you`, `watch`, `aces` | `home(target)`: that tab | I |
| `leaderboard` | `home("aces")` | I, §7 |
| `stats`, `account` | `home("you")` | I, §5, §8 |
| `spectate` | `home("watch")` | I |
| `history` | `historyPage()` | §6 |
| `patches` | `patchesPage()` | §10.1 |
| `notifications` | `notificationsPage()` | D1/E |
| `rules` | `rulesPage()` | §10.2 |
| `cards` | `cardGallery()` (debug; nothing asks for it) | — |
| `friends` | `friendsPage()` | §3.1 |
| `passplay` | `passPlayPage(0)` | D1 |
| `resume` | close sheet; `page = "room"`; `resume()` | §4.6 |
| `solo` | `playSolo()` | D1 |
| `host`, `tournament` | save `#username` if on screen; `startSetup(target)` | D1 (+ §13.1) |
| anything else | nothing | |

`home(tab)` always stops watching, clears the table's state, emotes and debug tool, and **closes the socket without leaving the table** (`app.js:1876-1886`). So opening any tab while seated keeps the seat but disconnects it (the 180 s absence rule of §4.2 then applies at Ranked, tournament and Quick Play tables).

### 11.2 The click handler (`app.js:5002-5444`)

Before anything else sees a tap, a page-wide filter decides whether it *is* one: the press must have begun and ended on the same control, moved no more than **12px**, and been released no more than 700 ms before the click; a control redrawn under the finger still counts when its replacement does the same thing (added 1.7.0) (`ui.js:493-557`).

Then one listener on the document handles every tap. Order matters — **the first matching rule wins**.

Before looking for a button:

1. Tap on the sheet's dimmed backdrop itself → close the sheet (`app.js:5004`).
2. Tap on the results scrim, or on the floating results outside its panel, graph, emote anchor and buttons, while results are showing → set the results aside (`board.summaryHidden = true`; C1) (`app.js:5009-5016`).
3. Find the nearest `button` or `a[data-nav]`; none, or disabled → ignore.

Then, in this order (attribute → action; owner in brackets). Any error thrown by any branch is shown as a toast with the error's message (`app.js:5441-5443`).

| # | Attribute on the tapped control | Action | Owner |
|---|---|---|---|
| 1 | `data-leave-choice="leave / stay / signin"` | `resolveLeavePrompt(choice)` | C2 |
| 2 | `data-tournament-open`; `data-leave` while spectating a tournament match; `data-cup-emotes`; `data-cup-emote`; `data-tournament-play`; `data-tournament-join / -remove / -start / -award / -leave` | `tournamentClick` | §13.5 |
| 3 | The home screen's and the You, Play, puzzle, profile and friends controls: `data-home-step`, `data-home-tab`, `data-aces-view`, `data-you-view`, `data-deck-pick`, `data-start-toggle`, `data-start-close`, `data-puzzle-retry`, `data-puzzle-start`, `data-tutorial-start`, `data-welcome-learn / -skip`, `data-race-join / -again / -leave`, `data-rule-puzzles`, `data-rule-puzzle-next`, `data-puzzle-intro-skip`, `data-ltm-intro-skip`, `data-ltm-play`, `data-puzzle-play`, `data-puzzle-board`, `data-match-open` (§6.6), `data-profile-back`, `data-profile-friend`, `data-profile-stats`, `data-profile-compare`, `data-friends-more`, `data-friends-sheet`, `data-friend-accept`, `data-friend-remove`, `data-home-refresh`, `data-my-stats`, `data-hide-my-stats` (§8.2) | `homeClick` (`tabs.js:1311-1472`) | I, F, G, H; §6, §8 |
| 4 | control is a card slot | keyboard activation only: `tapSlot(ref)` | C2 |
| 5 | `data-notes-view`, `data-notes-open` | Notifications page views | D1 |
| 6 | `data-bracket-round="{i}"` | `showRound(i)` | §13.8 |
| 7 | `data-list-tab`, `data-list-step="±1"` | `historyGo(list)` | §6 |
| 8 | `data-history-retry="{list}"` | forget that list, fetch it again | §6.2 |
| 9 | `data-info="{key}"` | toggle that field's explanation (`#info-{key}`), update expanded state | D1 |
| 10 | `data-rule-example` | show/hide a rule's examples; eye turns gold while open | C2 |
| 11 | `data-void-offer`, `data-void-reply="accept / decline"` | `POST /api/lobbies/{id}/void-offer` or `/void-reply {accept}`; close sheet; accept the snapshot | C2 |
| 12 | `data-sheet-close` | close the sheet | B |
| 13 | `data-lobby-rules` | open the lobby rules sheet for `chipMatch` | §3.5 |
| 14 | `data-confirm` | `confirmStaged()` | C2 |
| 15 | `data-undo` | `cancelStaged()` | C2 |
| 16 | `data-pref="{key}"` | `togglePref(key)` | D1 |
| 17 | `data-settings` | `settingsSheet()` | D1 |
| 18 | `data-signin` | `signIn()` | §5.2 |
| 19 | `data-split-recap-demo`, `data-welcome-demo` | debug previews | H, G |
| 20 | `data-invite-share` | share your invite link | H |
| 21 | `data-account-sheet`, `data-unique-name` | `accountSheet()`, `uniqueNameSheet()` | §5.4 |
| 22 | `data-theme-settings`, `data-theme-pick` | `themeSheet()`, `pickTheme(key)` | D1 |
| 23 | `data-home-screen` | Add to Home Screen help | D1 |
| 24 | `data-emote-pick="kind:id"`, `data-emote-drop="kind:id"` | `pickEmote` / `dropEmote`; ignored within 400 ms of the end of an emote drag | D1 |
| 25 | `data-game-menu` | `gameMenuSheet()` | C2 |
| 26 | `data-sheet-player="{seat}"` | `openRulesSheet(seat)` | C2 |
| 27 | `data-stats-for="me / opp"` | `playerStatsSheet(viewer or shown opponent)` | C2 |
| 28 | `data-rules-player="{seat}"` | close the sheet; `openRulesSheet(seat)` | C2 |
| 29 | `data-rules-for="me / opp"` | `openRulesSheet(...)` | C2 |
| 30 | `data-puzzle-addon="{rule}"` + `data-enable` | which add-on rules puzzles may be about | F |
| 31 | `data-live-rule="{key}"` + `data-enable` | `move("set_rule", { rule, enabled })` | C2 |
| 32 | `data-summary-emotes` | open or close the results' emote drawer in place | C1 |
| 33 | `data-chart-cycle` | next results graph | C1 |
| 34 | `data-summary-toggle` | show/hide results (a Tutorial lesson left part-way is gone back to instead) | C1, G |
| 35 | `data-emotes` | toggle the emote tray | D1 |
| 36 | `data-lobby-emotes` | toggle a lobby's emote menu | §3.7 |
| 37 | `data-emote-mute` | toggle muting opponents' emotes; stored as `golf-mute-emotes` | D1 |
| 38 | `data-emote="{id}"` | close the tray (or the lobby's menu); `sendEmote(id)` | D1, §3.7 |
| 39 | `data-queue-toggle="{ranked / quick / draft}"` | join, leave, or show the offer of that queue; before a limited-time mode opens or the first time it is played, its intro sheet | D1, G |
| 40 | `data-quick-requeue="{mode}"` | leave this table, home, back into that queue | C1, §3.6 |
| 41 | `data-queue-hide`, `data-queue-peek`, `data-queue-view` | hide the offer; peek at the pill; redraw it | D1 |
| 42 | `data-queue-leave`, `data-queue-reply="accept / decline"` | leave the queue / answer the offer (`POST /api/queue/offers/{id}/respond`), entering the match when matched | D1 |
| 43 | `data-social-close`, `data-patch-close`, `data-flag-dismiss` | close the invite dialog, the new patch's notes, a flag's notice | D1, H |
| 44 | `data-flag-claim`, `data-flag-demo` | claim flags; debug demo | H |
| 45 | `data-puzzle-help` | `puzzleHelpSheet()` | F |
| 46 | `data-challenge`, `data-challenge-send`, `data-challenge-reply`, `data-challenge-cancel` | challenging a friend | H |
| 47 | `data-invite-player="{player id}"` | invite to the hosted tournament lobby if one is on screen, else to the table; then poll presence | §3.4 |
| 47b | `data-invite-reply="accept / decline"` + `data-invitation="{id}"` | accept: leave the current table first if seated (guard, §3.6); `POST /api/invitations/{id}/respond { accept, username, avatar }`; mark dismissed; close dialog; accepted table → `enterRoom`; accepted tournament → `tournament = response`, `tournamentBack = "friends"`, `tournamentPage(id)`; poll presence. Error → toast, re-enable, poll. 404 `That invitation is no longer available.` | D1 / §13 |
| 48 | `data-invite-open` | open the invite-a-player dialog | §3.4 |
| 49 | `data-invite-friend="{unique name}"` | notify a friend who is not on | §3.4 |
| 50 | `data-signout` | sign out | §5.4 |
| 51 | `data-debug-end`, `data-debug-tool`, `data-debug-done`, `data-debug-bots` | debug tools (debug servers only) | C2 |
| 52 | `data-avatar="{id}"` | `pickAvatar(id)` (saves the profile when the You tab's form is on screen) | D1 |
| 53 | `data-preset` | `applyPreset` | D1 |
| 54 | `data-draft-rule="{key}"` | toggle that rule in the setup draft; preset becomes custom | D1 |
| 55 | `data-rules-toggle` | open/close the setup rules picker | D1 |
| 56 | `data-setup-next` | save name; setup step 1 | D1 |
| 57 | `data-setup-back` | setup step 0 | D1 |
| 58 | `data-setup-go` | `submitSetup()` (button disabled while it runs) | D1 |
| 59 | `data-nav="{target}"` | `navigate(target)` | §11.1 |
| 60 | `data-stats-player="{id}"` | close the sheet; player sheet or profile page | §9 |
| 61 | `data-lobby="{id}"` | `publicLobby(id)` | §3.2 |
| 62 | `data-join="{id}"` | join that table | §3.3 |
| 63 | `data-leave` while spectating | the Watch tab | I |
| 64 | `data-watch="{room id}"` | `watchGame(id)` | D1 |
| 65 | `data-pass-start`, `data-pass-next`, `data-pass-back`, `data-pass-ready` | pass & play setup and hand-over card | D1 |
| 66 | `data-leave` | leave the table (guarded); `state = null`; `home()` | §3.6 / C2 |
| 67 | `data-copy="{text}"` | copy to clipboard; toast | §3.4 |
| 68 | `data-guess-save` | toggle "keep this choice" on the Beggars prompt | C2 |
| 69 | `data-guess="{rank}"` | `move("guess", { rank, save })` (passing was removed in 1.7.0) | C2 |
| 70 | `data-columns="a,b / keep"` | `move("arrange", { columns })` (`keep` → null) | C2 |
| 71 | `data-draft-pick="{rule}"` | `move("draft_pick", { rule })`, one at a time | G |
| 72 | `data-action="{action}"` | inside the action bar or side actions → `barAction(action)`; inside the results → `resultsMove(button, action)` (the button holds pressed until the table moves on, waiting up to 8 s for a move still on its way); otherwise `move(action)` (this is how `Start Game` works) | C2, C1 |

Removed in 1.5.0: `data-leader-tab`, `data-emote-settings`, `data-stats-filters-toggle`, `data-stats-preset`, `data-stats-rule`, `data-stats-reset-all`, `data-history-more`.

### 11.3 Other listeners

| Target · event | Behaviour | Source |
|---|---|---|
| document · `visibilitychange`; window · `focus`, `blur` | `reportPresenceToTable` (§4.4) | `app.js:3560-3562` |
| document · `pointerdown` | A press anywhere outside the emote tray and its button closes the tray; outside a lobby's menu and its button closes that. | `app.js:5445-5456` |
| document · `touchstart`, `touchmove`, `wheel` | While a sheet, dialog or modal is up, only it scrolls; the page behind never does. | `app.js:708-759` |
| document · `submit` | Unique-name form (§5.4). | `app.js:4142-4166` |
| document · `input` | Fields marked with a character limit are cut to it (§2). | `ui.js:798-812` |
| app root · `input` | Typing in the display-name field → save after 700 ms (§5.3). | `app.js:5489-5493` |
| app root · `input` | Pass & play name fields (D1). | `app.js:5500-5503` |
| app root · `submit` | Always prevents the default submit. `#display-name-form` → `saveProfile()`. | `app.js:5494-5497` |
| app root · `change` | Display-name field → `saveProfile()`. Any picker field (`select.cover`) → copy the chosen option's text into the field's visible value. Pass & play player count (D1). Setup draft fields `[data-draft]` (D1; includes the tournament fields `tournamentName`, `format`, `seeding`, `fill`, `ranked` — the last four redraw setup step 0). `#username` → save `trimmed value or "Player"` and poll presence. | `app.js:5504-5529` |
| document · `change` | A profile's comparison picker (H). | `tabs.js:3725-3728` |
| document · `keydown` | Keyboard shortcuts (below). | `app.js:5530-5571` |
| window · `online`, `offline` | Redraw the home screen as it now stands (J). Added 1.6.0. | `offline.js:47-59` |
| window · `resize` | Re-centre the avatar wheel without animation; place the navigation bar's arrows (I); redraw the bracket's arrows and show or hide its round bar (§13.8); the queue pill (D1). | `app.js:5572, 1222`; `tabs.js:621-624`; `tournament.js:691-696` |
| window · `scroll` | Pin the queue pill (D1). | `app.js:1176` |
| window · `popstate` | `route()`; on error toast the message and `home()`. | `app.js:5693-5698` |
| document · touch, mouse and wheel gestures on the pager; drag gestures in Your Deck and the emote editor | I; H; D1 | `tabs.js:1131-1309, 2993-3046`; `app.js:2571-2605` |
| the bracket · mouse drag, scroll | §13.8 | `tournament.js:709-768` |
| app root · `pointerdown` / `pointermove` / `pointerup` / `pointercancel` | Debug card gallery only: drag a card (lifts, scale 1.08, springs back), double-tap within 350 ms to flip. | `app.js:3939-3986` |
| leave dialog · `cancel`, backdrop click | "stay" (C2). | `app.js:3342-3349` |
| void dialog · `cancel` | Prevented: it cannot be dismissed (C2). | `app.js:4687` |

Keyboard shortcuts (`app.js:5530-5571`), evaluated in this order:

| Key | Condition | Effect |
|---|---|---|
| `Escape` | a sheet is open | close the sheet (and nothing else) |
| `Escape`, `Delete`, `Backspace` | on the table, a move is staged, no sheet, focus not in a text/picker field | undo the staged move (C2) |
| `Enter` (not auto-repeat) | on the table, a staged move is ready, no sheet, focus not in a text/picker field, not on Undo, not inside a dialog or the emote tray | confirm the staged move (C2) |
| `Enter` (not auto-repeat) | on the table, no sheet, focus not on a field or button (card slots allowed), and `state.game.legal.end_turn` | `move("end_turn")` (C2) |

Not present anywhere in the client (`web/*.js`, verified by search): `beforeunload` / `pagehide`, `storage` events, and any listener for service-worker messages. The service worker (`web/sw.js`) shows push notifications and, when one is tapped, focuses the app and navigates it to the notification's URL — which arrives as an ordinary deep link (§12.1) — and since 1.6.0 also hands back the kept app when there is no connection (J). Gamepad hooks (`gamepadconnected`, `gamepaddisconnected`, wake lock) live in `gamepad.js` (Appendix E).

---

## 12. Routing and boot

### 12.1 Routes — `route()` (`app.js:5657-5692`)

`currentPath()` = the location path with the app's base path removed, or `/` (`app.js:5-7`). The server serves the app shell for exactly these paths (`server.py:6106-6128`); `/privacy` is a page of its own (E).

| Path | Screen | Notes |
|---|---|---|
| `/` | `welcomePage()` for someone new, else `home()` | the welcome: G. `?welcome` forces it. |
| `/flags`, `/you`, `/watch` | that home tab | |
| `/aces`, `/aces/records`, `/aces/solo`, `/aces/pvp`, `/aces/puzzles` | Aces, on that view (`records` when none is named) | Any other view name is an unknown path. |
| `/puzzle` | `home("play")` | |
| `/player/{id}` | `profilePage(id)` | H. Your own id → the You tab. |
| `/invite/{unique name}` | `arriveByInvite(name)`: home, with the inviter's welcome | H. Not anyone's → toast `That invite link isn't anyone's.` |
| `/patch-notes` | `patchesPage()` | |
| `/notifications` | `notificationsPage()` | D1/E |
| `/history` | `historyPage()` | list = last used this session, initially PvP |
| `/account`, `/stats` | `home("you")` | old addresses; `/stats`' query is ignored |
| `/leaderboard` | `home("aces")` | old address; the view last used this session, initially Records |
| `/spectate` | `home("watch")` | old address; also what the address bar shows while watching a table, so a reload lands on Watch |
| `/lobby/{id}` | `linkedLobby = id`; `publicLobby(id)` | invite link. Seated there already → straight to the table; otherwise the review-and-join screen. Unknown table → error → `home()` + toast `That lobby is no longer available.` An `offline-…` id is a game kept on this device: sat back down at, or home if it is gone (J). |
| `/tournament/{id}` | `tournamentLinked = id`; `tournamentPage(id)` | invite link / bookmark. Unknown → toast `That tournament is no longer available.` and Play with Friends. |
| anything else | `home()` | |

Ids in `/player/` and `/invite/` are percent-encoded (`bot%3Agolfbot`).

Screens with **no route**: Play with Friends, match setup, How to Play, Pass & Play, card gallery. They leave the URL as it was (Play with Friends additionally clears a `/lobby/…` or `/tournament/…` URL to `/`).

### 12.2 History rules

- **Only `enterRoom` pushes** a history entry (`/lobby/{id}`, `app.js:3600`). Every other screen **replaces** the current entry: a home tab with its own address (`tabs.js:130, 1106, 2654`), watching a table with `/spectate` (`app.js:3129`), and so on (see the inventory table). So no swipe or tap between tabs adds anything to go Back through.
- Browser Back/Forward → `popstate` → `route()` on the new URL. Typical effect: Back from a table returns to the URL of the screen the table was entered from and redraws it. Landing on a home tab this way runs `home()`, which clears `state` and **closes the socket without leaving the table** — the seat is kept, Start a Game shows `Resume your table`, and at a rated, tournament or Quick Play table the server's 180 s absence clock starts (§4.2).
- A `popstate` onto `/lobby/{id}` sets `linkedLobby` (§3.3).

### 12.3 What the on-screen Back does

| Screen | Back |
|---|---|
| Play with Friends | `home` (the Play tab) |
| Review & join (`publicLobby`) | `friends` |
| Waiting room | leave the table (guarded) → `home` |
| Match setup step 0 | `friends`; step 1 → step 0 (D1) |
| Match history, Patch notes, How to Play, Notifications, card gallery | `resume` (back to the table) when `session.room_id` is set, otherwise `home` |
| Player profile page | where it was opened from: that home tab; Match history; the tournament; the table; otherwise the Play tab (`tabs.js:3668, 1418-1426`) |
| Tournament: loading | `friends` |
| Tournament lobby, viewer is the host | **leaves, which closes the tournament — immediately, no "Sure?"** (§13.4) |
| Tournament lobby, anyone else | `friends` (an entrant stays entered) |
| Tournament dashboard | `tournamentBack`. Set when a tournament is opened by a tap: `history` or `friends` if tapped from that list, otherwise `spectate` → the Watch tab (a Watch card, a table's `Return` button). Set to `friends` on accepting an invitation. **Not** set when arriving by link or straight after creating the tournament — it keeps its last value, initially `spectate`. (`tournament.js:22, 817`; `app.js:5283`) |
| Table, spectating | game menu / results: the Watch tab, or the bracket for a tournament match |

The logo, on every page with a top bar, goes to the Play tab.

### 12.4 Boot sequence (`app.js:5699-5793`)

1. After 800 ms, if nothing is drawn yet, reveal the backdrop and the line `Shuffling the table…` (`index.html:50`; `style.css:902-910`).
2. Read the boot data embedded in the page (`<script id="boot-data">`: `{ session, rules, matchOptions, avatars, emoteVersions, queue }`, `server.py:6084-6094`). In parallel, for anything missing: `GET /api/session`, `GET /api/rules`, `GET /api/match-options`, `GET /api/avatars`; and wait for the display fonts (the two faces and the rough sticker cuts of both), for at most **1500 ms**.
3. `avatars = avatarInfo.avatars`; if boot data has a queue state, adopt it.
4. Opened with no connection (the kept copy of the page): the table to go back to is the one kept on this device, and no queue is waited in (`offline.js:265-275`; J).
5. When the limited-time modes open and close: `session.race_window`, `session.draft_window` (F, G).
6. Display name: a signed-in account's saved `display_name` wins and is stored on the device; otherwise the device's stored `golf-name` (if any) replaces `session.username`. Avatar: the device's stored `golf-avatar` is used if it is a selectable avatar.
7. `syncPrefs()` (§5.5); `loadMyFlags()` (H); `GET /api/leaderboards` to see whether a record changed hands while away (H); a non-empty deck is told to the server (H); the device's time zone is sent, `POST /api/clock {zone}` (H). None of these is waited for, and all fail silently.
8. Notifications: when any kind is wanted on this device, subscribe again silently with the switches as they are; if that fails, turn `alerts` off and unsubscribe. When none is wanted, unsubscribe (E).
9. Start the first presence poll (not awaited yet).
10. Start the presence ticker: every 500 ms, poll when at least `1500 − 50` ms (in a queue with status `waiting`/`offer`, **in a tournament, or with a challenge sent**) or `5000 − 50` ms (otherwise) have passed since the last poll.
11. `await route()`; on error → `home()` and toast the message.
12. Await the first presence poll, then `autoJoinQueue()` (D1): only with the `autoQueue` setting on, on the home screen, not seated, and not already queued/offered/matched.
13. 3000 ms later, with a connection and no data saver, keep what offline play needs (J).
14. If steps 2–11 throw: reveal the backdrop and show, in place of the app, `{error message}` followed by `Refresh to reconnect to your server.`

What does **not** happen at boot: there is no automatic return to an existing table. A seated player lands on home with `Resume your table` / `Pick up where you left off` at the top of Start a Game's list (I) — unless they opened `/lobby/{that id}`. The exceptions are server-driven, through the presence poll: a ready tournament match is entered automatically (§13.6), and so are a matched queue game (D1), a Puzzle Rush that has started (F) and an accepted challenge (H). The new patch's notes, a finished split's recap and flags to claim are raised by the home screen (D1, H).

### 12.5 `document.title` values

| Screen | Title | Source |
|---|---|---|
| Home: Play | `Golf` | `tabs.js:129` |
| Home: Flags, You, Watch, Aces | `Flags · Golf`, `You · Golf`, `Watch · Golf`, `Aces · Golf` | `tabs.js:7-13, 129, 1105` |
| Welcome | `Welcome · Golf` | `tabs.js:1730` |
| Player profile | `Player · Golf`, then `{name} · Golf` | `tabs.js:3669, 3678` |
| Play with Friends | `Play with Friends · Golf` | `app.js:3435` |
| Review & join; table; waiting room | `{table name} · Golf` | `app.js:3467, 3615` |
| Match setup | `Host · Golf` | `app.js:2811` |
| Match history | `Match history · Golf` | `app.js:4453` |
| Patch notes | `Patch notes · Golf` | `app.js:4929` |
| How to Play | `How to Play · Golf` | `app.js:4959` |
| Notifications | `Notifications · Golf` | `app.js:2231` |
| Pass & Play | `Pass & Play · Golf` | `app.js:3172` |
| Tournament (loading) | `Tournament · Golf` | `tournament.js:124` |
| Tournament (loaded) | `{tournament name} · Golf` | `tournament.js:780` |
| Card gallery | `Card gallery · Golf` | `app.js:3923` |

---

## 13. Tournaments (`web/tournament.js`, all)

A tournament is a bracket whose match-ups are ordinary 1v1 tables (`tournament.js:2-8`). Module state (`tournament.js:14-22, 230, 339-340, 518`): `TOURNAMENT_POLL = 2000`; `tournament` (last view from the server); `tournamentTimer`; `tournamentDrawn` (signature of what is on screen); `tournamentArmed` (the button currently asking "Sure?"); `tournamentLinked` (id the app was opened at by URL); `tournamentEntered` (the match table this player was last taken to); `tournamentEntering` (re-entrancy lock); `tournamentBack` (initially `spectate`); `cupColors` (each entrant's colour); `cupEmotesOpen`, `cupEmoteShown` (§13.11); `roundAt` (the round picked on the bar, back to 0 when another tournament is opened).

Since 1.5.0 the server calls its stand-in players **CPU** opponents in everything a player reads; the payload field is still `ai` and the setting's value still `"ai"`.

### 13.1 Host setup hooks (`tournament.js:24-51`; used by D1's `setupPage`, `app.js:2810-2855`)

`Host a Tournament` runs the normal two-step setup with `draft.mode = "tournament"`. Differences from hosting a table:

- Draft defaults (`app.js:2767-2772, 2797`): `tournamentName: "Golf Tournament"`, `format: "single"`, `seeding: "random"`, `fill: "byes"`, `ranked: "off"`; match length starts at **1** game.
- Step 0 heading `Host a Tournament`; the page scrolls. Field order: [`Your Display Name` if no profile chosen] → `Tournament Name` → `Format` (+ hint) → `Match Style` / `Length` (+ hint) → `Seeding` / `Empty Places` (+ hint) → `Ranked` → `Score Preview` → `Spectator Odds` → the continue button.
- `Tournament Name`: text field, max length 48, accessibility label `Tournament name` (`app.js:2827`).
- `Format` — `tournamentFormatField()`: picker (icon `trophy.fill`, accessibility label `Tournament format`) with a hint under it:

  | Value | Label | Hint |
  |---|---|---|
  | `single` | `Single elimination` | `Lose once and you're eliminated.` |
  | `double` | `Double elimination` | `Lose twice and you're eliminated.` |
  | `round_robin` | `Round robin` | `Everyone plays everyone once.` |

- `Match Style` offers only `Best of` and `Total pts`; `Length` offers `1 game`, `3 games`, `5 games`, `9 games`. The hint under them reads `Every match-up: ` + the usual style hint with its first letter lower-cased (e.g. `Every match-up: one game. The lowest score wins.`) (`app.js:2819-2822, 2836`).
- `tournamentSetupFields()`:
  - a row of two pickers: `Seeding` (accessibility label `Seeding`; `Random` = `random`, `By MMR` = `mmr`) and `Empty Places` (accessibility label `Empty places`; `Byes` = `byes`, `CPU opponents` = `ai`);
  - a hint that depends on fill and format:

    | Fill | Format | Hint |
    |---|---|---|
    | `ai` | round robin | `With an odd number of players, a CPU opponent joins so nobody sits out.` |
    | `ai` | elimination | `Empty places in the bracket go to CPU opponents, who can advance and win.` |
    | `byes` | round robin | `With an odd number of players, one player sits out each round.` |
    | `byes` | elimination | `Empty places in the bracket are byes: whoever meets one goes straight through.` |

  - `Ranked` picker (icon `sparkles`, accessibility label `Ranked`; `Off` / `On`) with an info sticker (accessibility label `About this setting`) revealing: on → `Matches between players count toward MMR, and are played on House rules. Matches against a CPU never count.`; off → `Matches don't affect anyone's MMR.`
- Continue button: `Continue` (to the rules step) — except when Ranked is on **and** a profile is already chosen, where step 0's button is `Create Tournament` and submits directly (`app.js:2844`).
- Step 1: Ranked → the rules picker is replaced by the hint `A Ranked tournament is played on House rules.`; the submit button reads `Create Tournament` (`app.js:2848-2849`).
- Submit (`app.js:3284-3314`): guard `abandonExisting()`; `POST /api/tournaments` with the table settings (`username, avatar, name, best_of, series_mode, score_preview, show_odds, house_rules, first, rules`) plus `game_type: "1v1"` and `tournamentSettings()` = `{ name: trimmed tournament name or "Golf Tournament", format, seeding, fill, ranked: boolean }` (which overrides `name`). House rules are forced when Ranked. Response = the tournament view → `tournament = view; tournamentPage(view.id)`.
- Errors: 409 `Leave your current tournament before hosting another.`; 503 `The server has too many tournaments. Try again later.` (30 at once); 409 `Leave your current table before creating or joining another.` (`server.py:5633-5640`).

### 13.2 Tournament rows in lists — `tournamentRows(list)` (`tournament.js:53-68`)

Used on Play with Friends (open ones, and live ones the viewer is in) and Match history → Tournaments (finished ones). The Watch tab has a card of its own for live ones (I).

List item fields (`server.py:5572-5593, 5617-5631`): `id, name, status ("open" | "live" | "finished"), format, format_name, ranked, entrants (count), host (name), champion (name or null), live (matches in play), settings, mine, created_at` / `finished_at`; open and live ones also `started_at, active_at, watchers, friends` (for the Watch card). Sorted live first, then newest.

A `button.list-item`, `data-tournament-open="{id}"`:

| Part | Content |
|---|---|
| Colour | `c-p4` (open or live), `c-fw` (finished) — row and badge |
| Leading | badge with `trophy.fill` 24 |
| Title | `youStar()` when `mine`, then the name |
| Subtitle | `{format_name}` + (` · Ranked` when ranked) + ` · ` + detail |
| Detail, open | `Hosted by {host} · {n} player[s] so far · waiting to start` |
| Detail, live | `{n} player[s] · {live} match[es] in play` |
| Detail, finished | `{n} player[s] · {dateLabel(finished_at)}` (or `Finished` when no time) + (` · {champion} won` when there is a champion) |
| Trailing | `chevron.right` glyph 20 |

`player`/`players` and `match`/`matches` are singular exactly at 1.

### 13.3 The tournament page: loading, polling, redraw

`tournamentPage(id)` (`tournament.js:114-130`): another tournament than the last → the round bar starts at its first round. Stop any tournament poll; stop spectating; **close the table socket and clear `state`**; `page = "tournament"`; clear the drawn signature and any armed button; URL replaced with `/tournament/{id}`; title `Tournament · Golf`. If the cached view is for another tournament, drop it and show the loading screen: `pageHead` (Back → `friends`; title `Tournament`) + `.loading`: `Loading the tournament…`. Then `refreshTournament(id)`.

`refreshTournament(id)` (`tournament.js:131-153`):

1. `GET /api/tournaments/{id}`.
2. Error → if still on the page: drop the view, toast the message (404 `That tournament is no longer available.`), go to Play with Friends.
3. If the page was left meanwhile → stop.
4. Store the view; `renderTournament()`.
5. **Auto-navigation**: if `view.you.room_id` is set and differs from `tournamentEntered` → `enterTournamentMatch(room_id)` (§13.6) and stop polling.
6. Otherwise schedule the next refresh **2000 ms after this response** (a chained timeout, not a fixed interval) — while it is open or live, and, since 1.5.0, also once it is **finished**, for as long as the server still holds it (the view then has an `emotes` list, §13.11). Only a tournament read back from saved history is not polled. The poll does not pause in the background.

`renderTournament()` (`tournament.js:769-804`): skipped when nothing that matters has changed since the last draw (JSON signature of the view, the armed button and, in a lobby, its emotes and open menu; outside a lobby emotes are drawn on their own). Title `{view.name} · Golf`; `chipMatch = { ...view.settings, name: view.name }` (for the rules chip); the "Host tools" disclosure's open state and the bracket's sideways scroll offset are kept across the redraw; lobby when `view.status === "open"`, else dashboard; then the bracket's arrows are drawn, its round bar shown or hidden, and what changed since the last draw animated (§13.8); a visitor about to join with no profile gets the avatar wheel centred.

View payload (`tournament.py:353-371`, `server.py:5535-5562`):

```
{ id, name, status: "open" | "live" | "finished", format: "single" | "double" | "round_robin", format_name,
  seeding: "random" | "mmr", fill: "ai" | "byes", ranked, host: entrantId, champion: entrantId | null,
  capacity: 32, can_start, created_at, started_at, finished_at,
  settings: { best_of, series_mode, first, house_rules, house_version, rules, score_preview, show_odds },
  entrants: [{ id, name, avatar, ai, seed, rating, withdrawn, out, player_id }],
  matches:  [{ id, bracket: "W" | "L" | "F" | "R", round, index, label, players: [entrantId | "bye" | null, …2],
               status: "pending" | "live" | "done", winner: 0 | 1 | null, score: [a, b] | null,
               note: "bye" | "forfeit" | "awarded" | null, room_id,
               live?: { game, wins: [a, b], points: [a, b], scores: [a, b] | null, watchers } }],
  sitting_out: { "{round}": entrantId },
  standings: [{ id, played, wins, draws, losses, points, seed, score }],     // [] while open
  emotes?: [{ entrant, id, sequence, age }],     // open and finished only; age in seconds, gone after 4
  you: { entrant: entrantId | null, host: bool, match: matchId | null, room_id: string | null } }
```

A tournament that finished and has left memory is served from saved history with `can_start: false`, `you.host: false` and no `emotes` (`server.py:5679-5689`).

Shared pill row — `tournamentPills(view)` (`tournament.js:166-169`), centred, in order: `{format_name}`; `Seeded by MMR` or `Random seeds`; `{matchLength(settings)}`; when ranked a `c-p3` pill with glyph `sparkles` 14 + ` Ranked`; `CPU fills empty places` or `Byes for empty places`; the rules chip.

"Sure?" buttons — `armedButton` (`tournament.js:161-165, 882-893`): first tap arms the button (its label changes; class `armed`: `filter: saturate(1.4) brightness(0.95)`, a 0.3rem `--p2` outline offset 0.2rem; `style.css:7135-7140`) and redraws; it disarms by itself after **4000 ms**; a second tap while armed performs the action. Only one button can be armed at a time.

### 13.4 Lobby — `tournamentLobby(view)` (`tournament.js:170-202`), `status === "open"`

Invite URL = `{origin}{basePath}/tournament/{id}`. `me = view.you.entrant`. `count = entrants.length`.

Layout (`.page`; the action stack is pinned to the bottom):

1. `pageHead`: Back = **leave** for the host (`data-tournament-leave`, no confirmation — closes the tournament), `friends` for everyone else. No title row.
2. `.stack.wide`:
   1. `.stack`: the name as a `tabTitle`; the pill row.
   2. Entrants only: the share row — field `Invite Link` (icon `link`; input accessibility label `Tournament invite link`) and the `Copy` sticker (accessibility label `Copy the invite link`), exactly as in the waiting room (§3.4).
   3. Visitors without a chosen profile only: `avatarPicker(count)` and the `Your Display Name` field (as §3.2, but this one still takes 32 characters as typed; the server cuts to 12. See §17).
   4. `.list` of entrants, in join order, row colour `c-s{index % 8}`: avatar badge; `strong` = `youStar()` for the viewer + name; `small` = `Host` (the host) / `CPU opponent` / `Player`, and for people ` · {statNumber(rating)} MMR`. The host sees, on every row but their own, a remove sticker — `xmark.circle.fill` 26, no label, accessibility label `Remove {name}`, `data-tournament-remove="{entrant id}"`, acts at once. Your own row ends with the chat button; emotes float over the rows (§3.7, §13.11).
   5. `<p class="hint dark">`: `{count} of up to {capacity} players. ` + one of: `The host starts when everyone is in. CPU opponents fill any places left over.` (can start, fill = CPU) / `The host starts when everyone is in.` (can start, byes) / `A tournament needs at least two players.` (cannot start).
3. Bottom `.stack` — one of:

| Viewer | Controls |
|---|---|
| Host | `btn c-p3` `Invite a Player` (`person.fill.badge.plus` 32; pad `x`; disabled when `count >= capacity`) — opens the invite dialog (§3.4). Then a row with `btn c-p4 grow` `Start Tournament` (`trophy.fill` 32; pad `y`; disabled unless `can_start`). |
| Entrant, not host | a row: non-interactive `btn c-fw grow` (1.8rem, status role) `Waiting for the host…`, and the armed sticker `close-btn c-p2` — `rectangle.portrait.and.arrow.right` 26 over `Leave`, armed label `Sure?`. |
| Visitor | a row with `btn c-p4 grow` `Join Tournament` (`trophy.fill` 32; pad `y`; disabled when full). |

`can_start` = at least 2 entrants, or a lone host when empty places go to CPUs (`tournament.py:123-126`). CPU entrants are created only at the start (`tournament.py:135-137`), named from `Golfbot, Birdie, Bogey, Eagle, Caddie, Mulligan, Fairway, Albatross, Divot, Sandy, Putter, Wedge, Tee, Driver, Rough, Bunker`, then `Golfbot {n}` (`tournament.py:24-25, 109-112`).

### 13.5 Actions — `tournamentClick(button, data)` (`tournament.js:805-918`)

Evaluated in this order; returns true when it handled the tap.

| Trigger | Behaviour |
|---|---|
| `data-tournament-open="{id}"` (list rows, Watch's cards; the table's `Return` / `Back to the bracket` buttons, C1) | If spectating → stop watching. Else if seated at a tournament table whose status is `finished` or `closed` → forget the seat (`session.room_id = null`) and `POST /api/lobbies/{id}/leave` in the background, ignoring errors. Set `tournamentBack` to the current page if it is `history` or `friends`, else `spectate`. `tournamentPage(id)`. |
| `data-leave` while spectating a tournament match | Stop watching; `tournamentPage(state.tournament.id)`. |
| `data-cup-emotes` | Open or close the drawer of quick emotes in place (§13.11). |
| `data-cup-emote="{id}"` | Send it (§13.11). |
| `data-tournament-play="{room id}"` | `tournamentEntered = null`; `enterTournamentMatch(room id)`. |
| Any other `data-tournament-*` | Requires a loaded view. If the control has `data-arm` and is not the armed one → arm it (above) and stop. Otherwise disarm, disable the button for the duration, and: |
| … `data-tournament-join` | save the name (`name()`); guard `abandonExisting()`; `POST …/join { username, avatar }` + `via: "link"` when `tournamentLinked === view.id` (accepted, no longer used, §3.3). |
| … `data-tournament-remove="{entrant}"` | `POST …/remove { entrant }` |
| … `data-tournament-start` | `POST …/start` |
| … `data-tournament-award="{match}:{place}"` | `POST …/matches/{match}/award { winner: place }` |
| … `data-tournament-leave` | `POST …/leave {}`; drop the view; stop polling; close the invite dialog; toast `Tournament closed.` (host leaving an open lobby) or `You left the tournament.`; go to Play with Friends. |

Join/remove/start/award responses are the new view and are drawn at once. Errors surface as toasts via the click handler:

| Status | Message | Source |
|---|---|---|
| 404 | `That tournament is no longer available.` | `server.py:5510` |
| 409 | `This tournament has already started.` | `server.py:5696` |
| 409 | `Leave your current tournament before joining another.` | `server.py:5699` |
| 409 | `You are already in this tournament on another device.` | `server.py:5563` |
| 409 | `A tournament holds up to 32 players.` | `tournament.py:102` |
| 409 | `Leave your current table before creating or joining another.` | `server.py:4304` |
| 403 | `Only the host can do that.` | `server.py:5754` |
| 409 | `That entrant cannot be removed.` | `server.py:5765` |
| 409 | `A tournament needs at least two players.` | `server.py:5778` |
| 409 | `That match cannot be awarded.` | `server.py:5797` |
| 409 | `This tournament is not taking players.` (invite) | `server.py:5717` |

Server effects of leaving (`server.py:5720-5749`): host leaving an open lobby cancels the tournament for everyone; another entrant leaving an open lobby is simply removed; leaving a live tournament forfeits the match in play and every later one (the entrant is marked `withdrawn`).

### 13.6 Being taken to your match — `followTournament`, `enterTournamentMatch` (`tournament.js:84-107`)

- `followTournament()` runs after **every presence poll** (`app.js:1544`), on any screen: with `mine = presenceState.tournament` (`{ id, name, status, room_id }`, `server.py:5521-5528`), if `mine.room_id` exists, is not `tournamentEntered`, and is not the table already on screen → `enterTournamentMatch(mine.room_id)`. While in a tournament the presence poll runs every 1.5 s (§12.4).
- The tournament page's own poll does the same check (§13.3 step 5).
- `enterTournamentMatch(roomId)`: one at a time (lock). `GET /api/lobbies/{roomId}/state`; then `tournamentEntered = roomId`; stop the tournament poll; stop spectating; close any sheet; `tableEpoch++`; `enterRoom(snapshot)`; toast `{snapshot.tournament.name or "Tournament"} · {snapshot.tournament.label or "your match"}` (e.g. `Friday Cup · Semifinal`). A failed fetch (not seated there) is silent; the next poll tries again.
- "Once": after being taken to a match, returning to the bracket does not pull the player back in; the dashboard shows `Play your match` instead, and that button (or the match's own card or status) clears `tournamentEntered` and enters.
- Server side: when a match becomes ready the server stands both players up from wherever they sit, creates the table (named `{tournament name}: {label}`), and deals at once (`server.py:5842-5900`). The table's snapshot carries `tournament: { id, match, slots, name, label }`.
- After the match: the table's results offer `Return` (series decided, or for anyone watching: no other move is offered) or `Back to the bracket` (table closed) → `data-tournament-open` (C1; `board.js:3511, 3550-3552`). Closed-table message from the server: `This match is over. The bracket has the result, and your next match if there is one.` (`server.py:1420`).

### 13.7 Dashboard — `tournamentDashboard(view)` (`tournament.js:458-495`), `status` `live` or `finished`

`.page.top.scroll.tournament-page` (max-width 76rem; nothing pinned). Definitions: `me` = the viewer's entrant; `done` = matches `done` whose note is not `bye`; `total` = matches with no `bye` place.

1. `pageHead`: Back → `tournamentBack` (§12.3); the tournament's name as the title; under it `Finished` or `In progress`, then ` · {done} of {total} matches played · {entrants.length} entrants`; at the title's right, for an entrant still in a live tournament (not withdrawn, not out): the armed `Leave` / `Sure?` sticker. (At 402pt the sticker's label lies over the end of that line; see §17.)
2. `.stack.wide`, in order:
   1. The pill row, centred.
   2. **Winner banner** (finished only): drawn as a big yellow button but not one (`btn c-p3 solve-btn cup-won`, min-height 6.4rem, 2.2rem): `trophy.fill` 34, the champion's name (with `youStar()` if it is the viewer) over `Wins the Tournament!` (1.4rem), a mirrored `trophy.fill` 34, the trophies yellow with a paper edge. No champion → `Nobody` over `No winner this time`. (`style.css:7770-7777, 10132-10141`.)
   3. **Your status** (entrants only):
      - a match of yours is on (`view.you.room_id`): `section.panel.c-p1.tournament-you` (column, centred, gap 1rem) with **`Your match is on.`** and `btn c-p1` `Play your match` (`play.fill` 28; pad `y`; `data-tournament-play`);
      - else, while live: `<p class="hint dark">` — out: `You're out of this one. Thanks for playing! You can still watch.`; still in: `Waiting for your next match. You'll be taken to it when it's ready.`
   4. The bracket (§13.8), with no heading of its own, and its round bar.
   5. Section title `Standings`, then the table (§13.9), and at the end of a tournament the quick emotes (§13.11).
   6. **Host tools** (host only, live, with at least one live match) — a disclosure `details.tournament-host` (column, gap 0.8rem; summary 800 1.6rem/1.4 rounded): summary `Host tools`; `<p class="hint dark">`: `Give a match to one player if it can't finish (someone stuck or gone).`; then one row per live match with two armed buttons (`btn small c-fw grow`, `checkmark.circle.fill` 26): `{player name} wins`, armed label `Sure? {player name} wins`.

Removed in 1.5.0: the `Matches in play` list, the headings `Bracket` / `Rounds`, and the separate `Play` / `Watch` buttons on matches. A match in play is opened by tapping its card in the bracket, or its status in the standings.

### 13.8 Bracket — `bracketHtml`, `matchCard` (`tournament.js:203-320`; `style.css:9762-10130, 10266-10303`)

**Match card** (`.bk-match.boxed`): **27rem** wide, column (gap 0.6rem, padding 1.6rem 1.2rem 1rem), border 0.4rem, radius 2rem, hard shadow 0.3rem. Its state is written centred on its top edge and gives its colour:

| State | Colour | Edge label |
|---|---|---|
| live | `c-s4` (orange) | `binoculars.fill` 17, then `{watchers} spectating now` when anyone is, else `Live · game {n}` |
| done | `c-p1` (blue) | `Forfeit`, `Awarded` or `Bye` from the note; `Drawn` with no winner; else `Match finished` |
| not started, both players known | `c-fw` (green) | `Starting Soon` |
| not started, a place undecided (or a bye to come) | `c-fw` | `Still Seeding` |

The **whole card is the button** while the match is live and has a table (accessibility label the match's label): yours → play it (`data-tournament-play`), anyone else's → watch it (`data-watch`, D1). Pressed scale 0.97. Otherwise it is not tappable.

The round's name stands over its topmost card only: centred, 1.8rem clear, 700 1.5rem, upper-cased, letter-spacing 0.06em.

Two player rows, the upper place first (`.bk-player`, gap 0.5rem):

- face, 3.2rem wide: the avatar 20 in the player's colour; the winner's is `trophy.fill` 20 in yellow; `person.fill` for an undecided place;
- `{seed}` (0.82em, 55%), the star for the viewer, the name (700 1.5rem, one line, ellipsis) — `Bye` or `To be decided` (weight 600) when nobody is there; then `CPU` (0.82em, 55%) for a CPU;
- under it, small (1.2rem), `{statNumber(rating)}MMR` (no space) for people — and for a CPU only if its rating is not the placeholder 1000, in which case it replaces `CPU`;
- at the right, the score as sticker numerals (3.2rem, the player's colour) with `pts` (a series by total points) or `wins` (otherwise; also for 1) at 1.5rem: live → games won or points so far; done → the saved score; otherwise `0`.
- the loser of a finished match: grayscale, 50% opacity.

**Player colours** — `entrantColor` (`tournament.js:227-255`): each entrant keeps one of the eight seat colours through the whole bracket and standings, dealt at random but the same on every device for that tournament. To match the web exactly: `seed` = 2166136261, then for each character of the tournament id `seed = ((seed xor code) × 16777619) mod 2^32`; `random()` steps `seed = (seed × 1664525 + 1013904223) mod 2^32` and returns `seed / 2^32`. Go through the entrants by bracket seed (then id); whenever the deck is empty refill it with `c-s0…c-s7` and shuffle (`i` from 7 down to 1, swap with `floor(random() × (i + 1))`); give each the **last** card of the deck. (In the lobby, rows are coloured by join order instead.)

**Layout**: one scroller, running the full width of the screen (padding 5.2rem top, 1.6rem sides, 1.2rem bottom), centred when it all fits, scrolling sideways otherwise with no scrollbar, stopping at each round's column. Columns are 5.6rem apart, cards 2.2rem; every column is as tall as the tallest, later ones spreading their fewer cards evenly (`space-around`), so each sits midway between the two that feed it. A match whose two places are both byes is never shown.

| Format | What is in the scroller |
|---|---|
| Single elimination | the rounds of bracket `W`, left to right |
| Double elimination | a row titled `Winners bracket` with `W`'s rounds **and the grand final's after them**, over a row titled `Losers bracket` with `L`'s, 1.2rem apart. They scroll together; each title (sticker letters, 700 2rem, pale blue edged blue) stays at the left edge. |
| Round robin | a column per round, cards from the top; under a round someone sits out, `{name} sits out` (700 1.3rem, 70%) |

**Arrows** (elimination only; `drawBracketArrows`, `tournament.js:608-690`): from each finished match's winner to their row in the match they play next in the same bracket, or from the winners' last round into the grand final. The losers' final has none (it would cross the whole height). Behind the cards: from under the middle of the winner's card straight out, a turn at 40% of the gap between the cards, down or up, across again, ending 9px short of the next card in an open head 6px long; corners rounded by `min(10px, half the height, a fifth of the gap)`. Drawn twice — 8.5px in paper, 3.5px in the winner's colour — with round ends, the stickers' rough grain and a 0.2rem shadow. They are redrawn when the window changes size.

**What changes is animated** between two draws of the same tournament (`tournament.js:548-600`), nothing under reduced motion; spring = `cubic-bezier(0.34, 1.56, 0.64, 1)`:

| Change | Motion |
|---|---|
| a match starts or ends | its card hops: scale 1 → 1.05 → 1, 520 ms spring |
| a score changes | it pops: 1 → 1.35 → 1, 520 ms spring |
| a winner | the trophy drops in: scale 0 → 1.25 (at 60%) → 1, turning −40° → 8° → 0, 700 ms after 150 ms |
| a loser | greys over 700 ms |
| someone new in a place | slides in from 1.4rem left, fading, 480 ms after 350 ms, spring |
| a new arrow | draws itself along its length, 600 ms after 200 ms; its head fades in at 760 ms over 160 ms |

**Round bar** (`roundTabs`, `showRound`, `followRounds`; `tournament.js:496-547, 601-607, 697-768`; `style.css:9961-10013`): only when the bracket is wider than the screen and has at least two rounds. A green box like Aces' strip, floating 1.2rem (plus the safe area) above the foot of the screen while the bracket is in view and settling under it once scrolled past. One button per round of the main bracket (the grand final counts as one more): the round's number in a 3rem ring over its short name (1.5rem), accessibility label the full name; the one in view is red (`c-p2`) with an arrow (`chevron.down` 15) over it that slides across in 420 ms (`--glide`).

| Round | Short name |
|---|---|
| `Quarterfinal` / `Semifinal` / `Final` | `Quarters` / `Semis` / `Finals` |
| `Winners final` / `Grand final` | `Final` / `Grand` |
| `Round 1` … `Round 8` | `One` … `Eight`; from 9 the number |

Tap → that column is scrolled to the left edge, smoothly, and stays the one lit even if it cannot get there; once the bracket is moved by hand the bar follows it again: the column nearest the left edge, or the last one at the far end (within 4px).

Round labels come from the server (`tournament.py:340-351`):

| Bracket | Label |
|---|---|
| Winners / single elimination | last round `Final`, the one before `Semifinal`, before that `Quarterfinal`, earlier `Round {n}`; in double elimination the winners' last round is `Winners final` |
| Losers | `Losers round {n}`; the last `Losers final` |
| Grand final | round 1 `Grand final`; round 2 `Grand final replay` |
| Round robin | `Round {n}` |

Grand final reset: the replay match (`F2-1`) exists only once the first grand final has been won by the losers'-bracket finalist (place 1); it then appears as one more column at the end of the upper row, with the same two players (`tournament.py:237-245`). The round bar does not gain a button for it.

A mouse can drag the bracket sideways (6px before it starts); the card under it is then not opened. Touch just scrolls.

### 13.9 Standings — `standingsHtml(view)` (`tournament.js:321-331, 423-457`; `style.css:9876-9960, 10216-10264`)

A green box holding a table that scrolls sideways edge to edge of it, the same columns for every format:

| Column | Cell |
|---|---|
| `Seed` | the entrant's seed, in the green's own colour |
| `Rank` | where they have placed: `1st`, `2nd`, `3rd`, `4th`…, `11th`–`13th`. **Level entrants share a place** (after two 1sts comes 3rd). |
| `Player` | avatar 20 in their colour, the star, the name (at most 9.6rem wide, ellipsis), `{rating}MMR` or `CPU` under it. A button to their profile (accessibility label `{name}'s profile`); a CPU opens Golfbot's. |
| `W-L-D` | `{wins}-{losses}-{draws}` |
| `Status` | below; on screens up to 480px wide the icon alone, the word kept for screen readers |

Level = the same losses, wins and draws in an elimination (the champion is never level with anyone), the same match points and card points in a round robin. Rows are listed by place, then by seed. (The server's order decides the places: elimination, champion first, then fewest losses, most wins, seed; round robin, match points with a draw worth half, then fewest card points, then seed — `tournament.py:303-328`.)

| Status, first that applies | Icon | Word | Colour |
|---|---|---|---|
| the champion | `trophy.fill` | `Winner` | `c-p3` |
| left the tournament | `xmark` | `Left` | `c-p2` |
| eliminated | `xmark` | `Out` | `c-p2` |
| a match of theirs is live | `binoculars.fill` | `Live` | `c-s4` |
| the tournament is finished | `checkmark.seal.fill` | `Done` | `c-fw` |
| otherwise | `hourglass` | `Waiting` | `c-fw` |

`Live` is a button (with a finger's room round the icon): someone else's match → watch it (accessibility label `Watch {name}'s match`), yours → play it (`Go to your match`).

Round robin only, under the table: `<p class="hint dark">`: `Ranked by matches won (a draw counts half), then fewest card points.`

### 13.10 Forfeits, absence and pacing (server rules the UI reflects)

| Rule | Value | Surfaces as | Source |
|---|---|---|---|
| Absence | A player with no connection to their tournament table for **180 s** while it is `playing` or `round_over` forfeits the match and is withdrawn from the tournament. The clock also runs from the deal for a player who never connects. | The match's label `Forfeit`; the entrant's status `Left`; the "You're out…" hint. **No countdown and no copy mentions the three minutes.** | `server.py:1241, 5420-5433, 5814-5820, 772-773` |
| Move clock | A match between two people has the 90 s move clock (A, C1). | the table's clock | `server.py:1242` |
| Vanished session | An entrant whose session no longer exists when their match is due is withdrawn. | as Absence | `server.py:5844-5847` |
| Leaving a table | Leaving a tournament table gives the match to the opponent (leave prompt copy, C2: `Leaving gives this tournament match to your opponent.`). | `Forfeit` | `app.js:3360-3361`; `server.py:5330-5331` |
| Host award | The host's `… wins` closes the table and records the result. | `Awarded` | `server.py:5789-5812` |
| Next game | In a multi-game match, a finished game is dealt again automatically after **45 s** if nobody asks. | — | `server.py:5503, 5925-5937` |
| CPU v CPU | Golfbot plays both seats at its own table, a move every 0.55 s and 4 s on each result; anyone can watch. | the live card | `server.py:5504-5505, 5857-5862` |
| Bracket advance | The server reads results and seats the next matches once a second. | the 2 s / 1.5 s polls | `server.py:5400-5404, 5450-5451, 5902-5923` |
| Retention | A tournament untouched for 12 h is dropped from memory; finished ones are saved to history first. | Match history → Tournaments | `server.py:5917-5923, 5946-5947` |

### 13.11 Emotes in a tournament (`tournament.js:332-422, 828-869`)

Added in 1.5.0 at the end of a tournament and in 1.5.1 in its lobby. Between the two, while it is live, there are none on this page.

| | Lobby | Finished |
|---|---|---|
| Who can send | every entrant | every entrant, while the server still holds the tournament |
| Where from | the chat button on your own row (§3.7) | a drawer under the standings card: a tab (`text.bubble.fill` 22 and a chevron; accessibility label `Show quick emotes` / `Hide quick emotes`), as under a game's results (C1). It drops open in place and stays open. |
| Where it shows | beside the sender's name in the list | beside the sender's name in the standings, 1.4rem past it, over the row |
| Your own | once the server has answered; the menu closes | **at once**; taken down again if the server refuses |

What can be sent is your own bar (D1), without the mute bell — others' emotes always show here, muted or not.

`POST /api/tournaments/{id}/emote { emote }` → the view. Haptic `tap` on sending. Errors are toasted: 403 `Only the tournament's players can emote here.`; 409 `Emotes are for the lobby and for once the tournament is over.`; 403 `Earn the flag “{flag}” to use this emote.` (`server.py:5657-5677`).

Timing (`cupEmoteOf`): an emote arrives up to two seconds old, yet is shown from its beginning and for its whole **4000 ms**; only one already more than 2.5 s old when first seen picks up part-way. It is taken down 4100 ms after it began even if no poll comes. The same emote is never shown twice, nor restarted by a redraw.

---

## 14. Porting notes (browser-specific behaviour → iOS)

| Web behaviour (exact) | Natural iOS equivalent |
|---|---|
| **URL routes** for deep links and reload: the table in §12.1; every screen but the table *replaces* the URL, the table *pushes* `/lobby/{id}`. | Universal links for `/lobby/{id}`, `/tournament/{id}`, `/invite/{name}`, `/player/{id}` and the home tabs' addresses, mapped onto the same entry functions; an explicit navigation model in place of the history stack. The old addresses (`/account`, `/stats`, `/leaderboard`, `/spectate`) are still in shared links and bookmarks. |
| `linkedLobby` / `tournamentLinked`: "arrived by opening the address" → `via: "link"` on join. | Optional: the server accepts it and ignores it. |
| Browser Back = `popstate` → `route()`; going Back from a table to a home tab closes the socket but keeps the seat (§12.2). Opening any home tab while seated does the same (§11.1). | No system Back to an arbitrary URL; only the on-screen Back rules of §12.3 apply. Opening a tab while seated must leave the player seated **and** disconnected, as on the web, or the absence rules differ between the two. |
| `document.title` per screen (§12.5). | Not visible in a native app; use as screen names for accessibility/analytics if wanted. |
| Session identity = HttpOnly cookies `golf_session` (365 days) and `golf_account` (30 days) under the app's base path; all requests are same-origin with cookies; the WebSocket upgrade carries them (`server.py:3126-3127, 3177-3178, 6021`). | A persistent cookie store shared by HTTP and WebSocket clients. The WebSocket must either omit `Origin` or send one whose host equals the request host, or the server closes with 4403 (`server.py:6017-6020`). |
| The server forgetting the session after a restart is mended silently by `api()` (§4.9). | The same one-time reopen-and-retry, or every request after a server restart fails until relaunch. The WebSocket needs it too: after a restart its upgrade is refused (4403) until `GET /api/session` has been called. |
| WebSocket lifecycle tied to page visibility/focus: `hidden`/`visible` frames on `visibilitychange`, `focus`, `blur`; immediate reconnect on return; fixed 1.8 s retry otherwise (§4.3-4.4). | Scene phase changes: send `hidden` on leaving the foreground and `visible` on return; reconnect immediately on return if the socket died. The server's 180 s absence rule at Ranked, tournament and Quick Play tables, and the 90 s move clock, run while the app is suspended. |
| Presence poll flag `visible: document.visibilityState === "visible"`; the 500 ms ticker keeps running in a background tab at the browser's throttled rate. | Send `visible: true` only while active; pause or slow polling in the background. |
| Google's own button laid invisibly over ours (§5.2); the callback's `credential` (ID token) is posted to `/api/auth/google` with `csrf_token`. | One native button with our look. Google Sign-In for iOS must produce an ID token whose **audience is the server's client id** and whose **nonce is `session.google_nonce`** (both are verified, `accounts.py:21-25`). The nonce is good until it is used once; after a successful sign-in fetch `/api/session` before another. The "inside another app's browser" refusal and the "tap once more" toast have no counterpart. |
| Native form validation on the unique-name form (`required`, 3–12, `[a-zA-Z0-9_]`), with browser-supplied messages. | Validate locally with the same rule; the server messages in §5.4 are the user-visible copy to fall back on. |
| Display names counted in graphemes (`Intl.Segmenter`), at most 12. | Swift's `Character` count is the same thing. |
| `navigator.clipboard.writeText(url)` → toast `Invite link copied.`; failure → `Copy the lobby link from the address bar.` | `UIPasteboard`; the failure string has no meaning on iOS (keep the success toast). Lobby and tournament links are copy-only; only a player's own invite link opens the share sheet (H). |
| Invite URLs are built from `location.origin` + base path (`/lobby/{id}`, `/tournament/{id}`). | Build from the configured server base URL so links open on the web or via universal links. |
| Local storage keys read or written in this range: `golf-name`, `golf-avatar` (profile; `profileChosen()` = both present), `golf-prefs` (settings, via `ui.js`), `golf-mute-emotes`, `golf-invited-by` (H), `golf-played-patch` (D1). | `UserDefaults` with the same semantics (Appendix E owns the prefs schema). |
| In-memory only (lost on reload): the history list showing, what each list has loaded, the boards cache, stats result, `tournamentBack`, `tournamentEntered`, armed button, round picked on the bracket. | View-model state for the app session; `tournamentEntered` being forgotten on relaunch means a live match is auto-entered again at launch (same as a web reload). |
| Same-page redraws patch the DOM (`show` morphs; tabs and history lists keep their header and scroll; emote bubbles and match tables are never rebuilt). | Diffable/identity-stable lists so polls do not reset scroll or replay entrance animations. An emote's bubble is identified by sender and sequence, and its animation is driven by when it began, not by when it was last drawn. |
| Match tables drawn in slices as they near the screen (§6.5). | A lazy list; keep the reserved height so nothing jumps. |
| Entrance animations: page slide-in 0.35 s; board rows `min(i,12) × 55 ms + 180 ms`; record cards `min(i,9) × 45 ms + 60 ms`; only on a page opened by a press, never on one swiped in; all disabled under reduced motion. | Same timings; honour Reduce Motion and the app's own `reduceMotion` setting. |
| Locale formatting via `Intl.NumberFormat(undefined, …)` and `toLocaleDateString(undefined, …)` (§6.4, §7.1). | `NumberFormatter` / `Date.FormatStyle` in the device locale with the same fraction-digit limits; the relative strings (`5 mins ago`) are fixed English. |
| Service worker: push display and `notificationclick` → focus and open the notification's URL. | APNs notification tap → the deep-link path in the payload's `url` (§12.1). Appendix E. |
| Horizontal overflow: match, stats and standings tables and the bracket scroll sideways, out to the edges of their card (the bracket: of the screen). | Horizontal scroll views with the padding inside them; the bracket snaps to its columns, and its scroll offset must survive the 2 s refresh. |
| The bracket's arrows are measured from the cards after layout and redrawn on resize (§13.8). | Draw them from the cards' frames (anchor preferences), after layout. |
| The page behind a sheet or dialog is frozen; a sheet is redrawn once after it has risen. | Standard modal behaviour; the redraw is a Safari workaround. |

---

## 15. Observations and open points

Things in the source that are easy to "fix" by accident when porting — port as they are unless the owner decides otherwise. (Open questions and defects are in §17.)

1. Reconnection has no backoff, limit or close-code handling; a 4403 is retried every 1.8 s indefinitely while `session.room_id` still names that table (§4.3).
2. The host's Back in a tournament lobby closes the tournament at once, with no "Sure?" (the in-page `Leave` sticker for other entrants does ask) (§13.4).
3. Opening a tournament page, or any home tab, while seated at an ordinary table closes that table's socket without leaving it (§3.6, §11.1) — at a Ranked, tournament or Quick Play table this starts the 180 s clock.
4. Match history lists every saved match on the server, not only the viewer's (§6.2); the viewer's own are on the Play tab.
5. Play with Friends table rows show no rule/House information; the join screen has no "who goes first" pill (§3.1-3.2).
6. A bracket match that has not started shows `0 wins` or `0 pts` for both places, and a single win is still `1 wins` (§13.8).
7. A finished tournament keeps being asked for every 2 s while its page is open (§13.3).
8. The PvP board does not mark a rating that is still settling; profiles and the player sheet do, with `?` (§7.4, §9.2).
9. The boards write records with en dashes (`12W–4L–1D`), stats tables with hyphens (`12W-4L-1D`), the standings without letters (`3-1-0`).
10. Copy that no longer matches behaviour but is user-visible and must be kept verbatim: record 8's `Counting started with this update.`; the queue's `Your Classic match is starting. Please wait a moment.` for what is now called Ranked.

Settled since 1.4.0: the comparison default of Advanced stats (the page is gone; every request now names its opponent, §8.1), and the bracket, which now has connecting arrows and a winner banner.

---

## 16. Changes since 1.4.0 (`2b39bc0` → `4b87c8f`)

The patch in brackets is the first one released with the change in it: the first change of patch number at or after the commit (1.6.1, a number the game carried for part of 2026-12-15 with no notes of its own, is counted as 1.7.0). The commit is the one that made the change, where known.

### Added

- Emotes in a table's waiting room: chat button on your own row, quick-emote menu, bubbles beside names (1.5.2, `3a03a3e`) — §3.7
- `Notify`: ask a friend who is not on to your table by push notification, from the invite dialog (1.5.1, `a01a306`) — §3.4
- Public table object: `quick`, `rule_draft`, `tutorial`, `tutorial_offer`, `tutorial_lesson`, `tutorial_paused` — §3.2
- After a finished game: flags earned and records changed are looked for (1.5.0, `5d84b16`; 1.5.1, `616e468`) — §4.5
- Quick Play and Rule Draft tables close after 180 s without a player's connection, with their own messages (1.5.3, `037b0b2`) — §4.2
- A table played on the device has no socket (1.6.0, `a7847e2`) — §4.2; offline errors `You're offline.` and `Can't reach Golf. Check your connection.` — §4.9
- A session the server has lost is reopened and the request repeated, unseen (1.5.3, `1d5ec47`) — §4.9
- Sign-in refused, with a reason, inside another app's browser; `Tap Sign in once more to continue with Google.` (1.5.3, `1d5ec47`) — §5.2
- Saving a unique name can make a friend of whoever invited you; toast `You and @{name} are now friends!` (1.5.2, `841b1e5`) — §5.4
- Synced settings: `autoAccept`, `tutorial`, `reduceMotion`, `puzzleIntroHidden`, `raceIntroHidden`, `draftIntroHidden`, `deck`, `puzzleAddons`; device-only: `casualAlerts`, `recordAlerts`, `inviteAlerts`, `challengeAlerts`, `dropAlerts` — §5.5
- Match history: avatars, seat colours, star and friend marks, players as buttons to their profile; `Voided` status; section title `Tournament Matches` — §6.2-6.3
- Match sheet over the home screen, with `All match history` (1.5.0) — §6.6
- Puzzles board (1.6.0, `3ff4d08`) — §7.4
- Boards: avatars and current names (1.5.1, `216ad55`); moved-since-last-look pills and the current streak (1.6.0, `7f05221`); your own row in blue (1.7.0, `a7a9344`) — §7.4
- Records `Well connected` (1.5.2, `69d5f46`) and `Daily Puzzle streak` (1.6.0, `619ddbe`); `NEW` pill; holder's avatar line; cards that open the holder's profile (1.5.0, `76cd22d`) — §7.5
- A personal best under every record: cards 5, 6, 14–19 had none (1.5.2, `52fc309`) — §7.5
- Rule activations broken down by part (1.5.0, `9e94d45`) — §8.3
- Player sheet at a table for a player tapped inside another sheet (1.5.0, `7d97e0a`) — §9
- Patch notes: an opening line (`intro`) (1.5.0, `57e7948`) — §10.1
- How to Play: `Play tutorial` / `Replay tutorial` (1.5.3, `cf7c3d3`) — §10.2
- Routes `/flags`, `/you`, `/watch`, `/aces`, `/aces/{view}`, `/player/{id}`, `/puzzle`, `/invite/{name}`; the welcome on `/` — §12.1
- Boot: limited-time mode windows, flags and records check, deck and time zone sent, offline kit kept — §12.4
- Tournaments: cards coloured by state with spectator counts, scores as stickers, MMR, one colour per player, arrows, animated changes, the round bar, mouse dragging (1.5.0, `7d97e0a`, `76cd22d`) — §13.8
- Tournament standings: seed, shared places, status icons, profiles (1.5.0, `76cd22d`); `Live` opens the match (1.5.2, `bf3dfe0`) — §13.9
- Emotes at the end of a tournament (1.5.1, `d05207b`) and in its lobby (1.5.2, `3a03a3e`); `POST /api/tournaments/{id}/emote`; `emotes` in the view — §13.11
- Tournament list items: `started_at`, `active_at`, `watchers`, `friends` — §13.2
- 90 s move clock, also in tournament matches between people (1.5.2, `69d5f46`) — §4.2, §13.10
- Page behind a pop-up holds still (1.5.0, `57e7948`) — §11.3
- A tap on a control redrawn under the finger still counts (1.7.0, `9a4c3aa`) — §11.2

### Changed

- Page titles are arched sticker letters, centred, with an optional line under them; `Open tables` → `Open Tables`; names of tables and tournaments drawn the same way (1.5.0, `7d97e0a`) — §2
- Three or more players: up to 32 at a table, from 30 (1.5.0, `8a4e759`) — §3.1
- Display names: at most 12 characters (from 32), an emoji counting as one; unique names 3–12 (from 24) (1.5.1, `8e88737`) — §2, §5.4
- Invite dialog: its list scrolls inside it under a fixed heading (1.7.0, `b116f3f`) — §3.4
- `via: "link"` no longer counts for anything; `Spreading the gospel` counts sign-ups through a player's own invite link (1.5.2, `841b1e5`) — §3.3, §7.5
- `next_round` and `rematch` are accepted whatever version they were sent for — §4.8
- Account: from a page to the You tab and two sheets (1.5.0, `7d97e0a`) — §5
- The sign-in nonce no longer expires after 600 s (1.5.3, `1d5ec47`) — §5.2
- A new account's display name starts as its unique name (1.5.2, `841b1e5`) — §5.4
- Saved settings may be 6000 characters, from 2000 (1.7.0, `ac63522`) — §5.5
- Match history: on the home screen's pager, in the order PvP, Tournaments, Solo, each with its own title (1.5.0, `5d84b16`); only the list showing is fetched, 12 at a time, more by scrolling (1.5.1, `616e468`); long tables drawn in slices (1.5.2, `3a03a3e`); your seat found by account (1.6.0, `331a4c9`) — §6
- Match table rows `Total pts` / `Game wins` → `Total` / `Wins`; points as stickers — §6.3
- Leaderboard: from a page to the Aces tab; the PvP board covers the split under way (1.5.2, `841b1e5`); the leader's card became a yellow row (1.6.0, `3ff4d08`); no win rate, no `?` — §7
- Records order is W, L, D everywhere; was W, D, L (1.5.1, `616e468`) — §7.1
- Record `AI vs. all players` → `CPU vs. all players`; `Quite the spectacle` has binoculars; two columns of their own heights — §7.5
- Stats: the table alone, on request, over every game; rule activations always shown in a card of their own; `MMR (series rating)` etc. lose their `· W–L–D` suffix and write `12W-7L-1D` (1.6.0, `331a4c9`) — §8.3
- `Golfbot (solo AI)` → `Golfbot (solo CPU)`; AI opponents are called CPU throughout tournaments (1.5.0, `7d97e0a`) — §8.1, §13
- Rules page is called How to Play (1.7.0, `79d1087`) — §10.2
- `/leaderboard`, `/stats`, `/account`, `/spectate` open home tabs — §12.1
- Presence is polled every 1.5 s also while a challenge is out (1.6.0, `619ddbe`) — §12.4
- Tournament page: progress line under the title, details centred, winner drawn between two trophies, the grand final in the winners' scroller, a round robin as columns, the whole card as the button — §13.7-13.8
- A finished tournament is still polled while the server holds it (1.5.1, `d05207b`) — §13.3
- Standings have the same columns for every format — §13.9
- A tournament table's way out is `Return`; it was `Bracket` — §13.6

### Removed

- Pages: Profile, Leaderboard, Advanced stats, Spectate (1.5.0, `7d97e0a`) — §1
- The profile form's two explanatory lines and the guest-grouping note (1.5.0); the `Previously: …` names line (1.5.1, `51fa888`) — §5.3
- `Load older matches` button; match history's filter chips (1.5.1, `616e468`) — §6
- The leader's large card with three tiles; win rates on the boards; `Ranked by …` and `All-time bests from every saved game.` under boards with rows — §7
- Advanced stats filters, patch picker, `Compare With`, ranking list, headline card, `How stats are counted`, `View rule activation`, the `Who went first has been recorded since patch 1.4.0…` footnote, `{n} games have no activation records…` — §8
- Tournament: `Matches in play` list, `Bracket` / `Rounds` headings, `Play` / `Watch` buttons, `Card pts` column — §13.7, §13.9
- Passing a Beggars guess (`data-guess="pass"`) (1.7.0, `af9c190`) — §11.2

---

## 17. Open items

Defects and questions for the owner

1. **Quirk (seen running)** — Match history: a list first reached by a **swipe**, or by any tap while reduced motion is on, stays on `Loading match history…` and is never fetched (§6.2). Almost certainly a bug since `616e468` made the lists load only when turned to. Recommended for iOS: fetch a list whenever it becomes the one showing. Does the owner want the web fixed too?
2. **Quirk (seen running)** — A profile page opened while seated (from Match history, or from a finished puzzle's best margins) is replaced by the table as soon as the next snapshot arrives, at most 20 s later, because `profile` is missing from `SIDE_PAGES` (§4.1); the address stays `/player/…`. The other side pages are not interrupted. Port as a side page unless told otherwise.
3. **Quirk** — A tournament dashboard's `Leave` sticker lies over the end of the progress line under the title at 402pt wide (§13.7).
4. **Quirk** — A double elimination of two entrants has a `Losers bracket` title with nothing under it (there is no losers' match), and `0 of 2 matches played` counts the grand final only once (§13.8).
5. **Quirk** — The name field of a tournament's join page allows 32 characters as typed where every other allows 12; the server cuts the name (`tournament.js:198`).
6. **Quirk** — A list's error replaces the matches already loaded, also when only older ones failed (`app.js:4391, 4415`).
7. **Quirk** — `Show my stats` gives no sign that it is working, and a signed-in player without a unique name gets `Choose your unique name before joining a game.` there (§8.2).
8. **Quirk** — A joining player's `Ranked by …` line shows only on an empty board: the text is built for every board but used for that one alone (`app.js:4749-4756`).

Dead code

9. **Dead** — `cardGallery` (§1, §11.1): no control leads to it any more; it can only be called by hand.
10. **Dead** — `matchAction` (`tournament.js:220-226`), `houseBadge` (`app.js:333-336`), `data-tournament-open`'s `spectate` page check beyond its fallback, and the names `stats`, `account`, `leaderboard`, `spectate` in `SIDE_PAGES`.
11. **Dead** — `GET /api/account/display-names`; the filter parameters, `players`, `leaderboard`, `patches` and `filters` of `GET /api/stats`; `via` on joining a table or tournament: still served, not used by the client.
12. **Dead** — CSS for the old pages: `.leader-tabs`, `.filter-row`, `.stat-hero` / `.stat-rate` / `.stat-tiles`, `.list-tabs`, `.bracket-match` and its parts, `.tournament-hero`, `.section-title` (`style.css:6516-6581, 6975-7118, 7144-7157`).

Unverified

13. The server's WebSocket origin check (`server.py:6017-6020`; Appendix A, A1.9 and A3.1): a handshake with no `Origin` header is accepted, and one with an `Origin` must have its host and port equal to the `Host` header, else the socket is closed with 4403. `UNVERIFIED:` which of the two an iOS WebSocket client does by default — check the handshake of a `URLSessionWebSocketTask` on a device or simulator against a local server; setting `Origin` to the server's own origin on the request makes either answer safe.
14. `UNVERIFIED:` that Google Sign-In for iOS can be given a server-supplied nonce and the web client id as audience, so that `accounts.py:15-26` accepts its token — needs a trial against a server with a Google client id.
