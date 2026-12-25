# Appendix A — Server contract

Everything a native client must know to speak to the GolfBot server. **Verified against commit `4b87c8f` (patch `1.7.0`, `patches.py:2`)**, House rules version `"14"` (`match_settings.py:4`), `server.py` = 6162 lines. First written at `2b39bc0` (patch 1.4.0); everything that changed since is listed in [A26](#a26-changes-since-140-2b39bc0--4b87c8f).

**Scope**: transport, identity, sessions, the index of every route, the WebSocket, the table snapshot, moves and game flow, the rules catalogue, timers and the move clock, presence, invitations, queues, spectating, tournaments (server side), accounts, preferences, read-only data and push: `server.py`, `game.py`, `scoring.py`, `match_settings.py`, `rule_help.py`, `tournament.py`, `records.py`, `player_stats.py`, `progression.py`, `match_history.py`, `accounts.py`, `avatars.py`, `patches.py`. For features owned by another appendix (puzzles F, Tutorial and Rule Draft G, friends / challenges / flags / decks / splits / profiles H, offline play J) this file gives the wire contract (request, response, errors) and leaves screens and behaviour to the owner.

**Conventions used here**

- Every item cites `file:line`. Strings in backticks are verbatim from the source (user-visible messages must be copied, never paraphrased).
- "Seat" = 0-based index into the table's per-seat arrays (`names`, `avatars`, `wins`, `game.players`, …). Seat 0 is the host (or the human at a solo table).
- "Token" = the value of the `golf_session` cookie. It is the only credential for a session.
- `UNVERIFIED:` marks something not provable from this repo alone, with what to check.
- Type sketches are TypeScript-ish: `T | null` means the key is always present and may be null; `key?:` means the key may be **absent** (matters for `Codable`).
- All times are Unix epoch **seconds** as floats (`time.time()`), unless a field name ends in `_ms`.

**Contents**

1. [Transport and identity](#a1-transport-and-identity)
2. [HTTP endpoint index and shared rules](#a2-http-endpoint-index-and-shared-rules)
3. [WebSocket `/ws/{room_id}`](#a3-websocket-wsroom_id)
4. [The table state snapshot](#a4-the-table-state-snapshot)
5. [Game flow through the API](#a5-game-flow-through-the-api)
6. [Timers and constants](#a6-timers-and-constants)
7. [Presence, invitations, queues](#a7-presence-invitations-queues)
8. [Spectating](#a8-spectating)
9. [Tournaments](#a9-tournaments)
10. [Accounts and preferences](#a10-accounts-and-preferences)
11. [Read-only data endpoints](#a11-read-only-data-endpoints)
12. [Push](#a12-push)
13. [What a native client needs changed or added on the server](#a13-what-a-native-client-needs-changed-or-added-on-the-server)
14. [Open questions](#a14-open-questions)
15. [The move clock](#a15-the-move-clock)
16. [Quick Play and Rule Draft tables](#a16-quick-play-and-rule-draft-tables)
17. [Puzzle tables and Puzzle Rush](#a17-puzzle-tables-and-puzzle-rush)
18. [The Tutorial's table](#a18-the-tutorials-table)
19. [Friends, challenges and player invite links](#a19-friends-challenges-and-player-invite-links)
20. [Flags, Your Deck and the time zone](#a20-flags-your-deck-and-the-time-zone)
21. [Ranked splits and the recap](#a21-ranked-splits-and-the-recap)
22. [Profiles](#a22-profiles)
23. [Notification History](#a23-notification-history)
24. [Offline files, health and deploy](#a24-offline-files-health-and-deploy)
25. [What a debug server adds](#a25-what-a-debug-server-adds)
26. [Changes since 1.4.0](#a26-changes-since-140-2b39bc0--4b87c8f)
27. [Open items](#a27-open-items)

---

## A1. Transport and identity

### A1.1 Process model

- One Uvicorn process, one worker; all tables, sessions, queues, invitations, challenges, Puzzle Rush races, time zones and running tournaments live in memory (`server.py:1145-1209`, `Dockerfile` CMD `--workers 1`). A restart drops all of those. Every merge to `main` that passes its tests is deployed, so restarts are routine (`README.md:89`, A24.3).
- What survives a restart, in SQLite (`data/matches.sqlite3` unless `GOLFBOT_HISTORY_DB` is set, `server.py:6162`): match history, accounts and login tokens (hashed), display names and preferences, friends and last-seen times, ratings of the split under way and of finished splits, solo streaks, signed-in Practice saves, finished tournaments, Daily Puzzle deals and margins, Rule Puzzle results, flag milestones and claims, games watched, Your Deck choices, notification History. Beside the database: `push-subscriptions.json` and `drops-announced.json` (`server.py:1186-1203`).
- On start, saved matches still marked `in_progress` become `interrupted` (`match_history.py:122-129`, `server.py:2215`).
- JSON over HTTP for commands and reads; one WebSocket per open table for state pushes. There is no other realtime channel: lobby lists, invitations, challenges, the queues, races one is waiting for, friends and tournaments are **polled** (A7).
- Responses of 1024 bytes or more are gzip-compressed when the request accepts it (`server.py:2246-2247`). `URLSession` handles this by itself.

### A1.2 Base path

| Fact | Source |
|---|---|
| The application is built as an inner FastAPI app and mounted **twice** on an outer app: at `/golf` and at `/`. Both serve the same store. | `server.py:6130-6157` |
| `GET /golf` → `308` to `/golf/` (query string kept). | `server.py:6151-6153` |
| `/Golfgame`, `/Golfgame/{rest}`, `/golfgame`, `/golfgame/{rest}` (methods GET, POST, DELETE, PATCH, PUT, OPTIONS, HEAD) → `308` to `/golf/{rest}`, query string kept, method and body kept (308). The redirect also re-sets any `golf_session` / `golf_account` cookie the request carried with `Path=/golf/`. | `server.py:6138-6149` |
| Under the `/golf` mount the ASGI `root_path` is `/golf`; cookies are set with `Path=/golf/`. Under the `/` mount `root_path` is `""` and cookies get `Path=/`. | `server.py:3126`, `3177`, `3281` |
| A cookie set under `/golf/` is not sent to the root mount: `GET /api/history` with a `/golf/` cookie → `401`. | `tests/test_subpath.py:64-72` |
| Production address: `https://sleptsov.dev/golf/`, served from a Raspberry Pi behind a named Cloudflare Tunnel. The tunnel only routes `^/(golf|Golfgame)(/.*)?$`; every other public path returns 404 before reaching this server. | `README.md:89`, `README.md:91`, `deploy/pi/tunnel.sh:39-43` |
| Localhost: `http://localhost:8000/golf/` (and the same routes at `/`). | `README.md:7`, `launch.py:22` |

**Rule for the native client:** pick one base, `https://<host>/golf/`, and use it for every HTTP and WebSocket URL. All paths in this document are relative to that base (`/api/session` means `https://<host>/golf/api/session`; the socket is `wss://<host>/golf/ws/{room_id}`).

Static files are served at `{base}static/…` from `web/` (`server.py:6071`). A request with `v=` in its query string that returns 200 gets `Cache-Control: public, max-age=31536000, immutable` (`server.py:87-95`). Examples: `static/emotes/laughing.png`, `static/assets/icon.png` (`tests/test_subpath.py:34`). The version of each emote picture is in the boot data (A1.10); a native client that loads them over the network without `v=` gets no long-lived cache header.

### A1.3 The session cookie `golf_session`

| Property | Value | Source |
|---|---|---|
| Name | `golf_session` | `server.py:60` |
| Value | `secrets.token_urlsafe(32)`: 43 characters, must match `[A-Za-z0-9_-]{43}` | `server.py:3117-3118` |
| Set by | `GET /api/session` (every call), and every HTML app page (A2.2 row 4) | `server.py:3107-3129`, `6073-6128` |
| Attributes | `Path={root_path}/`, `HttpOnly`, `SameSite=lax`, `Secure` only when the request scheme is `https`, `Max-Age=31536000` (365 × 86400) | `server.py:3126-3127` |
| Read by | every endpoint that calls `session_for` (`request.cookies`), and the WebSocket handshake (`ws.cookies`) | `server.py:2288-2289`, `6021` |

Creation rule (`server.py:3111-3120`):

1. Read the `golf_session` cookie.
2. If that token is not a live session: keep the token **if it matches the regex** (so the anonymous identity survives a server restart), otherwise mint a new one. Create a fresh in-memory `Session` for it.
3. Always answer with `Set-Cookie` for the token in use.

Consequences:

- A well-formed 43-character token the server has never seen is **adopted** as a new session. After a restart the client presents its old cookie and keeps the same guest identity (`browser:` id, below), but everything in memory about it is new: `username` is `"Player"`, `avatar` is `"club"`, `room_id` is null, and `public_id`, `csrf_token`, `google_nonce` are regenerated (`server.py:346-369`). The web client re-opens the session and repeats the request once when a call fails because the session was lost (`web/app.js:535-541`); do the same.
- Every endpoint other than `GET /api/session` and the HTML pages **does not create sessions**. Without a live session they answer `401` with detail `Open the home page to create a session.` (`server.py:1211-1216`). A native client must call `GET /api/session` first, and again after any such 401.

### A1.4 Session object (server side, for reference)

`server.py:346-369`

| Field | Meaning |
|---|---|
| `token` | cookie value |
| `username` | display name; default `"Player"`. For a signed-in account with a saved display name it is overwritten from the account on every request (`server.py:2292-2293`) |
| `room_id` | the table this session last sat at (may be a closed table) |
| `touched` | last use; refreshed by every authenticated HTTP request and every socket message (`server.py:1215`, `5263`, `6050`) |
| `account` | `{id, unique_name, display_name}` or null; re-read from the `golf_account` cookie on every request (`server.py:2290`) |
| `csrf_token` | `secrets.token_urlsafe(32)`, fixed for the life of the in-memory session |
| `google_nonce`, `nonce_spent` | sign-in nonce, and whether a sign-in has used it. It has **no expiry**: it is good until used, and the next `GET /api/session` (or page load) after that issues a new one (`server.py:355-357`, `3124-3125`) |
| `auth_attempts` | timestamps for the sign-in rate limit |
| `public_id` | `secrets.token_urlsafe(12)` (16 chars); the only id other players see for this session in presence lists |
| `online_until`, `looking_until` | presence windows (A7.1) |
| `seen_saved` | when this account's "last seen" was last written (at most once a minute, A7.1) |
| `invite_times` | timestamps for the rate limit that invitations, friend invites and challenges share |
| `avatar` | avatar id; default `"club"` |
| `watching`, `watch_tokens` | spectating state (A8) |
| `tournament_id` | tournament entered, if any |

### A1.5 Session and table lifetime

`Store.cleanup()` (`server.py:1222-1237`) runs once a minute (`server.py:5409-5414`) and at the start of `GET /api/session` / any app page, `GET /api/lobbies`, and every endpoint that creates a table (`server.py:2864`, `3113`, `3533`, `4310`, `4495`, `4546`, `4781`, `4830`):

- A **session** not touched for 24 × 3600 s is deleted.
- A **table** not touched for `TABLE_IDLE_SECONDS` = **15 minutes** (`server.py:1240`) **and** with no open player socket is deleted: its Practice save is written, every seat is marked departed, an open-ended series is completed, and its history is saved as abandoned. A table is touched by moves, joins, Ranked rematch votes, the next rule puzzle, Practice resume, AI-match moves and every player socket message (`server.py:2123`, `4978`, `2019`, `4542`, `4707`, `4926`, `6007`, `6051`). Reading `/state`, emotes and spectators do **not** touch it.
- A tournament that is not `live` and untouched for 12 × 3600 s is dropped from memory (`server.py:5946-5947`).

**Porting note**: iOS closes the socket soon after the app leaves the foreground. Fifteen minutes later a solo, puzzle, Pass & play, Tutorial or waiting table is gone: `/state` answers `404` `That lobby is no longer available.` and `room_id` in the session view is null. Only a **signed-in Practice** game can be resumed (A5.12). Ranked, tournament and Quick Play tables are decided much sooner, by the 180 s rule (A5.10).

### A1.6 The account cookie `golf_account`

| Property | Value | Source |
|---|---|---|
| Name | `golf_account` | `accounts.py:10` |
| Value | `secrets.token_urlsafe(32)`, must match `[A-Za-z0-9_-]{43}` or it is ignored | `accounts.py:59`, `65-67` |
| Set by | `POST /api/auth/google` on success | `server.py:3177-3178` |
| Attributes | `Path={root_path}/`, `HttpOnly`, `SameSite=lax`, `Secure` only on `https`, `Max-Age=2592000` (`LOGIN_DAYS` = 30 × 86400) | `server.py:3177-3178`, `accounts.py:9` |
| Server storage | only `sha256(token)` and an expiry of login time + 30 days (fixed, not sliding) | `accounts.py:61-62` |
| Cleared by | `POST /api/auth/logout` (`delete_cookie`, same path) | `server.py:3281` |

The account cookie is independent of the session cookie: it survives restarts, and any session that presents it is that account.

### A1.7 Identity strings

| Id | Format | Where it appears | Source |
|---|---|---|---|
| Session token | 43 url-safe chars | cookie only; never in a response body | `server.py:3118` |
| `public_id` | 16 url-safe chars, per in-memory session | `/api/presence` → `players[].id`, `invited[]`; an online friend's `invite_id` (A19.1); request body `player_id` of the two invite endpoints | `server.py:359`, `4052`, `4058`, `4253` |
| Browser id | first 32 hex chars of `sha256(token)` | inside `browser:` player ids | `server.py:2315-2316` |
| `player_id` (stats identity) | `account:<32 hex account id>` for a signed-in session, else `browser:<browser id>` | session view `player_id`; snapshot `player_ids[]`; `participants[].id` in history; `id` in leaderboards, records, stats | `server.py:2311`, `1542` |
| Other participant ids | `bot:golfbot` (Golfbot), `bot:puzzlebot` (PuzzleBot: Golfbot at a puzzle), `bot:debug-<name>` (debug table bots), `demo:<name>` (a debug server's demo players), `local:<seat>` (pass & play seats), `player:<display name>` (legacy saved games), `guests` (every guest folded into one row on boards and in stats) | history, stats, leaderboards, profiles | `server.py:2884`, `2907`, `4507`, `4800`, `1261`; `accounts.py:190`; `player_stats.py:8-9` |
| Account id | 32 hex chars | session view `account.id` | `accounts.py:57` |
| Table id | `secrets.token_urlsafe(9)` (12 chars) | snapshot `id`, URLs | e.g. `server.py:4317` |
| Match id (one series at a table) | `secrets.token_urlsafe(12)` (16 chars); renewed by a rematch | history `id` | `server.py:396`, `2025` |
| Tournament id | `secrets.token_urlsafe(9)` | tournament views | `server.py:5647` |
| Race id | `secrets.token_urlsafe(8)` (11 chars) | `race.id` (A17.4) | `puzzle_race.py:51` |
| Challenge id | `secrets.token_urlsafe(12)` | presence `challenges` | `server.py:4174` |
| Invitation id, queue offer id | `secrets.token_urlsafe(12)` | presence | `server.py:3626`, `4264` |

Participant profile (the public identity stored per seat, `accounts.py:179-191`, `server.py:2328-2338`):

```ts
type Participant =
  | { id: `account:${string}`, kind: "account", unique_name: string | null, display_name: string }
  | { id: `browser:${string}`, kind: "guest", display_name: string }
  | { id: "bot:golfbot" | "bot:puzzlebot" | `bot:debug-${string}` | `demo:${string}`, kind: "bot", display_name: string }
  | { id: `local:${number}`, kind: "guest", display_name: string }   // pass & play
```

A signed-in account **without a unique name** cannot take a seat: `participant()` raises, surfaced as `409` `Choose your unique name before joining a game.` (`accounts.py:186-187`, `server.py:2322-2326`). This applies to every endpoint that calls `profile_for` (noted per endpoint as "unique-name 409"). Unique names are 3–12 characters, display names at most 12 (A10.3, A2.1).

**Who "you" are** for puzzles, flags, decks, time zone, notifications, challenges and splits is always `account:<id>` when signed in, else `browser:<id>` (`puzzle_player`, `server.py:4443-4444`); none of these need a unique name.

### A1.8 CSRF token

- `csrf_token` is returned in the session view (`server.py:2306`).
- Required in the **JSON body** (field `csrf_token`, 1–128 chars) of exactly five endpoints: `POST /api/auth/google`, `POST /api/account/name`, `POST /api/auth/logout`, `POST /api/invite/accept`, `POST /api/split/recap/seen` (`server.py:314-343`, `3134`, `3184`, `3276`, `3245`, `4467`).
- Mismatch → `403` `Refresh the page and try again.` (`server.py:2318-2320`).
- No other endpoint checks it. It changes whenever the in-memory session is recreated (restart, 24 h cleanup).

### A1.9 Same-origin middleware (inner app, every HTTP request)

`server.py:2250-2268`

```
if method in (POST, DELETE, PATCH) and an Origin header is present
   and urlparse(Origin).netloc != the Host header:
       respond 403, body = plain text "Cross-origin changes are not allowed."
```

- The comparison is an exact string compare of `netloc` (host[:port]) against the raw `Host` header.
- **No `Origin` header → the request is allowed.** A native client that sends no `Origin` passes; one that sends `Origin` must send `https://<exactly the Host header value>`.
- The 403 body is **plain text, not JSON** (no `detail` key), and it skips the response headers below.
- `GET` is never checked. `PUT` is not checked (no route uses it). `DELETE` is used by one route (`/api/friends/{unique_name}`).

Headers added to every other response (`server.py:2262-2267`):

| Header | Value |
|---|---|
| `X-Content-Type-Options` | `nosniff` |
| `Referrer-Policy` | `no-referrer-when-downgrade` when scheme is `http` and host is `localhost`, `127.0.0.1` or `::1`; otherwise `strict-origin-when-cross-origin` |
| `Cross-Origin-Opener-Policy` | `same-origin-allow-popups` |
| `Cache-Control` | `no-store` when the path (after removing `root_path`) starts with `/api` |

The WebSocket route applies the same Origin rule itself (A3.1).

### A1.10 The boot-data blob in the HTML page

The app pages embed `<script id="boot-data" type="application/json">…</script>` before `</head>` (`server.py:6083-6093`). Keys (exactly these six, `tests/test_subpath.py:50`):

| Key | Content | Same data for a native client |
|---|---|---|
| `session` | session view (A10.1) | `GET /api/session` |
| `rules` | rules catalog (A11.1) | `GET /api/rules` |
| `matchOptions` | match options (A11.3) | `GET /api/match-options` |
| `avatars` | avatar catalog (A11.2) | `GET /api/avatars` |
| `emoteVersions` | `{[emote file stem]: 16 hex chars}`: content hash of each `web/emotes/*.png`, used as `static/emotes/{id}.png?v={hash}` so new artwork shows at once (`server.py:101-112`) | none: **only in the page**. The `static` list of `GET /api/offline` (A24.1) names every emote with the same `?v=` hash |
| `queue` | `{status: "off"}`, `{status: "waiting", mode}`, or the full `offer` / `matched` queue view (A7.4); never carries a `notice` (`server.py:3651-3659`) | `POST /api/presence` → `queue` |

The page also carries `<base href="{root_path}/">` (`server.py:6074-6075`) and, on a debug server, `data-debug` on `<html>` (`server.py:6077-6082`). Nothing else in the HTML is data.

---

## A2. HTTP endpoint index and shared rules

### A2.1 Shared rules for every endpoint

**Request**: JSON bodies (`Content-Type: application/json`). Endpoints with no body model accept an empty body.

**Auth column** in the index: `S` = needs a live session (cookie), else `401` `Open the home page to create a session.`; `–` = no session needed.

**Error body shapes** (three different ones):

| Case | Status | Body |
|---|---|---|
| Raised by handler code (`HTTPException`) | as listed | `{"detail": "<message string>"}` |
| Body/query failed pydantic validation | `422` | `{"detail": [ {"type": …, "loc": […], "msg": …, "input": …}, … ]}` — `detail` is an **array**. The web client shows `Check the form fields and try again.` for any non-string `detail` (`web/app.js:530-534`). |
| Cross-origin middleware | `403` | plain text `Cross-origin changes are not allowed.` |
| Unknown route | `404` | `{"detail": "Not Found"}` (framework default) |

**Name validation** (`clean_name`, `server.py:1294-1298`): the value is stripped; empty, or containing any character with code point < 32 → `422` `Please enter a name without control characters.` Used as is for table and tournament names (1–48).

**Display names** (`clean_display_name`, `server.py:1301-1324`): the same check, then **cut to the first 12 visible characters** (`DISPLAY_NAME_LENGTH`), silently. A character is what a person sees: an emoji with its skin tone, joined emoji, a two-letter flag and combining accents each count as one (`name_characters`, `server.py:1304-1318`). The pydantic field still limits the raw value to 1–32 **code points**, measured first, so a name of several joined emoji can fail with an array-detail 422 before it is cut. Applies to every `username` field and to Pass & play names. The session view (or snapshot) carries the name as cut: show that one.

**Avatar validation** (`choose_avatar` / `clean_avatar`, `server.py:1338-1344`, `avatars.py:52-57`): `null` keeps the session's current avatar; any id that is unknown or not selectable (`golfbot`, `puzzlebot`) → `422` `Choose one of the available avatars.`

**Rule dict validation** (`parse_rules`, `server.py:1327-1335`): keys must be among the 22 rule keys (A11.1); the retired keys `devils_row`, `gamblers_row`, `crazy_eights`, `angels_row` are read as `angel_numbers` (`game.py:128-140`), and `queen_swap` / `jack_swap` as `royal_pairs`. Any other key → `422` `Unknown rule selection.` Missing keys are `false`. (`royal_only` is also accepted: see A27.)

**"Leave your table first"** (`leave_old`, `server.py:4299-4304`): raised by endpoints that seat the session somewhere new.
- `409` `Your Classic match is starting. Please wait a moment.` — the session is mid-way into a match from a queue or a challenge being created.
- `409` `Leave your current table before {reason}.` when the session still holds a non-departed seat at its `room_id`. `{reason}` is one of `creating or joining another` (default), `changing sign-in`, `starting the puzzle` (Daily), `starting a puzzle` (Rule Puzzle), `starting the tutorial`, `joining a race`.

**Table cap**: creating a table when 200 exist → `503` (message varies per endpoint, quoted below). A debug server's demo tables are not counted (`server.py:1218-1220`). Accepting a challenge stops at 199 (A19.2).

**Models that reject unknown keys** (`extra="forbid"`): `Emote`, `Settings` (and `SoloSettings`, `TournamentSettings`), `PassPlay`, `DebugEdit`, `Move`, `Deck`, `Clock`, `ClaimFlags`, `TutorialHold`, `TutorialLesson`, `InviteAccept`, `SplitRecapSeen` (`server.py:146-343`). All other body models ignore unknown keys.

### A2.2 Index of every route

Inner app (reachable under `/golf/…` and `/…`). Section references give the full contract. Rows 1–61 existed at 1.4.0 (with the changes noted in their sections); rows 62–94 are new since. The list was reconciled with every `@app.` / `@host.` decorator in `server.py`; no routers are mounted.

| # | Method | Path | Auth | Body model | Returns | Details |
|---|---|---|---|---|---|---|
| 1 | GET | `/health` | – | – | `{status, patch, commit, playing}` | A24.2 |
| 2 | GET | `/sw.js` | – | – | service worker JavaScript, `Cache-Control: no-cache` | `server.py:3065-3069` |
| 3 | GET | `/privacy` | – | – | HTML (privacy page; no boot data, no session) | `server.py:6102-6104` |
| 4 | GET | `/`, `/history`, `/stats`, `/leaderboard`, `/spectate`, `/flags`, `/you`, `/watch`, `/aces`, `/aces/{view}`, `/player/{player_id}`, `/puzzle`, `/tournament/{tournament_id}`, `/patch-notes`, `/notifications`, `/account`, `/lobby/{room_id}`, `/invite/{unique_name}` | – (creates session) | – | the single-page app HTML with boot data, `Cache-Control: no-store` (`server.py:6106-6128`) | A1.10 |
| 5 | GET | `/static/{path}` | – | – | files from `web/` | A1.2 |
| 6 | GET | `/api/session` | – (creates session) | – | session view | A10.1 |
| 7 | POST | `/api/auth/google` | S | `GoogleCredential` | session view | A10.2 |
| 8 | POST | `/api/account/name` | S | `AccountName` | session view + `invited_by` | A10.3 |
| 9 | GET | `/api/account/display-names` | S | – | `{names}` | A10.4 |
| 10 | POST | `/api/auth/logout` | S | `Logout` | session view | A10.6 |
| 11 | POST | `/api/account/preferences` | S | `Preferences` | `{saved:true}` | A10.5 |
| 12 | POST | `/api/name` | S | `Join` | session view | A10.4 |
| 13 | GET | `/api/rules` | – | – | rules catalog | A11.1 |
| 14 | GET | `/api/avatars` | – | – | avatar catalog | A11.2 |
| 15 | GET | `/api/match-options` | – | – | match options | A11.3 |
| 16 | GET | `/api/patch-notes` | – | – | patch notes | A11.4 |
| 17 | GET | `/api/history` | S | query | history page | A11.5 |
| 18 | GET | `/api/stats` | S | query | stats | A11.6 |
| 19 | GET | `/api/leaderboards` | S | – | boards + records | A11.7 |
| 20 | GET | `/api/player-card` | S | query | player card | A11.8 |
| 21 | GET | `/api/tournament-history` | S | – | finished tournaments | A9.3 |
| 22 | POST | `/api/presence` | S | `Presence` | presence hub | A7.1 |
| 23 | GET | `/api/lobbies` | – | – | `PublicRoom[]` | A5.2 |
| 24 | POST | `/api/lobbies` | S | `Settings` | snapshot | A5.2 |
| 25 | GET | `/api/lobbies/{room_id}` | – | – | `PublicRoom` | A5.2 |
| 26 | POST | `/api/lobbies/{room_id}/join` | S | `Join` | snapshot | A5.3 |
| 27 | GET | `/api/lobbies/{room_id}/state` | S | – | snapshot | A5.4 |
| 28 | POST | `/api/lobbies/{room_id}/action` | S | `Move` | snapshot | A5.6 |
| 29 | POST | `/api/lobbies/{room_id}/preview` | S | `Move` | preview | A5.8 |
| 30 | POST | `/api/lobbies/{room_id}/emote` | S | `Emote` | snapshot | A5.9 |
| 31 | POST | `/api/lobbies/{room_id}/leave` | S | – | `{left:true}` | A5.10 |
| 32 | POST | `/api/lobbies/{room_id}/void-offer` | S | – | snapshot | A5.11 |
| 33 | POST | `/api/lobbies/{room_id}/void-reply` | S | `VoidReply` | snapshot | A5.11 |
| 34 | POST | `/api/lobbies/{room_id}/invite` | S | `InvitePlayer` | `{sent:true}` | A7.2 |
| 35 | POST | `/api/invitations/{invitation_id}/respond` | S | `InviteReply` | `{declined:true}` or snapshot or tournament view | A7.2 |
| 36 | POST | `/api/solo` | S | `SoloSettings` | snapshot | A5.12 |
| 37 | GET | `/api/practice` | S | – | saved-game info | A5.12 |
| 38 | POST | `/api/pass-play` | S | `PassPlay` | snapshot | A5.13 |
| 39 | POST | `/api/queue/join` | S | `QueueJoin` | queue view + `counts` | A7.3 |
| 40 | POST | `/api/queue/leave` | S | – | `{status:"off", counts}` | A7.3 |
| 41 | POST | `/api/queue/offers/{offer_id}/respond` | S | `InviteReply` | queue view | A7.3 |
| 42 | POST | `/api/queue/enter` | S | – | snapshot | A7.3 |
| 43 | GET | `/api/spectate` | S | – | watchable games | A8.1 |
| 44 | POST | `/api/spectate/{room_id}` | S | – | snapshot (spectator) | A8.2 |
| 45 | POST | `/api/spectate-follow` | S | – | snapshot (spectator) | A8.4 |
| 46 | POST | `/api/spectate-stop` | S | – | `{stopped:true}` | A8.5 |
| 47 | GET | `/api/tournaments` | S | – | tournament rows | A9.3 |
| 48 | POST | `/api/tournaments` | S | `TournamentSettings` | tournament view | A9.4 |
| 49 | GET | `/api/tournaments/{tournament_id}` | S | – | tournament view | A9.4 |
| 50 | POST | `/api/tournaments/{tournament_id}/join` | S | `Join` | tournament view | A9.4 |
| 51 | POST | `/api/tournaments/{tournament_id}/invite` | S | `InvitePlayer` | `{sent:true}` | A9.4 |
| 52 | POST | `/api/tournaments/{tournament_id}/leave` | S | – | `{left:true}` | A9.4 |
| 53 | POST | `/api/tournaments/{tournament_id}/remove` | S | `TournamentEntrant` | tournament view | A9.4 |
| 54 | POST | `/api/tournaments/{tournament_id}/start` | S | – | tournament view | A9.4 |
| 55 | POST | `/api/tournaments/{tournament_id}/matches/{match_id}/award` | S | `TournamentAward` | tournament view | A9.4 |
| 56 | GET | `/api/push/key` | S | – | `{key}` | A12.1 |
| 57 | POST | `/api/push/subscribe` | S | `PushSubscription` | `{ok:true}` | A12.1 |
| 58 | POST | `/api/push/unsubscribe` | S | `PushUnsubscribe` or none | `{ok:true}` | A12.1 |
| 59 | POST | `/api/debug/bot-table` | S, debug only | – | snapshot | A5.14 |
| 60 | POST | `/api/debug/practice/{room_id}` | S, debug only | `DebugEdit` | snapshot | A5.14 |
| 61 | WS | `/ws/{room_id}` | cookie | – | snapshots | A3 |
| 62 | POST | `/api/tournaments/{tournament_id}/emote` | S | `Emote` | tournament view | A9.4 |
| 63 | POST | `/api/lobbies/{room_id}/invite-friend` | S, signed in | `FriendRequest` | `{sent:true}` | A7.2 |
| 64 | GET | `/api/friends` | S | – | friends and requests | A19.1 |
| 65 | POST | `/api/friends` | S, signed in | `FriendRequest` | `{outcome, unique_name}` | A19.1 |
| 66 | POST | `/api/friends/{unique_name}/accept` | S, signed in | – | `{outcome:"accepted"}` | A19.1 |
| 67 | DELETE | `/api/friends/{unique_name}` | S, signed in | – | `{removed:true}` | A19.1 |
| 68 | POST | `/api/challenges` | S, signed in | `Challenge` | `{sent, online, notified, name, challenges}` | A19.2 |
| 69 | POST | `/api/challenges/cancel` | S | – | `{challenges}` | A19.2 |
| 70 | POST | `/api/challenges/{challenge_id}/respond` | S, signed in | `InviteReply` | `{declined:true}`, `{queue}` or `{race}` | A19.2 |
| 71 | GET | `/api/invite/{unique_name}` | S | – | `{unique_name, display_name, avatar}` | A19.3 |
| 72 | POST | `/api/invite/accept` | S, signed in | `InviteAccept` | `{invited_by}` | A19.3 |
| 73 | GET | `/api/profile` | S | query | player profile | A22 |
| 74 | GET | `/api/flags` | S | – | flags, unlocks, progress | A20.1 |
| 75 | POST | `/api/flags/claim` | S | `ClaimFlags` | `{claimed, unclaimed}` | A20.1 |
| 76 | POST | `/api/deck` | S | `Deck` | `{ok:true}` | A20.2 |
| 77 | POST | `/api/clock` | S | `Clock` | `{ok:true}` | A20.3 |
| 78 | GET | `/api/split/recap` | S | query | `{recap}` | A21.2 |
| 79 | POST | `/api/split/recap/seen` | S | `SplitRecapSeen` | `{seen:true}` | A21.2 |
| 80 | GET | `/api/puzzle` | S | query | today's Daily Puzzle | A17.2 |
| 81 | POST | `/api/puzzle` | S | – | snapshot | A17.2 |
| 82 | GET | `/api/rule-puzzle` | S | – | Rule Puzzle scores | A17.3 |
| 83 | POST | `/api/rule-puzzle` | S | `RulePuzzleStart` or none | snapshot | A17.3 |
| 84 | GET | `/api/race` | S | – | race view | A17.4 |
| 85 | POST | `/api/race/join` | S | `Join` | race view | A17.4 |
| 86 | POST | `/api/race/leave` | S | – | `{status:"off", counts}` | A17.4 |
| 87 | POST | `/api/tutorial` | S | `Join` | snapshot | A18 |
| 88 | POST | `/api/lobbies/{room_id}/tutorial-hold` | S | `TutorialHold` | `{ok:true}` | A18 |
| 89 | POST | `/api/lobbies/{room_id}/tutorial-lesson` | S | `TutorialLesson` | snapshot | A18 |
| 90 | GET | `/api/notifications` | S | query | notification History | A23 |
| 91 | POST | `/api/notifications/read` | S | – | `{unread:0}` | A23 |
| 92 | GET | `/api/offline` | – | – | offline manifest | A24.1 |
| 93 | GET | `/api/offline/python` | – | – | the game's Python, as JSON | A24.1 |
| 94 | POST | `/api/deploy` | bearer token | – | `202` `{status:"queued", commit}` | A24.3 |

"S, signed in" = also needs an account (the error for a guest is in the section). Outer app only (not under `/golf`): `GET /golf` and the four legacy redirect routes (A1.2).

### A2.3 Shared body models

`server.py:249-284`

```ts
type Join = {
  username: string            // required, 1–32 code points; kept as ≤12 visible characters (A2.1)
  avatar?: string | null      // ≤32 chars; null/absent keeps the session's avatar
  via?: "link" | null         // "link": arrived by opening the table's/tournament's invite link. Accepted, no longer counted for anything (A5.3)
}
type Presence = Join & { visible?: boolean }                      // default false
type QueueJoin = Join & { mode?: "ranked" | "quick" | "draft" }   // default "ranked"
type Challenge = Join & { unique_name: string, mode?: "ranked" | "quick" | "race" }   // default "quick"
type FriendRequest = { unique_name: string }         // 1–25 chars; a leading "@", spaces and capitals are forgiven
type InvitePlayer = { player_id: string }            // 1–32 chars: a public_id from /api/presence or a friend's invite_id
type InviteReply = {
  accept: boolean             // required
  username?: string           // 1–32, DEFAULT "Player"
  avatar?: string | null
}
```

`InviteReply.username` defaults to `"Player"`, and accepting a table invitation, a tournament invitation or a challenge applies it as the session's display name (and saves it to a signed-in account). Always send the real name.

---

## A3. WebSocket `/ws/{room_id}`

One socket per open table view. URL: `wss://<host>/golf/ws/{room_id}` (`ws://` on plain http). The web client builds it from the page host and base path (`web/app.js:3519-3521`).

### A3.1 Handshake (`server.py:6015-6034`)

Checks run in this order, all **before** the socket is accepted:

1. If an `Origin` header is present and `urlparse(Origin).netloc != Host` → `close(code=4403)`.
2. `token` = `golf_session` cookie from the handshake request. There is no other way to authenticate the socket (no query parameter, no header, no first-message auth).
3. **Spectator**: if the token is a live session, the table exists, the token holds no seat there, and that session's `watching == room_id` (set by `POST /api/spectate/{room_id}` or `/api/spectate-follow`) → spectator socket (A3.5).
4. Otherwise, if the token is not a live session, or the table does not exist, or the token holds no seat → `close(code=4403)`.
5. Accept. The socket is added to the seat's set (several sockets per seat are allowed), `disconnected[seat]` is cleared, Golfbot is woken if it is its turn, and the table is **broadcast to everyone** (so `connected[seat]` turns true for all).

A close issued before accept is a rejected handshake. `UNVERIFIED:` per the ASGI spec the server answers the upgrade with HTTP 403 and the client never sees close code 4403; the tests only assert that the connection fails (`tests/test_server.py:498-503`). Check with a real client against Uvicorn.

A seat-holder whose seat is marked departed (they left a table that is now `closed`) is still "in `room.seats`" and can connect.

### A3.2 Client → server (player socket, `server.py:6038-6055`)

Text frames only. `UNVERIFIED:` a binary frame is not handled (`receive_text`) and would end the socket with a server error; do not send binary.

| Message | Effect |
|---|---|
| `hidden` | This socket is marked "away" (app in the background). If the seat now has no socket that is not away, the turn in progress is excluded from that seat's move-time stats. Turn push notifications are sent only while every socket of the seat is away or closed (A12.2). |
| `visible` | Clears "away" for this socket. |
| anything else (the web client sends `ping`) | heartbeat only |

After **every** message, whatever its text:

1. If the token no longer holds a seat at this table → `close(code=4403)` (a real close frame this time).
2. The session and the table are touched (keeps both alive, A1.5).
3. Golfbot is woken if it is its turn and its task has died (watchdog).
4. The server replies **to this socket only** with one fresh snapshot.

So a heartbeat is also a state refresh. The server never requires heartbeats (no application-level idle timeout in `server.py`). The web client sends `hidden` or `visible` on open, then `ping` every 20 000 ms, and re-sends `hidden`/`visible` on visibility, focus and blur changes (`web/app.js:3524-3533`, `3553-3562`). `UNVERIFIED:` Uvicorn's own protocol-level ping/pong defaults apply on top (not configured in this repo).

### A3.3 Server → client

- Every frame is a complete **table state snapshot** (A4) as JSON text, the same object `GET /api/lobbies/{id}/state` returns. There is no envelope, no message type, no diff, no event stream.
- Each seat receives its own snapshot (viewer-relative fields differ); all spectators receive one shared spectator snapshot.

**Broadcast triggers** (everything that pushes a snapshot to all sockets of a table):

| Trigger | Source |
|---|---|
| a player socket connects / disconnects | `server.py:6037`, `6069` |
| a spectator socket connects / changes seat / disconnects | `server.py:5256`, `5268`, `5279` |
| someone starts spectating (`POST /api/spectate/{id}`) | `server.py:5221` |
| a player joins | `server.py:4979` |
| any `action` (including a Ranked rematch vote) | `server.py:5015` |
| an emote (player or spectator) | `server.py:5101` |
| a Golfbot move; Golfbot's reaction emote | `server.py:2692`, `2629` |
| a player leaves (not a puzzle table: it simply disappears, A5.10) | `server.py:5349` |
| a void offer is made / answered | `server.py:5471`, `5496` |
| once a second: a void offer expires; a Ranked/tournament seat forfeits by absence; a Quick Play table closes by absence; **a move is made for someone out of time** (A15) | `server.py:5415-5449` |
| a seated player's display name changes | `server.py:3989` |
| a player seated there changes their card designs (`POST /api/deck`) | `server.py:5058-5060` |
| Google sign-in adopts a guest Practice game; unique name chosen during Practice | `server.py:3174`, `3206` |
| the next rule puzzle or race puzzle is dealt at the same table | `server.py:4543`, `4708` |
| a Puzzle Rush changes: a player joins, leaves, scores or emotes; it starts or ends (pushed to **every** racer's own table) | `server.py:4616-4623` |
| the Tutorial starts again at its table; a house-rule lesson starts, ends, pauses or resumes | `server.py:4827`, `4881` |
| a tournament table deals its next game by itself; the host awards the match | `server.py:5936`, `5809` |
| AI-vs-AI tournament match moves | `server.py:5965`, `5974`, `6008` |
| debug bots / debug edits | `server.py:2828`, `2837`, `2848`, `2987` |
| win chances ready (spectator sockets only, a moment after the broadcast that changed the table) | `server.py:2373-2379` |

`POST /api/puzzle` (Daily Puzzle "again" at the same table) changes the table and its version **without** a broadcast: use the response (`server.py:4488-4493`).

`version` (A4.2) is **not** incremented by emotes, connects/disconnects, spectator changes, odds, deck changes, or anything about a Puzzle Rush other than one's own moves. Snapshots with an unchanged `version` therefore carry real changes (`emotes`, `connected`, `watchers`, `watchers_by_seat`, `odds`, `skins`, `clock`, `puzzle.race`). The web client discards a snapshot only when it is for the same table id and `next.version < state.version` (`web/app.js:3563-3564`); mirror that rule exactly (accept equal versions).

**Delivery** (`server.py:2361-2371`): each send has a 3 s timeout, all sends run concurrently. A socket whose send fails or times out is silently removed from the table's broadcast set but is **not closed**: it keeps answering heartbeats (A3.2 step 4) and stops receiving broadcasts. If that was the seat's only socket, `connected[seat]` reads false in the heartbeat reply. A client that sees `connected[viewer] == false` in a snapshot received over its own open socket should reconnect.

### A3.4 Disconnect handling (`server.py:6058-6069`)

When a player socket closes:

- It is removed. If the seat has no socket left: `disconnected[seat] = now`, the turn in progress is dropped from move-time stats, the Practice game is saved, and at a Practice table Golfbot's task is cancelled (it resumes when the player reconnects or fetches state).
- The table is broadcast (others see `connected[seat] == false`).
- At a **Ranked** or **tournament** table a seat with no socket for `RATED_GRACE` = 180 s forfeits (A5.10, A9.5); at a **Quick Play** (or Rule Draft) table the table closes with nothing lost (A16.2). That time also starts at the deal for any seat that has no socket at that moment (`server.py:772-773`). At every other table an absent player keeps their seat until the 15-minute cleanup (A1.5).
- The **move clock** (A15) does not wait for them: at a timed table their moves are made for them 90 s at a time while someone else is connected.
- Reconnecting is just opening the socket again; the web client retries 1800 ms after an unexpected close (`web/app.js:3539-3549`).

### A3.5 Spectator socket (`server.py:5246-5279`)

Differences from a player socket:

- On accept: the socket joins the table's watchers, the session is counted in the game's spectator total, the spectator gets the lowest free "slot" (a row index for spectator emotes), and the table is broadcast.
- Client → server: `seat:N` (N a decimal seat index `< len(seats)`) records which seat the spectator is watching from and broadcasts the table (`watchers_by_seat` changes). Any other text is a heartbeat answered with one spectator snapshot. `hidden` / `visible` have no special meaning here.
- On every message: if the session is gone or `session.watching != room_id` → `close(code=4403)`.
- On close: when it was the spectator's last socket, their seat and slot are released; the table is broadcast.
- Snapshots are built with `watch=True` (A4.1).

---

## A4. The table state snapshot

Built by `snapshot(room, token, watch=False)` (`server.py:1524-1684`) on top of `public_room(room)` (`server.py:1396-1411`). Returned by every table endpoint and pushed on the socket.

### A4.1 Who the snapshot is for

| Caller | `viewer` | `spectator` | Notes |
|---|---|---|---|
| A seated player | their seat index | `false` | |
| Pass & play device (`local` table) | the seat the device is acting for right now (A5.13) | `false` | changes from move to move |
| Spectator | always `0` | `true` | `legal` is all false/empty, no slot is ever `peeked`, `draft` is seat 0's view, `near_rules` is `[]`, `odds` may be set, `forfeit_mmr_loss` is absent. The web client then overrides `viewer` locally with the seat being watched (`web/app.js:3586-3588`). |
| Anyone else | – | – | `403` `You do not have a seat in this lobby.` (`server.py:1526-1527`) |

**Hidden information**: a face-down card is `{"visible": false, "card": null}` for **every** viewer, its owner included (`server.py:1652-1657`, `tests/test_server.py:150`). One exception: a card the viewer has peeked at (rules `capitalism`, `peeking_nines`) also carries `peeked`, in that viewer's snapshot only (A4.4). The draw pile is only a count. The discard pile is only its top card. The held (drawn) card is sent to everyone. Scores during play are computed from face-up cards only.

### A4.2 Top-level object

```ts
type Snapshot = PublicRoom & {
  viewer: number
  version: number
  spectator: boolean
  watchers: number
  watchers_by_seat: number[]
  emotes: Emote[]
  ready: boolean[]
  wins: number[]
  target: number | null
  history: GameResult[]
  champion: number | null
  series_complete: boolean
  points: number[]
  timeline: TimelinePoint[]
  player_ids: (string | null)[]
  skins: { [card: string]: string }[]      // per seat: {"QS": "goose-qs"}; {} for none
  streak: number | { current: number, best: number, draws: number } | null
  round: number
  connected: boolean[]
  local: boolean
  debug_table: boolean
  odds: number[] | null
  message: string
  game: Game | null
  ratings?: number[]              // only at Ranked tables
  forfeit_mmr_loss?: number       // only at Ranked tables, never for spectators
  puzzle?: DailyPuzzleState | RulePuzzleState   // only at a puzzle table (A17.1)
  move_seconds: number | null     // 90 at a timed table, else null (A15)
  clock: { seats: number[], left: number, paused: boolean } | null    // A15
  forced: { seats: number[], version: number } | null                 // A15
  void_offer: { by: number, expires_at: number } | null
  void_offered: boolean[]
  resume_notice: string | null
  draft: DraftState | null        // only at a Rule Draft table (A16.3)
}

type PublicRoom = {
  id: string
  name: string
  names: string[]
  status: "waiting" | "playing" | "round_over" | "finished" | "closed"
  best_of: number | null
  first: "host" | "guest" | "alternate" | "random" | "winner" | "loser"
  rules: Rules                    // all 22 keys, booleans (+ royal_only, A16.3)
  players: number
  solo: boolean
  house_rules: boolean
  house_version: string | null
  series_mode: "wins" | "points"
  game_type: "1v1" | "many"
  capacity: number
  score_preview: boolean
  show_odds: boolean
  patch: string
  avatars: string[]
  practice: boolean
  rated: boolean
  quick: boolean                  // a Quick Play or Rule Draft table (A16)
  rule_draft: boolean             // a Rule Draft table (then quick is true too)
  tutorial: boolean               // the Tutorial's table (A18)
  tutorial_offer: boolean         // its game is over and its house-rule lessons are offered
  tutorial_lesson: { index: number, count: number, rule: string, move: number | null, setup: number[] } | null
  tutorial_paused: number | null  // index of a lesson left part-way, to go back to
  rematch_votes: number[]
  tournament: { id: string, match: string, slots: number[], name: string, label: string } | null
  ai_match: boolean
}
```

All per-seat arrays are indexed by seat and have one entry per seat (`len(names)`), except `void_offered` (always length 2).

| Field | Meaning, values, nullability | Source |
|---|---|---|
| `id` | table id | `server.py:1397` |
| `name` | table name. Fixed names: `Solo table` (solo), `Pass & play`, `Classic golf match` (Ranked), `Quick Play`, `Rule Draft`, `Daily Puzzle #{n}`, `Puzzles` (Rule Puzzles), `Puzzle Rush`, `Tutorial`, `Debug: 8 bots`, `{tournament name}: {match label}` (tournament match) | `server.py:4792`, `2876`, `3630-3634`, `4504`, `4550`, `4602`, `4835`, `2902`, `5854` |
| `names` | display name per seat. A 1v1 table waiting for its guest has `"Waiting..."` in seat 1; a solo table has `"Golfbot"` in seat 1, a puzzle table `"PuzzleBot"` (an AI's own name at a tournament table) | `server.py:4317`, `4792`, `4505`, `5319` |
| `status` | see A5.1 | |
| `best_of` | number of games in the series (odd, 1–9), or `null` = open-ended ("continuous"; also Quick Play, Rule Draft and puzzles) | `server.py:195`, `207-212` |
| `first` | who starts each game (A5.5). Forced to `random` at House-rules and many-player tables | `server.py:4317` |
| `rules` | the rules in force. Dict with all 22 keys (A11.1). At a Rule Draft table: all false until the draft is done, then the drafted ones | `server.py:1398`, `784-786`, `625` |
| `players` | number of occupied seats (a solo table reports 1) | `server.py:1399` |
| `solo` | seat 1 is played by Golfbot | |
| `house_rules`, `house_version` | table plays the House preset; `house_version` is the preset version (`"14"`) or null | `server.py:1400` |
| `series_mode` | `wins`: first to `target` game wins. `points`: all `best_of` games are played, lowest total points wins | `server.py:976-989` |
| `game_type` | `1v1` or `many` (3–32 seats, host starts manually) | `server.py:200`, `701-703` |
| `capacity` | 32 for `many`, else 2 | `server.py:701-703` |
| `score_preview` | score previews (A5.8) and `near_rules` allowed. Always true at solo tables, **always false at puzzle tables** | `server.py:517-520`, `1402` |
| `show_odds` | spectators see win chances. Always true at solo tables, false at puzzle tables | `server.py:522-525`, `1402` |
| `patch` | patch the table was created under | `server.py:419` |
| `avatars` | avatar id per seat; `"club"` for an empty seat, `"golfbot"` for Golfbot, `"puzzlebot"` for PuzzleBot | `server.py:421`, `4802`, `4508` |
| `practice` | this is the "Play solo" run (House rules, open-ended, counts toward the solo streak) | `server.py:4784-4787` |
| `rated` | Ranked table (queue match, Ranked challenge or Ranked tournament match between two people) | `server.py:3754-3761`, `5885` |
| `quick`, `rule_draft` | a casual table from the Quick Play or Rule Draft queue (or a Quick Play challenge): open-ended, nothing rated, leaving costs nothing. `rule_draft` implies `quick` | `server.py:1404`, `3739-3753` |
| `tutorial`, `tutorial_offer`, `tutorial_lesson`, `tutorial_paused` | the Tutorial (A18) | `server.py:1404-1409`, `1945-1953` |
| `rematch_votes` | sorted seats that have asked for a Ranked rematch | `server.py:1410`, `2010-2020` |
| `tournament` | set at a tournament match table. `slots[seat]` = the bracket place (0 or 1) that seat plays for; `match` = match id; `label` = bracket label | `server.py:5892-5893` |
| `ai_match` | both seats are Golfbot (tournament AI vs AI); nobody is seated | `server.py:5857-5862` |
| `viewer` | the seat this snapshot is for (A4.1) | `server.py:1529` |
| `version` | optimistic-concurrency counter (A5.7). Starts at 0; never decreases for a table | `server.py:387` |
| `spectator` | built for a spectator | `server.py:1531` |
| `watchers` | spectators with at least one open socket | `server.py:1531` |
| `watchers_by_seat` | how many of them watch from each seat (a spectator who has not sent `seat:N` counts for seat 0) | `server.py:1533-1534` |
| `emotes` | emotes currently showing (A4.9) | `server.py:1457-1460` |
| `ready` | per seat: asked for the next game / is ready. Golfbot and bot seats are always true | `server.py:793-797`, `969-973` |
| `wins` | games won per seat in this series | |
| `target` | `best_of // 2 + 1` when `best_of` is set and `series_mode == "wins"`, else null | `server.py:732-734` |
| `history` | one entry per finished game of this series (A4.8) | `server.py:932-968` |
| `champion` | seat that won the series; null while undecided, when drawn, or after a forfeit/void | `server.py:390`, `5380` |
| `series_complete` | the series reached its end by play (stays true if the table later closes) | `server.py:420`, `1538-1539` |
| `points` | total final points per seat over `history` | `server.py:709-711` |
| `timeline` | score graph points for the game in play (A4.10) | `server.py:806-817` |
| `player_ids` | player id per seat (`account:…`, `browser:…`, `bot:…`, `demo:…`, `local:N`) or null for an empty seat; **null for yourself at a puzzle table** | `server.py:1542`, `4507` |
| `skins` | per seat: the custom card designs that player has chosen (Your Deck), card code → design id. A card in someone's hand wears its holder's design; the top discard, the design of `game.discard_owner`; a drawn card, the drawer's. Card codes `A`…`K` + suit letter, e.g. `"AS"`, `"10H"` | `server.py:114-119`, `1543-1544` |
| `streak` | solo, not Practice, not tournament, not a puzzle, not the Tutorial: **integer**, games in a row this browser has won against Golfbot. Practice: **object** `{current, best, draws}` from the saved profile (`draws` = consecutive drawn games). Everything else: null | `server.py:1545`, `1558-1560` |
| `round` | 1-based number of the game in play, or of the game just finished: `len(history) + (0 if the current game is already recorded else 1)`. Daily Puzzle: the number of today's attempts (at least 1). Rule Puzzle / race: how many puzzles have been dealt at this table | `server.py:1546`, `1567`, `1586` |
| `connected` | per seat: true if the seat has an open socket. Always true for bot seats, every seat of a pass & play or AI-vs-AI table, and Golfbot's seat at a solo table; false for an empty seat | `server.py:1547` |
| `local` | pass & play table (A5.13) | `server.py:1548` |
| `debug_table` | the debug 8-bot table | `server.py:1550` |
| `odds` | spectators only: each seat's chance of winning the game in play, in percent with one decimal (sums to ≈100); null until computed, when the game is not in play, when the host turned odds off, and always null for players | `server.py:1463-1470`, `1551`; `odds.py:201-223` |
| `message` | one status line for this viewer (A4.3) | `server.py:1414-1454` |
| `game` | the game in play or just finished; null before the first deal (status `waiting`) | `server.py:1602-1604` |
| `ratings` | Ranked only: each seat's current MMR (integer) | `server.py:1554-1555` |
| `forfeit_mmr_loss` | Ranked, players only: MMR the viewer would lose by leaving now (≥ 0) | `server.py:1556-1557`; `progression.py:418-431` |
| `puzzle` | key present only at a puzzle table (A17.1) | `server.py:1561-1586` |
| `move_seconds`, `clock`, `forced` | the move clock (A15) | `server.py:1587-1594` |
| `draft` | Rule Draft's draft for the game in play (A16.3); null everywhere else | `server.py:1598-1601` |
| `void_offer` | pending offer to void the game: `by` = offering seat, `expires_at` = server epoch seconds. Null otherwise | `server.py:1595`, `5469` |
| `void_offered` | `[bool, bool]`: whether each seat has used its one offer this game | `server.py:499`, `1596` |
| `resume_notice` | a one-line notice to show once on entering; only ever `Your saved game was reset for this update. Your solo streak is preserved.` or null. It stays on the table (shown again on each fetch unless the client de-duplicates) | `server.py:4774`, `4799` |

### A4.3 `message` (viewer-relative, verbatim)

Evaluated top to bottom (`server.py:1414-1454`):

| Condition | Text |
|---|---|
| a void offer is pending | `Gameplay paused: an offer to void this game is pending.` |
| status `closed`, tournament table | `This match is over. The bracket has the result, and your next match if there is one.` |
| status `closed`, Quick Play / Rule Draft, viewer's own seat departed (closed for being away) | `You were away a while, so this table closed. Nothing is lost by it.` |
| status `closed`, Quick Play / Rule Draft otherwise | `Your opponent left. Play again against someone else, or exit to the menu.` |
| status `closed` | `The other player left. Return to the menu to find a new table.` |
| no game yet, `many` table | `The host starts with at least three players.` |
| no game yet | `Waiting for a second player. The game starts when they join.` |
| Rule Puzzle or race puzzle over, best move made | `Puzzle done: {n} points. Correct: that was the best move.` |
| Rule Puzzle or race puzzle over otherwise | `Puzzle done: {n} points. Incorrect: there was a better move.` |
| Daily Puzzle over | `Puzzle done: you have {n} points, PuzzleBot {m}: a margin of {+d}.` (signed: yours minus PuzzleBot's, `-5` = won by 5, `+0` = level) |
| phase `over`, drawn | `Game drawn.` |
| phase `over` | `{winner name} wins this game.` |
| Rule Draft in progress, the viewer still has a pair to choose from | `Draft your rules: keep one of the two.` |
| Rule Draft in progress, the viewer is done | `Waiting for your opponent to draft their rules.` |
| phase `setup`, viewer has fewer than 2 cards up | `Select and flip two of your cards to start.` |
| phase `setup` otherwise | `Waiting for the opponent's opening flips.` |
| not the viewer's decision | `Waiting for {decision player's name}'s decision.` |
| phase `choose` | `Your turn: Flip, Draw, or Swap with the discard.` |
| phase `revealed` | `Swap the card you flipped, Draw, or End turn.` |
| phase `drawn` | `Swap with any of your cards, Flip a hidden card, or Discard.` |
| phase `drawn_revealed` | `Swap with the card you flipped, or Discard your draw.` |
| phase `bonus` | `Bonus swap ({n} left): select any two table cards.` (`n` = bonus swaps remaining; this is the only place that number is exposed) |
| phase `guess` | `Guess the rank of the selected opponent card.` |
| phase `guess_trade` | `Correct! Select your highest and their lowest highlighted cards; Swap.` |
| phase `arrange` | `Choose two columns for four of a kind, or keep the layout.` |
| phase `socialism`, `peek`, `lock`, `burn` (the viewer's own) and any other | `Waiting...` (**Quirk**: the server has no text for these phases; the engine's own prompt is never sent. The web client writes its own, see C2) |

### A4.4 `game` object

```ts
type Game = {
  phase: "setup" | "choose" | "revealed" | "drawn" | "drawn_revealed"
       | "bonus" | "guess" | "guess_trade" | "arrange"
       | "socialism" | "peek" | "lock" | "burn" | "over"
  current: number                 // seat whose turn it is
  decision_player: number         // seat that must act now
  first_player: number
  final_turn: boolean
  ending: boolean
  turn_order: number[]
  turns: number
  deck_count: number
  bot_moves_left: number | null   // Daily Puzzle only
  puzzle_moves: number | null     // puzzle tables only
  next_up: number | null
  up_in: (number | null)[]
  players: Slot[][]               // [seat][0..5]
  discard_locked: boolean
  last_burn: { ref: Ref, count: number } | null
  ability: { kind: "socialism" | "peek" | "lock" | "burn", player: number, left: number, target?: number } | null
  draw_count: number
  discard: Card | null
  held: Card | null
  discard_owner: number | null
  scores: number[]
  base_scores: number[]
  effect_totals: number[]
  effects: string[][]
  modifier_counts: number[]
  rule_previews: { [ruleKey: string]: { indices: number[], note?: string } }[]
  near_rules: string[]
  legal: Legal
  last_move: string
  guess_target: number | null
  last_guess: LastGuess | null
  table_refs: Ref[]
}
type Slot = {
  visible: boolean
  card: Card | null      // null when visible is false
  burned?: true          // the empty place of a burned card: visible false, card null
  locked?: true          // locked in place by Interlocking 10s
  peeked?: Card          // a face-down card THIS viewer has peeked at
}
type Card = { rank: number, label: string, suit: "S" | "H" | "D" | "C", points: number }
type Ref = [number, number] | ["draw", null] | ["discard", null]
```

| Field | Meaning | Source |
|---|---|---|
| `phase` | A5.5 | `server.py:1642` |
| `current` | the seat whose turn is in progress. During `setup` it is the seat that will play first | `game.py:215`, `439-440` |
| `decision_player` | the seat that must act: the Beggars guesser in `guess` / `guess_trade`, the four-of-a-kind owner in `arrange`, the ability's holder in `socialism` / `peek` / `lock` / `burn`, else `current`. May differ from `current` | `game.py:479-487` |
| `first_player` | seat with the first turn of this game | `server.py:775-783` |
| `final_turn` | the turn in progress is that player's last of the game | `game.py:1044`, `1056` |
| `ending` | someone has all six places face up (a burned place counts) and has "gone out"; everyone else gets one more turn. Never true during a puzzle | `server.py:1643`, `game.py:373-385` |
| `turn_order` | seats in playing order. `[0, 1]` at two-seat tables; shuffled at `many` tables | `server.py:780-783` |
| `turns` | completed turns this game | `game.py:1024` |
| `deck_count` | 1 for two players, else `1 + player_count // 3` | `game.py:208` |
| `bot_moves_left` | Daily Puzzle: moves PuzzleBot has still to make (the hand ends with its last). Null everywhere else, Rule Puzzles included | `server.py:1646`, `game.py:1062-1067` |
| `puzzle_moves` | Daily Puzzle: moves each side has in all. A Rule Puzzle sends a meaningless `5` (**Quirk**). Null outside puzzles | `game.py:175`, `201` |
| `next_up` | seat that plays after the turn in progress; null in `setup`/`over` or when the game ends with this turn | `game.py:449-458` |
| `up_in` | per seat: how many turns until its next turn (1 = next); null for the seat playing now, for seats that will not play again, and for all seats in `setup`/`over` | `game.py:460-477` |
| `players` | six slots per seat (layout below) | `server.py:1650-1657` |
| `discard_locked` | the top discard is locked in place: it cannot be taken, swapped or burned until another card is discarded on it | `server.py:1658`, `game.py:859-864` |
| `last_burn` | the latest burn of this game: `ref` = where the card was (`[seat, index]` or `["discard", null]`), `count` goes up by one with each burn (use it to detect a new one) | `game.py:783-784` |
| `ability` | in phases `socialism` / `peek` / `lock` / `burn`: whose ability is being used, its kind, how many picks are left (`peek` from `peeking_nines` starts at 2, everything else at 1), and `target` (Socialism only: the seat swapped with). Null in every other phase | `server.py:1661-1663` |
| `draw_count` | cards in the draw pile. During the Tutorial's `setup` it counts the discard too | `server.py:1667` |
| `discard` | top of the discard pile. **Can be null**: at the Tutorial before both opening flips are in (A18), and when the only discard has been burned | `server.py:1667`, `game.py:769-774` |
| `held` | the card drawn and not yet placed, visible to every viewer; null otherwise | `server.py:1668` |
| `discard_owner` | seat whose custom design the top discard wears: who put it there. Null for the card dealt, and after the top discard is burned | `server.py:1670`, `game.py:213-214`, `863`, `993` |
| `scores` | during play: card points of face-up cards with additive rule effects (column pairs, V3, King-Queen, Hold 'em, straights, suited rows, royal rows, V-Color, Colorblind, incoming additions, Poisoned Card) and **no** multiplications or divisions. In `over`: final scores | `server.py:1671`; `game.py:306-319` |
| `base_scores` | plain card points with matching columns cancelled and no optional rules (face-up cards only during play) | `server.py:1672-1674` |
| `effect_totals` | the number each score tag shows: face-up cards with every proven rule effect including multipliers and divisions (rounded up). In `over`: final scores | `server.py:1351-1356`; `scoring.py:514-528` |
| `effects` | per seat: human-readable effect lines (A4.6) | `scoring.py:447-511` |
| `modifier_counts` | per seat: **integer** count of optional-rule instances active on the seat's face-up cards. (In `history` entries the same key holds a per-rule dict instead, A4.8.) | `server.py:1367` |
| `rule_previews` | per seat: which card indices each active rule involves (A4.7) | `scoring.py:361-444` |
| `near_rules` | viewer only: rule keys not in play for the viewer that one single card placed in one of their slots would bring into play; sorted. `[]` for spectators, when `score_preview` is false, when the table is not `playing`, and in `setup`/`over` | `server.py:1678`, `2147-2165` |
| `legal` | what the viewer may do now (A4.5) | `server.py:1605-1628` |
| `last_move` | last completed move as text (A5.5), seat numbers already replaced by names | `server.py:1629-1636` |
| `guess_target` | in phase `guess`: index (0–5) of the face-down card being guessed, in `current`'s layout. Null in every other phase | `server.py:1680` |
| `last_guess` | the latest Beggars guess of this game (kept until the game ends), or null | `game.py:504-506` |
| `table_refs` | when `legal.bonus` is true: every ref on the table, **locked cards and burned places included** (a bonus swap of one of those is refused, A5.6). Otherwise `[]` | `server.py:1682`; `game.py:946-952`, `1000-1001` |

**Card** (`server.py:1347-1348`, `game.py:12-35`): `rank` 1–13 (1 = Ace, 11 = J, 12 = Q, 13 = K); `label` = `A`, `2`…`10`, `J`, `Q`, `K`; `suit` one of `S H D C` (hearts and diamonds are red); `points` = base value: A = 1, 2 = −2, 3–10 = face value, J = 10, Q = 10, K = 0. The deck index is not sent, so with several decks two identical cards are indistinguishable in the JSON.

**Burned places** (`game.py:43-46`, `server.py:1650-1657`): `{"visible": false, "card": null, "burned": true}`. Do not draw a card back: the place is empty. It scores 0, matches nothing, counts as face up for going out, is never in `legal.flip`, and is filled by swapping a card into it.

**Layout indices** (six slots, two rows of three; `scoring.py:6`, `98`, `185`):

```
index:   0  1  2      row 1 (top)
         3  4  5      row 2 (bottom)
columns: (0,3) (1,4) (2,5)  → "column 1", "column 2", "column 3" in effect text
V shapes: (0,4,2) and (3,1,5)
```

**Card refs** (`server.py:1687-1695`, `game.py:946-995`): `[owner, index]` with `owner` a seat (integer 0–31) and `index` 0–5; `["draw", null]` = top of the draw pile; `["discard", null]` = top of the discard pile. Used in `Move.refs`, `legal.trade`, `legal.pick`, `table_refs` and `last_burn`. `table_refs` lists every seat's six slots, then `["draw", null]` if the draw pile is not empty, then `["discard", null]` if the discard pile is not empty.

**`last_guess`** (`game.py:489-516`):

```ts
type LastGuess = {
  player: number      // seat that guessed
  owner: number       // seat whose card was guessed (the player whose turn it is)
  target: number      // index of that card in owner's layout
  rank: number        // the guess (1–13). (null = passed, in Practice games saved before 1.7.0 only)
  card: number        // the card's real rank (it is face up by now)
  correct: boolean
  saved: boolean      // made by itself from the guess kept with "save" (A5.6); absent in older saved games
  count: number       // 1 for the first guess of the game, +1 each guess (use it to detect a new one)
}
```

### A4.5 `legal` (viewer-relative)

`active` = not a spectator, table status `playing`, no void offer pending, and `decision_player == viewer`. `opening` = not a spectator, status `playing`, no void offer, phase `setup`, and the viewer has fewer than two cards face up. (`server.py:1605-1628`)

| Key | Type | True / non-empty when | Corresponding action |
|---|---|---|---|
| `flip` | `number[]` | `opening`, or `active` in phase `choose` or `drawn`: indices of the viewer's face-down cards | `flip` with `index` |
| `swap` | `number[]` | `active`: phase `choose` or `drawn` → every index; phase `revealed` or `drawn_revealed` → `[index of the card flipped this turn]`; other phases → `[]`. **Minus the viewer's locked cards**, and `[]` altogether when the discard would be taken (`choose`, `revealed`) but there is none or it is locked (`game.py:825-840`) | `swap` with `index` |
| `draw` | `boolean` | `active` in `choose` or `revealed` | `draw` |
| `discard` | `boolean` | `active` in `drawn` or `drawn_revealed` | `discard` |
| `end_turn` | `boolean` | `active` in `revealed` | `end_turn` |
| `bonus` | `boolean` | `active` in `bonus` | `swap` with two `refs` from `table_refs` |
| `guess` | `boolean` | `active` in `guess` | `guess` with `rank` (required: there is no passing) |
| `trade` | `[Ref[], Ref[]]` | `active` in `guess_trade`: first list = the guesser's own eligible cards (their highest-value face-up cards), second = the opponent's eligible cards (their lowest-value face-up cards) (`game.py:518-530`). `active` in `socialism`: first = the viewer's movable face-up cards, second = the lowest scorer's (`game.py:713-716`). Locked cards and burned places are left out. Otherwise `[[], []]` | `swap` with `refs` = one from each list |
| `pick` | `Ref[]` | `active` in `peek`, `lock` or `burn`: the cards the ability can be used on (`game.py:717-727`). `peek`: every face-down card in any hand the viewer has not peeked at; `lock`: every movable card in any hand, and the top discard; `burn`: the same (face-down cards included) | `pick` with `refs` = exactly one of them |
| `arrange` | `number[][]` | `active` in `arrange`: the column pairs that can hold the four matching cards, a subset of `[[0,1],[0,2],[1,2]]` | `arrange` with `columns` |
| `keep_layout` | `boolean` | `active` in `arrange` | `arrange` without `columns` |
| `set_rules` | `boolean` | not a spectator, solo table that is not a tournament match, viewer is seat 0, phase `setup`, and seat 0 has no card face up. (Also true at the Tutorial's table; never in a puzzle, which starts in `choose`.) | `set_rule` / `set_rules` |

`legal` describes game moves only. Table-level actions (`ready`, `start`, `next_round`, `rematch`) are governed by `status` (A5.6).

### A4.6 `effects` lines (per seat, verbatim formats)

Built by `active_rule_effects` (`scoring.py:447-511`) from face-up cards only, in this order. `{+n}` is a signed integer (`+5`, `-18`).

| Format | When |
|---|---|
| `Column {1-3} pair: 0 ({-n})` | two equal ranks face up in a column; `n` = points removed |
| `V3: 0 ({-n})` | rule `v3`: a V of three cards of one rank (once per V) |
| `Ripped 5: 0 ({-n})` | rule `ripped_five` cancelled a second 5 |
| `V2 /2` | rule `roman_fives`; **twice** when both Vs total 10 (the score is then quartered) |
| `V10 engine /5` | rule `v10` (once, however many Vs) |
| `Angel 666: opponents ×6`, `Angel 888: opponents ×8` | earned multiplier rows |
| `Angel 777: /7`, `Angel 999: /9` | earned divisor rows |
| `Hold 'em: -5 ({categories})` | categories are a comma-separated, alphabetically sorted subset of `flush`, `four kind`, `full house`, `straight` |
| `Straight row {1-2}: opponent {+n}` | ascending row |
| `Straight row {1-2}: {-n}` | descending row |
| `Suited row {1-2}: opponents {+n}` | red suited row |
| `Suited row {1-2}: {-n}` | black suited row |
| `All in red: opponents ×2` / `All in black: /2` | all six face up, one colour |
| `Royal row {1-2}: opponents +{2r}, -{2b}` | rule `royal_rows`: `r` red and `b` black cards in a K-Q-J row; a part that is 0 is left out |
| `Red V: opponents {+n}` / `Black V: {-n}` | rule `v_color` |
| `Colorblind: -4` | rule `colorblind`: all four suits showing |
| `Incoming straight row {1-2}{src}: {+n}` | an opponent's ascending row |
| `Incoming suited row {1-2}{src}: {+n}` | an opponent's red suited row |
| `Incoming All in red{src}: ×2` | |
| `Incoming royal row {1-2}{src}: +{2r}` | an opponent's royal row with red cards |
| `Incoming red V{src}: {+n}` | an opponent's red V |
| `Incoming Angel 666{src}: ×6` / `Incoming Angel 888{src}: ×8` | |
| `Poisoned Card: +1` | this seat went out first |
| `King-Queen column {1-3}: 5 (-5)` / `King-Queen column {1-3}: 15 (+5)` | same colour / different colours |

`{src}` is empty at a two-seat table; with more than one opponent it is ` (opponent {k})`, `k` = 1-based position in that seat's opponent list (turn order without the seat itself, `game.py:299-300`). Signed values can go the "wrong" way: a suited row or V whose counted card is a 2 moves −2 (`opponents -2`, or `+2` for yourself). No pattern ever includes a burned place.

### A4.7 `rule_previews` (per seat)

`rule_preview_data` (`scoring.py:361-444`). One dict per seat; keys are rule keys; each value is `{indices: number[], note?: string}` where `indices` are slots of **that seat's** layout (sorted). Only face-up cards count.

| Key | `indices` | `note` |
|---|---|---|
| `king_queen` | both cards of each King-Queen column | – |
| `roman_fives` | the cards of **every** qualifying V | – |
| `v10` | the three cards of the first qualifying V | – |
| `tricky_straights`, `suited_rows`, `royal_rows` | all cards of each qualifying row | – |
| `v3`, `v_color` | the cards of every qualifying V | – |
| `ripped_five` | the 5 of diamonds and the 5 it rips | – |
| `holdem` | the first five face-up cards that make a qualifying hand | – |
| `all_in_color`, `colorblind` | every face-up place | – |
| `angel_numbers` | cards of earned rows still intact; may be `[]` | `Earned earlier; still applies.` when no earned row is intact |
| `poisoned_card` | every face-up place | `Finisher penalty retained, including while cards are hidden.` (always) |
| `royal_pairs` | both cards of each face-up J-J or Q-Q column (whether or not its bonus was already used). With Rule Draft's single pair, only that pair (A16.3) | – |
| `four_kind` | only in phase `arrange`, on the deciding seat: the face-up cards of the pending rank | – |
| `beggars` | only in `guess` / `guess_trade`, on the guesser's seat: their highest-value face-up cards | – |

`socialism`, `capitalism`, `interlocking_tens`, `peeking_nines` and `burn_card` never appear here: use `ability`, `legal.pick` / `legal.trade`, `locked`, `peeked` and `burned`.

### A4.8 `history` entries (one per finished game)

Written by `record_result` (`server.py:918-1019`) and, for a Ranked forfeit, by `forfeit` (`server.py:5365-5378`).

```ts
type GameResult = {
  round: number                    // 1-based
  scores: number[]                 // final score per seat
  winner: number | null            // lowest score; null = drawn
  rules: Rules
  drafted?: string[][]             // Rule Draft: the four draft keys each seat picked (A16.3)
  house_rules: boolean
  house_version: string | null
  patch: string
  turns: number
  ended_at: number
  // absent on a forfeit entry:
  first?: number                   // seat that had the first turn
  first_random?: boolean           // first turn was left to chance
  spectators?: number              // distinct spectators of this game
  started_at?: number | null
  timeline?: number[][]            // showing scores after each turn (no final point)
  local_hours?: (number | null)[]  // hour (0–23) it was where each player is as the game ended (A20.3)
  move_seconds?: number[]          // seconds each seat spent on timed turns (1 decimal)
  move_counts?: number[]           // timed turns per seat
  moves?: string[]                 // each seat's moves as codes: f flip, d draw, x discard, s swap, e end turn, g guess, a arrange (flags are worked out from them)
  emote_spam?: boolean[]           // sent one emote three times running inside 2 s while it was played
  long_waits?: boolean[]           // ran out of time on a move, or kept an untimed table waiting 90 s
  activations?: string[][]         // rule keys each seat brought into play, sorted
  subrule_activations?: string[][] // the same by part: "angel_numbers:777", "holdem:flush" (A11.6)
  divisors?: number[]              // each seat's final divisor
  modifier_counts?: { [ruleKey: string]: number }[]   // per seat, final layout
  streak?: number                  // solo tables: the win streak against Golfbot as this game left it
  emotes?: number[]                // emotes each seat sent (added when the next result is saved or the table closes)
  // Ranked only:
  game_rating?: RatingChange[]     // per seat
  mmr?: RatingChange[]             // on the game that decided (or forfeited) the series
  series_winner?: number | null
  // forfeit only:
  forfeit?: true                   // synthetic game: scores are [0,0] with 1 for the seat that left
  series_forfeit?: number          // seat that gave the series up
}
type RatingChange = { id: string, label: string, before: number, after: number, delta: number, rd: number }
```

`RatingChange` values are rounded integers (`progression.py:320-322`). Puzzles and Tutorial lessons add no history entry. `moves` codes: `flags.py:17`; `pick` and `draft_pick` have none.

### A4.9 `emotes` entries

`server.py:1457-1460`, `5092-5095`, `2626-2628`

```ts
type Emote = {
  id: EmoteId             // one of the 37 ids in A5.9
  player: number | `spectator:${number}`   // seat, or a spectator's slot
  sequence: number        // per-table counter; a re-sent emote gets a new sequence
  expires_at?: number     // server epoch seconds. Absent on the racers' emotes at a Puzzle Rush table
  remaining_ms: number    // milliseconds left when this snapshot was built
  // spectator emotes only:
  seat?: number           // seat the spectator watches from
  slot?: number           // the spectator's row
  name?: string           // the spectator's display name
}
```

One live emote per sender (a new one replaces the old). An emote lives `EMOTE_SECONDS` = 4 s (`server.py:62`). Expired emotes are simply left out of the next snapshot; no snapshot is pushed when one expires, so the client must time them out itself from `remaining_ms`. All emotes are cleared at each new deal (`server.py:803`, `838`). They can arrive while `status` is `waiting` and `game` is null (players in a lobby may emote). When a seat leaves a `many` lobby, the later seats' emotes move down with them (`server.py:5311-5316`). Golfbot's own emotes use `player: 1` and ids `laughing`, `shocked`, `nervous` (`server.py:1391-1393`); the Tutorial's Golfbot sends none.

At a **Puzzle Rush** table `player` is `0` for yourself and `100 + {seat in the race}` for another racer (match `puzzle.race.players[].seat`), with the race's own `sequence` (`puzzle_race.py:154-160`, `server.py:1573-1574`).

### A4.10 `timeline`

`server.py:806-817`

```ts
type TimelinePoint = { turn: number, scores: number[], final: boolean }
```

A point is appended each time `turns` increases (scores = `effect_totals` at that moment, `final: false`), and one last point with the final scores and `final: true` when the game ends. The first point is `turn: 0`, added as the last opening flip is made. Cleared at each deal. Nothing is recorded during `setup`.

### A4.11 Illustrative full example

Produced by the real server code at `4b87c8f` (a House-rules table driven through the API on hand-set hands: seat 1 "Grace" drew and swapped, then seat 0 "Ada" flipped the King at index 2). The ids, `skins` and `clock.left` are made up to fit.

```json
{
  "id": "Zk3vQ0aP9x_L",
  "name": "Friendly Golf",
  "names": ["Ada", "Grace"],
  "status": "playing",
  "best_of": 3,
  "first": "random",
  "rules": {"royal_pairs": true, "angel_numbers": true, "king_queen": true, "holdem": false, "v10": true,
            "tricky_straights": false, "ripped_five": true, "roman_fives": true, "beggars": false, "four_kind": false,
            "poisoned_card": true, "suited_rows": true, "all_in_color": true, "socialism": false, "capitalism": false,
            "colorblind": false, "interlocking_tens": false, "peeking_nines": false, "burn_card": false, "v3": false,
            "royal_rows": false, "v_color": false},
  "players": 2,
  "solo": false,
  "house_rules": true,
  "house_version": "14",
  "series_mode": "wins",
  "game_type": "1v1",
  "capacity": 2,
  "score_preview": true,
  "show_odds": true,
  "patch": "1.7.0",
  "avatars": ["cat", "club"],
  "practice": false,
  "rated": false,
  "quick": false,
  "rule_draft": false,
  "tutorial": false,
  "tutorial_offer": false,
  "tutorial_lesson": null,
  "tutorial_paused": null,
  "rematch_votes": [],
  "tournament": null,
  "ai_match": false,
  "viewer": 0,
  "version": 4,
  "spectator": false,
  "watchers": 0,
  "watchers_by_seat": [0, 0],
  "emotes": [],
  "ready": [false, false],
  "wins": [0, 0],
  "target": 2,
  "history": [],
  "champion": null,
  "series_complete": false,
  "points": [0, 0],
  "timeline": [{"turn": 0, "scores": [12, 18], "final": false}, {"turn": 1, "scores": [12, 21], "final": false}],
  "player_ids": ["account:5f0c1d9a3b7e4c2e8a6d0b1f2c3d4e5f", "browser:9a1b2c3d4e5f60718293a4b5c6d7e8f9"],
  "skins": [{"5D": "ripped-5d"}, {}],
  "streak": null,
  "round": 1,
  "connected": [true, true],
  "local": false,
  "debug_table": false,
  "odds": null,
  "message": "Swap the card you flipped, Draw, or End turn.",
  "game": {
    "phase": "revealed",
    "current": 0,
    "decision_player": 0,
    "first_player": 1,
    "final_turn": false,
    "ending": false,
    "turn_order": [0, 1],
    "turns": 1,
    "deck_count": 1,
    "bot_moves_left": null,
    "puzzle_moves": null,
    "next_up": 1,
    "up_in": [null, 1],
    "players": [[{"visible": true, "card": {"rank": 8, "label": "8", "suit": "H", "points": 8}},
                 {"visible": false, "card": null},
                 {"visible": true, "card": {"rank": 13, "label": "K", "suit": "H", "points": 0}},
                 {"visible": false, "card": null},
                 {"visible": true, "card": {"rank": 4, "label": "4", "suit": "S", "points": 4}},
                 {"visible": false, "card": null}],
                [{"visible": true, "card": {"rank": 9, "label": "9", "suit": "D", "points": 9}},
                 {"visible": true, "card": {"rank": 3, "label": "3", "suit": "C", "points": 3}},
                 {"visible": false, "card": null},
                 {"visible": false, "card": null},
                 {"visible": true, "card": {"rank": 9, "label": "9", "suit": "C", "points": 9}},
                 {"visible": false, "card": null}]],
    "discard_locked": false,
    "last_burn": null,
    "ability": null,
    "draw_count": 38,
    "discard": {"rank": 3, "label": "3", "suit": "S", "points": 3},
    "held": null,
    "discard_owner": 1,
    "scores": [12, 21],
    "base_scores": [12, 21],
    "effect_totals": [12, 21],
    "effects": [[], []],
    "modifier_counts": [0, 0],
    "rule_previews": [{}, {}],
    "near_rules": ["king_queen", "roman_fives", "suited_rows"],
    "legal": {"flip": [], "swap": [2], "draw": true, "discard": false, "end_turn": true, "bonus": false, "guess": false,
              "trade": [[], []], "pick": [], "arrange": [], "keep_layout": false, "set_rules": false},
    "last_move": "Grace swapped 3S for 3C.",
    "guess_target": null,
    "last_guess": null,
    "table_refs": []
  },
  "move_seconds": 90,
  "clock": {"seats": [0], "left": 71.43, "paused": false},
  "forced": null,
  "void_offer": null,
  "void_offered": [false, false],
  "resume_notice": null,
  "draft": null
}
```

Fragments from the same generator for the richer fields (real engine output for hand-set layouts):

A hand with a column pair and a King-Queen column against a hand with `777` and a full house (a custom table with `holdem` on). Note `scores` (no divisions) against `effect_totals` (with the `/7`):

```json
{
  "scores": [5, 36], "base_scores": [10, 41], "effect_totals": [5, 6],
  "effects": [["Column 1 pair: 0 (-18)", "King-Queen column 2: 5 (-5)"],
              ["Angel 777: /7", "Hold 'em: -5 (full house)"]],
  "modifier_counts": [1, 2],
  "rule_previews": [{"king_queen": {"indices": [1, 4]}},
                    {"holdem": {"indices": [0, 1, 2, 3, 4]}, "angel_numbers": {"indices": [0, 1, 2]}}]
}
```

A bonus swap pending for the viewer (seat 1 completed a J-J column). `message` reads `Bonus swap (1 left): select any two table cards.`:

```json
{
  "phase": "bonus", "current": 1,
  "legal": {"flip": [], "swap": [], "draw": false, "discard": false, "end_turn": false, "bonus": true, "guess": false,
            "trade": [[], []], "pick": [], "arrange": [], "keep_layout": false, "set_rules": false},
  "table_refs": [[0,0],[0,1],[0,2],[0,3],[0,4],[0,5],[1,0],[1,1],[1,2],[1,3],[1,4],[1,5],["draw",null],["discard",null]],
  "rule_previews": [{"king_queen": {"indices": [1, 4]}}, {"royal_pairs": {"indices": [0, 3]}}],
  "last_move": "Grace swapped 10C for JH."
}
```

Beggars: seat 0 flipped index 2; seat 1 must guess (viewer = seat 1), then guessed right and must trade:

```json
{"phase": "guess", "current": 0, "decision_player": 1, "guess_target": 2, "last_guess": null,
 "legal": {"guess": true, "trade": [[], []]},
 "rule_previews": [{}, {"beggars": {"indices": [0]}}]}
```

```json
{"phase": "guess_trade", "current": 0, "decision_player": 1, "guess_target": null,
 "legal": {"guess": false, "trade": [[[1, 0]], [[0, 4]]]},
 "last_guess": {"player": 1, "owner": 0, "target": 2, "rank": 5, "card": 5, "correct": true, "saved": false, "count": 1}}
```

Peeking 9s: seat 0's flip completed a column of 9s; then it peeked at seat 1's card 2 (only seat 0's snapshot has `peeked`):

```json
{"phase": "peek", "current": 0, "decision_player": 0, "ability": {"kind": "peek", "player": 0, "left": 2},
 "legal": {"swap": [], "pick": [[0,2],[0,4],[0,5],[1,1],[1,2],[1,4],[1,5]]}}
```

```json
{"ability": {"kind": "peek", "player": 0, "left": 1}, "last_move": "Ada peeked at a face-down card.",
 "players[1][2]": {"visible": false, "card": null, "peeked": {"rank": 13, "label": "K", "suit": "D", "points": 0}}}
```

Burn a card: seat 0 reached 30 showing, then burned seat 1's card 0. Play resumes where it was interrupted (`revealed`):

```json
{"phase": "burn", "ability": {"kind": "burn", "player": 0, "left": 1}, "scores": [30, 8]}
```

```json
{"phase": "revealed", "last_burn": {"ref": [1, 0], "count": 1}, "last_move": "Ada burned a card.",
 "players[1][0]": {"visible": false, "card": null, "burned": true}}
```

(These fragments show only the keys that matter, and `players[1][2]` stands for that one slot; the real `legal` always has all twelve keys.)

---

## A5. Game flow through the API

### A5.1 Table `status`

| Status | Meaning | `game` |
|---|---|---|
| `waiting` | lobby: seats are being filled; no game dealt | null |
| `playing` | a game is in progress. The move that ends the game also changes the status, so `playing` with phase `over` is never sent | set |
| `round_over` | a game finished, the series continues; waiting for players to ask for the next game | set (phase `over`) |
| `finished` | the series is decided (`champion` set, or drawn with `champion` null) | set (phase `over`) |
| `closed` | the table is dead: someone left, forfeited (or, at Quick Play, was gone) by absence, a void was accepted, or a tournament match was awarded. No move is accepted | as it was |

Transitions:

| From → to | Cause | Source |
|---|---|---|
| `waiting` → `playing` | 1v1: the guest joins (automatic deal). `many`: host sends `start`. After a `rematch` when every seat is filled (automatic). Solo, pass & play, queue, challenge, puzzle, Tutorial and tournament tables are created already `playing`. | `server.py:4975-4976`, `1980-1984`, `2028-2029` |
| `playing` → `round_over` | game over, series not decided | `server.py:988-989` |
| `playing` → `finished` | game over and the series is decided; or a puzzle played to its end | `server.py:976-987`, `849-850`, `894-895` |
| `round_over` → `playing` | every seat has sent `next_round` (Golfbot is always ready; a pass & play device readies all). Tournament table: dealt automatically 45 s after the game ended. AI-vs-AI: after 4 s. Tutorial: a house-rule lesson | `server.py:1995-2002`, `5930-5937`, `5961-5966`, `1908-1932` |
| `finished` / `round_over` → `playing` | `rematch` (A5.6): series reset, new deal. Daily Puzzle: `retry` or `POST /api/puzzle`. Rule Puzzle: `POST /api/rule-puzzle`. Tutorial: `POST /api/tutorial`, or a lesson | `server.py:2003-2029`, `1991-1994`, `4538-4544`, `4816-4828` |
| any → `closed` | `leave` by anyone when the table is not `waiting`; `leave` by the host when it is `waiting`; forfeit by absence; Quick Play absence; void accepted; tournament award | `server.py:5335`, `5382`, `5391`, `5489`, `5803` |
| `closed` → `playing` / `round_over` | only a signed-in Practice run being resumed | `server.py:4923-4924` |

**Series end** (`record_result`, `server.py:974-989`), evaluated when a game ends:

- `series_mode == "points"` and `best_of` set and `len(history) >= best_of`: `champion` = the seat with the single lowest `points` total, else null. If null and the table must produce a winner (elimination-bracket tournament match), status is `round_over` (an extra game breaks the tie); otherwise `finished`, `series_complete = true` (a drawn series has `champion: null`).
- else `series_mode == "wins"` and `best_of` set and some seat has `target` wins: that seat is `champion`, `finished`.
- else `round_over`. With `best_of: null` a table never finishes by itself (Practice, Pass & play, Quick Play, Rule Draft).
- Puzzles do not go through this: they are marked (A17) and go straight to `finished`, with `champion` null, `wins` `[0, 0]` and an empty `history`.

A drawn game (`winner: null`) gives nobody a win.

### A5.2 Listing and hosting tables

**`GET /api/lobbies`** (no session; `server.py:3531-3535`) → `PublicRoom[]`: every table that is not solo, not pass & play, not a tournament match, and not `closed` — in memory order, **including** Ranked, Quick Play and other tables already `playing`, `round_over` or `finished`. Filter on `status == "waiting"` and `players < capacity` for joinable ones.

**`GET /api/lobbies/{room_id}`** (no session; `server.py:4938-4940`) → `PublicRoom`. `404` `That lobby is no longer available.` Used to show a table before joining from a link.

**`POST /api/lobbies`** — host a table (`server.py:4306-4326`). Body `Settings` (`server.py:191-212`, unknown keys rejected):

| Field | Type / constraint | Default | Notes |
|---|---|---|---|
| `username` | string 1–32 | `"Player"` | becomes the session's display name, cut to 12 characters (saved to a signed-in account). Always send it. |
| `name` | string 1–48 | `"Friendly Golf"` | table name, `clean_name` applied |
| `best_of` | strict integer 1–9, odd; or `null` | `3` | even → validation 422 (message `Best of must be an odd number.` inside the array detail). `null` = open-ended |
| `first` | `host` `guest` `alternate` `random` `winner` `loser` | `"alternate"` | overridden to `random` when `house_rules` is true or `game_type` is `many` |
| `rules` | `{[ruleKey]: boolean}` | `{}` | ignored when `house_rules` is true |
| `house_rules` | boolean | `false` | true → rules = the House preset, `house_version` = `"14"` |
| `series_mode` | `wins` `points` | `"wins"` | |
| `game_type` | `1v1` `many` | `"1v1"` | |
| `score_preview` | boolean | `true` | |
| `show_odds` | boolean | `true` | |
| `avatar` | string ≤32 or null | `null` | |

Order of checks and errors: `401` session → `409` leave-old (A2.1) → `503` `The server has too many tables. Try again later.` → `422` username → `422` avatar → `422` table name → `422` `Unknown rule selection.` → `409` unique-name. Side effects: the session leaves whichever queue it is in; `session.room_id` = the new table. Returns the snapshot: `status: "waiting"`, `game: null`, `version: 0`. 1v1: `names: [username, "Waiting..."]`, `players: 1`. `many`: `names: [username]` (one seat; seats are appended as players join).

Invite link for a table (built by the client): `{origin}{base}lobby/{room_id}` (`web/app.js:2729`, `3484`).

### A5.3 Joining — `POST /api/lobbies/{room_id}/join`

Body `Join` (A2.3). `server.py:4942-4980`.

1. `404` `That lobby is no longer available.`
2. If the session already holds a seat at this table → returns its snapshot, nothing changes (idempotent; this is also how a returning player re-enters).
3. `409` leave-old.
4. `409` `This lobby is full or already playing.` — solo table, or no open seat (status not `waiting`, or all seats taken).
5. `422` avatar, `422` name, `409` unique-name.
6. Seat taken: 1v1 → seat 1; `many` → a new seat appended at the end. `ready[seat] = true`.
7. `via: "link"` is accepted and ignored. Removed in 1.5.2: joining by a table's link counting for the host's "Spreading the gospel" record; that record now counts sign-ups through a player's own invite link (A19.3; `server.py:4949-4951`).
8. The session leaves whichever queue it is in.
9. **1v1: the first game is dealt immediately** (`status: "playing"`, phase `setup`). `many`: stays `waiting` until the host sends `start`.
10. `version += 1`, broadcast, returns the joiner's snapshot.

### A5.4 Reading state — `GET /api/lobbies/{room_id}/state`

`server.py:4982-4988`. `404` lobby; `403` `You do not have a seat in this lobby.` Returns the snapshot and wakes Golfbot if it is due. Spectators cannot use it (they use the socket or `/api/spectate-follow`). A puzzle table that has been left is deleted at once, so its state answers `404`.

### A5.5 Game phases and a turn

**Deal** (`start_round`, `server.py:754-804`; `GolfGame.__init__`, `game.py:179-278`): six face-down cards per seat, one card on the discard pile, phase `setup`. First player: `host` → seat 0; `guest` → seat 1; `random` → random of seats 0/1; `winner` → last game's winner; `loser` → the other seat; `alternate` (and `winner`/`loser` when there is no last winner) → `(games already played) % 2`. At a `many` table the turn order is shuffled every game and its first seat starts. At a saved Practice run on House rules each new deal takes the current House rules (`server.py:762-769`). A Rule Draft table deals with no rules and drafts them during `setup` (A16.3). Puzzles start in `choose` with cards already face up and no opening flips (`game.py:261-278`); the Tutorial's deal is fixed (A18).

| Phase | Who acts (`decision_player`) | Legal actions | Next |
|---|---|---|---|
| `setup` | every seat with fewer than 2 cards face up (no turn order; `legal.flip` is the signal) | `flip` (opening reveal); at a solo table `set_rule`/`set_rules` before the first flip; at a Rule Draft table first `draft_pick` | when every seat has 2 face up → `choose` for `first_player`, or first `socialism` / `peek` (below). At a solo table Golfbot's two cards turn up by themselves the moment the human's second card does (`game.py:435-437`). |
| `choose` | `current` | `flip` a face-down card → `revealed` (or `guess`); `draw` → `drawn`; `swap` any own unlocked slot with the discard top → turn ends | |
| `revealed` | `current` | `swap` the card just flipped with the discard top → turn ends; `draw` → `drawn_revealed`; `end_turn` | |
| `drawn` | `current` | `swap` the held card into any own unlocked slot (face up, face down or burned) → turn ends; `flip` a face-down card → `drawn_revealed` (or `guess`); `discard` the held card → turn ends | |
| `drawn_revealed` | `current` | `swap` the held card with the card just flipped → turn ends; `discard` → turn ends | |
| `guess` | the guesser (rule `beggars`) | `guess` with a rank | the card flips; if correct and a trade is possible → `guess_trade`, else back to `revealed` / `drawn_revealed` for `current` |
| `guess_trade` | the guesser | `swap` with two refs (one from each `legal.trade` list) | back to `revealed` / `drawn_revealed` for `current` |
| `arrange` | the seat with four of a kind (rule `four_kind`) | `arrange` with two columns, or keep | resumes where it interrupted (mid-turn, or finishing the turn) |
| `socialism` | `ability.player` | `swap` with two refs (one from each `legal.trade` list). Must be made | resumes (`choose`) |
| `peek`, `lock`, `burn` | `ability.player` | `pick` one ref from `legal.pick`. Must be made | the same phase again while `ability.left` > 0 and something can be picked; then the next ability waiting; then resumes where it interrupted |
| `bonus` | `current` (rule `royal_pairs`) | `swap` with two refs from `table_refs` (neither locked nor burned) | repeats while bonus swaps remain, then the turn ends |
| `over` | nobody | – | table status becomes `round_over` or `finished` in the same request |

Rules behind the interrupt phases:

- **`guess`** (`game.py:354-414`): on a `flip` in `choose`/`drawn` with `beggars` on, the guesser is the player showing the highest face-up card value at the table. **Tied at the top, it is whoever showed that value first** (`beggar_leader`, tracked after every move); a tie standing since the opening flips gives nobody. Nobody guesses when that player is `current`, or (at 3+ seats) is not the next seat in turn order. The flip is then held and that seat **must guess a rank**; there is no passing. `guess_target` is the index being flipped. A guess sent with `save: true` is kept for the rest of the game and made for them at once, with `last_guess.saved: true` and no `guess` phase (`game.py:409-412`, `489-516`). `guess_trade` swaps one of the guesser's highest face-up cards with one of `current`'s lowest face-up cards (`game.py:518-543`).
- **`arrange`** (`game.py:551-619`): offered once per rank per seat when it has four face-up cards of one rank, checked after flips, guesses and at the end of a turn. `columns` are two distinct column indices in 0–2; the server moves the four cards there with the fewest moves, never moving a locked card or a burned place (`game.py:569-572`).
- **Socialism** (`game.py:629-642`): as the opening flips complete, the one highest score showing must swap one of its face-up cards with one of the one lowest's. A tie at either end: no swap. Scores here are the `scores` values.
- **Capitalism** (`game.py:640-641`): then the one lowest score showing peeks at one face-down card in any hand. A tie for lowest: no peek. Works at any table size.
- **Interlocking 10s / Peeking 9s** (`game.py:651-677`): each face-up column of two 10s earns one `lock`, of two 9s two `peek`s, once per physical pair per game, for whichever seat has it, the seat on turn first. Checked after every flip, guess, arrangement, ability, bonus swap and at the end of each turn; never at the final reveal.
- **Burn a card** (`game.py:678-681`, `BURN_AT` = 30, `game.py:111`): the first time a seat's score showing (`scores`, no multipliers) reaches 30 or more it must burn one card, once per game. A card in a hand leaves an empty place that counts as face up; the top discard can be burned too, which uncovers the card under it.
- **Locks** (`game.py:954-970`): a locked card cannot be swapped, traded, rearranged, burned or bonus-swapped for the rest of the game. A locked discard also cannot be taken; the lock goes when a card is discarded on top of it.
- **`bonus`** (`game.py:913-1021`): at the end of a turn each newly face-up J-J or Q-Q column of `current` whose two physical cards have not earned one before gives one bonus swap. A bonus swap exchanges any two refs. A card moved into a layout keeps the face it had (a layout card swapped with `["draw", null]` arrives face down; with `["discard", null]` face up); the piles keep their own orientation.
- **Going out** (`game.py:373-385`, `1023-1093`): the first seat with all six places face up is the finisher (`ending: true`); every other seat then plays one final turn in order (`final_turn: true` during each). After the last one every card is turned face up; any J-J/Q-Q columns revealed then grant "final reveal" bonus swaps (phase `bonus`, `current` = the seat owed the swap, one at a time); then phase `over`. Cards the final reveal turns up earn no Angel number; a row a final bonus swap puts a card into does (`game.py:339-352`).
- **A puzzle has no final turns**: the Daily Puzzle ends with PuzzleBot's last move, when the player turns their last card face up, or when the deck runs out; a Rule Puzzle after one move of the player's (`game.py:1023-1040`). At a puzzle's reveal completed rows do earn Angel numbers.

**`last_move`** text (`game.py:260`, `278`, `515`, `541`, `608`, `743`, `750`, `753`, `756`, `853`, `856`, `902`, `910`, `1006`; names substituted at `server.py:1629-1636`):

| Text | After |
|---|---|
| `Reveal two cards each to start.` | the deal |
| `The puzzle is dealt.` | a puzzle's deal |
| `A house-rule lesson is dealt.` | a Tutorial lesson's deal (`server.py:1903`) |
| `{name} swapped {out}{suit} for {in}{suit}.` | a swap; cards as label + suit letter, e.g. `Grace swapped 7S for 3S.` |
| `{name} filled an empty place with {card}.` | a swap into a burned place |
| `{name} discarded {card}.` | discard of the held card |
| `{name} revealed {card} and ended the turn.` | `end_turn` |
| `{name} used a bonus swap.` | a bonus swap |
| `Beggars: guess missed.` / `Beggars: correct, but there was nothing to trade.` / `Beggars: correct guess and highest/lowest trade.` | a guess resolved |
| `Four matching cards were arranged into two columns.` | an arrangement (not when the layout was kept) |
| `{name} used Socialism to swap a card.` | Socialism's swap |
| `{name} locked a card in place.` | a lock |
| `{name} peeked at a face-down card.` | each peek |
| `{name} burned a card.` / `{name} burned the top discard.` | a burn |

`last_move` does not change on a flip or a draw by themselves. `Beggars: passed.` was removed in 1.7.0 with passing.

### A5.6 Actions — `POST /api/lobbies/{room_id}/action`

`server.py:5001-5022`, `1956-2124`. Body `Move` (`server.py:296-307`, unknown keys rejected):

```ts
type Move = {
  action: "flip" | "draw" | "swap" | "discard" | "end_turn" | "guess" | "arrange" | "pick"
        | "set_rule" | "set_rules" | "draft_pick"
        | "ready" | "start" | "next_round" | "rematch" | "retry"
  version: number                 // required, strict integer ≥ 0: the snapshot version the move was made on
  index?: number | null           // strict integer 0–5
  refs?: [Ref, Ref] | [Ref] | []  // at most 2 entries
  rank?: number | null            // strict integer 1–13
  save?: boolean                  // default false. With "guess": keep this guess for the rest of the game
  columns?: [number, number] | null
  rule?: string | null            // set_rule: a rule key; draft_pick: a draft key (A16.3)
  enabled?: boolean | null
  rules?: { [ruleKey: string]: boolean } | null
}
```

On success: the table is broadcast, Golfbot's reaction emote may be scheduled, Golfbot is woken, and the response is the mover's new snapshot.

**Checks common to every action, in order:**

| # | Condition | Status, detail |
|---|---|---|
| 1 | table missing | `404` `That lobby is no longer available.` |
| 2 | a Puzzle Rush table while the race is not running | `409` `The race is over.` / `409` `The race has not started yet.` |
| 3 | a void offer is pending | `409` `Respond to the pending offer before continuing play.` |
| 4 | tournament table and `action == "rematch"` | `409` `A tournament match is played once.` |
| 5 | Quick Play / Rule Draft table and `action == "rematch"` | `409` `Quick Play goes on game by game: the next deals when both players are ready.` |
| 6 | `version != table version`, **except for `next_round` and `rematch`**, which ignore it (the other player readying up must not turn this one's away) | `409` `The table changed. Please try your action again.` |
| 7 | no seat at this table (spectators included) | `403` `You do not have a seat.` |

**Table-level actions:**

| Action | Allowed when | Effect | Error otherwise |
|---|---|---|---|
| `ready` | status `waiting` and the caller is seat 1 | `ready[1] = true` | `409` `Only the guest can mark ready in a waiting lobby.` |
| `start` | caller is seat 0, status `waiting`, and: `many` → at least 3 seats; 1v1 → seat 1 is taken and ready | deals the first game | `409` `The host can start when the guest is ready.` |
| `next_round` | status `round_over` | `ready[seat] = true` (pass & play: every seat). When all are ready the next game is dealt. | `409` `The next game is not available yet.` |
| `rematch` | status `finished` (any seat), or status `round_over` and caller is seat 0 (restart a series in progress). | Resets `wins`, `history`, `champion`, `series_complete`, new match id; status `waiting`, then deals at once if the table is solo or every seat is taken. | `409` `A rematch can start once the series is over.` (wrong status) / `409` `Only the host can restart a series in progress.` |
| `rematch` at a **Ranked** table | status `finished` only | the caller's seat is added to `rematch_votes`; until every seat has voted nothing else happens (`version += 1`, broadcast, so the other player sees the vote). When both have voted the series resets as above. | `409` `A rematch can start once the series is over.` |
| `retry` | a **Daily Puzzle** table, at any moment | the same deal again, counted as a new attempt; `status: "playing"` | `409` `Only the Daily Puzzle can be tried again.` |
| `draft_pick` | a Rule Draft table whose draft is not done, with `rule` = one of the two keys in `draft.pair` | keeps that rule (A16.3) | `409` `There is no rule draft right now.` / `422` `Choose a rule to keep.` (no `rule`) / `409` `You have drafted all your rules.` / `409` `Pick one of the two rules in front of you.` |

In practice a 1v1 table deals by itself on join and after a rematch, so `ready`/`start` matter for `many` tables (`start`) and for a 1v1 table whose guest left while it was `waiting`. Never send `rematch` at a puzzle table (A27).

**Game actions** (need `game` present and status `playing`, else `409` `This table is not playing a game.`; while a Rule Draft is unfinished every one of them answers `409` `Draft your rules first: the cards are turned up once both of you have.`):

| Action | Fields | Phases | Effect | Server check |
|---|---|---|---|---|
| `flip` | `index` | `setup` (any seat with < 2 face up; no turn check) | opening reveal | |
| `flip` | `index` | `choose`, `drawn` | reveal a face-down card (or start a Beggars guess) | decision player only |
| `draw` | – | `choose`, `revealed` | take the top draw card as `held` | decision player only |
| `swap` | `index` | `choose`, `revealed` (with the discard top); `drawn`, `drawn_revealed` (with the held card). `index` must be in `legal.swap` | places the incoming card face up, the replaced card goes on the discard pile (nothing does when the place was burned); ends the turn | decision player only |
| `swap` | `refs` (exactly 2) | `bonus`, `guess_trade`, `socialism` | exchanges the two cards | decision player only |
| `discard` | – | `drawn`, `drawn_revealed` | held card to the discard pile; ends the turn | decision player only |
| `end_turn` | – | `revealed` | ends the turn | decision player only |
| `guess` | `rank` (required), `save` | `guess` | resolves the guess | decision player only |
| `arrange` | `columns`, or omitted/null to keep the layout | `arrange` | rearranges or keeps | decision player only |
| `pick` | `refs` (exactly 1) | `peek`, `lock`, `burn` | uses the ability on that card | decision player only |
| `set_rule` | `rule`, `enabled` | `setup`, solo non-tournament table, seat 0, before seat 0's first flip | toggles one rule | see below |
| `set_rules` | `rules` | same | sets all 22 rules at once (keys left out become false) | see below |

Errors of game actions:

| Condition | Status, detail |
|---|---|
| not the caller's decision (every game action except the `setup` flip and the rule setters) | `403` `It is not your decision.` |
| `set_rule`/`set_rules` when not (solo, non-tournament, seat 0, phase `setup`) | `403` `Lobby rules stay fixed during a match.` |
| `set_rule`/`set_rules` after seat 0 has flipped a card | `409` `Rules can only change before you flip a card.` |
| `set_rules` without `rules` | `422` `Choose the rules to enable.` |
| `set_rule` without `enabled` | `422` `Choose whether the rule is enabled.` |
| `set_rule` with an unknown or missing `rule` | `422` `Choose rules during the opening reveal, before the game starts.` |
| `set_rules` with an unknown key | `422` `Unknown rule selection.` |
| `guess` without `rank` | `422` `Choose a rank to guess.` |
| `swap` in `bonus`/`guess_trade`/`socialism` without exactly two refs | `422` `Select two different cards.` |
| `pick` outside `peek`/`lock`/`burn` | `409` `There is nothing to pick right now.` |
| `pick` without exactly one ref | `422` `Pick one card.` |
| a ref that is not `[int 0–31, int 0–5]`, `["draw", null]` or `["discard", null]` | `422` `Invalid card selection.` |

After a rule change the table's `house_rules` is recomputed (true only while every rule equals the House preset) and `house_version` follows (`server.py:2059-2062`).

Any rule violation inside the engine is returned as `422` with the engine's message (`server.py:5013-5014`). The complete list (`game.py`):

| Detail | Raised by |
|---|---|
| `Reveal exactly two of your own cards to start.` | `setup` flip: bad index, already two up, or wrong seat at a solo table (`game.py:429`) |
| `Choose a face-down card to flip.` | flip of a face-up card or a burned place (`game.py:395`, `432`) |
| `You cannot flip a layout card right now.` | flip outside `choose`/`drawn`, or missing index (`game.py:392`) |
| `You may draw once, before or after flipping your own card.` | draw outside `choose`/`revealed` (`game.py:818`) |
| `No cards available to draw.` | both piles exhausted (`game.py:813`) |
| `The deck is empty.` | a puzzle's deck has run out (it never reshuffles) (`game.py:806`) |
| `Select an eligible card from your own layout.` | single-card swap with an index not in `legal.swap`, or missing index (`game.py:845`) |
| `Draw a card before discarding it.` | discard outside `drawn`/`drawn_revealed` (`game.py:897`) |
| `You may end without another action only after flipping your own card.` | `end_turn` outside `revealed` (`game.py:907`) |
| `Choose a card rank to guess.` | `guess` outside phase `guess` (`game.py:493`) |
| `There is no guessed-card trade pending.` | (`game.py:534`) |
| `Choose the guesser's highest and the opponent's lowest eligible visible card.` | trade refs not one from each list (`game.py:537`) |
| `Choose two distinct columns.` | bad `columns` (`game.py:553`) |
| `There is no four-of-a-kind rearrangement pending.` | `arrange` outside phase `arrange` (`game.py:596`) |
| `Those columns can't hold the four matching cards.` | (`game.py:603`) |
| `Pick one of your face-up cards and one of theirs.` | Socialism refs not one from each list (`game.py:739`) |
| `Pick one of the cards that are lit.` | `pick` ref not in `legal.pick` (`game.py:746`) |
| `Choose an existing table card.` | a ref not in `table_refs` (`game.py:978`) |
| `Select two different table cards for the bonus swap.` | bonus swap with two equal refs (`game.py:999`) |
| `A locked card, or an empty place, can't be swapped.` | bonus swap of a locked card or burned place (`game.py:1001`) |

### A5.7 Version and concurrency

- `version` is a per-table integer. It increases by one for every accepted `action`, every join, leave, void offer/reply/expiry, forfeit, timed-out move, Golfbot move, automatic deal, new puzzle, Tutorial lesson, rename and debug edit. It does **not** change for emotes, socket connects/disconnects, spectator activity, deck changes, `tutorial-hold` or other racers' progress.
- An `action` or `preview` must carry the `version` of the snapshot it was decided on (`next_round` and `rematch` must carry one too, but it is not compared). A mismatch means the table moved on: `409` `The table changed. Please try your action again.` (action) / `409` `The table changed.` (preview). Nothing is applied. The web client answers an action 409 by re-fetching `/state`, and then repeats the move by itself, up to twice more, when it is still legal in the new state (`web/app.js:3855-3876`).
- All mutations of one table are serialised under a per-table lock (`server.py:5009`).
- Snapshots arriving out of order: keep the one with the higher `version`; accept equal versions (A3.3).

### A5.8 Score preview — `POST /api/lobbies/{room_id}/preview`

`server.py:4990-4999`, `2168-2197`. Body: a `Move` describing the staged move. Nothing is played; the move is tried on a copy and scored from face-up cards only.

| Staged move | Body |
|---|---|
| discard the held card | `{action: "discard", version}` in `drawn`/`drawn_revealed` |
| single-card swap | `{action: "swap", version, index}` |
| bonus swap / Beggars trade | `{action: "swap", version, refs: [a, b]}` in `bonus`/`guess_trade` |

Response:

```ts
type Preview = {
  version: number
  effect_totals: number[]      // as in Game
  effects: string[][]
  modifier_counts: number[]
  face_values: number[]        // per seat: plain sum of base points of face-up cards (no cancellation)
}
```

Errors, in order: `404` lobby → `403` `The host turned off score previews at this table.` (the snapshot's `score_preview` is false: turned off by the host, or a puzzle) → `403` `You do not have a seat.` → `409` `The table changed.` (no game, not `playing`, void offer pending, or version mismatch) → `403` `It is not your decision.` → `422` `Select two different cards.` (refs count) → `422` `Only a swap or a discard can be previewed.` (also for Socialism's swap and every `pick`) → engine messages as `422` (`Select two different table cards.`, `Select an eligible card from your own layout.`, `Choose an existing table card.`, `Invalid card selection.`).

### A5.9 Emotes — `POST /api/lobbies/{room_id}/emote`

`server.py:5063-5105`. Body `{emote: <id>}`; anything outside the list is a validation 422 (`server.py:179-188`):

| Ids | Who may send them |
|---|---|
| `unamused`, `shocked`, `laughing`, `cackling`, `nervous`, `woah`, `what`, `thanks`, `oops`, `wow`, `ofc`, `luck`, `tempo`, `wellplayed` | everyone |
| `pogcat`, `giveheart`, `crocscreech`, `poop`, `save`, `ranked`, `rushing`, `dragging`, `isit`, `gg`, `brb`, `goodswap`, `locked`, `doyouknow`, `gtg`, `goat`, `shouldveknown`, `study`, `popcorn`, `tv`, `crystalball`, `pencil` | players who have earned the flag that unlocks each (A20.1) |
| `freemmr` | debug servers only |

Checks, in order: `404` lobby → `403` `You do not have a seat in this lobby.` (no seat, and not spectating this table) → `409` `Emotes are available in the lobby and at the game table.` (no game, or `closed`) → `403` `That emote is a debug server's only.` → `403` `Earn the flag “{flag name}” to use this emote.` (curly quotes).

- Works while the table is `playing`, `round_over`, `finished`, and also `waiting` for seated players (a lobby).
- The emote replaces the sender's previous one, lives 4 s, and is broadcast. `version` is unchanged. Player emotes sent once a game has been dealt are counted per seat for the "Biggest yapper" record; lobby and spectator emotes are not. Three of the same within 2.0 s during play marks the seat's `emote_spam` (`server.py:5107-5120`).
- Returns the sender's snapshot (spectator snapshot for a spectator). No rate limit.
- From a pass & play device the sender is always seat 0.
- At a Puzzle Rush table it goes to every racer (A4.9).
- Images: `{base}static/emotes/{id}.png` (`tests/test_subpath.py:34`; version hashes in A1.10). A tournament's lobby and end have their own endpoint (A9.4).

### A5.10 Leaving and forfeits — `POST /api/lobbies/{room_id}/leave`

`server.py:5281-5384`. No body. Returns `{"left": true}`.

Errors: `409` `Your Classic match is starting. Please wait a moment.`; `404` lobby; `403` `You are not at this table.` Leaving twice is fine (`{"left": true}`).

Effects:

- `session.room_id` is cleared; a pending "matched" queue result for this table is cleared.
- **A puzzle table** (Daily, Rule Puzzle, Puzzle Rush): the table is deleted on the spot, with no forfeit, history or broadcast. Leaving a Puzzle Rush table leaves the race with it: points kept and marked `left` once it is running, gone from it before that (A17.4).
- **Status `waiting`, caller is not the host**: the seat is freed. 1v1: seat 1 becomes `"Waiting..."` again. `many`: the seat is **removed and later seats shift down by one index**. The table stays open.
- **Otherwise** (host leaves a waiting table, or anyone leaves once play has started, at any table size): the table becomes `closed` for everyone. The leaver is marked departed (at a solo table Golfbot too). At a **Quick Play** or Rule Draft table that is all: nothing is lost, the finished games stay in history. The series so far is saved to history as abandoned. Exception: an open-ended table (`best_of: null`, not a signed-in Practice run) with at least one finished game, once every seat has left (at a solo table that is immediately), is completed instead: `series_complete` becomes true, `champion` = most wins, ties broken by fewest points, null if still tied (`finish_continuous`, `server.py:736-743`), and it is saved as `finished`.
  - Signed-in Practice: the game is saved for resuming instead.
  - Guest Practice, game not finished: the solo streak is reset to 0.
  - **Ranked** (`forfeit`, `server.py:5352-5384`), when status was `playing` or `round_over` and the series was not complete: if the current game was not finished, a synthetic game is appended (`forfeit: true`, scores 1 for the leaver and 0 for the other, won by the other seat, and rated as a game); the series is rated as a win for the player who stayed (MMR), recorded on the last history entry as `mmr`, `series_winner`, `series_forfeit`. `champion` stays null and `series_complete` false.
  - **Tournament** match: the match is forfeited to the opponent (A9.5).
- `version += 1`, broadcast.

The players who did **not** leave still hold their seat at the closed table: they see `status: "closed"` and must call `leave` themselves before they can host, join, or sign in/out (`leave_old`).

**Forfeit by absence** (`monitor_tables`, `server.py:5400-5453`): once a second, at Ranked and tournament tables with status `playing` or `round_over`, a seat with no open socket for 180 s forfeits exactly as if it had left (and is withdrawn from its tournament). Golfbot's seat is exempt. At a **Quick Play** / Rule Draft table the same 180 s closes the table with no forfeit (`server.py:5386-5398`, `5434-5442`); the absent player, if they return, reads `You were away a while, so this table closed. Nothing is lost by it.`

### A5.11 Voiding a Ranked game

**`POST /api/lobbies/{room_id}/void-offer`** (no body; `server.py:5455-5472`): `403` `You are not at this table.`; `409` `A tournament match cannot be voided.`; `409` `You may offer once during each Ranked game.` (table not Ranked, not `playing`, the game already finished, an offer already pending, or this seat already offered this game). Sets `void_offer = {by, expires_at: now + 30}`, `void_offered[seat] = true`, `version += 1`, broadcast, returns snapshot.

While an offer is pending: every `action` is refused (A5.6 check 2), `legal` is empty, previews answer 409, `message` is the paused line, and the move clock stands still (`clock.paused: true`, A15).

**`POST /api/lobbies/{room_id}/void-reply`** body `{accept: boolean}` (`server.py:5474-5497`): `403` `You are not at this table.`; `409` `That offer has expired.`; `403` `Only your opponent can respond.` Decline: the offer is cleared, play resumes. Accept: the table becomes `closed`, `champion` null, `series_complete` false; finished games stay in history, the game in play is discarded, no series is rated. The void itself is saved with the series (even with no game finished; `voided`, `voided_at`), which is what the Rain check flag is earned by. `version += 1`, broadcast, returns snapshot.

An unanswered offer expires after 30 s (cleared by the once-a-second monitor or by the next request touching the table; `version += 1`, broadcast). `void_offered` resets at each deal.

### A5.12 Solo, Practice and resume

**`POST /api/solo`** (`server.py:4767-4808`). Body `SoloSettings` = `Settings` plus (`server.py:224-227`):

| Field | Default | Notes |
|---|---|---|
| `practice` | `false` | `true` = "Play solo" (Practice): one open-ended run against Golfbot on House rules that feeds the solo streak leaderboard |
| `best_of` | `1` | |
| `first` | `"host"` | |

With `practice: true` the server forces `best_of: null`, `series_mode: "wins"`, `house_rules: true`, `first: "random"` whatever was sent (`server.py:4784-4787`).

Flow:

1. `practice` and signed in: if a saved game exists and its schema or patch does not match the server's, it will be discarded and the new table gets `resume_notice` = `Your saved game was reset for this update. Your solo streak is preserved.`
2. `practice`: avatar applied; **resume** (signed-in only): if a compatible saved game exists it is restored and its snapshot returned (same table id as before; `version` incremented; a `closed` table comes back as `playing` or `round_over`; seat 0's name and avatar are updated to the current ones). `409` leave-old applies only if the session sits at a different, non-Practice table.
3. Otherwise: `409` leave-old → `503` `The server has too many tables.` → `422` name / avatar → `422` `Solo games use 1v1 mode.` (`game_type` not `1v1`) → `422` `Unknown rule selection.` → `409` unique-name.
4. The session's place in a queue is **kept** (a match found puts the solo table away). A table named `Solo table` is created with `names: [username, "Golfbot"]`, `avatars: [avatar, "golfbot"]`, dealt at once (status `playing`, phase `setup`). Returns the snapshot.

Facts about solo tables:

- Only seat 0 flips in `setup`; Golfbot's opening cards follow automatically.
- `legal.set_rules` is true until seat 0's first flip (Practice included; changing a rule makes the table no longer `house_rules`).
- Golfbot waits 0.45 s before each decision (0.1 s for a Beggars guess) and its search has a 4 s cap (`server.py:2636`, `bot_workers.py:15`). There is no move clock against Golfbot.
- **At a Practice table Golfbot only moves while the player has an open socket** (`server.py:2612`, `2639`); its task is cancelled when the last socket closes. At other solo tables it plays regardless.
- Golfbot may emote (`laughing`, `shocked`, `nervous`) 0.9 s after a move that swings the score gap by ≥ 8 (or flips the lead with a swing ≥ 5), with probability 0.4 and at most once per 60 s (`server.py:63-70`, `1371-1393`).
- `next_round` deals at once (Golfbot is always ready). `rematch` is available to seat 0.
- A signed-in Practice game is saved after every move and on leave (`server.py:532-541`); a guest's is not.
- A table untouched for 15 minutes with no open socket is put away (A1.5). Only a signed-in Practice run can be picked up again.
- A solo player can be invited to a table, challenged, and can join a queue while seated (A7, A19.2).

**`GET /api/practice`** (`server.py:4884-4891`) → `{"saved": false}` (guest, nothing saved, or an incompatible save) or `{"saved": true, "house_rules": boolean, "rules": Rules}`.

### A5.13 Pass & play — `POST /api/pass-play`

`server.py:2857-2889`. Body `PassPlay` (`server.py:215-221`, unknown keys rejected):

| Field | Type | Default |
|---|---|---|
| `names` | 2–8 strings, each a display name (A2.1: cut to 12 visible characters) | required |
| `avatars` | 0–8 avatar ids, by seat; seats without one get an unused selectable avatar in catalog order | `[]` |
| `house_rules` | boolean | `true` |
| `rules` | rule dict (used when `house_rules` is false) | `{}` |
| `first` | first-player policy; forced to `random` with House rules or more than 2 names | `"random"` |

Errors: `409` leave-old → `503` `The server has too many tables.` → `422` name → `422` `Choose one of the available avatars.` → `422` `Unknown rule selection.`

Result: a table named `Pass & play`, `local: true`, `best_of: null`, `game_type` `many` when more than two names, dealt at once; returns the snapshot. The session leaves its queue. Its games are never saved and count for nothing. (1.6.0 can also play it with no connection, in the browser: J.)

Semantics of a `local` table:

- The one session holds seat 0; the other seats are placeholders. All HTTP calls and the socket come from that session.
- `viewer` is the seat the device is acting for (`acting_seat`, `server.py:549-557`): in `setup` the first seat in `turn_order` with fewer than two cards up; during play `decision_player`; otherwise (not `playing`, or phase `over`) seat 0. `legal` and `message` follow `viewer`.
- An `action` is applied for that acting seat. `next_round` readies every seat at once.
- `connected` is all true. Emotes always come from seat 0.
- The table is not listed in `GET /api/lobbies`; it does appear in `GET /api/spectate`.

### A5.14 Debug endpoints (debug servers only)

Debug mode is on when the environment variable `GOLFBOT_DEBUG` is set to anything other than `""`, `"0"`, `"false"` (`server.py:1245-1246`); `launch.py --debug` sets it to `"1"` (`launch.py:34-38`). Otherwise both endpoints answer `404` `Not found.` No API field reports debug mode; the web page learns it from `data-debug` on `<html>` (`server.py:6082`). The snapshot's `debug_table` marks the 8-bot table.

A debug server also adds demo tables, tournaments and leaderboard rows, hands out every flag, and opens the limited-time modes early (A25).

**`POST /api/debug/bot-table`** (`server.py:2891-2914`): `409` leave-old; creates `Debug: 8 bots` (you plus `Ace`, `Birdie`, `Bogey`, `Caddie`, `Eagle`, `Fairway`, `Mulligan`), `many`, House rules, dealt at once; returns the snapshot. Bots act every 0.6 s. Never saved.

**`POST /api/debug/practice/{room_id}`** (`server.py:2916-2989`). Body `DebugEdit` (`server.py:287-293`): `{op: "end" | "flip" | "set" | "burn" | "lock", ref?: [seat, index] | ["discard", null], rank?: 1–13, suit?: "S"|"H"|"D"|"C"}`.

- `403` `Only your own Practice, Pass & Play or debug bot games can be changed.`; `409` `There is no game in play.`; `422` `Choose a card.` (no `ref`); `422` `That card is not on the table.`; `422` `Choose a rank and a suit.`; `409` `A locked card can't be burned.`; `409` `There is no discard to lock.`; `409` `That card is already burned.`; `409` `There is no discard to burn.`
- `end`: every card turns up and the game is scored now. `flip`: toggles one card's face. `set`: replaces one card's rank and suit. `burn`: burns any card or the top discard, whatever the rules. `lock`: locks any card or the top discard, or unlocks a locked one. (`["discard", null]` works for `burn` and `lock` only.)
- The table is flagged so its result is never recorded. Returns the snapshot.

### A5.15 Many-player tables (`game_type: "many"`)

- Capacity 32 seats; hosted with `game_type: "many"`; `first` is forced to `random` (`server.py:4316-4317`).
- Joiners are appended as seats while `waiting`; the host starts with `start` once there are at least 3 seats (`server.py:1981`).
- Turn order is reshuffled every game (`turn_order`); decks: `1 + seats // 3`.
- `next_round` needs **every** seat (`all(ready)`).
- Beggars: only the next player in turn order can be the guesser.
- Incoming effects in `effects` carry ` (opponent k)`.
- A seat leaving while `waiting` shifts later seats down; anyone leaving after the start closes the table for all.
- Timed like any table between people (A15): the opening flips are one clock for everyone, then one clock per turn.
- Never Ranked; the queues and tournaments are 1v1 only.

---

## A6. Timers and constants

### A6.1 Server-enforced

| What | Value | Where |
|---|---|---|
| **Move clock** (`MOVE_SECONDS`): tables between people | 90 s per turn, 90 s for the opening flips (A15) | `server.py:1242`, `627-658` |
| Rule Draft clock (`DRAFT_SECONDS`) | 60 s for all four picks (A16.3) | `rule_draft.py:37` |
| Emote lifetime (`EMOTE_SECONDS`) | 4 s | `server.py:62` |
| Emote spam (a flag) | the same emote 3 times within 2.0 s | `server.py:120-122` |
| Presence "online" window (`online_until`) | 30 s after the last `/api/presence`, `/api/queue/join`, `/api/race/join`, or a challenge sent or accepted | `server.py:4009`, `3672`, `4731`, `4161`, `4216` |
| Presence "looking" window (`looking_until`) | 15 s after the last `/api/presence` with `visible: true` | `server.py:4020` |
| "Last seen" written | at most once per 60 s per session, or at once when the avatar changes | `server.py:4010-4014` |
| Invitation expiry | 90 s | `server.py:4265` |
| Challenge expiry (`CHALLENGE_SECONDS`) | 300 s | `server.py:4122` |
| Invitations, friend invites and challenges (one shared limit) | 10 per sender per 60 s | `server.py:4260-4263`, `4100-4103`, `4164-4167` |
| Queue offer expiry | 60 s | `server.py:3627` |
| Declined-pair cooldown (`DECLINE_COOLDOWN`) | 10 s **and** one of the two must have re-joined the queue | `server.py:3547-3559` |
| Queue capacity | 500 sessions, all queues together | `server.py:3673` |
| Queue push throttle (`QUEUE_ALERT_GAP`) | one "someone joined" push per subscriber **per queue** per 600 s | `server.py:2463`, `2491-2495` |
| Absence (`RATED_GRACE`) | 180 s without a socket → forfeit at Ranked and tournament tables; table closes at Quick Play / Rule Draft | `server.py:1241`, `5423-5442` |
| Table/tournament monitor tick | every 1 s | `server.py:5404` |
| Void offer lifetime | 30 s | `server.py:5469` |
| Tournament: finished game auto-deals the next (`TOURNAMENT_NEXT_GAME`) | 45 s after the game ended | `server.py:5503`, `5930-5937` |
| Tournament AI-vs-AI move pace (`AI_MATCH_PACE`) | 0.55 s per step (2.2 s in a debug server's demo) | `server.py:5504`, `5956` |
| Tournament AI-vs-AI pause on a result (`AI_MATCH_BREAK`) | 4 s | `server.py:5505` |
| Golfbot think delay | 0.45 s per decision; 0.1 s when answering a Beggars guess; 1.1 s at the Tutorial | `server.py:2636` |
| Golfbot search cap | 4 s (then a quick legal move) | `bot_workers.py:15` |
| Golfbot reaction emote | swing ≥ 8, or lead flip with swing ≥ 5; chance 0.4; cooldown 60 s; shown 0.9 s after the move | `server.py:65-69` |
| Debug bot pace | 0.6 s (2.2 s at demo tables); stops after 600 s with nobody connected | `server.py:2816`, `2849` |
| Socket send timeout | 3 s per socket | `server.py:2366` |
| Spectator odds | recomputed after each table change while someone watches: up to 300 simulated games or 0.3 s (at least 40 games) | `server.py:1487`; `odds.py:201-210` |
| Finished series kept on Watch (`WATCH_FINISHED_FOR`) | 60 s | `server.py:5172` |
| Puzzle Rush | 60 s of play, 5 s countdown, 2–8 players, gone after 8 s silent in its queue, kept 600 s once over | `puzzle_race.py:40-44` |
| Puzzle Rush window | Dec 14, 2026 00:00 Eastern, 7 days | `puzzle_race.py:24-27` |
| Rule Draft window | Dec 21, 2026 00:00 Eastern, 7 days, but **not released** (`RELEASED = False`) | `rule_draft.py:21-27` |
| Ranked split | 14 days, turning at Eastern midnight between Sunday and Monday; split 2 began Dec 14, 2026 | `splits.py:12-18` |
| Daily Puzzle day | midnight to midnight, the server's local time | `puzzle.py:41-42` |
| Records holders re-checked | 5 s after a saved match or a friendship changes | `server.py:2590-2602` |
| Splits / limited-time modes announced | checked every 60 s | `server.py:2581-2588` |
| Session expiry | 24 h without use | `server.py:1235-1237` |
| Table cleanup (`TABLE_IDLE_SECONDS`) | **15 min** untouched with no player socket; swept every 60 s | `server.py:1240`, `1222-1234`, `5409-5414` |
| Tournament cleanup (not live) | 12 h untouched | `server.py:5946-5947` |
| Max tables | 200 (demo tables aside; a challenge is refused from 199) | `server.py:2865`, `3792`, `4311`, `4496`, `4547`, `4782`, `4831`, `4219` |
| Max tournaments in memory | 30 | `server.py:5639` |
| Max races in memory | 50 | `server.py:4740` |
| Tournament entrants | 2–32 (`MIN_ENTRANTS`, `MAX_ENTRANTS`) | `tournament.py:23` |
| Table capacity | 2, or 32 for `many` | `server.py:701-703` |
| Pass & play seats | 2–8 | `server.py:217` |
| Friends and requests per account | 200 | `friends.py:11` |
| Notifications kept per player | 100 | `match_history.py:77` |
| Google nonce lifetime | none: good until used (1.5.3; was 600 s) | `server.py:355-357`, `3124-3125` |
| Sign-in attempts | 8 per session per 60 s | `server.py:3138-3140` |
| Google certificate fetch timeout | 10 s | `accounts.py:19-20` |
| `golf_session` cookie | 365 days | `server.py:3127` |
| `golf_account` cookie and login token | 30 days (`LOGIN_DAYS`) | `accounts.py:9` |
| Unique name / display name length | 3–12 / at most 12 visible characters | `accounts.py:11`, `server.py:1301` |
| Preferences size | 6000 characters of JSON (`PREFERENCE_LIMIT`) | `accounts.py:12` |
| History page size | `limit`, 1–50, default 50 | `server.py:3313` |
| Finished tournaments listed | newest 50 | `match_history.py:334` |
| Web push TTL | 120 s | `server.py:2421` |
| Rating scale | start 1000, RD 350; "provisional" while RD > 110 | `glicko.py:14-17` |
| Record thresholds | Luck of the draw needs ≥ 20 games; time played counts at most 1800 s per game | `records.py:336`, `465` |

### A6.2 Web-client cadences the server windows assume (for reference; the menus appendix owns client behaviour)

| What | Value | Where |
|---|---|---|
| Table socket heartbeat (`ping`) | every 20 000 ms | `web/app.js:3531-3533` |
| Socket reconnect after an unexpected close | 1800 ms | `web/app.js:3546-3549` |
| Presence poll | every 5000 ms; every 1500 ms while queue status is `waiting`/`offer`, the player is in a tournament, or has a challenge out | `web/app.js:5770-5777` |
| Spectator "follow" retry | 4000 ms | `web/app.js:3149-3152` |

A queued player who stops polling presence for 30 s is removed from the queue (A7.3); invitations, challenges and the player list depend on the same 30 s window. Someone waiting for a Puzzle Rush is dropped after only **8 s** without asking (`/api/presence` or `GET /api/race`, A17.4).

### A6.3 Absolute timestamps

`void_offer.expires_at`, the queue offer's and a challenge's `expires_at`, a split's `ends_at`, and emote `expires_at` are server epoch seconds. No endpoint returns the server's current time. Emotes also carry `remaining_ms`; the move clock (`clock.left`), a race (`starts_in`, `remaining`) and the limited-time windows (`opens_in`, `closes_in`) are already relative seconds. The others are not, so a countdown needs a clock-skew estimate (for example from the HTTP `Date` response header) or accepts device-clock error. See A13.

---

## A7. Presence, invitations, queues

### A7.1 `POST /api/presence` — the polling hub

`server.py:3998-4075`. Body `Presence` (A2.3): `{username (required), avatar?, visible?}`.

Side effects of each call:

1. If the session is **not** seated at a table: `avatar` becomes its avatar, and, unless it is a signed-in account with a saved display name, `username` becomes its display name (so a guest's name and everyone's avatar reach the server through this poll). Errors: `422` name, `422` avatar.
2. `online_until = now + 30`. With `visible: true`: `looking_until = now + 15` (suppresses queue and challenge pushes to this session, A12.3).
3. Signed in: the account's last-seen time and avatar are written (A6.1). This device's push subscription follows whoever is signed in now.
4. Expired or dead invitations and challenges are pruned; the queue is pruned and paired (A7.3); races advance, and being asked after keeps a waiting racer in (A17.4).

Response (every key always present):

```ts
type PresenceView = {
  available_lobbies: number     // tables that are not solo, have an open seat, and the caller is not seated at
  spectatable_games: number     // games in play the caller is not seated at, tournament matches aside, plus live tournaments (A8.1)
  players: {
    id: string                  // public_id — pass as player_id when inviting
    display_name: string
    avatar: string
    unique_name: string | null  // null for guests
    solo: boolean               // true: currently playing Golfbot or a puzzle (can still be invited)
  }[]
  invitations: Invitation[]     // invitations addressed to the caller
  invited: string[]             // public_ids the caller has a live invitation out to
  queue: QueueView              // A7.4
  challenges: ChallengesView    // A19.2
  race: RaceView                // {status: "off"} or the race the caller waits for or is in (A17.4)
  race_window: ModeWindow       // Puzzle Rush
  draft_window: ModeWindow & { released: boolean }   // Rule Draft
  tournament: { id: string, name: string, status: "open" | "live", room_id: string | null } | null
  queue_size: number            // sessions in the Ranked queue, caller included
  quick_queue_size: number      // … the Quick Play queue
  draft_queue_size: number      // … the Rule Draft queue
  race_waiting: number          // players in races still gathering or counting down
  notifications_unread: number  // A23
  username: string              // the session's display name as the server has it now
}
type ModeWindow = {
  open: boolean                 // can be joined now
  opens_in: number              // seconds until it is released (0 once it has been)
  closes_in: number             // seconds until it goes (0 once it has)
  days: number                  // how long it is out for (7)
}
type Invitation =
  | { id: string, host: string, lobby: PublicRoom }
  | { id: string, host: string,
      tournament: { id: string, name: string, format_name: string, ranked: boolean,
                    best_of: number, series_mode: "wins" | "points", house_rules: boolean } }
```

| Key | Detail | Source |
|---|---|---|
| `players` | every other session that is online (`online_until > now`), is not seated with other people (a seat at a non-tournament solo table does not count), is not in an open/live tournament, and is not the caller's own account. Sessions of one account collapse to one entry. | `server.py:3824-3842`, `4052-4056` |
| `invitations[].host` | table invitation: the host's seat name. Tournament invitation: the host entrant's name, or `Host` | `server.py:4033-4043` |
| `race_window`, `draft_window` | on a debug server `open` is always true and `opens_in` 0. `draft_window.released` is **false** today on every other server, with `open: false`, `opens_in: 0`, `closes_in: 0`: show no sign of the mode (G) | `puzzle_race.py:30-38`, `rule_draft.py:40-49` |
| `tournament` | the open or live tournament the caller is entered in. `room_id` is the caller's match table once it has been created (then fetch `/api/lobbies/{room_id}/state` and open the socket); null otherwise | `server.py:5521-5528` |
| `username` | lets a second device pick up a display name changed elsewhere | `server.py:4074` |
| `queue.notice`, `challenges.notice` | delivered once (popped when read). Show each as a toast | `server.py:3646`, `4147` |

### A7.2 Invitations

**Send — `POST /api/lobbies/{room_id}/invite`** body `{player_id}` (`server.py:4077-4083`, `4251-4267`): `404` lobby; `403` `Only the host of an open lobby can invite players.` (solo table, caller is not seat 0, or no open seat); `409` `That player is no longer available.` (not in the caller's current `players` list); `429` `Please wait before sending more invitations.` Returns `{"sent": true}`. Inviting the same player to the same table again while the invitation is live returns `{"sent": true}` without creating a second one or counting toward the limit. Tournament invitations use `POST /api/tournaments/{id}/invite` with the same body and results (A9.4).

**Invite a friend who is not on Golf — `POST /api/lobbies/{room_id}/invite-friend`** body `{unique_name}` (`server.py:4085-4114`): a push notification that opens the table (A12.4), also kept in the friend's History (A23). Nothing appears in `invitations`. `404` lobby; `403` `Only the host of an open lobby can invite players.`; `403` `Sign in to invite your friends.`; `404` `You can only invite your friends this way.`; `429` `Please wait before sending more invitations.`; `409` `{name} hasn't turned on notifications. They'll see your invite when they next open Golf.` (no device of theirs wants invites; the History entry was still made). Returns `{"sent": true}`.

**Lifecycle**: an invitation `{host, target, room | tournament, expires: now + 90}` exists only in memory. It disappears (`prune_invites`, `server.py:3810-3822`) when: 90 s pass; the table is gone, no longer `waiting`, or full; the tournament is gone, started, full, or the target entered a tournament; the target's session is gone; or the target sits at a table with other people. The target sees it in `invitations` on their next presence poll; the host sees the target's `public_id` in `invited`. There is no push for these invitations (only for `invite-friend` and challenges).

**Answer — `POST /api/invitations/{invitation_id}/respond`** body `InviteReply` (`server.py:4269-4284`):

- `404` `That invitation is no longer available.` (unknown, expired, or not addressed to the caller).
- `accept: false` → `{"declined": true}`; the invitation is deleted.
- `accept: true`, table invitation → joins exactly like A5.3 and returns the **snapshot**. A player seated at a solo table gets `409` `Leave your current table before creating or joining another.`: the client must `leave` that table first, then respond again (`tests/test_patch140.py:308-312`).
- `accept: true`, tournament invitation → enters the tournament (A9.4 join) and returns the **tournament view**.

### A7.3 The queues: Ranked, Quick Play, Rule Draft

One endpoint family, three queues told apart by `mode`; a session waits in **one at a time**. A match is a 1v1 table created by the server (`QUEUE_LOBBIES`, `server.py:3630-3634`; `seat_match`, `server.py:3724-3770`):

| `mode` | Table name | Table |
|---|---|---|
| `ranked` | `Classic golf match` | House rules, `best_of: 5`, `series_mode: "points"`, `first: "random"`, `rated: true` |
| `quick` | `Quick Play` | House rules, `best_of: null`, `series_mode: "points"`, `first: "random"`, `quick: true` (A16) |
| `draft` | `Rule Draft` | drafted rules, `best_of: null`, `series_mode: "points"`, `first: "random"`, `house_rules: false`, `quick: true`, `rule_draft: true` (A16) |

**`POST /api/queue/join`** body `QueueJoin` (`server.py:3661-3693`): `409` `Leave your multiplayer table before joining the queue.` (seated at a non-solo table that has not closed; a solo, puzzle or Tutorial table, and a closed one, are fine); `409` `Rule Draft is not out right now.` (`mode: "draft"` outside its window); `409` unique-name; `422` name / avatar; `503` `The queue is full. Try again shortly.` Sets the display name and avatar, `online_until = now + 30`, clears the last match's stale `matched` result, leaves any other queue, enqueues (keeping the original join time if already in this queue), clears any pending notice, pairs, and, only when newly joined, sends the "someone joined" push (A12.3). Returns the queue view **plus `counts`**.

**`POST /api/queue/leave`** (`server.py:3695-3700`) → `{"status": "off", "counts": …}`. An open offer involving the caller is cancelled; the other player stays queued and gets the notice `Your match was called off. Still looking for another player.`

```ts
// so the badges move at once: the same four numbers as in presence (also from /api/race/leave)
type QueueCounts = { queue_size: number, quick_queue_size: number, draft_queue_size: number, race_waiting: number }
```

**Pairing** (`prune_queue`, `server.py:3595-3628`; runs on every presence poll, queue join, offer reply and app page load):

- A queued session is removed when its session is gone, its `online_until` has passed (no presence poll for 30 s), it has sat down at a non-solo table, or it waits for Rule Draft and the mode's window has closed. When a closing window removes a player, the **opponent** of an open offer is the one told `Rule Draft has ended.`
- An offer unanswered for 60 s: **both** players are removed from the queue with the notice `The queue offer expired. Join again when you are ready.`
- Players without an offer are paired in join order **within the same queue**, skipping two sessions of the same account and pairs under a decline cooldown. Each pair gets an offer `{seats: [a, b], accepted: {}, expires: now + 60, mode}`.

**`POST /api/queue/offers/{offer_id}/respond`** body `InviteReply` (`username` is ignored here; `avatar` is applied on accept) (`server.py:3772-3796`):

- `404` `That queue offer is no longer available.`
- `accept: false`: the offer is deleted; both stay queued; the other player gets the notice `Your opponent declined. Still looking for another player.`; the pair is not matched again for 10 s and until one of them re-joins. Returns the caller's queue view.
- `accept: true`: `422` avatar; then the acceptance is recorded. When both have accepted: `503` `The server has too many tables. Try again shortly.`; `409` unique-name; each player is made to leave the table they are at (a solo game is abandoned); the match table is created and dealt; both sessions get `room_id` and a queue result; both leave the queue. Returns the queue view: `offer` with `accepted: true` for the first to accept, `matched` for the second.

The web client accepts offers by itself (`autoAcceptOffer`, `web/app.js:1320`, `1560`); see D1.

**`POST /api/queue/enter`** (`server.py:3798-3808`): returns the match table's snapshot when the caller has a queue result for the table in `session.room_id`; otherwise the stale result is dropped and `404` `There is no new queue match.` Idempotent (safe to retry; a second device can call it too). A challenge accepted for Ranked or Quick Play is entered the same way (A19.2).

### A7.4 Queue view

`queue_view`, `server.py:3636-3649`. Evaluated in this order:

```ts
type QueueView =
  | { status: "matched", room_id: string }
  | { status: "offer", id: string, opponent: string, mode: QueueMode, accepted: boolean, expires_at: number,
      lobby: { name: string, best_of: 5 | null, series_mode: "points", first: "random",
               house_rules: boolean, rules: Rules | {} } }      // {} for Rule Draft
  | { status: "waiting", notice: string | null, mode: QueueMode }
  | { status: "off", notice: string | null }                    // no `mode` key
type QueueMode = "ranked" | "quick" | "draft"
```

- `matched` is returned for as long as the session keeps its seat at that match table: the result is cleared when the player leaves the table (`server.py:5308-5309`) or joins a queue again. A client must treat `matched` with `room_id == session.room_id` as "already there" (the web client does, `web/app.js:1556-1560`).
- `offer.opponent` is the other player's display name; `accepted` is whether the caller has accepted; `expires_at` is server epoch seconds.
- `notice` strings (each delivered once): `Your match was called off. Still looking for another player.`, `The queue offer expired. Join again when you are ready.`, `Your opponent declined. Still looking for another player.`, `Rule Draft has ended.`
- The boot-data form (A1.10) of `waiting`/`off` has no `notice` key.

Queue lifecycle as a client sees it: `off` → (`join`) `waiting` → `offer` (accept within 60 s) → `offer` with `accepted: true` → `matched` → `POST /api/queue/enter` → snapshot → open the socket. Any of the notices returns the status to `waiting` or `off`.

Ranked table specifics (cross-references): `ratings`, `forfeit_mmr_loss` (A4.2); void offers (A5.11); forfeit on leave and after 180 s away (A5.10); the move clock (A15); rematch by mutual vote (A5.6); per-game `game_rating` and series `mmr` in `history` (A4.8); splits (A21).

---

## A8. Spectating

### A8.1 `GET /api/spectate`

`server.py:5122-5205`. What the Watch tab lists: every table with a game that is in play, **between the games of a series** (`round_over`), or whose series finished **less than 60 s ago** (showing who won). Solo, pass & play, debug and AI-vs-AI tables are included; puzzles and the Tutorial in play are not (one exception in A27). Tournament matches are included, with `tournament` set (the web client files them under their tournament's card, I).

Order: tables with one of your friends first; then the most recent move first. Each row is `PublicRoom` plus:

| Key | Type | Meaning |
|---|---|---|
| `round` | number | game number in the series |
| `turns` | number | completed turns |
| `scores` | `number[] \| null` | showing scores (`effect_totals`) of the game in play; null between games and once finished (then they are in `points`) |
| `finished` | boolean | the series has just finished |
| `champion` | `number \| null` | the winning seat, when `finished` |
| `ended_at` | `number \| null` | when it finished, else null |
| `watchers` | number | spectators connected |
| `streak` | `{current, draws} \| null` | solo non-tournament tables only: the player's win streak against Golfbot (`draws` is 0 outside Practice) |
| `started_at` | number | when the series began |
| `active_at` | `number \| null` | when anything last happened: the last move, else the deal |
| `moved_at` | `number \| null` | the last move; null before any |
| `wins`, `points` | number[] | the series so far |
| `mmr` | `(number \| null)[]` | per seat: MMR of signed-in players (and demo players); null for guests and bots |
| `friends` | boolean[] | per seat: one of your friends |
| `mine` | boolean | the caller is seated at this table |

`spectatable_games` in presence counts only games being played right now, without tournament matches, plus one per live tournament (`server.py:4049-4051`, `5126-5129`).

### A8.2 `POST /api/spectate/{room_id}`

`server.py:5207-5222`. No body. `404` lobby; `409` `You're playing at this table.`; `409` `That game has ended.` (no game, or `closed`). Any other table can be watched by id, puzzles included: a friend's Daily Puzzle is watched this way, from `room_id` in the friends list (A19.1). Records `watching = room_id` and the tokens of the players to follow, broadcasts the table, and returns the spectator snapshot (A4.1). A finished game can still be watched if the table is not closed (`round_over`, `finished`).

Then open the socket `/ws/{room_id}` (A3.5) and send `seat:N` to choose a seat.

### A8.3 What a spectator gets

- Snapshot with `spectator: true`, `viewer: 0`, empty `legal`, `near_rules: []`, no `forfeit_mmr_loss`; `ratings` present at Ranked tables.
- `odds` (A4.2): pushed in a second snapshot shortly after each table change, when `show_odds` is true.
- Spectators can send emotes (A5.9). They appear as `player: "spectator:<slot>"` with `seat`, `slot`, `name`.
- `action`, `preview`, `state`, void and leave endpoints answer 403 for a spectator.
- At a puzzle table the spectator's snapshot carries `puzzle` as the player's own does (their board, their marks), with `odds` null. At a Rule Draft table `draft` is seat 0's view: it shows seat 0's pair.
- Games watched to their end are counted for signed-in and guest players alike (Front row seat, Binge watcher; `server.py:906-916`).
- Players see `watchers` and `watchers_by_seat` change as spectators connect and switch seats. A spectator counts only while a socket is open.

### A8.4 `POST /api/spectate-follow`

`server.py:5224-5238`. No body. If the watched table still exists, is not `closed` and has a game → its spectator snapshot. Otherwise the server looks for another watchable table (game present, status `playing` or `round_over`, not all departed) where one of the originally watched players sits and has not left, and the caller is not seated; the newest one becomes `watching` and its snapshot is returned (different `id`: reconnect the socket to it). None → `404` `The players haven't started another game yet.` The followed players stay the ones from the original `POST /api/spectate/{id}`.

### A8.5 `POST /api/spectate-stop`

`server.py:5240-5244`. Clears the watching state, returns `{"stopped": true}`. The spectator socket is closed by the server (4403) on its next message; the client should close it itself.

---

## A9. Tournaments

A tournament is a bracket whose match-ups are played at ordinary 1v1 tables. The bracket lives in memory (`tournament.py`); a finished one is saved to the database (`server.py:5918-5923`). All updates are polled: there is no tournament socket.

### A9.1 Lifecycle

| `status` | Meaning |
|---|---|
| `open` | gathering players (the "lobby"); host can invite, remove, start |
| `live` | bracket drawn; matches are being played |
| `finished` | every match done; `champion` set (or null) |
| `cancelled` | the host left while `open`; treated as not found |

- Once a second the server reads every live tournament's tables into the bracket and creates the next tables (`advance_tournament`, `server.py:5902-5923`).
- Formats (`tournament.py:20-21`): `single` (`Single elimination`), `double` (`Double elimination`), `round_robin` (`Round robin`).
- Elimination brackets have a power-of-two size; with `fill: "ai"` empty places become AI entrants, with `fill: "byes"` they are byes (`players` entry `"bye"`; the opponent advances at once, match `note: "bye"`). Round robin with `fill: "ai"` adds one AI to make the field even; with an odd field one entrant sits out each round (`sitting_out`).
- AI entrant names, in order: `Golfbot`, `Birdie`, `Bogey`, `Eagle`, `Caddie`, `Mulligan`, `Fairway`, `Albatross`, `Divot`, `Sandy`, `Putter`, `Wedge`, `Tee`, `Driver`, `Rough`, `Bunker`, then `Golfbot {n}` (`tournament.py:24-25`, `109-112`).
- Seeding: `random` shuffles; `mmr` orders by rating (people before AIs on a tie). Seed 1 is the top seed; ratings and names are refreshed from the sessions at `start` (`server.py:5779-5784`).
- Double elimination: winners bracket `W`, losers bracket `L`, grand final `F1-1`; if the losers-side player wins it, a replay `F2-1` is created (`tournament.py:237-245`).

### A9.2 Tournament view

`Tournament.view()` (`tournament.py:353-371`) plus per-viewer additions (`server.py:5535-5558`).

```ts
type TournamentView = {
  id: string
  name: string
  status: "open" | "live" | "finished"
  format: "single" | "double" | "round_robin"
  format_name: string
  seeding: "random" | "mmr"
  fill: "ai" | "byes"
  ranked: boolean
  settings: {                        // what every match table is created with
    best_of: number                  // 1–9, odd
    series_mode: "wins" | "points"
    first: string                    // "random" when house_rules
    house_rules: boolean
    house_version: string | null
    rules: Rules
    score_preview: boolean
    show_odds: boolean
  }
  host: string                       // entrant id
  champion: string | null            // entrant id
  capacity: 32
  can_start: boolean                 // open, and ≥ 2 entrants (or 1 entrant with fill "ai")
  created_at: number
  started_at: number | null
  finished_at: number | null
  entrants: Entrant[]                // join order while open; seed order once started
  matches: Match[]                   // bracket order; [] while open
  sitting_out: { [round: string]: string }   // round robin: entrant id with no match that round
  standings: Standing[]              // [] while open
  you: { entrant: string | null, host: boolean, match: string | null, room_id: string | null }
  emotes?: { entrant: string, id: EmoteId, sequence: number, age: number }[]   // only while status is "open" or "finished"
}
type Entrant = {
  id: string                         // "e1", "e2", …
  name: string
  avatar: string | null
  ai: boolean
  seed: number | null                // null until started
  rating: number                     // MMR used for seeding
  withdrawn: boolean
  out: boolean                       // eliminated (or withdrawn)
  player_id: string | null           // stats id; null for an AI
}
type Match = {
  id: string                         // "{bracket}{round}-{index}", e.g. "W1-1", "L2-1", "F1-1", "R3-2"
  bracket: "W" | "L" | "F" | "R"
  round: number                      // 1-based within its bracket
  index: number                      // 1-based within its round
  label: string
  players: [string | null, string | null]   // entrant id, "bye", or null while unknown; position = "place" 0 / 1
  status: "pending" | "live" | "done"
  winner: 0 | 1 | null               // winning place; null when done = drawn (round robin only)
  score: [number, number] | null     // per place: games won (wins mode) or total points (points mode)
  note: "bye" | "forfeit" | "awarded" | null
  room_id: string | null             // the match's table once created
  live?: {                           // only while status is "live" and the table exists
    game: number                     // game number in the match
    wins: [number, number]           // per place
    points: [number, number]
    scores: [number, number] | null  // showing scores of the game in play; null between games
    watchers: number
  }
}
type Standing = { id: string, played: number, wins: number, draws: number, losses: number,
                  points: number, seed: number | null, score: number }
```

- `label` (`tournament.py:340-351`): round robin `Round {n}`; `Grand final`, `Grand final replay`; losers bracket `Losers round {n}`, `Losers final`; winners bracket `Final`, `Semifinal`, `Quarterfinal`, earlier `Round {n}`, and `Winners final` for the last winners round of a double-elimination bracket.
- `standings` (`tournament.py:303-328`): `score` = wins + draws / 2; `points` = total card points over matches that reported them. Round robin order: highest `score`, then fewest `points`, then seed. Elimination order: champion first, then fewest losses, most wins, seed. Byes are not counted.
- `you.match` / `you.room_id`: the caller's live match and its table, when there is one.
- `emotes`: what its players are saying in the lobby or at the end, each for 4 s. `age` is seconds since it was sent (2 decimals), so an emote seen late is shown from where it is. The latest one per entrant. Polled, like everything here.
- A finished tournament no longer in memory is served from its saved view with `can_start: false` and `you: {entrant, host: false, match: null, room_id: null}` (`server.py:5682-5688`); its matches carry no `live` and it has no `emotes`.

### A9.3 Lists

**`GET /api/tournaments`** (`server.py:5572-5595`): open and live tournaments, live first, then newest.

```ts
type TournamentRow = {
  id: string, name: string, status: "open" | "live" | "finished",
  format: string, format_name: string, ranked: boolean,
  entrants: number,                 // count
  host: string,                     // host's name ("" if unknown)
  champion: string | null,          // champion's name
  live: number,                     // matches being played
  settings: TournamentView["settings"],
  mine: boolean,
  created_at?: number,              // /api/tournaments only, with the next four:
  started_at?: number | null,
  active_at?: number | null,        // the last move at any of its tables, or the last match to begin or end; null before the start
  watchers?: number,                // everyone watching one of its matches now
  friends?: number,                 // how many of your friends are entered
  finished_at?: number | null       // /api/tournament-history only
}
```

**`GET /api/tournament-history`** (`server.py:5617-5631`): the newest 50 finished tournaments, `status: "finished"`, `live: 0`, `mine` = the caller's player id is among the entrants. `409` unique-name for a signed-in account without one.

### A9.4 Endpoints

All need a session. `404` `That tournament is no longer available.` for an unknown or cancelled id (except the saved-view fallback of the GET).

| Endpoint | Body | Behaviour and errors |
|---|---|---|
| `POST /api/tournaments` (`server.py:5633-5655`) | `TournamentSettings` = `Settings` plus `format` (`single`\|`double`\|`round_robin`, default `single`), `seeding` (`random`\|`mmr`, default `random`), `fill` (`ai`\|`byes`, default `byes`), `ranked` (default false); `name` default `Golf Tournament`; `best_of` strict integer 1–9 odd, default 1, **not nullable** (`server.py:230-238`). `game_type` is accepted but ignored. | `409` leave-old; `409` `Leave your current tournament before hosting another.`; `503` `The server has too many tournaments. Try again later.`; `422` name/avatar/rules; `409` unique-name. `ranked: true` forces House rules. The caller becomes entrant `e1` and host; leaves its queue. Returns the view (`status: "open"`). |
| `GET /api/tournaments/{id}` (`server.py:5679-5689`) | – | the view; a saved finished tournament if not in memory |
| `POST /api/tournaments/{id}/join` (`server.py:5691-5708`) | `Join` | already entered → the view. `409` `This tournament has already started.`; `409` leave-old; `409` `Leave your current tournament before joining another.`; `422` name/avatar; `409` unique-name; `409` `You are already in this tournament on another device.`; `409` `A tournament holds up to 32 players.` Leaves its queue. `via` is accepted and ignored (A5.3). Returns the view. Invite link (client-built): `{origin}{base}tournament/{id}` (`web/tournament.js:171`). |
| `POST /api/tournaments/{id}/invite` (`server.py:5710-5718`) | `{player_id}` | `403` `Only the host can do that.`; `409` `This tournament is not taking players.` (not open, or 32 entrants); then as A7.2 (`409`, `429`). Returns `{"sent": true}`. |
| `POST /api/tournaments/{id}/leave` (`server.py:5720-5749`) | – | Returns `{"left": true}` always. Open + host: the tournament is cancelled for everyone. Open + other: the entrant is removed. Live: the caller's table is left (forfeit), the entrant is withdrawn (every remaining match of theirs goes to the opponent), and the bracket advances. |
| `POST /api/tournaments/{id}/remove` (`server.py:5757-5770`) | `{entrant}` (entrant id, 1–16 chars) | `403` host only; `409` `That entrant cannot be removed.` (not open, unknown entrant, or the host). Returns the view. |
| `POST /api/tournaments/{id}/start` (`server.py:5772-5787`) | – | `403` host only; `409` `A tournament needs at least two players.` Draws the bracket, creates the first tables. Returns the view (`status: "live"`). |
| `POST /api/tournaments/{id}/matches/{match_id}/award` (`server.py:5789-5812`) | `{winner: 0 \| 1}` (the winning **place**) | `403` host only; `409` `That match cannot be awarded.` (not live, unknown match, already done, or a place still unknown). If the match table is open it is closed (`status: "closed"`, broadcast). The match is recorded with `note: "awarded"`. Returns the view. |
| `POST /api/tournaments/{id}/emote` (`server.py:5657-5677`) | `Emote` (A5.9) | `403` `Only the tournament's players can emote here.`; `409` `Emotes are for the lobby and for once the tournament is over.` (while `live`); `403` the two emote gates of A5.9. Shown beside the player's name for 4 s. Returns the view. |

### A9.5 How matches are played

`start_match`, `server.py:5842-5900`. When a match has both players known and free, the server creates its table, named `{tournament name}: {label}`, with the tournament's `settings`, deals it (`status: "playing"`, phase `setup`), and marks the match `live` with `room_id`.

| Pairing | Table |
|---|---|
| two people | a normal 1v1 table; first-listed entrant in seat 0. `rated: true` (with `ratings`, MMR and game ratings) when the tournament is `ranked`. |
| a person and an AI | a **solo** table: the person in seat 0, the AI (under its entrant name) in seat 1 played by Golfbot. `tournament.slots` is `[1, 0]` when the AI is the first-listed entrant; the `first` policy `host`/`guest` is mirrored accordingly. |
| two AIs | `ai_match: true`, `solo: true`, nobody seated; the server plays both sides; anyone may spectate. Not saved to match history. |

- **Players are moved, not asked**: before seating, each person is taken out of their queue and made to leave whatever table they hold (`vacate`, `server.py:5835-5840`); then `session.room_id` is set to the match table. No socket message or push announces it. The client learns it from `/api/presence` → `tournament.room_id` (or the view's `you.room_id`), then loads `/api/lobbies/{room_id}/state` and connects the socket.
- A person whose session no longer exists when their match is due is withdrawn (`server.py:5844-5847`).
- Snapshot `tournament` = `{id, match, slots, name, label}`. `rematch` → `409` `A tournament match is played once.`; void offers → `409`; `set_rules` is never legal.
- Elimination matches must produce a winner: a points series level after `best_of` games plays extra games. Round-robin matches may end drawn (`winner: null`).
- Matches between two people are on the move clock (A15); a person against an AI is not.
- Between games the table is `round_over`: both players may send `next_round`; after 45 s the server deals anyway.
- **Result** (`match_outcome`, `server.py:5822-5833`): a completed series reports the champion's place with `score` and points. A table that closed early (a player left, was absent 180 s, or the table is gone) is a `forfeit` to the other place; absence also withdraws the absent entrant from the whole tournament (`server.py:5429-5430`, `5814-5820`). Leaving a match table through `POST /api/lobbies/{id}/leave` forfeits that match only; `POST /api/tournaments/{id}/leave` forfeits everything still to come.
- When the bracket finishes, `status: "finished"`, `champion` is set, and the view is saved (later visible through `GET /api/tournaments/{id}` and `/api/tournament-history`). Match tables of people (not AI-vs-AI) are saved to match history with `tournament: {id, name, label, match}` (`match_history.py:155-157`).

---

## A10. Accounts and preferences

Accounts are optional. A guest is a full player identified by its session cookie (`browser:` id). An account is a Google identity plus a permanent unique name; the server stores the Google subject id, the unique name, the display name and a creation time, and no email or photo (`accounts.py:33-51`, `GOOGLE_SIGNIN.md:18`).

### A10.1 Session view — `GET /api/session`

`server.py:2303-2313`, `3107-3129`. Also returned by sign-in, logout, unique-name (with one key more, A10.3) and rename.

```ts
type SessionView = {
  username: string                 // display name
  room_id: string | null           // table the session last sat at, if it still exists (may be closed)
  avatar: string
  account: { id: string, unique_name: string | null, display_name: string | null } | null
  google_client_id: string         // "" when sign-in is not configured
  csrf_token: string
  google_nonce: string
  patch: string                    // server's current patch, "1.7.0"
  race_window: ModeWindow          // Puzzle Rush: released, open, gone (A7.1)
  draft_window: ModeWindow & { released: boolean }   // Rule Draft (A7.1)
  player_id: string                // "account:<id>" or "browser:<id>"
  preferences: { [key: string]: string | number | boolean } | null   // null for guests and for accounts that never saved
}
```

`GET /api/session` additionally: runs cleanup, creates the session if needed (A1.3), sets the cookie, and replaces `google_nonce` with a new one **if a sign-in has used the current one** (`server.py:3124-3125`). An unused nonce does not expire.

`username` is at most 12 visible characters (A2.1). `preferences` values are always flat (A10.5).

`google_client_id` comes from the `GOLFBOT_GOOGLE_CLIENT_ID` environment variable, else `client_id` in `data/google-signin.json` (`server.py:2203-2207`). It is a Google **Web application** OAuth client id (`GOOGLE_SIGNIN.md:3`, `7`).

### A10.2 Sign in — `POST /api/auth/google`

`server.py:3131-3179`. Body `{credential: string (1–8192), csrf_token: string}`: `credential` is a Google **ID token** (JWT).

What the server verifies (`verify_google_token`, `accounts.py:15-26`):

1. `google.oauth2.id_token.verify_oauth2_token(credential, request, audience=client_id)`: Google's signature, expiry, and that the token's `aud` equals the configured **web client id** (one string).
2. `iss` is `accounts.google.com` or `https://accounts.google.com`.
3. `sub` is a non-empty string.
4. The token's `nonce` claim equals the session's `google_nonce` (constant-time compare).

Sequence and errors:

| # | Step | Failure |
|---|---|---|
| 1 | session | `401` `Open the home page to create a session.` |
| 2 | CSRF | `403` `Refresh the page and try again.` |
| 3 | table check: allowed while not seated, or while seated at one's own **guest Practice** table in status `playing`/`round_over` (the game is then adopted by the account); any other seat blocks | `409` `Leave your current table before changing sign-in.` / `409` `Your Classic match is starting. Please wait a moment.` |
| 4 | sign-in configured | `503` `Google sign-in is not available yet. You can play as a guest.` |
| 5 | rate limit (8 attempts / 60 s; counted from here on) | `429` `Please wait a minute before trying again.` |
| 6 | nonce not used already | `401` `Refresh the page to sign in again.` |
| 7 | token verification (any failure) | `401` `Google sign-in could not be verified. Please try again.` |
| 8 | nonce unchanged and still unused after verification | `401` `Refresh the page to sign in again.` |
| 9 | the table situation of step 3 unchanged | `409` `Your table changed. Please try signing in again.` |

On success (`server.py:3151-3179`):

- The nonce is consumed (`nonce_spent`). A further sign-in needs a new nonce: call `GET /api/session` (it issues one because the old one is spent). A **failed** attempt does not consume it.
- Any previous account login of this cookie jar is revoked; the account for this Google subject is created if new (no unique name yet) and a 30-day login token is issued as the `golf_account` cookie.
- Display name: if the account has a saved one, the session takes it; otherwise the session's current name is saved to the account (until the unique name is chosen, which replaces it: A10.3).
- A guest Practice game in progress moves to the account (streak carried over when it is at least as long, `progression.py:558-590`), and the table is broadcast.
- Returns the session view (`account` set, `player_id` now `account:…`, `preferences` loaded).

A new account has `unique_name: null` and cannot sit at a table until it chooses one (A10.3); Practice sign-in adoption is the one exception that works before the name is chosen (`server.py:2328-2332`).

### A10.3 Unique name — `POST /api/account/name`

`server.py:3181-3207`, `accounts.py:78-94`. Body `AccountName` = `{unique_name: string (3–12 chars), invited_by?: string | null (≤25 chars), csrf_token}`.

- The name is trimmed and lower-cased, then must match `[a-z0-9_]{3,12}`. Uniqueness is case-insensitive. Accounts named before 1.5.1 may hold names of up to 24 characters: do not reject or truncate them.
- Errors: `403` CSRF; `401` `Sign in with Google first.`; `422` `Use 3–12 letters, numbers or underscores for your unique name.` (the dash is an en dash, U+2013); `422` `Please sign in again.` (account row missing); `422` `Your unique name is permanent. Your display name can change each game.` (already has a different one); `422` `That unique name is already taken.` A body shorter than 3 or longer than 12 characters fails pydantic first (array-detail 422).
- Re-sending the name the account already has succeeds.
- **The display name becomes the unique name** (a new account starts with it; it can be changed at once). Re-sending the same unique name therefore also resets the display name.
- `invited_by`: the unique name in the player invite link that brought this player to Golf, if one did. The two become friends outright and the inviter is credited with a sign-up (A19.3). An unknown name is ignored.
- Returns the session view plus `invited_by: {unique_name, display_name} | null` (who they were made friends with). If the caller is at their Practice table its seat identity is updated and the table broadcast.

### A10.4 Display names

- **`POST /api/name`** (`server.py:3991-3996`) body `Join` (`avatar` and `via` are ignored): sets the session's display name; for a signed-in account also saves it as the account's display name (which then follows the account to every device: on each request the session's name is replaced by the account's, `server.py:2292-2293`). If the caller is seated, the seat's name changes at once (`version += 1`, broadcast). The name is cut to 12 visible characters (A2.1). `422` `Please enter a name without control characters.` Returns the session view.
- Other endpoints that set the display name from their `username` field: `POST /api/lobbies`, `/api/solo`, `/api/tournaments`, `/api/lobbies/{id}/join`, `/api/tournaments/{id}/join`, `/api/queue/join`, `/api/race/join`, `/api/tutorial`, `/api/challenges`, accepting an invitation or a challenge, choosing the unique name, and `/api/presence` (guests and accounts without a saved display name, when not seated).
- Display names are not unique; 1–12 visible characters after the checks in A2.1.
- **`GET /api/account/display-names`** (`server.py:3253-3271`): `401` `Sign in with Google first.` Returns `{"names": string[]}`: every display name this account has used (saved names plus names it played under in saved games), most recently used first, without the current one.

### A10.5 Preferences — `POST /api/account/preferences`

`server.py:3961-3971`, `accounts.py:105-122`. Body `{preferences: object}`.

- `401` `Sign in to save your settings to your account.` (guests cannot save).
- The object must be flat: every key a string, every value a string, number or boolean. Otherwise `422` `Settings must be simple values.` (null, arrays and nested objects are rejected).
- `json.dumps(preferences)` longer than 6000 characters → `422` `Too many settings to save.`
- The whole blob replaces the previous one. The server does not interpret any key. Returns `{"saved": true}`.
- Read back as `preferences` in the session view. The key set is defined by the web client (see E). Your Deck's choices are kept in it too, as one string; the server's own copy of them is separate (A20.2).

### A10.6 Logout — `POST /api/auth/logout`

`server.py:3273-3282`. Body `{csrf_token}`. `403` CSRF; `409` `Leave your current table before changing sign-in.` (any held seat blocks, Practice included). Revokes the login token, deletes the `golf_account` cookie, issues a new nonce, returns the session view (`account: null`; `username` unchanged; `player_id` back to `browser:…`).

---

## A11. Read-only data endpoints

### A11.1 Rules catalog — `GET /api/rules`

`server.py:3284-3296`, `game.py:83-106`, `rule_help.py`. No session. Array of 22, in this order:

```ts
type RuleInfo = { key: string, name: string, title: string, description: string }
```

| `key` | `name` | `title` | In House rules (v14) | Since |
|---|---|---|---|---|
| `royal_pairs` | `J-J / Q-Q: bonus swap` | `Queen-Queen and Jack-Jack bonus swaps` | yes | |
| `angel_numbers` | `Angel numbers` | `Angel numbers` | yes | |
| `king_queen` | `King-Queen: color scoring` | `King-Queen Column` | yes | |
| `holdem` | `Hold 'em` | `Hold 'em` | **no** (until 1.7.0: yes) | |
| `v10` | `V10 engine` | `V10 engine` | yes | |
| `tricky_straights` | `Tricky straights` | `Tricky straights` | **no** (until 1.7.0: yes) | |
| `ripped_five` | `Ripped 5` (was `The ripped 5`) | `Ripped 5` | yes | |
| `roman_fives` | `V2` | `V2` | yes | |
| `beggars` | `Beggars Will be Choosers` | `Beggars Will be Choosers` | no | |
| `four_kind` | `Fantastic 4` (was `4 of a Kind`) | `Fantastic 4` | no | |
| `poisoned_card` | `Poisoned Card` | `Poisoned Card` | yes | |
| `suited_rows` | `Suited rows` | `Suited rows` | yes | |
| `all_in_color` | `All in red/black` | `All in red/black` | yes | |
| `socialism` | `Socialism` | `Socialism` | no | 1.7.0 |
| `capitalism` | `Capitalism` | `Capitalism` | no | 1.7.0 |
| `colorblind` | `Colorblind` | `Colorblind` | no | 1.7.0 |
| `interlocking_tens` | `Interlocking 10s` | `Interlocking 10s` | no | 1.7.0 |
| `peeking_nines` | `Peeking 9s` | `Peeking 9s` | no | 1.7.0 |
| `burn_card` | `Burn a card` | `Burn a card` | no | 1.7.0 |
| `v3` | `V3` | `V3` | no | 1.7.0 |
| `royal_rows` | `Royal rows` | `Royal rows` | no | 1.7.0 |
| `v_color` | `V-Color` | `V-Color` | no | 1.7.0 |

`title` and `description` are read from `RULES.md` (the `### ` heading and the **first paragraph** of the section carrying `<!-- rule: key -->`; a rule's sub-rules, listed after it, are the client's own text), with `**` and backticks removed and whitespace collapsed (`rule_help.py:6-21`). Fetch the descriptions from the endpoint rather than copying them.

`Rules` everywhere is a dict with exactly these 22 boolean keys (`game.py:55-78`, `157-163`), plus, at a Rule Draft table only, the string `royal_only` (`"J"` or `"Q"`, A16.3). Decode it leniently: games saved by older patches have fewer keys (missing = off).

How the scoring rules count (the numbers behind `scores` and `effects`, `scoring.py`):

| Rule | Effect |
|---|---|
| column pair (always on) | two equal ranks in a column are worth 0 |
| `v3` | a V of three cards of one rank: each is worth 0 |
| `ripped_five` | the 5 of diamonds and one uncancelled 5 in the other row are worth 0 |
| `king_queen` | a K-Q column is worth 5 (same colour) or 15 |
| `roman_fives` | a V totalling 10: final score ÷ 2, and **÷ 4 with both** (since 1.5.2) |
| `v10` | 10, J, Q on a V: final score ÷ 5, once |
| `angel_numbers` | 666 / 888: opponents × 6 / × 8; 777 / 999: own ÷ 7 / ÷ 9 |
| `holdem` | −5, once |
| `tricky_straights` | the row's rightmost card's points: rising adds them to every opponent, falling takes them off you |
| `suited_rows` | the row's middle card's points: red adds them to every opponent, black takes them off you |
| `royal_rows` | a K-Q-J row in any order: +2 to every opponent per red card, −2 to you per black card |
| `v_color` | a one-colour V: its lowest card's points: red adds them to every opponent, black takes them off you |
| `colorblind` | all four suits in the hand: −4 |
| `all_in_color` | six red: opponents × 2; six black: own ÷ 2 |
| `poisoned_card` | first to go out: +1 |

Additions come first, then multiplications, then divisions, rounded up (`game.py:306-319`).

### A11.2 Avatars — `GET /api/avatars`

`server.py:3288-3300`, `avatars.py:24-49`. No session. `{"default": "club", "avatars": Avatar[]}`:

```ts
type Avatar = { id: string, name: string, icon: string, selectable: boolean, shared: boolean,
                rules: [], bonuses: [], abilities: [] }
```

| `id` | `name` | `icon` (SF Symbol name) | `selectable` | `shared` |
|---|---|---|---|---|
| `tree` | `Tree` | `tree.fill` | true | false |
| `bird` | `Bird` | `bird.fill` | true | false |
| `dog` | `Dog` | `dog.fill` | true | false |
| `cup` | `Cup` | `cup.and.heat.waves.fill` | true | false |
| `fork` | `Fork` | `fork.knife` | true | false |
| `club` | `Golfer` | `figure.golf` | true | true |
| `cat` | `Cat` | `cat.fill` | true | false |
| `fish` | `Fish` | `fish.fill` | true | false |
| `hare` | `Hare` | `hare.fill` | true | false |
| `tortoise` | `Tortoise` | `tortoise.fill` | true | false |
| `ladybug` | `Ladybug` | `ladybug.fill` | true | false |
| `golfbot` | `Golfbot` | `gamecontroller.fill` | false | false |
| `puzzlebot` | `PuzzleBot` | `puzzlepiece.fill` | false | false |

Order is the picker order. `rules`, `bonuses`, `abilities` are reserved and always empty. `golfbot` is Golfbot's avatar (`BOT_AVATAR`) and `puzzlebot` the one it wears at puzzles (`PUZZLE_BOT_AVATAR`); neither can be chosen. Any number of players may wear the same avatar (`server.py:4959`). The avatar a session uses is whatever it last sent in a request's `avatar` field; in the session it is in-memory only (reset to `club` after a restart, so the client must keep it and send it). For a signed-in account the last one worn is also remembered, for how **others** see them: friends, boards, profiles, the puzzle board (`friends.py:120-124`, `server.py:3844-3861`).

### A11.3 Match options — `GET /api/match-options`

`server.py:3291-3304`, `match_settings.py:12-14`. No session.

```json
{
  "house_rules": {"royal_pairs": true, "angel_numbers": true, "king_queen": true, "holdem": false, "v10": true,
                  "tricky_straights": false, "ripped_five": true, "roman_fives": true, "beggars": false,
                  "four_kind": false, "poisoned_card": true, "suited_rows": true, "all_in_color": true,
                  "socialism": false, "capitalism": false, "colorblind": false, "interlocking_tens": false,
                  "peeking_nines": false, "burn_card": false, "v3": false, "royal_rows": false, "v_color": false},
  "house_version": "14",
  "first": "random",
  "patch": "1.7.0"
}
```

`house_version` is a string. `first` is the first-player policy House-rules tables always use.

### A11.4 Patch notes — `GET /api/patch-notes`

`server.py:3306-3308`, `patches.py`. No session. `{"current": "1.7.0", "patches": Patch[]}`, newest first. Versions present: `1.7.0`, `1.6.0`, `1.5.4`, `1.5.3`, `1.5.2`, `1.5.1`, `1.5.0`, `1.4.0`, `1.3.0`, `1.2.0`, `1.1.2`, `1.1.1`.

```ts
type Patch = {
  version: string
  intro?: string                                                          // only 1.5.0: one line above the headings
  rules: { revisions: string[], additions: string[] }                     // empty from 1.4.0 on
  changes: string[]                                                       // empty from 1.4.0 on
  sections?: { title: string, notes: string[] }[]                         // 1.4.0 and later
  labels?: { revisions: string, additions: string, changes: string }      // only 1.3.0: headings for the three lists
}
```

### A11.5 Match history — `GET /api/history`

`server.py:3310-3325`, `match_history.py:131-227`. Session required.

| Query | Type | Default | Meaning |
|---|---|---|---|
| `offset` | integer ≥ 0 | `0` | rows to skip |
| `kind` | `pvp` \| `solo` \| `tournament` | none | `solo`: games against Golfbot outside tournaments; `tournament`: tournament matches; `pvp`: everything else; omitted: all |
| `mine` | boolean | `false` | only matches the caller played: in this browser or, signed in, under their account on any device |
| `limit` | integer 1–50 | `50` | page size |

Response: `{"matches": SavedMatch[], "next_offset": number | null}`: up to `limit` matches, newest finished game first; `next_offset` = `offset + limit` when more exist. Without `mine` it lists **everyone's** saved matches. A series voided before any game was finished is saved but never listed.

```ts
type SavedMatch = {
  id: string                       // match id (one series)
  lobby_name: string
  names: string[]
  solo: boolean
  best_of: number | null
  rules: Rules
  house_rules: boolean
  house_version: string | null
  patch: string
  series_mode: "wins" | "points"
  game_type: "1v1" | "many"
  participants: (Participant | null)[]
  avatars?: string[]               // per seat (1.5.0)
  local?: boolean                  // always false here: pass & play is not saved (1.5.0)
  rated?: boolean                  // a Ranked series (1.5.0)
  quick?: boolean                  // Quick Play or Rule Draft (1.5.3)
  rule_draft?: boolean             // Rule Draft (1.7.0)
  voided?: boolean, voided_at?: number | null   // a Ranked series both agreed to void (1.5.3)
  tournament: { id: string, name: string, label: string, match: string } | null
  started_at: number
  updated_at: number
  status: "finished" | "ended" | "abandoned" | "in_progress" | "interrupted"
  winner: number | null            // series champion seat
  wins: number[]
  series_leaders: number[]         // seats that share the result when there is no single winner
  rounds: GameResult[]             // A4.8
  points: number[]
  last_game_ended_at: number
  viewer: number | null            // the caller's seat in this match (by session cookie or account), null if they did not play
  mmr?: (number | null)[]          // only with mine=true: each seat's MMR now; null for bots and empty seats
}
```

`status` (`match_history.py:159`): `finished` = series complete or has a champion; `ended` = open-ended table that everyone left; `abandoned` = closed early; `in_progress` = still being played; `interrupted` = was in progress when the server restarted. Matches saved by older patches may lack newer keys (`participants`, `tournament`, `game_type`, per-game `first`, `timeline`, …): decode every key except `id`, `names`, `rounds` as optional. Pass & play, debug-bot, demo, puzzle and Tutorial tables are never saved.

### A11.6 Stats — `GET /api/stats`

`server.py:3327-3377`, `player_stats.py`. Session required.

| Query | Type | Default | Meaning |
|---|---|---|---|
| `player` | string ≤ 64 | the caller's player id | whose stats |
| `opponent` | string ≤ 64 | `bot:golfbot` | head-to-head opponent; an **empty string** means no comparison |
| `enabled` | repeated rule key | none | only games with this rule on |
| `disabled` | repeated rule key | none | only games with this rule off |
| `house_rules` | boolean | `true` | only House-rules games |
| `patch` | string ≤ 32 | none | only games of this patch |

With **neither** `player` nor `opponent` given, every guest is one shared player: the caller's own `browser:` id too is read as `guests` (`player_stats.py:18-31`, `251-255`). As soon as either is given, guests are kept apart and a `browser:` id means that one guest (`server.py:3347-3349`). The ranking (`leaderboard`) always folds guests into one row.

Errors: `422` `Choose valid, non-conflicting rule filters.` (unknown key, or a key in both lists); `422` `Turn off House rules to choose custom rule filters.` (`house_rules` true with any rule filter); `422` `Choose a patch from the available history.`; `422` `That player has no saved results.`; `422` `That comparison player has no saved results.` (rare: the server first retries with no comparison, so an unknown opponent usually gives `comparison: null`); `422` `Choose two different players to compare.`; `409` unique-name.

```ts
type Stats = {
  players: PlayerProfile[]                 // everyone with saved results, plus the caller and Golfbot
  leaderboard: StatsStanding[]             // best game win rate first; guests folded into one row
  player: StatsEntry | null
  comparison: StatsEntry | null
  patches: string[]                        // newest first; "legacy" = games saved before patches were labelled
  filters: { enabled: string[], disabled: string[], house_rules: boolean, patch: string | null }
}
type PlayerProfile = {
  id: string, username: string, unique_name: string | null, is_bot: boolean,
  display_names: string[], is_guest: boolean,
  label: string,                           // "@unique", "Name (guest)", "Golfbot (solo CPU)", "Guest"
  guests?: number                          // only on the folded Guest row of `leaderboard`
}
type StatsStanding = { profile: PlayerProfile } & Pick<Summary,
  "rounds" | "round_wins" | "round_losses" | "round_draws" | "round_win_rate" | "completed_matches"
  | "match_wins" | "match_losses" | "match_draws" | "match_win_rate" | "average_points">
type StatsEntry = {
  profile: PlayerProfile
  overall: Summary
  head_to_head: Summary | null
  ratings?: { series: Rating, game: Rating }      // accounts only; `series` is MMR
  records?: { [recordKey: string]: object }       // `player` only: the records this player holds (A11.7), unfiltered
}
type Rating = { rating: number, rd: number, provisional: boolean, wins: number, draws: number, losses: number }   // this split's
```

The numbers include Quick Play and Rule Draft games (they count in stats, never towards records or boards). On a debug server a `demo:` player answers with a reduced `overall` (A25).

`Summary` (`player_stats.py:198-238`); "rounds" are single games, "matches" are series; rates are 0–1 or null when there is no data:

| Key | Meaning |
|---|---|
| `rounds`, `round_wins`, `round_losses`, `round_draws`, `round_win_rate` | games matching the filters and their results |
| `completed_matches`, `match_wins`, `match_losses`, `match_draws`, `match_win_rate` | finished series whose every game matches the filters |
| `unfinished_matches` | series with matching games that did not finish |
| `ambiguous_matches` | series skipped because the player could not be told apart from another seat |
| `total_points`, `average_points`, `average_opponent_points`, `average_advantage` | points (lower is better); advantage = own − opponents' average |
| `average_turns`, `known_turn_games` | average game length over games that recorded it |
| `known_first_games`, `first_games`, `first_rate`, `first_wins`, `first_win_rate`, `later_games`, `later_wins`, `later_win_rate` | how often the player had the first turn and results with and without it |
| `average_move_seconds`, `timed_turns` | seconds per timed turn |
| `average_rules_in_play`, `known_modifier_games`, `unknown_modifier_games` | average active rule instances at the end of a game |
| `best_round`, `worst_round` | lowest / highest single-game score |
| `known_activation_games`, `unknown_activation_games` | games with activation records |
| `rule_activations` | 22 entries `{key, name, games, rate, wins, win_rate, subrules}`, in catalog order |
| `rule_activations[].subrules` | the parts a rule is broken into, each `{key, name, games, rate, wins, win_rate}` over the games that recorded parts; `[]` for a rule with none. Parts (`game.py:115-126`): `royal_pairs` `queens` `Queen-Queen`, `jacks` `Jack-Jack`; `angel_numbers` `666`, `777`, `888`, `999`; `king_queen` `same` `Same color`, `mixed` `Different colors`; `holdem` `flush` `Flush`, `straight` `Straight`, `full_house` `Full house`, `four_kind` `Four of a kind`; `tricky_straights` `up` `Ascending`, `down` `Descending`; `beggars` `right` `Guessed right`, `wrong` `Guessed wrong`, `passed` `Passed`; `four_kind` `moved` `Moved into columns`, `kept` `Left in place`; `suited_rows` `red` `Red row`, `black` `Black row`; `all_in_color` `red` `All red`, `black` `All black`; `v_color` `red` `Red V`, `black` `Black V` |
| `known_subrule_games` | games that recorded parts |

### A11.7 Leaderboards and records — `GET /api/leaderboards`

`server.py:3379-3448`, `progression.py:599-676`, `records.py`. Session required.

```ts
type Leaderboards = {
  pvp: PvpRow[]            // everyone with a rated series THIS SPLIT, highest MMR first
  solo: SoloRow[]          // all-time solo streaks, best streak first (earliest reached first on a tie)
  puzzles: PuzzleRow[]     // Rule Puzzle points, most first (earliest reached first on a tie)
  patch: string
  split: { number: number, starts_at: number | null, ends_at: number }   // the Ranked split under way (A21)
  records: Records
  personal: PersonalRecords | {}
}
type PvpRow = {
  id: string, label: string, avatar: string | null, mmr: number, provisional: boolean,
  wins: number, draws: number, losses: number, win_rate: number | null,   // series results, this split
  game_rating: number, games: { wins: number, draws: number, losses: number },
  rd?: number,             // absent on the Guest row
  guests?: number          // Guest row only: how many guests it stands for
}
type SoloRow = {
  id: string, label: string, avatar: string | null, best_streak: number, best_at: number | null,
  current_streak: number, draws_in_row: number,       // after one draw the run is on notice; a second ends it
  wins: number, draws: number, losses: number, win_rate: number | null,
  guests?: number
}
type PuzzleRow = {
  id: string, label: string, avatar: string | null, points: number, level: number, puzzles: number,
  best_score: number | null, top3_score: number | null,   // percentages, 1 decimal
  at: number | null, guests?: number
}
```

All guests are folded into one row with `id: "guests"`, `label: "Guest"`: on the PvP and Solo boards MMR and game rating are averaged and streaks are the best any guest holds (`progression.py:599-625`); on the Puzzles board the row is the one guest furthest along (`server.py:3417-3426`). Signed-in players show the display name and avatar they have **now** (`server.py:3844-3861`, `3402-3411`). Debug servers add three demo rows to `pvp` (A25).

`records` (`build_records`, `records.py:605-626`). Every value is an object or null; every object with an `id` can also carry `avatar?: string | null` (the holder's). `at` is epoch seconds (may be null). `id` is a player id; `label` a display name. **Quick Play and Rule Draft games never count** (`records.py:19-22`). Titles are the web client's card headings and are given only to identify each key:

| Key | Web title | Shape | Meaning |
|---|---|---|---|
| `highest_mmr` | Highest MMR | `{id, label, mmr, at, patch}` | highest MMR ever reached, in any split |
| `pvp_streak` | Best PvP win streak | `{id, label, streak, at}` | most 1v1 games against a person won in a row |
| `comeback` | Biggest comeback | `{id, label, points, scores, opponents, at}` | most points a game's winner was ever behind |
| `games_today` | Most games today | `{id, label, games}` | most games finished since server-local midnight |
| `most_modifier` | Most common rule | `{key, name, games, active, activations, rate}` | most activated rule (never `poisoned_card`) |
| `least_modifier` | Least common rule | same | lowest activation rate; null with fewer than 2 rules |
| `comeback_modifier` | Comeback rule | `{key, name, wins}` | rule most often in play for a come-from-behind winner (never `poisoned_card`) |
| `modifiers_in_game` | Most rules in play on one hand | `{id, label, count, rules, at}` | `rules` = rule names |
| `yapper` | Biggest yapper | `{id, label, emotes}` | most emotes sent |
| `longest_pvp` | Longest 1v1 game | `{turns, players, scores, ids, id, label, at}` | `id`/`label` = winner (null if drawn) |
| `bogey` | Bogey monster | `{id, label, points, scores, at}` | highest single-game score |
| `lowest` | Lowest score | `{id, label, points, scores, at}` | lowest single-game score |
| `party` | It's a party | `{count, players, ids, seats, at}` | most signed-in players at one table |
| `most_time` | Most hours played | `{id, label, seconds}` | time in games |
| `ai_vs_players` | CPU vs. all players | `{id: "bot:golfbot", label: "Golfbot", bot_points, player_points, games}` | totals over all solo games |
| `luck` | Luck of the draw | `{id, label, games, first, rate}` | highest share of random first turns (≥ 20 games) |
| `gospel` | Spreading the gospel | `{id, label, count, at}` | most people who **signed up** through the player's invite link (A19.3) |
| `spectacle` | Quite the spectacle | `{count, players, scores, ids, id, label, at}` | most-watched game |
| `recruit` | Newest recruit | `{id, label, unique_name, at}` | newest account with a unique name |
| `upset` | David vs. Goliath | `{id, label, opponent, gap, ratings, points, winner, at}` | series won from furthest behind on rating; `ratings` = `[winner's, loser's]` going in |
| `connected` | Well connected | `{id, label, count, at}` | most friends |
| `daily_streak` | Daily Puzzle streak | `{id, label, count, at}` | most days in a row with the Daily Puzzle finished |
| `always_in_play` | – | `string[]` | rule names excluded from "most common": `["Poisoned Card"]` |

`personal` (`personal_records`, `records.py:575-602`): the caller's own best at each, `{}` with no id, else an object with `id` and one entry per record above, each null or shaped like the matching record, with these differences: `most_modifier` is `{key, name, activations}`; `vs_cpu` replaces `ai_vs_players`: `{bot_points, player_points, games}`; `recruit` is `{at}` (when the player joined); `least_modifier` is `{key, name, games, active, rate}`. For `bot:golfbot` (through a profile, A22) the keys are `id`, `vs_people: {wins, draws, losses, games}`, `pvp_streak`, `comeback`, `games_today`, `most_modifier`, `modifiers_in_game`, `longest_pvp`, `bogey`, `lowest`, `most_time` (`records.py:522-572`), or `{}` before it has played.

### A11.8 Player card — `GET /api/player-card?player={player id}`

`server.py:3450-3456`, `records.py:509-519`. Session required. `player` is required (≤ 64 chars), a player id such as a snapshot's `player_ids[seat]`.

```ts
type PlayerCard = {
  id: string
  mmr: number | null            // null if not rated this split
  provisional: boolean
  pvp_streak: number            // best 1v1 win streak
  current_pvp_streak: number    // the 1v1 win streak they are on now
  seconds_played: number
  records: { [recordKey: string]: object }   // the records this player holds or took part in
}
```

`records` keys are drawn from: `highest_mmr`, `pvp_streak`, `comeback`, `games_today`, `modifiers_in_game`, `most_time`, `yapper`, `longest_pvp`, `bogey`, `lowest`, `party`, `ai_vs_players`, `luck`, `gospel`, `spectacle`, `recruit`, `upset`, `connected`, `daily_streak` (`records.py:497-506`).

No `401` beyond the session, and no error for an unknown player: they get nulls and zeros. Everything here is also in the profile (A22).

---

## A12. Push

Only **Web Push** exists (VAPID + `pywebpush`); there is no APNs code.

### A12.1 Endpoints

| Endpoint | Body | Result |
|---|---|---|
| `GET /api/push/key` (`server.py:3017-3023`) | – | `{"key": "<VAPID public key>"}`: base64url without padding of the uncompressed P-256 point. `404` `Notifications are not available on this server.` when `pywebpush` is not installed. |
| `POST /api/push/subscribe` (`server.py:3025-3049`) | `{subscription: object, …switches}` (below); `subscription` is a browser `PushSubscription.toJSON()` | `422` `That is not a push subscription.` unless `subscription.endpoint` is a string starting with `https://` and `subscription.keys` is an object. Stores the endpoint, keys, switches and whose device it is **for this session token** (one subscription per session; a new one replaces it; any other session's entry with the same endpoint is deleted, so a device has one). Returns `{"ok": true}`. |
| `POST /api/push/unsubscribe` (`server.py:3051-3063`) | none, or `{endpoint?: string \| null}` | forgets this session's subscription, and any other entry with that `endpoint`. `{"ok": true}` |

The switches (`server.py:2991-2999`). **A key left out takes its default**, so always send all seven:

| Key | Default | Sends |
|---|---|---|
| `turn` | true | "Your turn" (A12.2) |
| `queue` | false | someone joined the **Ranked** queue (A12.3) |
| `casual` | false | someone joined **Quick Play, Rule Draft or a Puzzle Rush** (A12.3) |
| `records` | true | a record won or lost (A12.4) |
| `invites` | true | a friend's invitation to their table (A12.4) |
| `challenges` | true | a friend's challenge (A12.4) |
| `drops` | false | a new Ranked split, or a limited-time mode released (A12.4) |

Key handling (`server.py:2382-2405`): the VAPID key pair is generated on first use and kept in `data/push-keys.json` (`{private: PEM, public: base64url}`). Subscriptions are kept in memory and written to `push-subscriptions.json` beside the database, keyed by session token, so they survive a restart as long as the client keeps its cookie (`server.py:1186-1203`, `2407-2412`). Each remembers its player (`player`), updated by presence when someone else signs in on the device (`server.py:4021-4025`); that is how pushes reach an account's devices after a restart (`subscriptions_for`, `server.py:2516-2524`). The VAPID `sub` claim is `https://<request host>` of the last subscribe call, or `https://localhost` (`server.py:3047-3048`, `2423`). Pushes are sent with TTL 120 s on a worker thread; a `404`/`410` from the push service deletes the subscription (`server.py:2414-2432`).

### A12.2 "Your turn" (`notify_turn`, `server.py:2443-2461`)

Evaluated after **every** table broadcast.

Sent when all of these hold:

1. The table is `playing` and the phase is not `setup` or `over`.
2. The seat that must act (`decision_player`: this includes a Beggars guess, a four-of-a-kind decision or an ability on someone else's turn) is a person with a subscription whose `turn` is true.
3. This token has not already been processed for this turn. The turn key is `{room id}|{games finished}|{turns}|{seat}`; it is remembered **before** the next check, so a turn that begins while the player is looking is never pushed later, even if they then leave.
4. None of the seat's sockets is in front: every socket of that token at this table is marked away (`hidden`) or there is none.

Payload (JSON, exactly these keys):

```json
{"title": "Your turn in Golf", "body": "{table name}: it's your move.", "tag": "golf-turn", "url": "lobby/{room_id}"}
```

`url` is relative to the app base. The service worker shows `title`/`body`, uses `tag` so a newer notification replaces the older one (with `renotify`), and opens or focuses `{base}{url}` on tap (`web/sw.js:91-126`). It is not sent for the opening flips or a Rule Draft, though both are on a clock.

### A12.3 "Someone joined" a queue (`notify_queue`, `server.py:2463-2498`)

Evaluated when a session **newly** joins a queue, and on every `POST /api/race/join`. Sent to every stored subscription with the right switch (`queue` for Ranked, `casual` for the other three), except:

- the joiner, anyone already in any queue, and anyone in a race still gathering or counting down;
- a subscriber whose session is live and who (a) is seated at an open non-solo table, or (b) polled presence with `visible: true` in the last 15 s, or (c) is the same account as the joiner;
- a subscriber notified of **this** queue less than 600 s ago.

A subscriber whose session no longer exists in memory (after a restart) is still notified.

| Queue | `title` | `body` | `tag` | `url` |
|---|---|---|---|---|
| Ranked | `Join a ranked match!` | `{joiner} joined the Ranked queue. Join now to play them.` | `golf-queue` | `""` |
| Quick Play | `Join a Quick Play match!` | `{joiner} joined the Quick Play queue. Join now to play them.` | `golf-queue-quick` | `""` |
| Rule Draft | `Join a Rule Draft match!` | `{joiner} joined the Rule Draft queue. Join now to play them.` | `golf-queue-draft` | `""` |
| Puzzle Rush | `Join a Puzzle Rush!` | `{joiner} joined a Puzzle Rush. Join now to race them.` | `golf-queue-race` | `""` |

### A12.4 Records, friends, splits and modes

Each of these is **also kept in the player's notification History** (A23), whether or not any device is sent it. Unlike A12.2 and A12.3 they go to every device of the player that wants them.

| Event | Switch | `title` | `body` | `tag` | `url` | Source |
|---|---|---|---|---|---|---|
| the player takes a record | `records` | `Record broken!` | `You now hold {record}.` | `golf-record-{record}` | `aces` | `server.py:2526-2538` |
| someone takes the player's record | `records` | `Record lost` | `{name} took your {record} record.` (`Someone` with no name) | `golf-record-{record}` | `aces` | same |
| a friend invites them to a table (`invite-friend`, A7.2) | `invites` | `{name} invited you to play!` | `Join them at {table name}.` | `golf-invite-{room_id}` | `lobby/{room_id}` | `server.py:4104-4113` |
| a friend challenges them (A19.2) | `challenges` | `{name} challenged you!` | `To {what}. Open Golf to answer.` with `{what}` = `a Ranked series`, `Quick Play` or `a Puzzle Rush` | `golf-challenge` | `""` | `server.py:4181-4190` |
| a Ranked split begins | `drops` | `Split {n} has started!` | `Ranked MMR has reset. Play Ranked to climb the new leaderboard.` | `golf-split` | `""` | `drops.py:21-33` |
| Puzzle Rush is released | `drops` | `Puzzle Rush is out now!` | `A limited-time mode: Race others to the most puzzle points in a minute.` | `golf-ltm-puzzle_rush` | `""` | `drops.py:15-32` |
| Rule Draft is released (not while `RELEASED` is false) | `drops` | `Rule Draft is out now!` | `A limited-time mode: Draft your rules before every game, two at a time.` | `golf-ltm-rule_draft` | `""` | same |

- Records that push: Highest MMR, Best PvP win streak, Biggest comeback, Most games today, Most rules in play on one hand, Biggest yapper, Bogey monster, Lowest score, Most hours played, Luck of the draw, Spreading the gospel, David vs. Goliath, Well connected (`server.py:2501-2506`). Holders are compared within 5 s of each saved match or friendship made or lost; the first look after a start only takes the holders in, so a change during a restart is never told (`server.py:2540-2556`, `2590-2602`).
- A challenge is pushed only when no session of the friend had Golf in front in the last 15 s; a challenge to someone looking appears in their presence poll instead (A19.2).
- Splits and modes: each is announced once ever (`drops-announced.json`), within a minute of its start.

There are no other notifications (none for table invitations to someone online, queue offers, friend requests, tournament matches, flags, the Daily Puzzle or rematch requests).

---

## A13. What a native client needs changed or added on the server

Everything below marked **Recommendation** is a suggestion, not something the source does today. "No change needed" means the current server already works for a native client that follows the stated rule.

### A13.1 Browser assumptions and the minimal change for each

| # | Assumption in the server | Where | Native client today | Recommendation |
|---|---|---|---|---|
| 1 | **Cookie-only auth for HTTP.** The session is read only from the `golf_session` cookie; the account only from `golf_account`. | `server.py:2288-2290`, `3114`, `3121` | Works: `URLSession` stores and returns both cookies (both carry `Max-Age`, so they persist across launches). Use one base path (`/golf/`), because the cookies are scoped to `Path=/golf/`. | No change needed. Optional **Recommendation**: also accept the token from a request header (for example `Authorization: Bearer <token>`) in `session_for`, `open_session` and the socket handler, so the client can keep the token in the Keychain instead of the cookie store. |
| 2 | **Cookie-only auth for the WebSocket.** The handshake must carry the `golf_session` cookie. | `server.py:6021` | `UNVERIFIED:` whether `URLSessionWebSocketTask` attaches cookies from `HTTPCookieStorage` to the upgrade request. If it does not, set the `Cookie` header on the `URLRequest` by hand (`golf_session=<token>`). Check with a test socket: a missing cookie shows as a refused handshake. | No change needed if the header can be set. The optional header fallback of row 1 would cover the socket too. |
| 3 | **Sessions are created only by `GET /api/session` or an HTML page.** | `server.py:3111-3129`, `1211-1216` | Call `GET /api/session` at launch and after any `401` `Open the home page to create a session.` (server restart or 24 h idle). Then re-send name and avatar: both reset to `Player` / `club` in a re-created session. | No change needed. |
| 4 | **Same-origin check on POST/DELETE/PATCH and on the socket**: an `Origin` header must match `Host`. | `server.py:2250-2254`, `6017-6020` | Passes when no `Origin` is sent. `UNVERIFIED:` whether `URLSessionWebSocketTask` adds an `Origin` header by default; if it does and it differs from the host, the socket is refused. Either way the client can set `Origin: https://<host>` explicitly, which satisfies the check. | No change needed. |
| 5 | **Google sign-in audience is one Web client id.** `verify_oauth2_token(..., audience=client_id)`, plus a `nonce` claim equal to the session's `google_nonce`. | `accounts.py:15-26`, `server.py:3144-3148` | The ID token an iOS app obtains must therefore have `aud` = the server's web client id (`session.google_client_id`) and `nonce` = `session.google_nonce`. `UNVERIFIED:` that the Google Sign-In iOS SDK can do both (a "server client id" setting that becomes the token's audience, and a caller-supplied nonce). Check by decoding a token from the SDK. An iOS OAuth client in the same Google Cloud project is needed regardless. | If the SDK can do both: no server change. Otherwise **Recommendation**: let `verify_google_token` accept a list of audiences (web id + iOS id), configured by a second setting such as `GOLFBOT_GOOGLE_IOS_CLIENT_ID`; keep the nonce check. |
| 6 | **The nonce is single-use and only renewed by `GET /api/session`.** | `server.py:3124-3125`, `3154` | Fetch `GET /api/session` immediately before starting each sign-in and use that `google_nonce` and `csrf_token`. The nonce no longer expires, but a restart or 24 h idle replaces the session and with it the nonce. | No change needed. |
| 7 | **CSRF token in five bodies** (A1.8). | `server.py:2318-2320` | Read `csrf_token` from the session view; it changes when the session is re-created. | No change needed. |
| 8 | **Web Push only.** Subscriptions must be `{endpoint: "https://…", keys: {…}}`; delivery is `pywebpush` with VAPID. | `server.py:2414-2432`, `3025-3049` | An iOS app cannot register a Web Push subscription. No notifications reach it. | **Recommendation**: add an APNs path beside the existing one. (a) `POST /api/push/apns` with `{device_token: string, environment: "sandbox" | "production"}` plus the seven switches of A12.1, stored per session token like web subscriptions (and removed by the existing `/api/push/unsubscribe`). (b) In `send_push`, branch on the subscription type and send through APNs (token-based auth: `.p8` key, key id, team id, bundle id as topic). (c) Map the existing payload unchanged: `title`/`body` → `aps.alert`; `tag` (A12.2–A12.4) → `apns-collapse-id` (Apple limits it to 64 bytes; every tag fits) and `thread-id`; `url` (`lobby/{room_id}`, `aces` or `""`) → a custom key the app routes on; TTL 120 s → `apns-expiration`. (d) Keep the conditions of `notify_turn`, `notify_queue`, `notify_record`, `announce_drops`, invites and challenges as they are, and drop a device token when APNs answers that it is no longer valid, as the 404/410 handling does now. |
| 9 | **"Is the player looking?" comes from the page.** Turn pushes are suppressed while any socket of the seat is not `hidden`; queue pushes while `visible: true` was polled in the last 15 s. | `server.py:2457-2458`, `2488`, `4019-4020`, `6041-6046` | Send `hidden` on the table socket when the app leaves the foreground and `visible` when it returns; send `visible: true` in `/api/presence` only while the app is active. A socket closed by iOS in the background also counts as "not looking". | No change needed. |
| 10 | **First-render data is embedded in HTML.** | `server.py:6083-6093` | Use `GET /api/session`, `/api/rules`, `/api/match-options`, `/api/avatars`, and the first `/api/presence` for the queue state (A1.10). | No change needed. |
| 11 | **Invite links are web page URLs**: `{base}lobby/{room_id}`, `{base}tournament/{tournament_id}` and, for a player, `{base}invite/{unique_name}` return the web app. | `server.py:6106-6128`; `web/app.js:2729`; `web/tournament.js:171` | The app can build and share the same URLs. `via: "link"` no longer does anything, but is harmless to send. Opening such a link on a phone opens the web app unless Universal Links are set up. | **Recommendation** (only if links should open the app): serve `/.well-known/apple-app-site-association` (JSON, no redirect) at the domain root listing `/golf/lobby/*`, `/golf/tournament/*` and `/golf/invite/*`. Two places need it: a route on the **outer** app (`server.py:6132`), and the Cloudflare tunnel ingress, which today forwards only `^/(golf|Golfgame)(/.*)?$` (`deploy/pi/tunnel.sh:39-43`). |
| 12 | **Absolute expiry times with no server clock.** `void_offer.expires_at`, the queue offer's and a challenge's `expires_at` are server epoch seconds; the browser compares them with its own clock. | `server.py:5469`, `3644` | Countdowns are off by the device's clock error unless the client estimates skew (the HTTP `Date` header is available on every response). | Optional **Recommendation**: add `remaining_ms` to all three objects, as emotes already have (`server.py:1459`). |
| 13 | **Debug mode is announced only in HTML** (`<html data-debug>`). | `server.py:6077-6082` | The app cannot tell a debug server from the API. Calling a debug endpoint on a normal server just returns `404` `Not found.` | Optional **Recommendation**: add `"debug": boolean` to the session view. |
| 14 | **Client and server ship together on the web** (asset hashes force the newest script); the API has no version negotiation. | `server.py:6094-6097` | A store-installed app can be older than the server. The only signal is `patch` in the session view and in each table. | **Recommendation**: add a small compatibility field to the session view (for example `min_app_version`) so an outdated app can ask for an update instead of mis-rendering new fields. Until then, decode unknown keys leniently. |
| 15 | **Background tabs keep polling; phones do not.** A queued session that stops polling presence for 30 s is dropped; a Ranked or tournament seat without a socket for 180 s forfeits; a Practice Golfbot stops while no socket is open; since 1.5.2 the move clock plays for a player who is gone, and since 1.5.0 an idle table is deleted after 15 minutes. | `server.py:3600`, `5423-5433`, `2612` | iOS suspends the app shortly after it leaves the foreground, so these timers run against it exactly as against a backgrounded mobile browser tab. | No server change recommended. The main design should decide what the app does on backgrounding (for example leave the queue, warn before leaving a Ranked table; what to show when the table is gone on return). |
| 16 | **`Cross-Origin-Opener-Policy`, `Referrer-Policy`, `/sw.js`, cookie `HttpOnly`/`SameSite`** exist for the browser. | `server.py:2262-2265`, `3065-3069` | Irrelevant to a native client. | No change needed. |
| 17 | **Error bodies come in three shapes** (string `detail`, array `detail`, plain text). | A2.1 | Decode all three; show the string `detail` verbatim; show `Check the form fields and try again.` for an array (as the web client does). | No change needed. |
| 18 | **Emote artwork versions are only in the page** (`emoteVersions`). | `server.py:6088`, `101-112` | The app bundles the emotes, or loads `static/emotes/{id}.png` without a version and revalidates with `ETag`. | Optional **Recommendation**: return the map from an API endpoint. |
| 19 | **Offline play is the server's own Python run in the browser** (`GET /api/offline`). | `offline_bundle.py:1-93`, `server.py:3071-3081` | A native app cannot use it as is; see J for what it must reproduce. | No change needed. |

### A13.2 Other server facts the app must work around (not browser-specific)

- **Avatar and guest name live in the in-memory session.** They are whatever the client last sent (`avatar` / `username` fields) and reset on restart. The client must keep them locally and send them (presence does this for a guest who is not seated).
- **`username` defaults silently to `Player`** in `Settings` and `InviteReply` (challenges included); omitting it renames the player (and a signed-in account's saved display name).
- **A closed table still holds its remaining players.** They must call `leave` before hosting, joining, signing in or out (A5.10).
- **Emotes, connection changes, odds, decks and race standings arrive without a `version` change** (A3.3).
- **A table nobody is connected to is deleted after 15 minutes** (A1.5), and a left puzzle at once: treat `404` on `/state` as "that table is gone", go home quietly, and do not retry.
- **Moves can be made for the player** (A15): a snapshot may show the viewer's own turn played without their action; `forced` says so.
- **The same request can fail for a limited-time reason** (`Rule Draft is not out right now.`, `Puzzle Rush has ended.`): drive the buttons from `race_window` / `draft_window`, not from dates in the app.
- **Every key may grow**: 1.5–1.7 added keys to the session view, presence, snapshots and history without any version signal.
- **`matched` stays in the queue view** for as long as the player sits at the match table (A7.4).
- **`/api/history` lists every player's matches** unless `mine=true`, and stats/leaderboards fold all guests into one `Guest`.

### A13.3 Possible store-policy gaps (outside the server contract; verify against current App Store rules)

- `UNVERIFIED:` whether App Review requires an in-app way to delete an account for apps that let users create one. The server has no account-deletion endpoint (accounts are only ever inserted, `accounts.py:54-63`).
- `UNVERIFIED:` whether offering Google sign-in obliges the app to offer another sign-in option such as Sign in with Apple. The server can only verify Google ID tokens and the accounts table requires a Google subject (`google_sub TEXT UNIQUE NOT NULL`, `accounts.py:33`); a second provider would need a new endpoint and a schema change.
- A privacy policy page exists at `{base}privacy` (`server.py:6102-6104`).

---

## A14. Open questions

1. **Refused socket handshake.** What does `URLSessionWebSocketTask` report when the server closes before accepting (A3.1)? Needed to tell "not seated / session expired" (re-fetch session and state) from a network failure.
2. **`URLSessionWebSocketTask` and cookies / `Origin`** (A13.1 rows 2 and 4).
3. **Google Sign-In on iOS**: can the ID token carry the web client id as `aud` and the server's nonce (A13.1 row 5)?
4. **Idle socket timeouts in front of the server.** Production runs behind a Cloudflare tunnel (`README.md:89`). `UNVERIFIED:` whether the proxy closes idle WebSockets; the web client's 20 s `ping` suggests keeping the same heartbeat.
5. **Session deleted while a socket is open.** `store.session(token)` in the socket loop raises if the session was cleaned up (`server.py:6050`, `1211-1214`); the socket would end abnormally rather than with 4403. Only reachable after 24 h without any request, so treat any socket failure as "re-fetch session, then state".
6. **Spectate list contents.** By code, pass & play, debug and AI-vs-AI tables (but not puzzles, nor a Tutorial in play: A27.2 quirk 6) appear in `GET /api/spectate` and in `spectatable_games` (A8.1). Confirm that listing someone's pass & play game is intended before copying it.
7. **`ready` action.** It is accepted only from seat 1 of a `waiting` table (`server.py:1976-1979`), and joining already sets `ready`. No current flow appears to need it; confirm with the menus appendix whether the web client ever sends it.
8. **Which server the iOS app targets during development.** Debug endpoints need `GOLFBOT_DEBUG`; sign-in needs the Google client configured for that host.
9. **Deployment note (not part of the contract).** The `Dockerfile` copies a fixed list of modules that leaves out most of what `server.py:31-57` imports (`rule_draft.py`, `drops.py`, `records.py`, `odds.py`, `glicko.py`, `tournament.py`, `puzzle.py`, `rule_puzzles.py`, `puzzle_race.py`, `flags.py`, `offline_bundle.py`, `claims.py`, `friends.py`, `splits.py`). `UNVERIFIED:` an image built from it should fail at import; irrelevant, since production runs from a checkout on the Pi (`docs/raspberry-pi.md`).

---

## A15. The move clock

New in 1.5.2's run-up (`69d5f46`). Drawing it is C1's; this is the contract.

**Which tables** (`Room.timed`, `server.py:594-601`): every table where people play each other on their own devices: hosted 1v1 and `many` tables, Ranked, Quick Play, Rule Draft, and tournament matches between two people. Not: any solo table (Golfbot, puzzles, the Tutorial, a tournament match against an AI), Pass & play, AI-vs-AI and demo tables. `move_seconds` is `90` at a timed table (in every state, before the deal too) and `null` elsewhere.

**When it runs** (`clock`, `server.py:627-658`). It runs while the table is `playing` and waits on a person, **and someone other than the one player it waits on has the table open**. With nobody else connected there is no clock (`clock: null`) and nothing is forced; it starts afresh at the full time when they come back. The waited-on player need not be connected.

| It waits for | `clock.seats` | Time | One clock for |
|---|---|---|---|
| a Rule Draft | every seat with picks still to make | 60 s | the whole draft |
| the opening flips | every seat with fewer than 2 cards up | 90 s | everyone's opening flips |
| a turn | `[decision_player]` | 90 s | every step of that turn (a flip, then a draw: one clock) |

When the decision passes to someone else inside a turn (a Beggars guess, a four of a kind, an ability), that is a new clock of 90 s for them, and another when it comes back.

```ts
clock: { seats: number[], left: number, paused: boolean } | null
forced: { seats: number[], version: number } | null
```

- `left`: seconds left when this snapshot was built (2 decimals, never below 0). Count down locally from the moment of receipt; every snapshot (each heartbeat included) corrects it.
- `paused: true` while a void offer is pending: the time stands still (`server.py:1735-1737`). Do not count down then.
- The server looks once a second, so a move is made up to about 1 s after `left` reaches 0 (`server.py:5443-5449`).

**Out of time** (`force_move`, `server.py:660-694`; `timeout_action`, `server.py:1698-1722`): the least there is to do is done, to the end of that player's turn:

| Waiting on | What is done for them |
|---|---|
| Rule Draft | one of each remaining pair, at random |
| opening flips | their first face-down cards, by index, until two are up |
| `choose` | draw, then discard it (a legal fallback move when there is nothing to draw) |
| `revealed` | end the turn |
| `drawn`, `drawn_revealed` | discard the drawn card |
| `guess` | a random rank |
| `arrange` | keep the layout |
| `socialism`, `peek`, `lock`, `burn` | a random legal pick |
| `bonus` | swap two of their own cards, two face-down ones if they have them |

`version` goes up by one for the whole forced turn, so several steps arrive in **one** snapshot. `forced` names the seats it was done for and the `version` of that snapshot; it stays in later snapshots until the next deal, so announce it only when `forced.version` is new. The seat's `long_waits` is set in the game's history entry (the Give me a min flag). Nothing else is lost by it: no forfeit, no rating penalty.

---

## A16. Quick Play and Rule Draft tables

### A16.1 What they are

Casual games between two people paired from a queue (A7.3), or a Quick Play challenge to a friend (A19.2). Quick Play arrived in 1.5.3 (`037b0b2`); Rule Draft is built but **not released** (`RELEASED = False`, `rule_draft.py:21`; `af9c190`). Both have `quick: true`; Rule Draft also `rule_draft: true`.

### A16.2 How they differ from a Ranked table

- `best_of: null`, `series_mode: "points"`: games go on one after another with a running total (`wins`, `points`). The status after each game is `round_over`, never `finished`, and `target` is null.
- The next game is dealt when **both** have sent `next_round`. Nothing deals it by itself. `rematch` is refused (A5.6). Void offers are refused (`You may offer once during each Ranked game.`).
- Nothing is rated: no `ratings`, `forfeit_mmr_loss`, `game_rating` or `mmr`.
- Leaving at any moment costs nothing and closes the table for both. A player with no open socket for 180 s has left (A5.10). The two messages are in A4.3.
- On the move clock (A15).
- Games are saved to Match history (`quick: true`) and counted in stats and flags, but never in records, leaderboards or streaks (`records.py:19-22`).

### A16.3 Rule Draft's draft

Each game is dealt with no rules; before anyone turns a card up each player is shown eight rules, two at a time, and keeps one of each two (`rule_draft.py:52-121`, `server.py:784-789`, `608-625`). The two pools never share a rule. Screens and words: G.

```ts
type DraftState = {
  pair: [string, string] | null   // the two draft keys in front of this viewer; null once done
  step: number                    // picks made by this viewer, 0–4
  steps: 4
  picks: string[][]               // per seat: the draft keys picked so far, the opponent's included
  done: boolean                   // the whole draft is over (both seats)
}
```

- `draft` is null at every other table. It stays, with `done: true`, for the rest of the game; the next deal starts a new one.
- Send `{action: "draft_pick", rule: <one of pair>, version}` (A5.6). The table is broadcast after each pick; the last pick puts all eight rules into `rules` and the opening flips can begin.
- **Draft keys** are the 22 rule keys with `royal_pairs` split in two, `royal_jacks` and `royal_queens`: 23 in all (`rule_draft.py:29-33`). `GET /api/rules` has no name or description for those two.
- In the rules that result, either or both of them turn `royal_pairs` on. With just one, `rules.royal_only` is `"J"` or `"Q"` and only that pair earns a bonus swap (`scoring.py:13-18`); with both, or at any other table, the key is absent.
- All four picks share one clock of 60 s (A15).
- **Quirk**: while a draft is unfinished `game.phase` is `setup` and `legal.flip` lists every card, yet a flip answers `409` `Draft your rules first: the cards are turned up once both of you have.` Gate on `draft && !draft.done`.
- On a debug server, joining the Rule Draft queue alone seats you at once against a bot called `Golfbot` that drafts at random; nothing is saved (`server.py:3689-3722`).

---

## A17. Puzzle tables and Puzzle Rush

Owner: F (rules of each mode, screens, levels, texts, motion). This section is the wire contract. Daily Puzzle: 1.5.0 (`7d97e0a`, `5d84b16`); Rule Puzzles: 1.5.1 (`a793eea`); Puzzle Rush: 1.6.0 (`6248e92`).

### A17.1 What every puzzle table has in common

- A solo table against PuzzleBot: `solo: true`, `names: [you, "PuzzleBot"]`, `avatars: [yours, "puzzlebot"]`, `player_ids: [null, "bot:puzzlebot"]`, `best_of: null`, `streak: null`, `score_preview` and `show_odds` false (previews answer 403, `near_rules` is empty), no move clock.
- **Your own `skins` entry is always `{}`** at a puzzle (seat 0 has no participant, `server.py:4507`): draw your own cards in your own deck from local state.
- Starts in phase `choose`, you first, some cards already face up. At a Rule Puzzle PuzzleBot's six cards are all face up, except at a `poisoned_card` puzzle, where only two to five of them are (`game.py:264-265`, `rule_puzzles.py:895-897`): draw what `visible` says. Played with the ordinary actions. The move that ends it sets `status: "finished"` and fills `puzzle.last`.
- Not in `/api/lobbies` or `/api/spectate`; can be watched by id (A8.2). Not saved to Match history.
- A place in a queue is kept while puzzling (not when racing). `leave` deletes the table at once.
- `puzzle.kind` is `"move"` for a Rule Puzzle (and a race); **absent** for the Daily Puzzle.

```ts
type DailyPuzzleState = {
  number: number                  // #1 was 2026-11-24
  day: string                     // "2026-12-18", the server's local date
  theme: { key: string, name: string, blurb: string, moves: number, face_up: number, rules: string[], house_rules: boolean }
  last: { score: number, bot: number, margin: number, won: boolean, drawn: boolean, new_best: boolean } | null
  best: number | null             // your best margin today (yours minus PuzzleBot's: lower is better)
  attempts: number                // started today, finished or not
  rank: number | null             // your place today, ties sharing it
  board: PuzzleBoardRow[]         // up to 50 at the table
}
type PuzzleBoardRow = {
  name: string, avatar: string | null, score: number /* best margin */, attempts: number,
  mine: boolean, friend: boolean,                // friend is always false in the table's snapshot
  id?: string,                                   // player id, opens their profile
  mmr?: number, provisional?: boolean            // only for players with a Ranked series this split
}
type RulePuzzleState = {
  kind: "move"
  rule: string                    // the one rule in play
  face_up: number                 // how many of your cards start face up
  difficulty?: "easy" | "medium" | "hard" | "expert" | "impossible"   // not in a race
  paid?: [number, number, number] // points for the best, 2nd and 3rd best move at that difficulty; not in a race
  count: number                   // puzzles dealt at this table
  last: RulePuzzleMarks | null
  house: string[]                 // the rules always in the pool
  addons: string[]                // the rules that can be chosen as add-ons
  race?: RaceView                 // Puzzle Rush only (A17.4)
}
type RulePuzzleMarks = {
  score: number, bot: number, margin: number     // as the hand ended
  rule: string
  loss: number                    // points given up on average against the best play (2 decimals)
  best: boolean                   // the best move was made
  top3: boolean                   // among the best three
  expected: number                // margin your play gives on average (1 decimal)
  best_expected: number           // … the best play
  played: string                  // your move in words, e.g. "Go fish then discard draw (4♣)"
  played_parts: Piece[]
  better: string | null           // the best move in words; null when you made it
  top: { text: string, parts: Piece[], value: number, place: number, yours: boolean }[]   // up to 3, best first
  place: number | null            // where yours came; null when two slips are told as one move
  moves: number                   // how many moves there were
  value: number                   // your move's average margin
  race_points?: number            // in a race, instead of the next three
  difficulty?: string
  stats?: RulePuzzleStats         // A17.3
  progress?: { total: number, earned: number, per_level: 10, level_step: 2, levels_per_step: 10 }
}
type Piece = string | { card: string }                                       // "4♣": draw with its suit
                    | { owner: 0 | 1, slot: number, card: string | null }    // a place in a hand
```

(`server.py:824-904`, `1561-1586`, `1496-1521`; `puzzle.py:141-154`, `291-298`, `350-362`; `rule_puzzles.py:215-280`, `612-648`, `1007-1050`.) All of `puzzle.last` reappears in every snapshot until the next deal.

### A17.2 Daily Puzzle

**`GET /api/puzzle?limit={1–50, default 5}`** (`server.py:4471-4481`) → `{number, day, hand, board, theme, players, moves, best, attempts, rank}`: `hand` = your six starting slots (`{visible, card}`); `board` = the top `limit` rows (with `friend`); `players` = how many have finished today, **at most 50**; the rest as above. No side effects.

**`POST /api/puzzle`** (no body, `server.py:4483-4517`) starts an attempt and returns the snapshot. If the session is already at its own Daily Puzzle table it deals again there (same table id, `version += 1`, no broadcast). At any other table: `409` `Leave your current table before starting the puzzle.`; **except** at one's own Rule Puzzle or Puzzle Rush table, where the request fails with a server error (`500`, plain text `Internal Server Error`, no `detail`) and the table is left as it was (`server.py:4487-4493` calls `start_puzzle()` with no puzzle to deal, `server.py:824-830`): `leave` first (A27). `503` `The server has too many tables.` Every start counts as an attempt. `retry` (A5.6) does the same from inside the table. No limit on attempts; the best margin counts.

PuzzleBot plays at Golfbot's pace (0.45 s a step). `game.bot_moves_left` / `game.puzzle_moves` say how long is left.

### A17.3 Rule Puzzles

**`POST /api/rule-puzzle`** (`server.py:4526-4562`) body `{addons?: string[]}` (≤ 40 keys; unknown ones are ignored) → snapshot of a new puzzle. Send the player's chosen add-ons **every time**: they are not stored on the server (the House rules are always in the pool, `rule_puzzles.py:47-54`). At one's own Rule Puzzle table the next puzzle is dealt there; otherwise `409` `Leave your current table before starting a puzzle.`; `503` `The server has too many tables.`; `503` `Could not make a puzzle just now. Try again.` It is normally instant (puzzles are made ahead), but one made on the spot can take several seconds: show a busy state. There is no `retry`.

**`GET /api/rule-puzzle`** (`server.py:4519-4524`) → `RulePuzzleStats`:

```ts
type RulePuzzleStats = { all: Scores, week: Scores }          // week: the last 7 × 24 h
type Scores = { puzzles: number, best: number, best_score: number | null,        // percent, 1 decimal
                top3: number, top3_of: number, top3_score: number | null }
```

Points and levels (`rule_puzzles.py:1053-1194`): a finished puzzle earns, by difficulty, best / 2nd / 3rd: easy and medium 3/1/1, hard 4/2/1, expert 5/2/1, impossible 10/3/1. Climbing a level costs 10 points at levels 1–10, 12 at 11–20, 14 at 21–30, and so on. `progress` gives the total **with this puzzle included** and what it earned; the client works out the level (F).

### A17.4 Puzzle Rush (a race)

A limited-time mode: open while `race_window.open` (A7.1). Two to eight players are dealt the same puzzles in the same order, each at a table of their own, for 60 s (`puzzle_race.py:40-46`). 3 points for the best move, 1 for another of the best three.

```ts
type RaceView =
  | { status: "off" }
  | { id: string, status: "gathering" | "countdown" | "running" | "over",
      duration: 60, min_players: 2, max_players: 8,
      players: { name: string, avatar: string, points: number, solved: number, best: number,
                 left: boolean, you: boolean, seat: number }[],    // in standing order; seat = order joined
      starts_in?: number,      // countdown only, seconds
      remaining?: number,      // running only, seconds
      place?: number,          // over only: your place, ties sharing it
      room_id?: string }       // your table, once you have one
```

| Endpoint | Behaviour and errors |
|---|---|
| `POST /api/race/join` body `Join` (`server.py:4719-4755`) | `403` `Puzzle Rush is not out yet.` / `403` `Puzzle Rush has ended.`; `409` `Leave your current table before joining a race.`; `422` name / avatar; `503` `Too many races are under way. Try again shortly.` Leaves every queue and any other waiting race, joins the race that is gathering or counting down (or starts one). Returns the race view. |
| `GET /api/race` (`server.py:4713-4717`) | the race you wait for or are in, else `{status: "off"}`. Asking (here or through presence) is being here: **8 s** without it while waiting in the queue and you are dropped. |
| `POST /api/race/leave` (`server.py:4757-4765`) | leaves the queue for a race (only before you have a table) → `{status: "off", counts}`. With a table, leave the table. |

Flow: `gathering` (one player, polling) → a second joins → `countdown` 5 s: **everyone is sat at a table at once** (`room_id` appears; the joiner gets it in the join answer, the others on their next poll), where more may still join → `running` 60 s → `over`. The tables are named `Puzzle Rush`; their snapshot's `puzzle.race` is this view, pushed to every racer when anyone's points change. Moves answer `409` `The race has not started yet.` / `409` `The race is over.` outside `running`. After each puzzle send `POST /api/rule-puzzle` for the next one (the race's own; `addons` is ignored); before the current one is finished, or once the race is not running, it answers the unchanged snapshot (`server.py:4697-4711`). If too few are left during the countdown it goes back to `gathering` at their tables.

Race puzzles never touch the player's own scores, points or level. The race advances only when somebody asks (a poll, `GET /api/race`, a join, a next puzzle): there is no server timer, so poll at the start and at the end of the time (`advance_races`, `server.py:4625-4662`).

A friend challenged to a race gets a private one for the two of you (A19.2). On a debug server a bot `PuzzleBot` joins a race with too few players.

---

## A18. The Tutorial's table

Owner: G (the coach, its words, the lessons). Added in 1.5.3 (`cf7c3d3`), house-rule lessons in 1.7.0 (`79d1087`).

**`POST /api/tutorial`** body `Join` (`server.py:4810-4842`) → snapshot. `409` `Leave your current table before starting the tutorial.`; `503` `The server has too many tables.`; `422` name / avatar; `409` unique-name. At the Tutorial's own table it deals a fresh game there. The table: `name: "Tutorial"`, `tutorial: true`, `solo: true`, no rules, `best_of: 1`, you first, `streak: null`. It is never saved to history; finishing it earns a flag (A20.1).

- The deal is the same every time (`server.py:1767-1789`). **During `setup` `game.discard` is `null`** and `draw_count` is one higher; when your second card is up the first discard appears, chosen to match one of your face-up cards (`server.py:1637`, `1664-1667`, `1822-1839`).
- Golfbot plays by a fixed simple rule, one step every 1.1 s, and sends no emotes.

**`POST /api/lobbies/{room_id}/tutorial-hold`** body `{hold: boolean}` (`server.py:4844-4857`) → `{"ok": true}`: Golfbot waits while the coach is being read, and goes on when released. `403` `Only the Tutorial's own table can hold Golfbot.` No broadcast. A client that never asks has a Golfbot that never waits.

**`POST /api/lobbies/{room_id}/tutorial-lesson`** (`server.py:4859-4882`) → snapshot, broadcast. Body:

```ts
{ lesson?: number | null, pause?: boolean, resume?: boolean }
```

| Body | Effect |
|---|---|
| `{lesson: n}` (0-based) | into lesson `n`, from the offer or from another lesson. Golfbot is **held**: release it with `tutorial-hold` |
| `{}` / `{lesson: null}` | turn the offer down, or out of the lessons: back to the Tutorial's finished game and its results |
| `{lesson: null, pause: true}` | the same, keeping the lesson in play to come back to (`tutorial_paused` = its index) |
| `{resume: true}` | back to the paused lesson as it was |

Errors: `403` `Only the Tutorial's own table has its lessons.`; `422` `There is no such lesson.`; `409` `There is no lesson to go back to.`; `409` `The house rules are taught once the Tutorial's game is over.`

Snapshot keys: `tutorial_offer` is true once the game is over, until a lesson is taken or the offer turned down. `tutorial_lesson` = `{index, count, rule, move, setup}`: `count` is 9 (one per House rule that has a lesson: `royal_pairs`, `angel_numbers`, `king_queen`, `v10`, `ripped_five`, `roman_fives`, `poisoned_card`, `suited_rows`, `all_in_color`), `move` = the slot of yours the discard is to be swapped onto, `setup` = the slots the coach points at. The server does **not** stop other moves in a lesson; the client must. A lesson is never recorded or played out: go on with the next `{lesson}`.

---

## A19. Friends, challenges and player invite links

Owner: H. Friends: 1.5.0 (`7d97e0a`); invite links: 1.5.2 (`841b1e5`); challenges: 1.6.0 (`619ddbe`).

### A19.1 Friends

**`GET /api/friends`** (`server.py:3894-3925`), polled. A guest, or an account with no unique name, gets `{"signed_in": false, "friends": [], "incoming": [], "outgoing": []}`.

```ts
type FriendsView = { signed_in: boolean, friends: Friend[], incoming: FriendRequestRow[], outgoing: FriendRequestRow[] }
type FriendRequestRow = { unique_name: string, display_name: string, since: number, id: string /* account:… */, avatar: string | null }
type Friend = { unique_name: string, display_name: string, since: number, id: string, avatar: string | null, mmr: number | null } & (
  | { status: "in_game", room_id: string | null, solo: boolean, points: number | null }   // room_id: watch it (A8.2); null between games
  | { status: "puzzle", room_id: string | null, points: number | null }                   // a puzzle, watchable while it is played
  | { status: "online", invite_id: string }       // pass as player_id to /invite
  | { status: "offline", last_seen: number | null })
```

Order: in game, puzzle, online, offline; then most recently seen; then name. `points` = the score showing on their tag now. A friend sitting at a finished or waiting table reads `online`; inviting them can still answer `409` `That player is no longer available.`

| Endpoint | Result and errors |
|---|---|
| `POST /api/friends` `{unique_name}` (`server.py:3927-3939`) | `{outcome: "requested" \| "accepted" \| "friends", unique_name}`: asking someone who has already asked you accepts. `403` `Sign in and choose your unique name to add friends.`; `404` `Nobody goes by @{name}.`; `409` `That's you!`; `409` `Your friends list is full.` (200 friends and requests) |
| `POST /api/friends/{unique_name}/accept` (`server.py:3941-3949`) | `{outcome: "accepted"}`; `404` `That friend request is no longer there.` |
| `DELETE /api/friends/{unique_name}` (`server.py:3951-3959`) | unfriend, decline, or take back a request: always `{removed: true}` |

There is no push or notice for a request: it shows in `incoming`.

### A19.2 Challenges

**`POST /api/challenges`** body `Challenge` (`server.py:4149-4191`): `403` `Sign in to challenge your friends.`; `404` `You can only challenge your friends.`; `403` `Puzzle Rush is not out right now.` (`mode: "race"`); `422` name / avatar; `409` `Leave your table before challenging a friend.` (seated with other people, or in a tournament; a solo table is fine); `429` `Please wait before sending more challenges.` One at a time: a new challenge replaces the last. Returns `{sent: true, online, notified, name, challenges}`: `online` = they are on Golf now, `notified` = a device of theirs was sent a push, `name` = how to call them.

```ts
type ChallengesView = { incoming: ChallengeRow[], outgoing: ChallengeRow | null, notice: string | null }
type ChallengeRow = { id: string, mode: "ranked" | "quick" | "race", from: string, to: string, avatar: string /* the challenger's */, expires_at: number }
```

- Both sides see it in presence `challenges` (incoming on **every** device of the account). It waits 300 s, for as long as the sender stays online and free to play; otherwise it silently disappears.
- `notice` to the sender, told once: `{name} didn't answer your challenge.` / `{name} declined your challenge.`
- **`POST /api/challenges/cancel`** → `{challenges}`.
- **`POST /api/challenges/{id}/respond`** body `InviteReply` (`server.py:4202-4249`): `404` `That challenge is no longer waiting.`; decline → `{declined: true}`. Accept: `409` `Leave your table before accepting a challenge.`; `503` `The server has too many tables. Try again shortly.`; `403` `Puzzle Rush has ended.` Both leave every queue and race and whatever solo table they are at, and are sat down at once: `ranked` / `quick` → `{queue: {status: "matched", room_id}}` (then `POST /api/queue/enter`); `race` → `{race: RaceView}`. The sender learns it from their next presence poll (`queue.status: "matched"`, or `race`).

### A19.3 Player invite links

A signed-in player's link is `{origin}{base}invite/{unique_name}`. Opening it on the web shows a welcome and signs the newcomer up.

- **`GET /api/invite/{unique_name}`** (`server.py:3229-3238`) → `{unique_name, display_name, avatar: string | null}`. `404` `That invite link isn't anyone's.`
- A **new** account passes the name as `invited_by` when it chooses its unique name (A10.3): the two become friends and the inviter gets a sign-up for Spreading the gospel.
- An **existing** account: `POST /api/invite/accept` body `{unique_name, csrf_token}` (`server.py:3240-3251`) → `{invited_by: {unique_name, display_name}}`: friends outright, no sign-up counted. `403` CSRF; `403` `Sign in and choose your unique name first.`; `404` `That invite link isn't anyone else's.` (unknown, or your own).

---

## A20. Flags, Your Deck and the time zone

Owner: H. Flags and decks: 1.5.0 (`5d84b16`, `96f7b69`); claims: 1.5.2 (`841b1e5`).

### A20.1 Flags (achievements)

**`GET /api/flags`** (`server.py:4392-4409`):

```ts
type FlagsView = {
  earned: string[]                         // flag names, sorted
  emotes: string[]                         // emote ids they unlock
  themes: string[]                         // "poker" | "pool" | "focus" | "night"
  cards: string[]                          // card design ids they unlock
  puzzle_card: string                      // "puzzle-7s": the one card Puzzle Master's design falls on for this player, earned or not
  progress: { [flag: string]: number }     // whole percent, all 36 flags
  share: { [flag: string]: number }        // percent of players who have it, 1 decimal
  unclaimed: string[]                      // earned but not claimed, oldest first
}
```

A flag's **name is its key** (`flags.py:267-384`), punctuation included (`Let's go gambling!`, `Chat disabled for 3s.`). Rewards are live the moment a flag is earned; claiming only records that its `Flag Complete!` popup was seen, on every device.

**`POST /api/flags/claim`** body `{flags: string[]}` (≤ 64) → `{claimed: string[], unclaimed: string[]}`; names not earned are ignored.

Guests earn flags too, under their `browser:` id; they do not follow them into an account. On a debug server every flag counts as earned (but `unclaimed` lists only those really earned).

### A20.2 Your Deck — `POST /api/deck`

Body `{choices: {[card]: design}}`, at most 52 (`server.py:5034-5061`). Replaces the whole choice; `{}` clears it. Always `{"ok": true}`: an entry the player may not have is **dropped silently**. Card codes: `A`, `2`–`10`, `J`, `Q`, `K` + `S H D C`. Designs any server offers (`server.py:139-143`): `ripped-5d`, `goose-q{s,c,h,d}`, `raccoon-j{s,c,h,d}`, `buck-k{s,c,h,d}`, `club-ac`, and `puzzle-{card}` (39 of them; a player may only have their own `puzzle_card`). All need their flag: Tear it up!, Silly Goose, Masked Bandit, A buck or two, Ace of Clubs, Puzzle Master (`flags.py:400-408`). The server does not check that a design matches the card it is put on.

Kept in the database across restarts (1.7.0, `ac63522`) and shown to everyone at the table through `skins` (A4.2); tables the player sits at are broadcast.

### A20.3 Time zone — `POST /api/clock`

Body `{zone: string}` (IANA name, ≤ 64 chars; `server.py:5026-5032`) → `{"ok": true}`; `422` `Unknown time zone`. Used only for `local_hours` in the games that follow (the flags Just one more game and Early bird). In memory only: **send it at every launch**, or those flags cannot be earned after a restart.

---

## A21. Ranked splits and the recap

Owner: H. Added in 1.5.2 (`841b1e5`); the recap in 1.6.0 (`e781873`).

### A21.1 Splits

- MMR and the game rating start over every 14 days, at 00:00 Eastern (`America/New_York`) between a Sunday and a Monday. Split 1 was everything before 2026-12-14; split 2 began then (`splits.py:17-49`). A split is named `Split {n}`.
- `GET /api/leaderboards` → `split: {number, starts_at: number | null, ends_at}` (`starts_at` is null for split 1). `pvp`, `ratings` (stats, snapshots) and `mmr` anywhere are the split's; `highest_mmr` is all-time.
- Everyone starts a split at 1000 and `provisional`. A rating is worked out from **all** of the split's results at once rather than step by step (`progression.py:24-37`, `glicko.py:94-117`); a win always raises it and a loss always lowers it (before rounding). `before` / `after` / `delta` in `history` are the numbers to show. The first decided series between two new players moves them ±130.

### A21.2 The recap of a finished split

**`GET /api/split/recap`** (`server.py:4446-4461`) → `{recap: SplitRecap | null}`; null before a split has ended, or when nobody played in the last one.

```ts
type SplitRecap = {
  number: number, ended_at: number
  players: number                   // rows its board had (guests as one)
  top: RecapRow[]                   // up to 3
  me: (RecapRow & { rank: number }) | null      // null: you sat it out
  next: { number: number, starts_at: number, ends_at: number }   // the split that followed
  seen: boolean                     // you have had your look (show the sheet only when false)
  preview: boolean
}
type RecapRow = { id: string, label: string, avatar: string | null, mmr: number, provisional: boolean,
                  wins: number, draws: number, losses: number, game_rating: number,
                  games: { wins: number, draws: number, losses: number }, guests?: number }
```

**`POST /api/split/recap/seen`** body `{split: number ≥ 1, csrf_token}` → `{"seen": true}`. Seen per account (any device), or per browser for a guest. `?preview=true` recaps the split under way, on a debug server only.

---

## A22. Profiles

**`GET /api/profile?player={player id}`** (≤ 64 chars, `server.py:3458-3529`), for another player or yourself. Owner: H. 1.5.0 (`7d97e0a`).

Everything in the player card (A11.8) plus:

| Key | Type | Meaning |
|---|---|---|
| `self` | boolean | this is you |
| `label` | `string \| null` | display name (accounts: now; guests: as they last played). Null for someone unknown |
| `unique_name` | `string \| null` | accounts only |
| `avatar` | `string \| null` | |
| `status`, `last_seen` | `"in_game" \| "puzzle" \| "online" \| "offline" \| null`, `number \| null` | accounts only; `last_seen` when offline |
| `friend` | `"self" \| "friend" \| "incoming" \| "outgoing" \| "none" \| "signin" \| null` | accounts only; `signin` when the viewer is a guest |
| `flags` | string[] | flags they have earned |
| `personal` | `PersonalRecords` | their own bests (A11.7) |
| `mine` | `PersonalRecords \| null` | yours, to compare; null for your own profile, or with no unique name |
| `current_solo_streak`, `best_solo_streak`, `solo_streak` | number | against Golfbot: now; the most ever; `solo_streak` is the same as `best_solo_streak` |
| `last_split` | `{number, mmr, rank, provisional} \| null` | how they finished the last split they played in |
| `puzzle_level` | `{level, points, per_level: 10, level_step: 2, levels_per_step: 10}` | Rule Puzzles |
| `puzzle` | `{attempts, players, today}` | only for `bot:puzzlebot`: attempts made against it, by how many, and today's |

`bot:golfbot` answers as `Golfbot` and `bot:puzzlebot` as `PuzzleBot`. An unknown id is not an error: zeros and nulls. A profile page also asks `/api/stats?player=…&opponent=…`.

---

## A23. Notification History

1.7.0 (`57d3aaa`). Owner of the page: D1.

**`GET /api/notifications?limit={1–100, default 50}`** (out-of-range values are clamped, `server.py:3004-3008`) →

```ts
{ items: { id: number, at: number, kind: "records" | "invites" | "challenges" | "drops",
           title: string, body: string, url: string, unread: boolean }[],   // newest first
  unread: number }
```

Exactly the notifications of A12.4, with the same `title`, `body` and `url`, kept whether or not push is on, up to 100 per player. Those for everyone (`drops`) count from the first time the server saw the player. Your turn and queue notifications are not kept.

**`POST /api/notifications/read`** (no body) → `{"unread": 0}`: marks everything up to now read. `notifications_unread` in presence drives the badges.

---

## A24. Offline files, health and deploy

### A24.1 `GET /api/offline`, `GET /api/offline/python`

Owner: J. 1.6.0 (`a7847e2`). No session. The manifest (`offline_bundle.py:87-93`): `{version, engine: "https://cdn.jsdelivr.net/pyodide/v314.0.8/full/", engine_files: string[], python: "api/offline/python?v={hash}", static: string[]}`; `static` names every page file with a version (`?v=` content hash for scripts, styles and emotes, `?k=` for the rest). The second is `{version, entry: "offline_table", files: {[name]: source}}`: the server's own Python, which a browser runs to play Solo, Rule Puzzles and Pass & play with no connection. A table made offline has an id starting `offline-` and must never be sent to the server (`offline_table.py:30`).

### A24.2 `GET /health`

`server.py:3083-3085` → `{"status": "ok", "patch": "1.7.0", "commit": "<40 hex>" | null, "playing": number}`: `playing` = games under way between people. No session. Useful as a cheap reachability check.

### A24.3 `POST /api/deploy`

For GitHub's deploy workflow, not for clients (`server.py:3087-3105`): needs `Authorization: Bearer <GOLFBOT_DEPLOY_TOKEN>`; `404` `Not found.` when no token is configured, `403` `Wrong deploy token.`, else `202` `{"status": "queued", "commit"}`. The restart it leads to drops every live table; clients see their sockets close, then `401` / `404` (A1.1, A1.3).

---

## A25. What a debug server adds

Debug mode is A5.14's environment variable. Besides the debug endpoints, such a server:

- keeps four demo tables on Watch, played by bots at 2.2 s a step: `Demo: five players`, `Demo: one on one`, `Demo: solo`, `Demo: 32 players` (`server.py:2700-2733`);
- keeps four demo tournaments: `Demo Cup`, `Demo Open`, `Demo Double`, `Demo Round Robin` (`server.py:2730-2731`);
- adds `Ace`, `Birdie` and `Bogey` to the PvP board (ids `demo:ace`…; MMR 1284, 1172, 1046) with profiles and stats of their own (`server.py:1256-1291`);
- counts every flag as earned, so every emote, theme and card is open, allows any design id in `/api/deck`, and allows the `freemmr` emote;
- opens Puzzle Rush and Rule Draft whatever the date, with a bot to race or draft against (A16.3, A17.4);
- honours `preview=true` on the split recap.

None of it is saved. Do not mistake any of it for production behaviour.

---

## A26. Changes since 1.4.0 (`2b39bc0` → `4b87c8f`)

Everything in this appendix's scope that a client can observe and that differs between the two commits: one line per change, with the patch, the commit where known, and the section that documents it. `git log --oneline 2b39bc0..4b87c8f` lists 128 commits (8 of them merges); the ones that touch no server file are not here.

**Patch labels: one rule, here and in A1–A25.** A change carries the first patch released with it in: the first change of `PATCH_VERSION` (`patches.py:2`) at or after its commit, tested with `git merge-base --is-ancestor <commit> <bump>`. The bumps: `57e7948` 1.5.0, `a793eea` 1.5.1, `30132c2` 1.5.2, `3536560` 1.5.3, `b15ca41` 1.5.4, `1c4947d` 1.6.0, `4fb6b71` 1.7.0. `PATCH_VERSION` read `1.6.1` for part of 2026-12-15 (`79d1087`) and has no notes of its own: those changes are 1.7.0. Ancestry decides, not the date: `c016818` (2026-11-24) was merged after the 1.5.0 bump and is 1.5.1. `c3a473b` (a unique name made at sign-in) was undone by `d86551b` before any release: no change.

No route that existed at `2b39bc0` has been removed or renamed (74 routes then, 115 now; A2.2 lists every one).

### Added

**Routes** (index: A2.2 rows 62–94, and row 4 for the pages)

- `POST /api/tournaments/{tournament_id}/emote` (1.5.1, `d05207b`) — A9.4
- `POST /api/lobbies/{room_id}/invite-friend` (1.5.1, `a01a306`) — A7.2
- `GET /api/friends`, `POST /api/friends`, `POST /api/friends/{unique_name}/accept`, `DELETE /api/friends/{unique_name}` (1.5.0, `7d97e0a`) — A19.1
- `POST /api/challenges`, `POST /api/challenges/cancel`, `POST /api/challenges/{challenge_id}/respond` (1.6.0, `619ddbe`) — A19.2
- `GET /api/invite/{unique_name}`, `POST /api/invite/accept` (1.5.2, `841b1e5`) — A19.3
- `GET /api/profile` (1.5.0, `7d97e0a`) — A22
- `GET /api/flags` (1.5.0, `5d84b16`) — A20.1
- `POST /api/flags/claim` (1.5.2, `841b1e5`) — A20.1
- `POST /api/deck` (1.5.0, `5d84b16`) — A20.2
- `POST /api/clock` (1.5.0, `96f7b69`) — A20.3
- `GET /api/split/recap`, `POST /api/split/recap/seen` (1.6.0, `e781873`) — A21.2
- `GET /api/puzzle`, `POST /api/puzzle` (1.5.0, `7d97e0a`) — A17.2
- `GET /api/rule-puzzle`, `POST /api/rule-puzzle` (1.5.1, `a793eea`) — A17.3
- `GET /api/race`, `POST /api/race/join`, `POST /api/race/leave` (1.6.0, `6248e92`) — A17.4
- `POST /api/tutorial` (1.5.3, `cf7c3d3`) — A18
- `POST /api/lobbies/{room_id}/tutorial-hold` (1.6.0, `5d2d1a9`) — A18
- `POST /api/lobbies/{room_id}/tutorial-lesson` (1.7.0, `79d1087`) — A18
- `GET /api/notifications`, `POST /api/notifications/read` (1.7.0, `57d3aaa`) — A23
- `GET /api/offline`, `GET /api/offline/python` (1.6.0, `a7847e2`) — A24.1
- `POST /api/deploy` (1.5.1, `c016818`) — A24.3
- Page routes `/flags`, `/you`, `/watch`, `/aces`, `/aces/{view}`, `/player/{player_id}`, `/puzzle` (1.5.0, `7d97e0a`) — A2.2 row 4
- Page route `/invite/{unique_name}` (1.5.2, `841b1e5`) — A2.2 row 4, A19.3

**Transport, session and accounts**

- Responses of 1024 bytes or more are gzip-compressed when asked for (1.5.0, `7d97e0a`) — A1.1
- `GET /health` answers `patch`, `commit` and `playing` beside `status` (1.5.1, `c016818`) — A24.2
- Boot-data key `emoteVersions` (1.6.0, `12f1884`) — A1.10
- Session view keys `race_window` (1.6.0, `6248e92`) and `draft_window` (1.7.0, `af9c190`) — A10.1, A7.1
- `POST /api/account/name`: body field `invited_by`, and `invited_by` in the answer (1.5.2, `841b1e5`) — A10.3
- Player id `bot:puzzlebot` and avatar `puzzlebot` (1.5.0, `5d84b16`) — A1.7, A11.2
- Player ids `demo:…`, on a debug server only (1.5.0, `7d97e0a`; kept to debug servers by `57e7948`) — A25
- `GET /api/patch-notes`: an entry for each of 1.5.0, 1.5.1, 1.5.2, 1.5.3, 1.5.4, 1.6.0 and 1.7.0 (the bump commits above; words touched up later in 1.5.2 `d229016`, 1.5.3 `62e93b3`, `a211182`, 1.5.4 `92674e8`, 1.7.0 `d50faa5`) — A11.4
- `GET /api/patch-notes`: the key `intro`, on 1.5.0's entry only (1.5.0, `57e7948`) — A11.4

**Snapshot** (A4)

- `skins` (1.5.0, `5d84b16`) — A4.2, A20.2
- `puzzle`, present only at a puzzle table (Daily 1.5.0, `7d97e0a`; Rule Puzzle 1.5.1, `a793eea`; `puzzle.race` 1.6.0, `6248e92`) — A17.1
- `move_seconds`, `clock`, `forced` (1.5.2, `69d5f46`) — A15
- `quick` (1.5.3, `037b0b2`) — A4.2, A16
- `rule_draft` and `draft` (1.7.0, `af9c190`) — A4.2, A16.3
- `tutorial` (1.5.3, `cf7c3d3`) — A18
- `tutorial_offer`, `tutorial_lesson`, `tutorial_paused` (1.7.0, `79d1087`) — A18
- `rules.royal_only`, present only after a Rule Draft that dealt one of the two pairs (1.7.0, `af9c190`) — A16.3
- `game.bot_moves_left`, `game.puzzle_moves`, `game.discard_owner` (1.5.0, `5d84b16`) — A4.4
- `game.discard_locked`, `game.last_burn`, `game.ability` (1.7.0, `79d1087`) — A4.4
- Slot keys `burned`, `locked`, `peeked` (1.7.0, `79d1087`) — A4.4
- `game.last_guess.saved` (1.7.0, `af9c190`) — A4.4
- Phases `socialism`, `peek`, `lock`, `burn`, and `legal.pick` (1.7.0, `79d1087`) — A5.5, A4.5
- `message`, `effects`, `rule_previews` and `last_move` lines of the nine new rules, among them `{name} filled an empty place with {card}.` (1.7.0, `79d1087`) — A4.3, A4.6, A4.7, A5.5
- `message` lines of a closed Quick Play table: `You were away a while, so this table closed. Nothing is lost by it.` (1.5.3, `037b0b2`) and `Your opponent left. Play again against someone else, or exit to the menu.` (1.5.3, `037b0b2`; these words 1.6.0, `31e4301`) — A4.3
- `history` entry keys `moves` (1.5.0, `5d84b16`), `local_hours` and `emote_spam` (1.5.0, `96f7b69`), `subrule_activations` (1.5.0, `9e94d45`), `long_waits` (1.5.2, `3a03a3e`), `streak` (1.7.0, `57d3aaa`), `drafted` (1.7.0, `af9c190`) — A4.8

**Actions and table endpoints** (A5)

- Action `retry` (1.5.0, `7d97e0a`), with `409` `Only the Daily Puzzle can be tried again.` (1.5.1, `a793eea`) — A5.6
- Action `draft_pick` and its four errors (1.7.0, `af9c190`) — A5.6, A16.3
- Action `pick` and `409` `There is nothing to pick right now.` (1.7.0, `79d1087`) — A5.6
- `save` on `guess`: the same guess made for the rest of the game (1.7.0, `af9c190`) — A5.5, A5.6
- `409` `Quick Play goes on game by game: the next deals when both players are ready.` for `rematch` at a Quick Play or Rule Draft table (1.5.3, `037b0b2`) — A5.6
- `409` `Draft your rules first: the cards are turned up once both of you have.` (1.7.0, `af9c190`) — A5.6, A16.3
- `403` `Only the Tutorial's own table can hold Golfbot.` (1.6.0, `5d2d1a9`) and the four `tutorial-lesson` errors (1.7.0, `79d1087`) — A18
- Emote ids `pogcat`, `woah`, `what`, `giveheart`, `crocscreech`, `poop`, `isit` (1.5.0, `96f7b69`) — A5.9
- Emote ids `rushing`, `dragging` (1.5.0, `5d84b16`) — A5.9
- Emote id `gg` (1.5.1, `d2ff256`) — A5.9
- Emote id `brb` (1.5.2, `3a03a3e`) — A5.9
- Emote ids `wellplayed`, `goodswap`, `locked`, `doyouknow` (1.5.2, `841b1e5`) — A5.9
- Emote id `freemmr`, a debug server's only, with `403` `That emote is a debug server's only.` (1.5.2, `6c379ed`) — A5.9, A25
- Emote id `gtg` (1.5.3, `037b0b2`) — A5.9
- Emote id `goat` (1.5.3, `cf7c3d3`) — A5.9
- Emote ids `shouldveknown`, `study` (1.5.4, `b15ca41`) — A5.9
- Emote ids `popcorn`, `tv`, `crystalball`, `pencil` (1.6.0, `619ddbe`) — A5.9
- Emotes locked behind flags: `403` `Earn the flag “{flag name}” to use this emote.` (1.5.0, `5d84b16`) — A5.9, A20.1
- A seat's `emote_spam` mark: the same emote three times within 2.0 s (1.5.0, `96f7b69`) — A5.9, A6.1
- An emote at a Puzzle Rush table goes to every racer (1.6.0, `6248e92`) — A5.9, A4.9
- Debug edit ops `burn` and `lock`, `ref` `["discard", null]`, and their four `409`s (1.7.0, `79d1087`) — A5.14

**Rules and scoring**

- Nine rules: `socialism`, `capitalism`, `colorblind`, `interlocking_tens`, `peeking_nines`, `burn_card`, `v3`, `royal_rows`, `v_color`; 22 keys in all (1.7.0, `79d1087`) — A11.1, A5.5
- Parts of a rule in stats and history: `subrule_activations`, `rule_activations[].subrules` (1.5.0, `9e94d45`) — A4.8, A11.6

**Timers and tables**

- The move clock: 90 s a turn at every table between people, a move played for whoever runs out (1.5.2, `69d5f46`) — A15, A6.1
- Quick Play: a second queue and its casual tables: nothing rated, a game at a time, and 180 s away closes the table with no forfeit (1.5.3, `037b0b2`) — A7.3, A16, A5.10
- Rule Draft: a third queue, its tables and the draft, 60 s for the four picks; built but not released (1.7.0, `af9c190`) — A7.3, A16.3
- Daily Puzzle tables (1.5.0, `7d97e0a`, `5d84b16`) — A17.1, A17.2
- Daily Puzzle: the number of moves is the deal's own, 2 to 7, sent as `game.puzzle_moves` (1.5.2, `e9a6b32`) — A4.4
- Daily Puzzle: the hand also ends when the player turns their last card up (1.5.2, `52fc309`) — A5.5
- Rule Puzzle tables, points and levels (1.5.1, `a793eea`) — A17.1, A17.3
- Rule Puzzle results: `played_parts`, the best three moves and `top3` scores (1.5.2, `068b837`) — A17.1
- Rule Puzzle `difficulty` and `paid` (1.7.0, `9a4c3aa`); `level_step` (1.7.0, `d50faa5`) — A17.1
- Rule Puzzles: `house` and `addons` in the view, `addons` in the body of `POST /api/rule-puzzle` (1.7.0, `1fb799c`) — A17.1, A17.3
- Rule Puzzles are about 15 rules: `poisoned_card`, `colorblind`, `v3`, `royal_rows` and `burn_card` joined (1.7.0, `1fb799c`) and `royal_pairs`, out since 1.6.0 (`6248e92`), came back (1.7.0, `64aa802`); a client reads them from `puzzle.house` and `puzzle.addons` — A17.1
- Rule Puzzles: at a `poisoned_card` puzzle some of PuzzleBot's cards are face down (1.7.0, `64aa802`) — A17.1
- Rule Puzzles: a go-fish draw's placement is judged, told as `Go fish then …` with `place: null` (1.7.0, `4b87c8f`) — A17.1
- Puzzle Rush: races, `race_points`, 60 s of play, 2–8 players (1.6.0, `6248e92`; the name Puzzle Rush `b9f7f89`) — A17.4
- The Tutorial's table (1.5.3, `cf7c3d3`); its fixed deal (`f329987`), Golfbot's step of 1.1 s and no saved games (`dea1e88`) — A18
- The Tutorial's nine house-rule lessons (1.7.0, `79d1087`) — A18
- Finished series stay on Watch for 60 s (1.5.0, `7d97e0a`) — A8.1, A6.1
- A debug server's demo tables, tournaments and board rows (1.5.0, `7d97e0a`, `57e7948`) — A25

**Presence, queues, invitations**

- Presence keys `quick_queue_size` (1.5.3, `037b0b2`), `race`, `race_window`, `race_waiting` (1.6.0, `6248e92`), `challenges` (1.6.0, `619ddbe`), `draft_window`, `draft_queue_size` (1.7.0, `af9c190`), `notifications_unread` (1.7.0, `57d3aaa`) — A7.1
- `mode` in the `waiting` and `offer` queue views; `QueueMode` (1.5.3, `037b0b2`; `"draft"` 1.7.0, `af9c190`) — A7.4
- `counts` in the answers of `POST /api/queue/join`, `/api/queue/leave` and `/api/race/leave` (1.7.0, `ac63522`) — A7.3
- `409` `Rule Draft is not out right now.` and the notice `Rule Draft has ended.` (1.7.0, `af9c190`) — A7.3, A7.4
- `challenges.notice`: `{name} didn't answer your challenge.` / `{name} declined your challenge.` (1.6.0, `619ddbe`) — A19.2
- A challenge to a private Puzzle Rush (1.6.0, `619ddbe`) — A19.2, A17.4

**Spectating and tournaments**

- Watch rows: `finished`, `champion`, `ended_at`, `started_at`, `wins`, `points`, `mmr`, `friends` (1.5.0, `7d97e0a`) — A8.1
- Watch rows: `moved_at` (1.5.0, `8a4e759`) and `active_at` (1.5.2, `1c3aedc`) — A8.1
- A friend's Daily Puzzle can be watched by its `room_id` (1.5.1, `d05207b`) — A8.2, A19.1
- Games watched to their end are counted, for the flags (1.6.0, `619ddbe`) — A8.3
- Tournament view key `emotes` (1.5.1, `d05207b`) — A9.2
- Tournament list keys `started_at`, `watchers` (1.5.0, `7d97e0a`), `friends` (1.5.1, `616e468`), `active_at` (1.5.2, `1c3aedc`) — A9.3

**Read-only data**

- `GET /api/history`: query `mine` and `limit`; `mmr` on each match with `mine` (1.5.0, `7d97e0a`) — A11.5
- Saved-match keys `avatars`, `rated` (1.5.0, `7d97e0a`), `local` (1.5.0, `5d84b16`), `quick`, `voided`, `voided_at` (1.5.3, `037b0b2`), `rule_draft` (1.7.0, `af9c190`) — A11.5
- Leaderboards: `avatar` on records (1.5.0, `76cd22d`) and on board rows (1.5.1, `216ad55`) — A11.7
- Leaderboards: `split` (1.5.2, `841b1e5`) — A11.7, A21.1
- Leaderboards: the `puzzles` board (1.6.0, `3ff4d08`) — A11.7
- Records `connected` (Well connected; 1.5.2, `69d5f46`) and `daily_streak` (1.6.0, `619ddbe`) — A11.7
- `SoloRow.draws_in_row` (1.5.3, `1d3afc7`) — A11.7
- Player card `current_pvp_streak` (1.5.1, `d2ff256`) — A11.8
- Golfbot holds records of its own (1.5.0, `76cd22d`) — A11.7
- Profiles, with `current_solo_streak` (1.5.1, `d2ff256`), `last_split` (1.5.2, `841b1e5`), `puzzle_level` (1.6.0, `3ff4d08`) — A22

**Push** (A12)

- Switches `records`, `invites` (1.5.1, `aa1c616`), `casual` (1.7.0, `79d1087`), `challenges` (1.7.0, `57d3aaa`), `drops` (1.7.0, `af9c190`) — A12.1
- Kind: a record won or lost, `Record broken!` / `Record lost` (1.5.1, `616e468`) — A12.4
- Kind: a friend's invitation to a table, `{name} invited you to play!` (1.5.1, `a01a306`) — A12.4, A7.2
- Kind: a friend's challenge, `{name} challenged you!` (1.6.0, `619ddbe`) — A12.4, A19.2
- Kind: a new Ranked split or a limited-time mode released, tags `golf-split`, `golf-ltm-…` (1.7.0, `af9c190`) — A12.4
- Kind: someone joined Quick Play, Rule Draft or a Puzzle Rush, tags `golf-queue-quick`, `golf-queue-draft`, `golf-queue-race` (1.7.0, `79d1087`) — A12.3
- `POST /api/push/unsubscribe` takes an optional `{endpoint}` (1.7.0, `64aa802`) — A12.1
- A subscription remembers whose device it is (`player`) (1.5.1, `a01a306`) — A12.1
- Notification History: records, invites, challenges and drops are kept, up to 100 a player (1.7.0, `57d3aaa`) — A23

**Other features with a contract of their own**

- Friends, and a friend's `points` (1.5.0, `7d97e0a`; `points` 1.5.1, `8e88737`) — A19.1
- Flags, with `progress`, `share` and what they unlock: 36 at `4b87c8f` (1.5.0, `5d84b16`, `96f7b69`; `unclaimed` and claims 1.5.2, `841b1e5`) — A20.1
- Your Deck: designs `ripped-5d` (1.5.0, `57e7948`), `goose-q…` (1.6.0, `31e4301`), `raccoon-j…`, `buck-k…` (1.6.0, `1c4947d`), `club-ac`, `puzzle-{card}` and `puzzle_card` (1.7.0, `79d1087`) — A20.2
- Ranked splits of 14 days (1.5.2, `841b1e5`) — A21.1
- The recap of a finished split (1.6.0, `e781873`; `rank` and `players` are the board's, guests as one row, `8529900`) — A21.2
- Offline files for the web client (1.6.0, `a7847e2`) — A24.1

### Changed

**Transport, session and accounts**

- An idle table is deleted after 15 minutes, not 12 hours, and tables are swept every 60 s, not only on certain requests (1.5.0, `8a4e759`) — A1.5, A6.1
- The Google nonce no longer expires after 600 s: it is good until a sign-in uses it (1.5.3, `1d5ec47`) — A1.4, A10.1, A6.1
- `csrf_token` is required by five endpoints, not three: also `POST /api/invite/accept` (1.5.2, `841b1e5`) and `POST /api/split/recap/seen` (1.6.0, `e781873`) — A1.8
- Display names are cut to 12 visible characters, from 32 characters, everywhere a name is taken, the names of `POST /api/pass-play` included (1.5.1, `8e88737`) — A2.1, A10.4, A5.13
- Unique names are 3–12 characters, from 3–24; the error reads `Use 3–12 letters, numbers or underscores for your unique name.` (1.5.1, `8e88737`) — A10.3
- Choosing the unique name also makes it the display name (1.5.2, `841b1e5`) — A10.3
- Preferences may be 6000 characters of JSON, from 2000 (1.7.0, `ac63522`) — A10.5
- `POST /api/presence` sets the avatar of a signed-in player with a saved name too, and writes the account's last-seen time (1.5.0, `7d97e0a`; the avatar 1.5.1, `216ad55`) — A7.1, A1.4
- `POST /api/push/subscribe` keeps one entry per device: another session's entry with the same endpoint is deleted (1.7.0, `64aa802`) — A12.1

**Snapshot, moves and rules**

- `capacity` of a `many` table is 32, from 30 (1.5.0, `8a4e759`) — A4.2, A5.15, A6.1
- `rules` has 22 keys, from 13 (1.7.0, `79d1087`) — A4.2, A11.1
- House rules are version `"14"`, from `"13"`: `holdem` and `tricky_straights` are no longer in them (1.7.0, `79d1087`) — A11.3, A11.1
- Rule name `4 of a Kind` is `Fantastic 4`, in `GET /api/rules` and in the `arrange` prompt (1.5.0, `96f7b69`) — A11.1
- Rule name `The ripped 5` is `Ripped 5` (1.7.0, `8c55dae`) — A11.1
- A rule's `description` is the first paragraph of its section only (1.5.2, `69d5f46`) — A11.1
- V2 (`roman_fives`): with both Vs totalling 10 the final score is ÷ 4, from ÷ 2 (1.5.2, `e31fdb5`) — A11.1
- Beggars: the guess must name a rank; the prompts read `Guess the rank of the selected opponent card.` and `Choose a rank to guess.` (1.7.0, `af9c190`) — A4.3, A5.5, A5.6
- Beggars: tied for the highest card showing, the guess is whoever showed that value first; before, a tie gave nobody the guess (1.7.0, `af9c190`) — A5.5
- After a final-reveal bonus swap only the rows the swap put a card into can earn an Angel number; at `2b39bc0` every completed row then did (1.5.2, `068b837`) — A5.5
- `game.discard` can be null: at the Tutorial before both opening flips are in (1.5.4, `7b45096`), and when the only discard is burned (1.7.0, `79d1087`) — A4.4, A18
- `next_round` and `rematch` are accepted whatever `version` they carry (1.7.0, `9a4c3aa`) — A5.6, A5.7
- Emotes work at a table still `waiting` (a lobby) for seated players; the refusal reads `Emotes are available in the lobby and at the game table.` (1.5.2, `3a03a3e`) — A5.9
- Emotes `save` and `ranked` need their flags (1.5.0, `96f7b69`) — A5.9, A20.1
- `via: "link"` on a join is accepted and counted for nothing (1.5.2, `841b1e5`) — A5.3, A2.3

**Queues, presence, invitations**

- `POST /api/queue/join` takes `QueueJoin` (`mode`, default `ranked`), is allowed from a closed table, and leaves any other queue (1.5.3, `037b0b2`) — A7.3, A2.3
- Players are paired within their own queue, and an offer's `lobby` differs by mode (`best_of: null` for Quick Play, `rules: {}` for Rule Draft) (1.5.3, `037b0b2`; 1.7.0, `af9c190`) — A7.3, A7.4
- A voided Ranked series is saved with `voided` and `voided_at` (1.5.3, `037b0b2`) — A5.11, A11.5
- `spectatable_games` leaves out tournament matches and counts each live tournament once (1.5.0, `7d97e0a`) — A7.1, A8.1
- `players[].solo` is true for someone at a puzzle too (1.5.0, `7d97e0a`) — A7.1
- The Ranked queue push is titled `Join a ranked match!`, and the 600 s throttle is per queue (1.5.1, `8e88737`; 1.7.0, `79d1087`) — A12.3

**Spectating and tournaments**

- `GET /api/spectate` also lists tables between games (`round_over`) and series finished less than 60 s ago; `scores` is null then (1.5.0, `7d97e0a`) — A8.1
- Its order is tables with a friend first, then the most recent move first, not newest table first (1.5.0, `7d97e0a`, `8a4e759`) — A8.1
- Emotes can be sent in a tournament's lobby and at its end (1.5.1, `d05207b`) — A9.4

**Read-only data**

- `GET /api/history`: page size is `limit` (1–50), and `viewer` and `mine` go by account as well as by browser (1.5.0, `7d97e0a`; by account 1.6.0, `331a4c9`) — A11.5
- Quick Play and Rule Draft games count in stats and flags but never in records, leaderboards or streaks (1.5.3, `037b0b2`) — A16.2, A11.7
- `personal` in the leaderboards holds a best for every record, with `vs_cpu` in place of `ai_vs_players`; at `2b39bc0` it held twelve (1.5.2, `52fc309`) — A11.7
- Stats label `Golfbot (solo AI)` is `Golfbot (solo CPU)` (1.5.0, `7d97e0a`) — A11.6
- Stats: with a player named, guests are kept apart, not folded into one row (1.5.0, `76cd22d`) — A11.6
- Boards, records and puzzle boards show a signed-in player's name and avatar as they are now, not as saved (1.5.1, `216ad55`) — A11.7
- `pvp`, `ratings` and every `mmr` are the split's: they start over every 14 days (1.5.2, `841b1e5`) — A21.1, A11.7
- MMR is worked out from all of the split's results at once (1.6.0, `619ddbe`); a win always raises it and a loss always lowers it (1.7.0, `2e16ecf`) — A21.1
- `gospel` counts sign-ups through a player's invite link, not joins by a table's link (1.5.2, `841b1e5`) — A11.7, A19.3

### Removed

- Passing a Beggars guess, with `Beggars: passed.`, `Choose a card rank or pass on the guess.` and the words `, or pass` in the prompt (1.7.0, `af9c190`) — A5.5, A5.6
- The nonce's expiry (`nonce_expires`, 600 s) (1.5.3, `1d5ec47`) — A1.4
- The credit for `via: "link"`: joining by a table's link no longer counts for anyone (1.5.2, `841b1e5`) — A5.3
- `409` `Emotes are available at the game table.` (1.5.2, `3a03a3e`) — A5.9
- `422` `Use 3–24 letters, numbers or underscores for your unique name.` (1.5.1, `8e88737`) — A10.3
- Push title `Someone wants a Ranked match` (1.5.1, `8e88737`) — A12.3
- `holdem` and `tricky_straights` from the House rules; both remain rules a host can choose (1.7.0, `79d1087`) — A11.3
- The 12-hour life of an idle table (1.5.0, `8a4e759`) — A1.5
- A rating growing less certain at each new patch: a new patch now leaves ratings be (1.5.3, `9b74bb8`; `progression.py:200-203`) — A21.1

---

## A27. Open items

### A27.1 Unverified

Each is marked UNVERIFIED where it stands; none can be settled from this repo.

1. A3.1: whether a refused socket handshake reaches the client as HTTP 403 and never as close code 4403. Check with a real client against Uvicorn.
2. A3.2: a binary frame is not handled and would end the socket with a server error. Do not send one; check only if needed.
3. A3.2: Uvicorn's own protocol-level ping/pong defaults apply on top of the application heartbeat (nothing in this repo sets them).
4. A13.1 row 2: how `URLSessionWebSocketTask` carries cookies.
5. A13.1 row 4: which `Origin` header it sends by default.
6. A13.1 row 5: whether Google Sign-In for iOS can issue an ID token with the web client id as `aud` and the server's nonce.
7. A13.3: whether App Review requires account deletion in the app (the server has no endpoint for it).
8. A13.3: whether offering Google sign-in obliges the app to offer Sign in with Apple.
9. A14 item 4: whether the Cloudflare tunnel in front of production closes idle WebSockets.
10. A14 item 9: an image built from the `Dockerfile` should fail at import (it copies too few modules); not tried.

### A27.2 Quirks

Behaviour a client must work around. Each was read from the code; those marked "tried" were also run against a server with an in-memory store at `4b87c8f`.

1. **No prompt for the four ability phases.** In `socialism`, `peek`, `lock` and `burn` the player who must act is sent `Waiting...` as `message` (A4.3). Write the prompt on the client.
2. **A Rule Puzzle sends `game.puzzle_moves: 5`**, which means nothing there (A4.4; tried). Read it at a Daily Puzzle only.
3. **`legal.flip` lists every card while a Rule Draft is unfinished**, yet a flip answers 409 (A16.3). Gate on `draft && !draft.done`.
4. **`POST /api/puzzle` from one's own Rule Puzzle or Puzzle Rush table is a server error**: `500` with the plain-text body `Internal Server Error` and no `detail` (A17.2; tried at a Rule Puzzle table). `puzzle_start` takes any puzzle table of the caller's for a Daily one and calls `start_puzzle()` with nothing to deal (`server.py:4487-4493`, `824-830`); the table is left as it was. `leave` first. The other way round is handled: `POST /api/rule-puzzle` from a Daily Puzzle table answers `409` `Leave your current table before starting a puzzle.`
5. **`rematch` is accepted at a finished puzzle table** and turns it into an ordinary game against PuzzleBot: `status: "playing"`, phase `setup`, the name and the `puzzle` key unchanged, `puzzle_moves: null` (A5.6; tried at a Rule Puzzle table). Nothing in the `rematch` branch looks at `room.puzzle` (`server.py:2003-2029`). Never send it there; use `retry` (Daily) or `POST /api/rule-puzzle`.
6. **A finished Tutorial is on Watch for 60 s.** `on_watch` leaves the Tutorial out through `watchable` only while it is played; once its game is `finished` only the 60 s test is made (`server.py:5177-5183`; tried: the row has `tutorial: true`, `finished: true`). This is the one exception of A8.1. Filter rows with `tutorial: true` out.
7. **`royal_only` is accepted in a client's `rules`.** It is a field of the rules dataclass, so `parse_rules` lets it through (`server.py:1333-1334`, `game.py:81`); `true` is stored and sent back as `rules.royal_only: true` and changes nothing, since only `"J"` and `"Q"` mean anything (`scoring.py:13-18`; tried on `POST /api/lobbies`). A string there fails validation (array-detail 422). Never send the key; it is Rule Draft's own (A16.3).
8. **The Tutorial's `draw_count` counts the discard during `setup`**, and `game.discard` is null then (A4.4, A18): draw the pile one card short, with an empty discard, until the second flip.
9. **A puzzle player's own `skins` entry is always `{}`** and `player_ids[0]` is null (A17.1): draw their cards in their own deck from local state.

### A27.3 Dead

In the code at `4b87c8f` and not reachable, or reachable and without effect. Do not build for any of it.

1. `403` `Score previews are off at this table.` (`server.py:2176-2178`): the endpoint has already answered `403` `The host turned off score previews at this table.` for the same condition (`server.py:4994-4995`; A5.8).
2. `Beggars: passed.` as `last_move`, the part `beggars:passed`, and `last_guess.rank: null` in a new game (`game.py:501-502`, `515`): a guess without a rank is refused first (`game.py:492-493`). Only Practice games saved before 1.7.0 can still carry them (A4.4, A5.5).
3. `There is nothing to use right now.` (`game.py:732-733`): the server checks the phase before the engine is asked (`pick` → `409` `There is nothing to pick right now.`, A5.6).
4. `This race has started.` (`puzzle_race.py:73`): both callers join a race that is still open (`server.py:4738-4744`, `4238-4242`).
5. `via` in `Join` (`server.py:253`): accepted, passed along, counted for nothing since 1.5.2 (A5.3).
6. `GET /api/account/display-names` (`server.py:3253`; A10.4): works, and no file under `web/` asks for it at `4b87c8f` (only `tests/test_accounts.py:163-186` does).
7. Actions `ready` and `set_rules`: accepted (A5.6), and neither name appears as a quoted string in any `web/*.js` at `4b87c8f`. See A14 item 7.
8. `PATCH_VERSION` `1.6.1`: never released, no patch notes (A11.4, A26).

### A27.4 Open questions of A14

A14 keeps its nine questions; they are not copied here. Each was checked again at `4b87c8f` and still holds as written (`server.py:6050`, `1211-1214`, `1976-1979`; `README.md:89`). Two of them carry the Unverified items 9 and 10 above. To item 7 this much can be added: the web client does not appear to send `ready` at all (A27.3 item 7).

### A27.5 Questions for the game's owner

1. `POST /api/puzzle` from a Rule Puzzle table (Quirk 4): is a `409` like the one `POST /api/rule-puzzle` gives meant? Today it is a 500.
2. `rematch` at a puzzle table (Quirk 5): should it be refused, as it is at Quick Play?
3. Should a finished Tutorial show on Watch (Quirk 6)?
4. Should the server send prompts for `socialism`, `peek`, `lock` and `burn` (Quirk 1), or is the client's own text the design? The iOS app needs the same words as the web either way (C2).
5. Should `legal.flip` be empty while a draft is unfinished (Quirk 3), and `puzzle_moves` null at a Rule Puzzle (Quirk 2)?
6. Should `royal_only` be refused in rules a client sends (Quirk 7)?
7. Rule Draft is built and `RELEASED` is false, with a window starting 2026-12-21 (`rule_draft.py:21-27`). Is it to be released, and should the app ship it behind `draft_window.released`?
8. Puzzle Rush is out for 7 days from 2026-12-14 (`puzzle_race.py:24-27`). Should the app carry a mode that may be gone before the app is out, and will the window move?
9. The time zone a client sends (`POST /api/clock`) is kept in memory only (A20.3). Is losing it at every deploy intended?
10. `GET /api/account/display-names` has no caller on the web (Dead 6). Keep it for the app, or drop it?
11. A13.1 lists what a native client needs changed on the server (cookies, `Origin`, sign-in audience, APNs). Who decides which of those changes are made?
