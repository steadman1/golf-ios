# Appendix J — Offline play

Scope: playing with no connection. What the device keeps and how it is refreshed, how the client decides the site is out of reach, the on-device game engine and its whole interface, the three kinds of table it deals, Golfbot's moves on the device, the saved game, and every offline state of every screen. Verified against `4b87c8f` (patch 1.7.0).

Sources: `offline_table.py`, `offline_bundle.py`, `web/offline.js`, `web/offline-worker.js`, `web/sw.js` (its fetch half; its push half is E), the offline branches in `web/app.js` and `web/tabs.js`, the parts of `server.py`, `bot.py`, `rule_puzzles.py` and `practice_save.py` the engine runs, and the tests (`tests/test_offline_table.py`, `frontend.test.cjs:3156-3300`). Every item cites `file:line`. Strings in backticks are verbatim.

Owned elsewhere: puzzle rules, solver and result screen (F); the table as drawn (C1) and played (C2); the snapshot schema and what each move does (A4, A5); Pass & Play's setup screens and hand-off card (D1 §14); the home screen's pager, bars and Start a Game sheet (I); Your Deck (H); web push (E §6).

Conventions used below

- **out / offline**: `offlineNow()` is true (§2.1). **ready**: `offlineReady()` is true (§1.6).
- **offline table**: a table whose id starts with `offline-` (`offline.js:24`, `offline_table.py:30`). It stays an offline table after the connection returns.
- **the site**: the Golf server. **the engine**: `offline_table.py` and what it imports, running on the device.
- **view**: the table snapshot of A4, plus `"offline": true` (`offline_table.py:125-128`).
- Findings marked *(run)* were confirmed by loading the engine the way the browser does (the server's packages blocked, as in `tests/test_offline_table.py:196-227`) and calling it.

The one idea to carry over: **an offline game is the online game.** The engine runs the server's own table, rules and bot, unchanged (`offline_table.py:5-8`), and the client talks to it through the same requests and the same answers (§3.1). Nothing at the table is a reduced version, apart from the differences listed in §4.5.

---

## 0. Constants

| Name | Value | Meaning | Source |
|---|---|---|---|
| `SCHEMA` (offline save) | `1` | version of the saved-game wrapper | `offline_table.py:28` |
| `SCHEMA` (table save) | `1` | version of the save inside it | `practice_save.py:7` |
| `TOKEN` | `"offline"` | the one player's seat token | `offline_table.py:29` |
| `PREFIX` | `"offline-"` | start of every offline table id; the rest is `token_urlsafe(6)`, 8 characters of `[A-Za-z0-9_-]` | `offline_table.py:30`, `offline_table.py:193` |
| `BOT_PAUSE` | 0.45 s | Golfbot's wait before each move | `offline_table.py:31` |
| `GUESS_PAUSE` | 0.1 s | its wait when the phase is `guess` | `offline_table.py:31` |
| `REACTION_DELAY` | 900 ms | Golfbot's move to its emote | `offline-worker.js:15` |
| `EMOTE_SECONDS` | 4 s | how long an emote lasts | `server.py:62` |
| Golfbot's search limit | 1.0 s | per decision | `bot.py:248` |
| `OFFLINE_CACHE` / `KEPT` | `golf-offline-v1` | the file cache | `offline.js:19`, `sw.js:17` |
| `SHELL` | `offline-shell` | the cache entry holding the page itself | `sw.js:18` |
| `PAGE_WAIT` | 8000 ms | how long a page load waits for the site before the kept page is shown | `sw.js:19` |
| `OFFLINE_KIT` | `golf-offline` | `localStorage`: what is kept | `offline.js:20` |
| `OFFLINE_TABLE` | `golf-offline-table` | `localStorage`: the saved game | `offline.js:21` |
| keep delay | 3000 ms | after the first page and first presence poll are done | `app.js:5784-5788` |
| parallel fetches | 3 | while keeping files | `offline.js:97` |

---

## 1. What is kept on the device

### 1.1 The pieces

| Piece | What | Where it is listed | Size *(run)* |
|---|---|---|---|
| The page's files | every file under `web/` except `.html`, `.cjs`, `.map`, `sw.js` and dotfiles | `offline_bundle.py:25-26`, `offline_bundle.py:72-74` | 166 files, 6.9 MB (132 png, 15 woff2, 10 js, 7 svg, 1 css, 1 webmanifest) |
| The game | the repository's Python that `offline_table.py` imports, directly or not, and `RULES.md` | `offline_bundle.py:21-23`, `offline_bundle.py:33-61` | 30 modules, 14,955 lines, 0.85 MB of JSON |
| Pyodide | a Python for the browser, from `https://cdn.jsdelivr.net/pyodide/v314.0.8/full/`: `pyodide.mjs`, `pyodide.asm.mjs`, `pyodide.asm.wasm`, `python_stdlib.zip`, `pyodide-lock.json` | `offline_bundle.py:19-20` | 13 MB unpacked, about 6 MB sent (`offline_bundle.py:9-10`) |
| The page itself | the last HTML the site sent, with the session, rules, match options, avatars and emote versions inside it | `sw.js:55-65`, `server.py:6083-6093` | — |
| The kit | `{version, engine, python}` | `offline.js:101` | — |
| The saved game | §5 | `offline.js:114-122` | about 12 KB at the first deal, growing with each finished game |

The 30 modules: `accounts avatars bot bot_workers claims drops flags friends game glicko match_history match_settings odds offline_bundle offline_table patches player_stats practice_save progression puzzle puzzle_race records rerate_152 rule_draft rule_help rule_puzzles scoring server splits tournament`. The list is computed by following imports (`offline_bundle.py:33-48`); most are there only because `server.py` imports them.

### 1.2 When it is fetched

`keepForOffline()` (`offline.js:78-105`) runs:

1. at every page load, 3000 ms after the first route and first presence poll finish, if `navigator.onLine` is not false and data saver is off (`app.js:5786-5788`);
2. when the connection comes back while the home screen is showing, if data saver is off (`offline.js:54-57`).

It is silent: no progress, no "ready" message, and errors are swallowed at both call sites. A call made while one is running shares it (`offline.js:79`, `offline.js:103`). It gives up, returning `false`, where there is no service worker, no cache or no `Worker` (`offline.js:80`).

### 1.3 How it is fetched

`GET /api/offline` (`server.py:3074-3076`) answers the manifest (`offline_bundle.py:87-93`):

| Field | Type | Meaning |
|---|---|---|
| `version` | 16 hex characters | sha256 of the engine address, the bundle's version and the file list: changes when anything kept does |
| `engine` | string | Pyodide's address, ending in `/` |
| `engine_files` | string[5] | file names under `engine` |
| `python` | string | `api/offline/python?v=<bundle version>` |
| `static` | string[] | `static/<path>?v=…` or `static/<path>?k=…` |

How each file is named (`offline_bundle.py:76-82`): scripts and styles directly under `web/`, by `?v=` + 16 hex characters of their content's sha256; emote pictures by `?v=` + their content hash; everything else, and `offline-worker.js`, by `?k=` + 12 hex characters of a hash of modification time and size.

`GET /api/offline/python` (`server.py:3078-3081`) answers `{"version", "entry": "offline_table", "files": {"<name>": "<text>"}}` (`offline_bundle.py:51-61`). `version` is 16 hex characters of the sha256 of the files. **The server ignores `?v=`** and always sends the current bundle. Both routes need no session and are sent `Cache-Control: no-store` like all of `/api` (`server.py:2266-2267`).

The client then (`offline.js:82-102`):

1. lists every wanted address, and queues those not already in the cache;
2. fetches the queue three at a time. The CDN's files go without credentials; any status that is not OK throws `<status> for <url>` and abandons the run;
3. only once everything is there, deletes cache entries nobody asked for (all but `offline-shell`);
4. writes the kit to `localStorage`.

Because the kit is written last and old files are deleted last, an interrupted update leaves the previous version whole and playable. The next run fetches only what is still missing.

### 1.4 How it is handed back (the service worker)

Only `GET` requests are looked at (`sw.js:73-89`):

| Request | Answer |
|---|---|
| another site | untouched, except `cdn.jsdelivr.net` under `/pyodide/`: kept first (`sw.js:78-82`) |
| a page (navigation) in scope, not `privacy`, `api/…`, `static/…` | the site's, stored as `offline-shell` when it is a 200 HTML answer. If the site fails, **or** a kept page exists and the site takes over 8000 ms, the kept page with `data-offline-shell` added to `<html>` (`sw.js:55-72`) |
| `static/…` or `api/offline/python` with `?v=` | kept first; otherwise fetched and kept; otherwise any kept version of that path (`sw.js:31-43`) |
| the same without `?v=` | the network's; what is kept, under any version, only when the fetch fails (`sw.js:45-53`) |
| anything else (all other `api/…`) | untouched: it fails with no connection |

With a connection nothing a player sees changes. The page's own calls to `/api` are never answered from the cache.

### 1.5 Versions

- Nothing is tied to the patch number at this level. A changed file has a new address, so it is fetched; an unchanged one is not fetched again.
- The page and the engine can differ for a few seconds. After a release, the first page load shows the new page while the kit still names the old engine until §1.3 finishes. If the connection drops in that window, the new page plays with the old engine: its rules, its patch number, its saved-game check (§5.4). Both are kept and work.
- If the named bundle has gone from the cache but the site answers, the worker's request is answered with the current bundle, stored under the old address (`offline-worker.js:23`, `sw.js:31-37`).

### 1.6 Whether the device is ready

`offlineReady()` = the kit is in `localStorage` and `Worker` exists (`offline.js:61-69`). It does not check that the files are still there. If they were evicted, the engine fails to start and the player gets `Offline play isn't set up on this device yet. Open Golf with a connection first.` (`offline.js:22`, `offline.js:139`, `offline.js:151-160`).

> **Porting note.** A native app ships its code and pictures, so it is always ready, including on a first launch with no connection. The *not ready* states (dimmed Solo, Puzzles and Pass & Play, the second subtitle of §6.2, the "isn't set up" error) then never appear. What must survive is the result: with no connection the app opens as usual, and all three modes play at once. The rules, bot and puzzle generator in the app must be those of the server's patch; see §5.4 for what depends on that number.

---

## 2. Knowing the site is out of reach

### 2.1 The signal

`offlineNow()` = `navigator.onLine === false` **or** `siteOut` (`offline.js:27`). `siteOut` is whether the last request made through `api()` failed to reach the site (`offline.js:25`):

| Event | Effect | Source |
|---|---|---|
| a request throws (no answer at all) | `siteReached(false)` | `app.js:514-517` |
| a request gets any answer, errors included | `siteReached(true)` | `app.js:523` |
| boot from the kept page, or with `onLine` false | `siteOut = true` | `offline.js:270-272` |

An HTTP 500 counts as reached. Requests to an offline table (§3.1) touch neither.

So there are two ways to be offline: the device says so, or the site cannot be reached although the device has a network. They behave the same but for one sentence (§2.3).

### 2.2 When it changes

`offlineChanged()` runs when `siteOut` flips (`offline.js:29-33`) and on the window's `online` and `offline` events (`offline.js:59`). It does nothing unless the home screen is showing and there is a session (`offline.js:49`). Then (`offline.js:48-58`):

1. back online on the kept page: the whole page reloads, so the real one is fetched (`offline.js:51`);
2. otherwise the tab in front and Start a Game are redrawn in place, with no transition of their own; an open Start a Game list stays open (`offline.js:52-53`, `tabs.js:2193-2201`);
3. back online: the tab's data is fetched, and the kept files are brought up to date (§1.2).

There is no toast or banner for going offline or coming back.

How soon it is noticed: the presence poll runs every 5 s, or every 1.5 s while in a queue, a tournament or a sent challenge (`app.js:5770-5777`), online or not. So the site's return is noticed within about 5 s. When the device's `online` event fires after a failed request, `siteOut` is still true, so the home screen stays offline until the next request succeeds.

### 2.3 What a request does with no connection

`api()` in order (`app.js:501-523`):

1. the address is an offline table's: the engine answers (§3.1). Online or offline.
2. `navigator.onLine === false` and the request is one the engine can deal (§2.4): dealt on the device, without asking the site.
3. the request is for the next puzzle, at an offline puzzle table: dealt on the device, online or not (`offline.js:232`).
4. otherwise the site is asked. If that throws, and the engine can deal it, it is dealt on the device after all.
5. otherwise an error marked `offline: true` is thrown (`offline.js:35-39`):
   - `You're offline.` when `navigator.onLine` is false;
   - `Can't reach Golf. Check your connection.` otherwise.

Callers that show errors in a toast show that sentence. The exception is the home tabs' own loading, which stays quiet for `offline` errors (`tabs.js:854-857`).

### 2.4 The requests that can be dealt on the device

| Request | Condition | Engine call | Source |
|---|---|---|---|
| `POST /api/solo` | `body.practice` is true (Play Solo) | `resume` the saved solo game, else `start` | `offline.js:212`, `offline.js:221` |
| `POST /api/pass-play` | — | `pass_play(body)` | `offline.js:221` |
| `POST /api/rule-puzzle` | — | `puzzle({username, avatar, deck, addons})` | `offline.js:221` |

Nothing else: not a solo match with rules of its own, the Tutorial, a table for friends, or the Daily Puzzle (`frontend.test.cjs:3212-3215`).

If the kit is there but the engine is not running, a toast says `Setting up the table on this device…` as dealing begins (`offline.js:224-225`). It is shown once per engine start, which means again after every table left (§3.2).

> **Porting note.** If the app's engine starts instantly, that toast has nothing to say; whether to keep it is the owner's call (§11).

---

## 3. The engine and its interface

### 3.1 The client's side: the same requests

A request whose address matches `/api/lobbies/(offline-…)/(state|action|preview|emote|leave)` is answered by the engine (`offline.js:241-262`):

| Address ends in | Engine call | Body used |
|---|---|---|
| `/state` | `state()` | — |
| `/action` | `act(body)` | the whole move |
| `/preview` | `preview(body)` | the whole move |
| `/emote` | `emote(body.emote)` | the emote's id |
| `/leave` | none: §3.2 | — |

Any other address under an offline table's id (`/void-offer`, and `/api/debug/practice/<id>`) is not matched and goes to the site.

Before answering, the client makes sure the engine is seated at that table (`offline.js:246-251`): if it is not, and the saved game has that id, it sits back down (§5.3). Otherwise it throws a 404 with `That table is not being played any more.`

There is no socket. `connectRoom` returns at once for an offline table (`app.js:3517-3518`), so there are no pings, no "Reconnecting to the table…" and no presence. The engine pushes instead (§4.2): a pushed view is accepted only if the table screen is in front at that table (`offline.js:234-236`), and is saved either way (`offline.js:144`).

### 3.2 Its life

- Started by the first call that needs it, in a module worker (`offline.js:137-155`): `load` with `{engine, python}`, which loads Pyodide and the bundle together, writes the files to `/golf` and imports `offline_table` (`offline-worker.js:17-34`). Calls made meanwhile wait for it.
- A failed start ends the worker and throws `Offline play isn't set up on this device yet. Open Golf with a connection first.`; the next call tries again (`offline.js:151-160`).
- **Leaving a table ends it** (`offline.js:252-257`): the saved game is forgotten, the worker is terminated, and calls still out are refused with `That table is not being played any more.` The answer is `{ok: true}`.
- What lived only in the engine goes with it: the puzzle scores and the order of the rules (§4.4).
- Going to the home screen without leaving does not end it.
- One table at a time. Dealing a new one replaces the old (`offline_table.py:104`).

### 3.3 Messages

In: `{id, call, args: []}`. Out: `{id, result}`, or `{id, error: "<text>"}` when something broke, or `{push: view}` (`offline-worker.js:67-84`). Calls are answered in order, and none is answered while Golfbot is thinking.

Every result that is a table (it has an `id`) also carries `kept`, the saved game as text (`offline-worker.js:36`). The client stores it and removes the field before anyone sees the view (`offline.js:114-122`).

### 3.4 Every call

All arguments and answers are JSON text inside the engine. `who` is `{username, avatar, deck}`: the session's name or `"Player"`, its avatar or `""`, and the card designs chosen on this device (`offline.js:170`).

| Call | Arguments | Answer | Source |
|---|---|---|---|
| `load` | `{engine, python}` | `true` | `offline-worker.js:70-73` |
| `start` | `who` | view of a new solo game | `offline_table.py:249-262` |
| `pass_play` | `{names, avatars, house_rules, rules, first}` | view of a new Pass & Play game | `offline_table.py:178-207` |
| `puzzle` | `who` + `addons: string[]` | view of the next puzzle: at the same table if a rule puzzle is already there, else at a new one | `offline_table.py:210-246` |
| `resume` | saved text, `who` | view, or `null` if it cannot be resumed (§5.4) | `offline_table.py:274-306` |
| `state` | — | view | `offline_table.py:309-310` |
| `act` | a move: `{action, version, …}` (A5) | view after it | `offline_table.py:313-323` |
| `preview` | a move | `{version, effect_totals, effects, modifier_counts, face_values}` | `offline_table.py:326-332`, `server.py:2196-2197` |
| `emote` | emote id | view | `offline_table.py:335-344` |
| `leave` | — | `{"ok": true}`. **Dead**: the client ends the worker instead (§3.2) | `offline_table.py:347-351` |

Used inside the worker only:

| Call | Answer | Source |
|---|---|---|
| `saved()` | the saved game as text; `""` with no table, or at a puzzle | `offline_table.py:265-271` |
| `bot_wait()` | seconds until Golfbot's next move: 0.1 in the `guess` phase, else 0.45; `null` when it is not Golfbot's move, at a Pass & Play table, during the opening flips, or when no game is in play | `offline_table.py:354-360` |
| `bot_move()` | view + `reaction` (an emote id or `null`); `null` when there is no move to make | `offline_table.py:363-389` |
| `bot_react(id)` | view with Golfbot's emote; `null` unless the status is `playing`, `round_over` or `finished` | `offline_table.py:392-401` |

### 3.5 Errors

A refused call answers `{"error", "status"}` (`offline_table.py:108-122`). The client turns it into the same thrown error as a server refusal, with `status` (`offline.js:162-166`), so C2's handling applies unchanged: a 409 refetches the table and may try again (`app.js:3870-3881`).

| Status | Text | When | Source |
|---|---|---|---|
| 404 | `That table is not being played any more.` | no table, or another table's id | `offline_table.py:125-127`, `offline_table.py:316-317`, `offline_table.py:329-330`, `offline.js:248-250` |
| 409 | `Emotes are available in the lobby and at the game table.` | `emote` with no game | `offline_table.py:338-339` |
| 422 | `Pass & Play is for 2 to 8 players.` | fewer than 2 or more than 8 names | `offline_table.py:185-186` |
| 422 | `Choose who goes first.` | 2 players, not House rules, unknown `first` | `offline_table.py:191-192` |
| 422 | `Choose one of the available avatars.` | an unknown avatar, a locked one or `null` | `avatars.py:52-57` |
| 422 | `Please enter a name without control characters.` | an empty name, or one with a control character | `server.py:1294-1298` |
| 422 | `Unknown rule selection.` | an unknown rule key | `server.py:1333-1334` |
| 503 | `Could not make a puzzle just now. Try again.` | five rules in a row gave no puzzle | `offline_table.py:228-229` |
| 409 | `The table changed. Please try your action again.` | a move with a stale `version` (not asked of `next_round` or `rematch`) | `server.py:1968-1969` |
| 403 | `It is not your decision.` | a move out of turn | `server.py:2064-2065`, `server.py:2184-2185` |
| 403 | `Score previews are off at this table.` | `preview` at a puzzle | `server.py:2176-2178` |
| 409 | `The table changed.` | `preview` with a stale version | `server.py:2180-2181` |
| 422 | the rules' own sentence | a move the rules refuse | `offline_table.py:112-113` (sentences: A5) |
| 422 | `That move cannot be made.` | the same, with no sentence | `offline_table.py:113` |
| — | `The game is not loaded.` | a call the worker does not know, or before it has loaded | `offline-worker.js:75` |
| — | `The game could not be loaded.` | the bundle's request got an error answer; the player sees the "isn't set up" sentence instead | `offline-worker.js:24`, `offline.js:158-160` |

Any other failure inside the engine reaches the player as the error's raw text (**Quirk**, §11).

The server checks every field of a move and refuses unknown ones (`server.py:296-307`); the engine's stand-in does not (`offline_table.py:44-55`). A well-behaved client never notices.

---

## 4. The three tables

### 4.1 What is dealt

| | Play Solo | Pass & Play | Rule puzzle |
|---|---|---|---|
| Table name | `Solo table` | `Pass & play` | `Puzzles` |
| Players | you, `Golfbot` | 2–8, as entered | you, `PuzzleBot` |
| Rules | House rules | House rules, or the rules chosen | the puzzle's one rule |
| Who goes first | at random | at random with House rules or 3+ players (who also sit in a shuffled order); otherwise as chosen | you |
| Length | open-ended | open-ended | one move; then the next puzzle |
| `solo` / `practice` / `local` | true / true / false | false / false / true | true / false / false |
| `house_rules`, `house_version` | true, `"14"` | as chosen, `"14"` or `null` | false, `null` |
| `score_preview` / `show_odds` | true / true | true / true | false / false |
| `player_ids` | `["offline:player", "bot:golfbot"]` | `["local:0", "local:1", …]` | `[null, "bot:puzzlebot"]` |
| Golfbot moves | yes | no | PuzzleBot never moves |
| Saved | yes | yes | no |
| Source | `offline_table.py:249-262`, `offline_table.py:135-142` | `offline_table.py:178-207` | `offline_table.py:234-245` |

All of them: `best_of` is `null`, `streak` is `null`, `watchers` is 0, every seat is `connected`, and `move_seconds`, `clock`, `void_offer`, `resume_notice`, `tournament` and `draft` are `null` *(run)*. There is no move clock because none of these tables is timed online either (`server.py:594-601`).

Names. Solo and puzzles use the session's name as it is, or `Player` when empty. Pass & Play names are trimmed and cut to 12 characters (`server.py:1321-1324`). Avatars: an empty one becomes `club` (`avatars.py:42`); Pass & Play players without one get the first selectable avatars nobody has chosen (`offline_table.py:199-201`). The client always sends one for each player (`app.js:3220-3226`, D1 §14).

Solo and Pass & Play go on with `next_round` from the results, dealing again at the same table. Solo still lets you change rules until your first flip (`server.py:2043-2062`); once changed, later games keep those rules and the table stops being a House rules table.

### 4.2 Golfbot

After every call but `preview` and `leave`, and after each of its own moves, the worker asks `bot_wait()`. If it is Golfbot's turn it moves once after that pause, pushes the view, and asks again (`offline-worker.js:38-55`, `offline-worker.js:79-80`). A new call restarts the pause. `bot_wait` is asked on resume too, so a table left on Golfbot's turn carries on.

How it chooses (`offline_table.py:371-383`) is the server's bot:

- with one legal action, that one, at once (`bot.py:243-247`);
- otherwise a search of two turns ahead, at most six decisions, from the cards anyone can see: 8 samples, 3200 transitions, beam 3, root beam 8, stopping after 1.0 s (`bot.py:142-155`, `bot.py:236-248`);
- if the search fails or returns something illegal, the first legal action in the order discard, end, arrange, guess, flip, draw, swap, trade, bonus, ability (`bot.py:251-258`).

It is seen only once decided, so on screen each move comes after the pause plus up to about 1 s of thinking. Online the thinking is done elsewhere; offline it holds up other calls for that long, so an emote sent meanwhile is confirmed late (it shows at once all the same: `app.js:246-261`).

### 4.3 Golfbot's emotes

After **its own** move only, Golfbot may answer an upset (`server.py:1371-1393`). Let the margin be your showing score minus its own. It reacts when one move swings the margin by 8 or more, or by 5 or more while changing who is ahead (`server.py:65-66`), at most once in 60 s, and then 40% of the time (`server.py:67-68`):

| Swing | Emote |
|---|---|
| toward Golfbot | `laughing` |
| away from it, and the lead changed | `shocked` |
| away from it, and the lead did not | `nervous` |

The emote comes 900 ms after the move and lasts 4 s (`offline-worker.js:47-51`, `offline_table.py:392-401`). The bubble is C1 §9.

**Quirk: offline it never answers *your* moves.** Online, your move can earn a reaction too (`server.py:5012-5016`). Offline the server's code still works it out (`server.py:2120`) and starts the 60 s wait, but nobody reads it, so it is lost and also silences the next minute. In effect `shocked` and `nervous` become much rarer offline than online.

### 4.4 Puzzles (the rules are F)

What offline play does differently:

- **Which rule**: a shuffled bag of the rules allowed (every House rule, and the add-ons chosen; `rule_puzzles.py:52-54`), each once before any comes round again. A rule no longer allowed is passed over; when nothing allowed is left the bag is filled afresh. A rule that gives no puzzle is used up, and another tried, five at most (`offline_table.py:215-229`). Online the server picks for your level and avoids repeating the last rule.
- **No difficulty.** The puzzle has no `difficulty` or `paid` field (`rule_puzzles.py:1007-1014`) and the result's is `null`, so no difficulty name or pill shows (`board.js:2052-2054`).
- **No points.** The result has no `progress` (`offline_table.py:319-321`), so it shows the `Correct` / `Almost` / `Incorrect` tile instead of `Earned`, and no level bar (`board.js:2802-2807`, `board.js:2838-2843`).
- **The two scores** (`Best move`, `Top 3 move`) count only the puzzles played since the engine started (`offline_table.py:145-165`), not your real history. `week` is the same as `all`. Leaving the table ends the engine (§3.2), so they start again from nothing at the next table.
- **Made on the spot.** Online, puzzles are made ahead. Here each is made when asked for (`offline_table.py:225`): usually well under a second, at worst about 5 s, in plain Python on a Mac *(run: 6 seeds for each of the 15 rules)*. UNVERIFIED: the time in a browser on a phone; measure `rule_puzzles.generate` in the worker. Nothing on screen says it is working.
- The next puzzle, or `Skip to another puzzle`, is dealt at the same table: same id, `count` and `round` one higher, `version` one higher. It is dealt on the device even when the connection is back (`offline.js:232`), until that table is left.
- At a puzzle table **on the site**, if the connection goes, `Next puzzle` deals an offline table in its place (`tabs.js:1775-1785`).

### 4.5 Offline against online, at the table

| | Online | Offline |
|---|---|---|
| Streak flame at a solo table | shown (C1 §7) | hidden: `streak` is `null` (`board.js:1687-1693`) |
| Streak, XP, MMR, flags, records, match history, puzzle level | kept | none, and never sent later (`offline_table.py:10-14`) |
| Emote locked behind a flag | refused by the server | not checked (`offline_table.py:335-344`); the emote bar still offers only what is unlocked (D1 §3) |
| Unknown designs on your cards | checked against your flags | taken as given (`offline_table.py:141`) |
| Spectators | yes | none |
| Golfbot answers your moves | yes | no (§4.3) |
| A guest leaving a solo game | asked to sign in to keep the streak | just leaves (§5.5) |
| A player's sheet (tap a name) | profile and stats | the table's tally, then the error sentence of §2.3 (`app.js:3780-3783`) |
| `Copy invite link` in the table menu | at tables with people | still shown at Pass & Play, and useless (`app.js:2741`; the same online) |
| Debug tools (debug builds) | work | the request goes to the site, and fails (`app.js:2635-2637`) |

The same on both: card designs on your own cards (drawn from the device's choice, `board.js:467-473`), previews before Confirm, the rules sheet, results and graphs, the hand-off card, haptics and controllers. An emote sent at Pass & Play belongs to the first seat whoever is up, online and offline (`offline_table.py:341`, `server.py:5085`).

After a finished game the client still asks for flags and records, 700 ms and 900 ms later (`app.js:3571-3576`). With no connection both fail silently.

---

## 5. The saved game

One game is saved on the device, solo or Pass & Play, under `golf-offline-table`. It belongs to the device, not to the account.

### 5.1 When it is written

With every view the engine answers or pushes (§3.3): the deal, each of your moves, each Golfbot move and emote, your emotes, `state`, `resume`. So it is never more than one move behind. A failure to store it is ignored (`offline.js:116-118`).

It is written at the results too; a game saved there opens on its results.

A puzzle saves `""`, which is not written: an earlier saved game is left as it was while you play puzzles (but see §5.5).

### 5.2 What it holds

The wrapper (`offline_table.py:265-271`):

| Field | Type | Meaning |
|---|---|---|
| `schema` | 1 | must match (§5.4) |
| `patch` | string | the engine's patch, `"1.7.0"`; must match |
| `at` | seconds | when it was saved. Never read |
| `kind` | `"solo"` or `"passplay"` | which table it is |
| `timeline` | list | the score graph of the game in play |
| `save` | object | below |

`save` is the same format the server keeps a signed-in player's solo game in (`practice_save.py:62-65`): `{schema: 1, patch, room, rules, game}`.

- `room` (`practice_save.py:56-59`): `id name best_of first names status ready wins history version round_recorded last_winner champion match_id started_at participants house_rules house_version series_mode game_type patch series_complete avatars`.
- `rules`: every rule key, on or off.
- `game`: the whole game, hidden cards, draw pile and random state included. Values JSON has no word for are tagged: `$card [rank, suit, deck]`, `$slot [card, visible]`, `$rules`, `$rng`, `$tuple`, `$set`, `$frozenset` (`practice_save.py:10-53`).

Not saved, so fresh after a resume: emotes showing, whose hand was on screen, score previews and chances settings (back to on), and Golfbot's 60 s wait.

> **Porting note.** A native app need not read the web's saves: they live in different storage. What must match is which state survives a quit, and that the hidden cards and the draw order do (a resumed game is the same game, not a reshuffle).

### 5.3 When it is picked up

| Way in | Condition | What happens |
|---|---|---|
| Play Solo with no connection | the saved game is `solo` (or has no `kind`) | resumed; if it cannot be, a new game is dealt (`offline.js:212`) |
| `Resume your table` | the app started offline and ready: the session's table is set to the saved id (`offline.js:270-274`) | resumed |
| opening the table's own address, `/lobby/offline-…` | the saved id, or the seated one, matches; online too | resumed. Otherwise the home screen, with no message (`app.js:5679-5682`) |
| any request for that table after a reload | the saved id matches | resumed first, then answered (`offline.js:246-251`) |

On resuming (`offline_table.py:274-306`): your name, avatar and designs are today's, not those saved (solo only; Pass & Play keeps everyone's); a `closed` or `paused` table goes back to `round_over` or `playing`; `version` goes up by one; the turn in progress is left out of the timing. Golfbot moves if it was its turn. At Pass & Play the hand-off card comes up for whoever is up, as at a first deal (`app.js:3247-3250`).

Started **online**, the app does not offer the saved offline game anywhere: the session's table is the site's. The game stays on the device, and Play Solo picks it up the next time there is no connection.

When the connection returns while you are at an offline table, nothing changes: you play on, and the table is still offline.

### 5.4 After an update

`resume` answers `null` when the wrapper's schema, the save's schema **or the patch number** differs from the engine's, or the save cannot be read (`offline_table.py:280-283`, `offline_table.py:294-295`). The client then deletes it (`offline.js:198`). Any change of patch therefore ends the saved game, without a word:

- Play Solo: a new game is dealt. (Online the server says `Your saved game was reset for this update. Your solo streak is preserved.`, `server.py:4771-4774`. Offline there is no such message.)
- `Resume your table`, or the address: a toast, `That table is not being played any more.`

**Quirk: after that, Play Puzzles and Pass & Play are stuck until a restart.** The app still believes you are at the old table, so both first try to leave it, are told 404, and stop with the same toast (`app.js:3400-3404`, `tabs.js:1778`, `app.js:3218`). Play Solo is not affected, and clears it.

### 5.5 When it is lost

| What you do | Saved game |
|---|---|
| leave the table (menu, or the results' Quit) | deleted at once, no question asked (`app.js:3408`, `offline.js:252-255`) |
| go home without leaving | kept |
| start a new Pass & Play game | the table you are at is left first, then the new one is saved over it |
| Play Solo while a Pass & Play game is saved | overwritten by the new solo game, no question (`offline.js:212`) |
| Play Puzzles after starting the app offline | deleted: the saved table is left first (`tabs.js:1778`, `offline.js:273`) |
| Play Puzzles after going offline mid-session | kept while you play, **deleted when you leave the puzzle** (`offline.js:187-192`, `offline.js:254`) |
| `Play tutorial` on How to Play, with the saved table as the app's table | deleted: the table is left before the site is asked, and then the Tutorial fails (`tabs.js:1767-1768`) |
| an update | deleted when next opened (§5.4) |

**Quirk**: the two puzzle rows and the Tutorial row look accidental. Online, a signed-in player's solo game is safe whatever else they play.

---

## 6. Every screen with no connection

### 6.1 Opening the app

| Situation | Result | Source |
|---|---|---|
| opened before, files kept | opens as ever, from the kept page. Session, name, account, rules and avatars are those of the last page the site sent | `sw.js:66-71`, `app.js:5724-5732` |
| the site takes over 8 s | the kept page, treated as offline | `sw.js:59-61`, `offline.js:271-272` |
| never opened before | nothing of Golf's: the browser's own error page | `sw.js:67` |
| opened, but the page's built-in data is missing | `You're offline.` (or `Can't reach Golf. Check your connection.`) over `Refresh to reconnect to your server.`, alone on the page | `app.js:5789-5792` |

At an offline start (`offline.js:270-275`): the session's table becomes the saved offline game if the device is ready, or none; the queue is set to off. A signed-in player still appears signed in. The welcome for newcomers is not shown while offline, since the Tutorial needs the site (`tabs.js:1700-1704`); it is not marked as seen, so it can come later.

An address that needs the site (`/lobby/<id>` of a real table, a tournament, an invite link) fails: the home screen, with the error in a toast (`app.js:5778-5783`).

### 6.2 Home: the Play tab

Offline, the whole tab is one title and one line (`tabs.js:1477-1479`, `offline.js:43-46`):

- title, the arched sticker heading every tab has (`tabTitle`, B and I): `You're Offline`
- line under it, ready: `Play Puzzles, Solo or Pass & Play matches!`
- line under it, not ready: `Open Golf with a connection once, and it can be played offline.`

Markup: `<div class="tab-body play-body offline-home">`. `offline-home` has no style rule of its own. Nothing else of the tab is drawn: no patch or notifications chip, Daily Puzzle, Tutorial button, Friends, Match History or credits. The logo, Settings gear, tab bar and Start a Game stay.

### 6.3 Home: Start a Game

The list, in order (`tabs.js:2155-2182`):

| Button | Offline | Pressed offline |
|---|---|---|
| `Resume your table` / `Pick up where you left off` | shown when the app has a table; never dimmed | an offline table: resumed. A table on the site: toast, the error of §2.3 |
| `Pass & Play` (replaces `Play with Friends` / `or Pass & Play`) | blue `c-p1`, `person.2.fill` both sides, no second line, no badge; full strength when ready | straight to Pass & Play's first screen |
| `Play Ranked` | dimmed | toast, the error of §2.3 |
| `Quick Play` | dimmed | toast |
| `Play Solo` | full strength when ready | dealt on the device, or the saved game |
| `Play Puzzles` | full strength when ready | dealt on the device |
| `Rule Draft` (while its window lasts) | dimmed | its intro sheet if due or not out yet (G), otherwise toast |
| `Puzzle Rush` (while its window lasts) | dimmed | the same |
| `Debug Table` (debug builds) | dimmed | toast |

Dimmed is the class `offline`: every child at `opacity: 0.5` except the limited-time pill, the count badge and the hidden haptic switch, so the button's own color stays at full strength (`style.css:11571-11574`). It is not disabled: it presses and answers as usual. When not ready, Pass & Play, Play Solo and Play Puzzles are dimmed too. Pressed, Solo and Puzzles toast `Offline play isn't set up on this device yet. Open Golf with a connection first.`; Pass & Play says so only after its setup, on `Start`.

The second lines and queue counts of dimmed buttons are those last known; they are not cleared. A queue you were in when the connection went is still shown as joined, and its pill stays, because a failed presence poll changes nothing (`app.js:1570-1573`).

**Quirk: going offline mid-session with a table on the site.** The app still holds that table. Play Puzzles, and Pass & Play on `Start`, first try to leave it, cannot reach the site, and stop with a toast (`app.js:3400-3404`). Play Solo does not try, and works. Restarting the app offline clears it (§6.1).

**Quirk**: pressing `Resume your table` for a table on the site marks the table screen as showing before it fails (`app.js:4991-4995`), so the home screen no longer redraws itself when the connection returns (`offline.js:49`) until a tab is pressed.

### 6.4 The other home tabs

| Tab | Offline, nothing loaded yet | Offline, loaded earlier |
|---|---|---|
| Aces | its strip and heading, then `You're offline.` where `Loading…` would be (`tabs.js:2616`) | the boards last fetched |
| Watch | `PvP Games` / `Watch golfers battle it out live!`, then `Finding games…`, for as long as it lasts (`tabs.js:2245-2246`): the offline line was not added here (**Quirk**) | the games last fetched, going stale |
| You | name, avatar, emote bar and Your Deck work. `Personal Records` stays at `Loading your records…` (`tabs.js:3109`). `Show my stats` gives the error of §2.3 in place of the table (`tabs.js:3142-3149`, `tabs.js:3138`) | records last fetched |
| Flags | the flags last known, kept on the device (`tabs.js:3222-3230`, `ui.js:393-395`) | the same |

Watch goes on asking every 5 s while in front, and the Play tab for friends every 20 s (`tabs.js:877-889`); failures are silent.

### 6.5 Other screens

| Screen | Offline | Source |
|---|---|---|
| Pass & Play setup | works. Its first screen's Back leads home instead of to Play with Friends | `app.js:3187` |
| Notifications, History | `You're offline.` where `Loading…` would be; the list if it was loaded before | `app.js:2098-2099` |
| Notifications, switches | turning one on or off fails: toast, and the main switch goes off | `app.js:2132-2140` |
| Match history | under the list's title, the error of §2.3 and `Try again` | `app.js:4391`, `app.js:4413-4415` |
| Patch notes page | the error of §2.3 as the page's one line | `app.js:4947-4953` |
| Another player's page | the same | `tabs.js:3679-3680` |
| How to Play, Settings, themes | work: their data came with the page | `app.js:4958-4971` |
| `Play tutorial` / `Replay tutorial` | toast, the error of §2.3 | `tabs.js:1762-1769` |
| Privacy | not kept: the browser's own error page | `sw.js:85`, `offline_bundle.py:25` |
| Name or avatar, signed in | changed on the device; the save to the account fails with a toast | `app.js:5472-5479` |
| Preferences, signed in | changed on the device; the save to the account fails silently and is not retried until the next change | `app.js:4709-4720` |
| A new patch's pop-up | not shown; tried again the next time the home screen opens | `app.js:1649-1658` |

Rule for everything not listed: what needs the site fails with the sentence of §2.3, in a toast (`app.js:5441-5443`).

The word `Offline` elsewhere is about people, not this device: a friend who is not on Golf (`tabs.js:2024`, H), a player whose connection dropped at a table (`board.js:1845-1846`, C1 §5).

### 6.6 At a table when the connection goes

- At an offline table: nothing.
- At a table on the site: it is **not** carried over to the device. The socket closes, `Reconnecting to the table…` shows, and it tries again every 1.8 s (`app.js:3538-3547`, D2 §4). A move fails with the sentence of §2.3.

### 6.7 What the privacy page says

Under the heading `Playing offline` (`privacy.html:51-61`): `So that solo games, puzzles and Pass & Play can be played with no connection, your browser keeps a copy of the game's files on your device, and the game you are playing offline. An offline game stays on your device: nothing about it is sent to the server. One of those files, the software that runs the game in your browser (Pyodide), is downloaded from the jsDelivr content delivery network, which receives that request as any website does. Clearing this site's data in your browser removes everything kept.`

A native app with a built-in engine makes the CDN sentence untrue; the owner must reword it.

---

## 7. Edge cases

| Case | What happens |
|---|---|
| Data saver on (`navigator.connection.saveData`) | nothing is ever fetched for offline play (`app.js:5787`, `offline.js:56`), so the device never becomes ready. The line `Open Golf with a connection once…` is then not true (**Quirk**) |
| Connection lost while the files are being fetched | nothing is ready yet (first time), or the previous version stays in use. Continues at the next load |
| Network present, site down or unreachable | as offline, with `Can't reach Golf. Check your connection.` Solo, Pass & Play and puzzles are dealt on the device after the request fails (§2.3) |
| Site up but pages take over 8 s and its API answers | the kept page opens, the first successful request reloads it, and the wait starts over: it can loop (**Quirk**) |
| A request that reached the site but whose answer was lost | counts as unreachable: a solo game may exist on the site and another be dealt on the device |
| Back online at an offline table | the table goes on, on the device. Play Solo from the home screen then opens the **site's** solo game; the offline one stays saved |
| Back online, the app's table still an offline one | `Resume your table` still works. Joining a queue from the button is allowed; "Join Ranked on open" is not acted on while the app has a table (`app.js:1283-1284`) |
| App closed during Golfbot's turn | saved before that move; on resuming, Golfbot moves after 0.45 s |
| App closed at a puzzle | the puzzle is gone; its address leads home |
| Storage full or blocked | the game plays, unsaved |
| Reduced motion | no difference: nothing here moves on its own |
| Signed out, or signing in or out | no difference: the saved game belongs to the device |
| `Resume your table` while the engine starts | nothing on screen says so; the "Setting up…" toast is only for dealing |
| Several tabs open | each has its own engine, all write the one saved game: the last to write wins |

---

## 8. Tests as a parity checklist

| Test | What it fixes |
|---|---|
| `test_offline_table.py:79` | a solo game dealt, played to its end and dealt again |
| `test_offline_table.py:94` | refusals: 404, 409 stale, 403 or 422 early; Golfbot still during the opening flips |
| `test_offline_table.py:106` | saved mid-game and resumed identical, with today's name; another patch or an unreadable save is refused |
| `test_offline_table.py:131` | emotes do not change `version`; both players' emotes; previews; leaving |
| `test_offline_table.py:149` | Pass & Play: 3 players, distinct avatars, every seat plays, saved and resumed; 2 players' choice of first; 1 and 9 names refused |
| `test_offline_table.py:176` | puzzles: one rule, not saved, scores counted, no `progress`, the next at the same table about another rule |
| `test_offline_table.py:196` | the engine loads with none of the server's packages |
| `test_offline_table.py:236`, `test_offline_table.py:248` | the bundle and the manifest |
| `frontend.test.cjs:3157-3254` | the offline signal and its sentences, the home tab, the dimmed list, what is dealt where, the table's requests, leaving, the offline start |
| `frontend.test.cjs:3255-3300` | the service worker's answers |

---

## 9. Porting notes

Stated as results, not as a design.

1. **Same game.** Given the same cards and choices, the device and the server must reach the same scores, phases, refusals and sentences. The web gets this by running the server's code; a separate implementation has to prove it. The server's Python can be asked for expected results by test, as the engine is in `tests/test_offline_table.py`.
2. **Same shapes.** The table screens draw one kind of state. An offline table must supply every field of A4, `null` where §4.1 says so.
3. **Golfbot's strength** depends on work done within 1.0 s, with a ceiling of 3200 transitions. Faster code must keep the ceiling, or Golfbot plays differently from the web. The pauses (0.45 s, 0.1 s, 900 ms) are fixed and separate from thinking time.
4. **The patch number gates the saved game.** Decide what it means for an app whose updates are not the server's (§11).
5. **`navigator.onLine` is not enough**: the second signal, the last request's failure, is what catches a network with no way through.
6. **Keep polling while offline.** The return of the site is noticed by the presence poll, not by the system alone.
7. **Dimmed is not disabled.** The buttons that need the site still answer, with a sentence.
8. The service worker, cache, kit, worker messages and Pyodide have no counterpart to build; §1 is there to say what must be available with no connection.

---

## 10. Changes since 1.4.0 (`2b39bc0` → `4b87c8f`)

None of this existed at 1.4.0. Offline play was committed while the patch number still read 1.5.4, and first went out under a new number with 1.6.0. **No patch note mentions it.**

### Added

Commit `a7847e2` (patch number 1.5.4) unless another is named.

- Play Solo, Play Puzzles and Pass & Play with no connection (§2.4, §4.1)
- The files, game code and Pyodide kept on the device, refreshed by version (§1)
- `GET /api/offline` and `GET /api/offline/python` (§1.3)
- The service worker answers page, file and engine requests when the site cannot be reached; before, it only handled push (§1.4)
- `offlineNow`: the device's word, or the last request's failure (§2.1)
- `You're offline.` and `Can't reach Golf. Check your connection.` in place of the browser's own error text (§2.3)
- The engine, its calls and its refusals (§3)
- No socket at an offline table: Golfbot's moves are pushed by the engine (§3.1, §4.2)
- The game saved on the device and resumed, and dropped on another patch (§5)
- `You're Offline` in place of the Play tab, with its two lines (§6.2)
- Start a Game offline: `Pass & Play` in place of `Play with Friends`, and the modes that need the site dimmed (§6.3)
- Home redrawn when the connection comes or goes; the kept page reloads itself once the site is back (§2.2)
- `You're offline.` in place of `Loading…` on Aces (§6.4)
- The next puzzle at an offline puzzle table is dealt on the device even when online (§4.4)
- The toast `Setting up the table on this device…` (§2.4)
- `Playing offline` on the privacy page (§6.7)
- The address of an offline table opens it, or leads home (§5.3)
- The welcome for newcomers, itself new, is held back while offline: `5d2d1a9`, 1.5.4 (§6.1)
- Offline puzzles follow the add-on rules chosen, and the six new puzzle rules: `1fb799c`, 1.7.0 (§4.4)
- `You're offline.` in the new Notifications history: `57d3aaa`, 1.7.0 (§6.5)

### Changed

- Home tabs no longer toast when they fail to load for want of a connection: `a7847e2` (§2.3)
- Pass & Play's Back leads home when offline: `a7847e2` (§6.5)
- A guest leaving an offline solo game is not asked to sign in: `a7847e2` (§5.5)
- Opening another table clears a Pass & Play hand-off card left up: `a7847e2` (`app.js:3580-3585`; D1 §14)
- Offline puzzles drawn from a bag of the allowed rules, not of all rules: `1fb799c`, 1.7.0 (§4.4)
- With difficulties and levels online, offline puzzles have neither: `9a4c3aa`, 1.7.0 (§4.4)

### Removed

- Nothing.

---

## 11. Open items

**UNVERIFIED**

- UNVERIFIED: how long the engine takes to start, and a puzzle to be made, in a browser on a phone. Measure both in `offline-worker.js` on a device.
- UNVERIFIED: how strong Golfbot is under Pyodide, where fewer positions fit in 1.0 s than on the server. Count transitions used per decision in both.

**Quirks** (they look accidental; port or fix is the owner's decision)

- Golfbot never reacts to your moves offline, and a lost reaction silences it for 60 s (§4.3).
- Playing a puzzle, or pressing `Play tutorial` offline, can delete the saved solo or Pass & Play game (§5.5).
- Play Solo silently overwrites a saved Pass & Play game (§5.5).
- After an update drops the saved game, Play Puzzles and Pass & Play fail until a restart (§5.4).
- With a table on the site when the connection goes, Play Puzzles and Pass & Play fail though they could be dealt (§6.3).
- A failed `Resume your table` stops the home screen noticing the connection's return (§6.3).
- Watch says `Finding games…`, and Personal Records `Loading your records…`, for as long as you are offline (§6.4).
- The puzzle scores restart each time a table is left; the comment in the code says they last while the page is open (§4.4, `offline_table.py:145-148`).
- Data saver: the Play tab promises something that will not happen (§7).
- A slow site can make the kept page reload in a loop (§7).
- An unexpected failure in the engine is shown to the player as raw Python error text (`offline_table.py:114`, `offline-worker.js:81-83`).

**Dead code**

- **Dead**: the engine's `leave()` and the worker's `leave` call (§3.4).
- **Dead**: `You're offline. Today's puzzle needs a connection.` (`tabs.js:1570`), and the offline lines in the Friends and Match History boxes (`tabs.js:1994`, `tabs.js:2072`). They are drawn only by the Play tab, which is replaced whole when offline.
- **Dead**: `version` in the kit and `at` in the saved game are written and never read.

**For the owner**

1. Should an app update end a saved offline game whenever the patch number changes, or only when the rules did? App updates can arrive overnight, mid-game.
2. Must an app that is behind the server's patch still offer offline play with its own, older rules? The web always fetches the current ones.
3. Should puzzles played offline ever count toward the level? Today they never do.
4. Is the toast `Setting up the table on this device…` wanted where there is nothing to set up?
5. The privacy page's wording about Pyodide and jsDelivr for an app that uses neither.
6. Should offline play be announced? No patch note has.
