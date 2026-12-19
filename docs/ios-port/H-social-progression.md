# Appendix H — Social and progression

Written from and verified against commit `4b87c8f` (patch 1.7.0). Most of it did not exist at `2b39bc0` (patch 1.4.0).

**Scope.** Friends, challenges, invite links, Flags (achievements), claims and drops, Your Deck (choosing card designs), profiles and the You tab's contents, Ranked splits and the split recap, records and progression (ratings, streaks).

**Sources.** Server: `friends.py`, `flags.py`, `claims.py`, `drops.py`, `splits.py`, `progression.py`, `glicko.py`, `rerate_152.py`, `records.py`, `player_stats.py`, `match_history.py`, `accounts.py`, `avatars.py` and their routes in `server.py`. Client: `web/tabs.js` (friends 1988-2068, You and Your Deck 2674-3151, Flags 3153-3472, profiles 3474-3742), `web/app.js` (challenges 1449-1507, split recap 1671-1864, record cards 4843-4922, invite links 5573-5654), `web/board.js` (Your Deck's data 364-495, friends beside the table 563-626), `web/ui.js`, `web/style.css`.

**Owned elsewhere.** The tab shell, pager, tab bar, Play, Watch and Aces pages: Appendix I. Sheets, pills, toasts, badges and the sticker primitive as components: B. Presence polling, queues, table invitations, the Notifications page and the emote editor: D1. Account sheet, sign-in, Match history and stats tables: D2. How a custom card face is drawn and what each seat's cards wear at the table: C1. Offline play: J. Puzzle levels and scores: F. The Tutorial: G.

**Conventions**

- Strings in backticks are verbatim. `{x}` is a substituted value. `[…]` inside a string is an optional part, with its condition beside it.
- Color classes: `c-p1` blue, `c-p2` red, `c-p3` yellow, `c-p4` purple, `c-fw` fairway green, `c-s0`…`c-s7` seat colors. Each sets `--c` (edge), `--c2` (fill) and `--ct` (text). Values per theme: B §2.
- `icon n` means SF Symbol at size n; `tilted` means the same leaned −6°.
- `--spring` = `cubic-bezier(0.34, 1.56, 0.64, 1)`, `--glide` = `cubic-bezier(0.22, 1, 0.36, 1)` (`style.css:190-192`).
- `statNumber(v)`: `—` for null, else a locale number with at most 2 decimals. `statPercent(v)`: `—` for null, else a locale percent with at most 1 decimal (`app.js:4507-4521`).
- `agoShort(at)`: `just now` under 60 s, `{n}m ago`, `{n}h ago`, `{n}d ago`; empty for no time (`tabs.js:107-114`).
- `dateLabel(at, …)` for records: within 24 hours `{n} second(s) ago`, `{n} min(s) ago`, `{n} hour(s) ago`; later a locale date such as `Dec 14, 2026` (`ui.js:8-15`, `app.js:4859`).
- `timeParts(seconds)`: null → `0`, `hrs`; from 3600 s, hours to one decimal with `hr` when exactly 1 else `hrs`; below that, whole minutes with `min` when exactly 1 else `mins` (`app.js:4833-4841`).
- `recordText(w, l, d)` = `{w}W-{l}L-{d}D` with hyphens (`app.js:4514`). The boards and the split recap use `{w}W–{l}L–{d}D` with en dashes (`app.js:4762`, `app.js:1722`). Reproduce both.

---

## 1. Player identity, marks and looks

### 1.1 Player ids

| Form | Who | Source |
|---|---|---|
| `account:{32 hex}` | a signed-in player | `accounts.py:185-189` |
| `browser:{32 hex}` | a guest: first 32 hex digits of SHA-256 of the session cookie | `server.py:2315-2316`, `match_history.py:17-19` |
| `bot:golfbot`, `bot:puzzlebot` | the CPU players | `player_stats.py:8`, `server.py:3491-3496` |
| `demo:{name}` | a debug server's demo players | `server.py:1249-1261` |
| `guests` | the one row all guests share on a board (`Guest`) | `progression.py:18`, `progression.py:600-625` |

The client's own id is `session.player_id`, sent with `/api/session` (`app.js:4532-4533`, `server.py:2311`). Friends, requests, challenges and invite links exist only between accounts with a **unique name** (3 to 12 of `a-z`, `0-9`, `_`; `accounts.py:11`). Flags, Your Deck, claims, records and split recaps also work for guests, keyed by their `browser:` id.

### 1.2 Name marks

Set like a letter in the name's own color, before the name (`ui.js:273-283`):

| Mark | Symbol | When | Size | Read as |
|---|---|---|---|---|
| You | `star.fill` | the row is you | width 0.86em, right margin 0.12em, baseline −0.06em (`style.css:824-829`) | `you` |
| Friend | `figure.2` | the id is in your loaded friends list | width 1.15em, otherwise as the star (`style.css:9690-9692`) | `friend` |

You wins over friend. The friend test reads the client's last `/api/friends` answer, so marks on boards appear only once that has loaded; when the set of friend ids changes, Aces and You are drawn again (`tabs.js:844-848`).

### 1.3 Current names and avatars

Boards, record holders, the puzzle board and the split recap show each **signed-in** player under their account's display name as it is now, and the avatar they last chose: that of the live session most recently on, else the one stored when last seen (`server.py:3844-3861`, `friends.py:120-134`). A guest keeps the name and avatar of their last game. An avatar that is null draws as the **first avatar in the catalog, the tree** (`app.js:376-378`, `avatars.py:24-25`).

### 1.4 Avatars

| Id | Name | Symbol | Selectable |
|---|---|---|---|
| `tree` | Tree | `tree.fill` | yes |
| `bird` | Bird | `bird.fill` | yes |
| `dog` | Dog | `dog.fill` | yes |
| `cup` | Cup | `cup.and.heat.waves.fill` | yes |
| `fork` | Fork | `fork.knife` | yes |
| `club` | Golfer | `figure.golf` | yes, the default |
| `cat` | Cat | `cat.fill` | yes |
| `fish` | Fish | `fish.fill` | yes |
| `hare` | Hare | `hare.fill` | yes |
| `tortoise` | Tortoise | `tortoise.fill` | yes |
| `ladybug` | Ladybug | `ladybug.fill` | yes |
| `golfbot` | Golfbot | `gamecontroller.fill` | no |
| `puzzlebot` | PuzzleBot | `puzzlepiece.fill` | no (added since 1.4.0) |

(`avatars.py:24-44`.) `rules`, `bonuses` and `abilities` in the catalog are always empty: ignore them. Choosing an unselectable or unknown one is refused with 422 `Choose one of the available avatars.` (`avatars.py:52-57`). Any number of players may wear the same avatar. The picker is D1's.

`avatarFit(id, size, wide)` draws an avatar beside a name no wider than `wide` rem: `min(size, floor(wide × 1000 / glyph width))` (`app.js:383-386`). `avatarBadge` is a 4.4rem square with the avatar at 24 and no box or outline (`app.js:387-388`, `style.css:1651-1660`).

---

## 2. Friends

### 2.1 Model

One row per pair: who asked, when, and when it was accepted (`friends.py:10-20`).

| Action | Effect |
|---|---|
| Ask someone new | a request, `outcome: "requested"` |
| Ask again while yours waits | nothing changes, `"requested"` |
| Ask someone who has asked you | accepted at once, `"accepted"` |
| Ask a friend | nothing changes, `"friends"` |
| Accept | a friendship |
| Remove | unfriends, declines, or takes back your own request: all one action, no confirmation |

(`friends.py:30-87`.) Limit: 200 friends and requests together per account (`friends.py:11`), checked when a request is made by the asker, and on both sides for an invite link (§3). **No notification is sent for a friend request**: no push and nothing in the Notifications history (`server.py:3927-3939`). The other player sees a count on their Play tab (§2.6).

### 2.2 Server contract

Every route needs the session cookie. `POST`, accept and `DELETE` answer 403 `Sign in and choose your unique name to add friends.` without an account that has a unique name (`server.py:3889-3892`).

**`GET /api/friends`** (`server.py:3894-3925`). Signed out, or signed in with no unique name: `{"signed_in": false, "friends": [], "incoming": [], "outgoing": []}`. Otherwise `signed_in: true` and three lists of entries:

| Field | Type | In | Meaning |
|---|---|---|---|
| `unique_name` | string | all | without `@` |
| `display_name` | string | all | falls back to the unique name |
| `since` | number | all | Unix seconds: when accepted, else when asked |
| `id` | string | all | `account:…` |
| `avatar` | string or null | all | live avatar, else last seen |
| `status` | `in_game`, `puzzle`, `online`, `offline` | friends | §2.3 |
| `room_id` | string or null | `in_game`, `puzzle` | the table to watch; null when it cannot be watched right now |
| `points` | number or null | `in_game`, `puzzle` | the points showing on their face-up cards; null between games |
| `solo` | bool | `in_game` | playing Golfbot |
| `invite_id` | string | `online` | their public session id. The client does not read it |
| `last_seen` | number or null | `offline` | Unix seconds |
| `mmr` | number or null | friends | this split's MMR. **1000 for someone who has not played Ranked this split** (§10.3), null only on a storage error |

`friends` is sorted `in_game`, `puzzle`, `online`, `offline`; then most recently seen; then display name, ignoring case (`server.py:3923-3924`).

| Request | Body | Answer | Errors |
|---|---|---|---|
| `POST /api/friends` | `{unique_name}` (1-25 characters; `@`, spaces around and capitals are ignored) | `{outcome, unique_name}` | 404 `Nobody goes by @{name}.` · 409 `That's you!` · 409 `Your friends list is full.` |
| `POST /api/friends/{unique_name}/accept` | `{}` | `{"outcome": "accepted"}` | 404 `That friend request is no longer there.` |
| `DELETE /api/friends/{unique_name}` | none | `{"removed": true}`, whether or not there was anything to remove | – |

(`server.py:3927-3959`.)

### 2.3 What a friend is up to

`friend_status` looks at the friend's sessions that were polling within the last 30 s (`online_until`, set by `/api/presence`, `server.py:4009`, `server.py:3865-3887`):

| Status | When | `room_id` is set when |
|---|---|---|
| `puzzle` | seated at a puzzle table that is playing or between games | the puzzle is still being played |
| `in_game` | seated at any other table that is playing or between games | the game is in play (not between games) |
| `online` | any live session, none of the above | – |
| `offline` | no live session | – |

Last seen is written at most once a minute while on, or at once when the avatar changes (`server.py:4010-4016`).

### 2.4 The Friends box on the Play tab

A `boxed c-fw` card with `Friends` on its top edge (`tabs.js:1991-2019`; box: 0.4rem border, radius 2rem, padding 1.8rem 1.4rem 1.2rem, label 700 1.5rem at left 1.8rem, top −1.3rem, `style.css:7327-7347`). Its place among the Play tab's cards: I.

| State | Contents |
|---|---|
| Not loaded | `Loading friends…`, or `You're offline.` with no connection |
| `signed_in` false | `Sign in to add friends and see when they're playing.` and a small blue button `Sign in` (icon `person.crop.circle.fill` 22) |
| No friends | `No friends yet. Add someone by their @name.` and the add button |
| Friends | rows, then `View {n} more` when there are more than 10, then the add button |

**Add button** (full width, no box, 700 1.5rem in `--c`): `person.fill.badge.plus` 22 and `Add a friend`, or `Friend requests ({n})` while requests wait for you (`style.css:7911-7923`). It opens the Friends sheet (§2.5).

**View more**: `chevron.down` 14 and `View {n} more` (700 1.5rem, 80%). It shows every friend until the app is reloaded; it cannot be folded again (`tabs.js:1441-1445`).

**Row** (`style.css:7793-7906`): grid `4rem 1fr auto auto`, gap 0.8rem, at least 4.8rem tall. Enters with `row-in` (from opacity 0, 0.8rem lower; `style.css:7779-7784`) over 0.4 s on `--spring`, 50 ms after the row above, and only when the page was opened by a press (I).

1. Avatar, tilted, `avatarFit(avatar, 34, 4.1)`.
2. Name button, 700 2rem, cut with an ellipsis, and the MMR after it in 700 1.2rem at 80% (no `MMR` unit, no `?`). A tap opens their profile (§5). Pressed: scale 0.96. Label `{name}'s profile`.
3. What they are up to:
   - in a game or puzzle with points: the points as sticker digits (700 2.6rem, red fill `--p2`, paper edge, 0.55rem) and `pts` (1.3rem, 0.4rem edge), **instead of** the words. Label `{status words}: {points} points`.
   - otherwise words, 700 1.3rem, right-aligned: `In-game`, `Playing Golfbot` (solo), `Solving the puzzle`, `Online`, `Active {agoShort}`, or `Offline` when never seen (`tabs.js:2020-2025`). Colors: `--ct` for someone on, `--c` for offline.
   - before the words of `in_game` and `puzzle`, a 0.8rem red dot that beats: opacity 0.35 and scale 0.8 at the middle of a 1.6 s ease-in-out loop (`style.css:7861-7878`).
4. A 4.4rem wide mark: `binoculars.fill` 28, tilted, in orange (`--p5b` fill, `--p5` edge) when there is a `room_id`, or for an online friend `circle.fill` 16 in `--fw` with a paper edge, pulled 1.5rem to the left. Nobody else has one. The binoculars watch that table (`POST /api/spectate/{room_id}`; D1 §13). Label `Watch {name}`, pressed scale 0.88.

**Offline friends** keep the same drawing with the avatar's colors faded: fill and edge at 40% of their chroma, mixed 75/25 with the box's fill; shadow at 75% of its usual alpha (`style.css:7810-7820`). The name stays at full strength.

The list is fetched with the Play tab (kept for 15 s between visits; `tabs.js:798-811`), and again **every 20 s** while Play is in front, the app is visible and Start a Game is closed (`tabs.js:877-889`). It is redrawn when the page is at rest.

### 2.5 The Friends sheet

A `c-fw` sheet titled `Friends` with Close (`tabs.js:2026-2043`). It draws what was last loaded; it does not fetch when opened.

1. Field `Add by @name` (icon `person.fill.badge.plus`, placeholder `@name` in the sheet's `--c`, at most 25 characters, no capitalization, no spell check, label `Their unique name`).
2. Blue button `Send friend request` (icon `plus.circle.fill` 26; 5.6rem tall, 1.9rem).
3. Yellow button `Invite a friend` (icon `link` 26): shares your invite link (§3.2).
4. `Asking to be your friend`, when there are any: each with `Accept` and `Decline`.
5. `Waiting on them`: each with the note `Asked` on the card and `Cancel`.
6. `Your friends`: each with `Remove`.

Section headings are 700 1.6rem at 70%, margins 1.8rem above and 0.8rem below (`style.css:5595-5599`, `style.css:7931-7934`). With no one in any list the sheet is only the form.

**Person**: a green card (avatar badge, display name 2rem, `@{unique_name}` 1.3rem at 75%) and, outside it to its right, each action as an icon 30 over its word (700 1.3rem, 6.6rem wide, 0.8rem between):

| Action | Symbol | Color | Label | Request |
|---|---|---|---|---|
| `Accept` | `checkmark.circle.fill` | `c-p1` | `Accept {name}` | `POST …/accept` |
| `Decline` | `xmark.circle.fill` | `c-p2` | `Decline {name}` | `DELETE` |
| `Cancel` | `xmark.circle.fill` | `c-p2` | `Cancel the request to {name}` | `DELETE` |
| `Remove` | `trash.fill` | `c-p2` | `Remove {name}` | `DELETE` |

After any action the list is fetched again, the Play page redrawn and the sheet **opened afresh**: it rises again and the typed name is cleared (`tabs.js:2044-2053`). Errors are toasted.

**Sending a request** (`tabs.js:2054-2068`): one leading `@` is dropped and an empty name does nothing. Then a toast:

| Outcome | Toast |
|---|---|
| `requested` | `Friend request sent to @{name}.` |
| `accepted` | `You and @{name} are now friends!` |
| `friends` | `You're already friends with @{name}.` |
| error | the server's message |

### 2.6 Request count

A badge on the **left** corner of the Play tab's icon with the number of incoming requests, hidden at zero, label `{n} friend request(s)` (`tabs.js:868-872`, `style.css:7513-7517`). It changes whenever the list is fetched. Badge motion: B; its place beside the other badges: I.

### 2.7 Friends beside the table

On a screen **at least 900px wide and wider than tall**, at any table but the Tutorial's, a slim `Friends` box stands to the right of the table, across from the action bar (`board.js:563-626`, `style.css:9289-9388`). On an iPhone in portrait it never shows; on an iPad in landscape it does.

- Left edge `calc(100% - (62rem - 42.4rem) / 2 + 3.6rem)` of the table, centered vertically, width `min(19.6rem, (100vw - 42.4rem) / 2 - 3.6rem - 1.2rem)`, as tall as the action bar, scrolling inside without a scrollbar.
- Row: 3.2rem avatar column (avatar 19), name 700 1.45rem cut with an ellipsis, 3.6rem mark column. 0.5rem between rows, at least 2.9rem each.
- Mark: `circle.fill` 12, **orange** (`--s4b`, `--s4`) for someone in a game or puzzle, green for online, none for offline, whose avatar is faded as in §2.4 and whose name is mixed to 55%.
- Nothing in it can be tapped. Label `{name}, in a game`, `{name}, solving the puzzle`, `{name}, online`, `{name}, offline`.
- Hidden with no friends. Fetched every 20 s while on show and signed in (looked at every 2 s), and at once when the screen becomes wide enough.

### 2.8 Asking a friend who is away to your table

In a waiting room's `Invite a Player` dialog (D1 §5 owns the dialog), under the players who are on (`app.js:1377-1396`): heading `Your friends`, the line `Not on Golf right now: they get a notification on their phone to join you.`, and every friend who is neither listed above nor `in_game`. Each is a green card and a bell (`bell.fill` 30) `Notify`; once sent, `checkmark.circle.fill` `Notified`, disabled for the rest of this visit (kept in memory only). The section is not offered for a tournament.

`POST /api/lobbies/{room_id}/invite-friend` `{unique_name}` → `{"sent": true}`, toast `Notification sent.` (`app.js:5304-5315`, `server.py:4085-4114`). The notification: title `{your name} invited you to play!`, body `Join them at {table name}.`, opening `lobby/{id}`. It is kept in the friend's Notifications history even when it cannot be sent.

| Status | Message |
|---|---|
| 403 | `Only the host of an open lobby can invite players.` |
| 403 | `Sign in to invite your friends.` |
| 404 | `You can only invite your friends this way.` |
| 409 | `{name} hasn't turned on notifications. They'll see your invite when they next open Golf.` |
| 429 | `Please wait before sending more invitations.` (10 a minute, shared with table invitations and challenges) |

---

## 3. Invite links

A link `https://{site}/invite/{unique_name}` makes whoever opens it and signs in the sharer's friend, with no request to accept. A **new** account also counts for the sharer's `Spreading the gospel` record (§12).

### 3.1 Contract

| Request | Body | Answer | Errors |
|---|---|---|---|
| `GET /api/invite/{unique_name}` | – | `{unique_name, display_name, avatar: string or null}` | 404 `That invite link isn't anyone's.` |
| `POST /api/invite/accept` | `{unique_name, csrf_token}`, nothing else allowed | `{"invited_by": {unique_name, display_name}}` | 403 `Sign in and choose your unique name first.` · 404 `That invite link isn't anyone else's.` · 403 `Refresh the page and try again.` (bad token) |
| `POST /api/account/name` | `{unique_name, invited_by?, csrf_token}` | the session, plus `invited_by` as above or null | D2 §5 |

(`server.py:3181-3251`.) `befriend` accepts a waiting request either way or makes the friendship outright. A full friends list on either side is only logged: the answer still says `invited_by`, so the client announces a friendship that was not made (§20). A sign-up is recorded once per pair (`accounts.py:156-164`). An unknown or own name in `invited_by` is ignored.

### 3.2 Sharing yours

`Invite a friend` in the Friends sheet (`app.js:5636-5654`). With no unique name: toast `Choose your unique name first.` Otherwise the system share sheet opens with the text `Let's play some golf !` (a space before the exclamation point) and the link. Closing it says nothing. Where there is no share sheet, text and link are copied, one to a line, with the toast `Invite link copied. Send it to a friend!`, or if that fails `Your invite link: {url}`.

### 3.3 Opening one

`arriveByInvite` (`app.js:5594-5623`): the address becomes the home page's, the Play tab opens, and then:

| Who | What happens |
|---|---|
| Link is nobody's, or the request failed | toast `That invite link isn't anyone's.` |
| It is your own link | nothing |
| Signed in with a unique name | friends at once: toast `You and @{name} are now friends!`, friends list refreshed |
| Anyone else | the inviter is remembered on this device (`golf-invited-by`) and the welcome sheet opens |

**Welcome sheet**: `c-p1`, title `You're invited!`, Close. A blue card with the inviter's avatar, display name and `@{name} invited you to play Golf`. Then a line and a button:

| Case | Line | Button |
|---|---|---|
| Signed out | `Sign in to make an account and you'll be friends right away: you'll see when {name} is playing, and can invite each other to a table.` | `Sign in to play together` (`person.crop.circle.fill` 26); left out when signing in is not possible |
| Signed in, no unique name yet | `Choose your unique name and you'll be friends right away: you'll see when {name} is playing, and can invite each other to a table.` | `Choose your unique name` (`character.cursor.ibeam` 26) |
| Inside another app's browser | `Google doesn't allow signing in from inside {app}. Copy the link and open it in Safari or Chrome to sign in and play together.` | `Copy the link` (`link` 26), toast `Invite link copied.` |

Last, always: green `Look around first` (`figure.golf` 26), which closes the sheet. The inviter stays remembered.

**Afterwards.** A new account sends the remembered name with its unique name; 1.8 s after that succeeds: `You and @{name} are now friends!` (`app.js:4142-4166`). An account from before, signing in, calls `/api/invite/accept` 1.5 s later (`app.js:4106-4111`). Either way the remembered name is then forgotten.

**Porting note.** Handle `/invite/{name}` as a universal link, cold start included. The in-app-browser case and Google's button laid over ours have no native counterpart. Keep the remembered inviter across an app restart until it is used.

---

## 4. Challenges

A player asks a friend to a game from the friend's profile. Accepted, both are seated at once with no lobby. Added after 1.5.4 (`619ddbe`).

### 4.1 Asking

`Challenge` is on a friend's **profile page** only, not on their sheet at the table (§5.3). It opens a green sheet (`app.js:1461-1468`):

- Title `Challenge {display name}`, and under it (700 1.5rem, 75%) `{display name} will get a notification that you challenged them!`
- A button per mode, 5.6rem tall, its icon 26, the name, and a line under it (1.4rem, 80%; `style.css:11930-11939`):

| Mode | Name | Line | Symbol | Color |
|---|---|---|---|---|
| `quick` | `Quick Play` | `Casual games · nothing at stake` | `bolt.fill` | `c-p1` |
| `ranked` | `Ranked` | `Best of 5 · for MMR` | `crown.fill` | `c-p3` |
| `race` | `Puzzle Rush` | `1 minute race at puzzles` | `flag.pattern.checkered` | `c-s5`; only while Puzzle Rush is open (F) |

Sending closes the sheet and toasts (`app.js:1475-1481`):

| Answer | Toast |
|---|---|
| `online` | `Challenge sent to {name}.` |
| not online, `notified` | `{name} isn't on Golf right now: they've been sent a notification.` |
| neither | `{name} has challenge notifications off, so they'll only see your challenge the next time they open Golf.` |

### 4.2 Contract

**`POST /api/challenges`** `{unique_name, mode: "quick" | "ranked" | "race", username, avatar}` → `{sent: true, online: bool, notified: bool, name: string, challenges: View}` (`server.py:4149-4191`).

| Status | Message |
|---|---|
| 403 | `Sign in to challenge your friends.` |
| 404 | `You can only challenge your friends.` |
| 403 | `Puzzle Rush is not out right now.` |
| 409 | `Leave your table before challenging a friend.` (at a table with people, or in a tournament; a game against Golfbot is fine) |
| 429 | `Please wait before sending more challenges.` (10 a minute, the same count as §2.8) |

One challenge at a time: a new one replaces the last without a word to anyone (the friend's history keeps a line for each). Every challenge is kept in the friend's Notifications history: title `{name} challenged you!`, body `To a Ranked series. Open Golf to answer.`, `To Quick Play. Open Golf to answer.` or `To a Puzzle Rush. Open Golf to answer.` A push goes to their devices that have not turned challenges off, unless Golf is in front of them on some device.

**`POST /api/challenges/cancel`** `{}` → `{challenges: View}`.

**`POST /api/challenges/{id}/respond`** `{accept: bool, username, avatar}` (`server.py:4202-4249`) → `{"declined": true}`, `{queue: {status: "matched", room_id}}`, or `{race: …}` (F). Errors: 404 `That challenge is no longer waiting.` · 409 `Leave your table before accepting a challenge.` · 503 `The server has too many tables. Try again shortly.` · 403 `Puzzle Rush has ended.`

**View**, also sent with every presence update as `challenges` (`server.py:4139-4147`):

| Field | Type | Meaning |
|---|---|---|
| `incoming` | array | challenges waiting on you, on any device of your account |
| `outgoing` | object or null | the one this session sent |
| `notice` | string or null | `{name} declined your challenge.` or `{name} didn't answer your challenge.`; given **once** |

Item: `{id, mode, from, to, avatar, expires_at}`: two display names, the sender's avatar, Unix seconds.

### 4.3 Lifetime

A challenge waits **300 s**, and only while the sender stays on (a presence update within 30 s) and free to play (`server.py:4122-4137`). Run out of time, the sender gets the notice. If the sender leaves Golf or sits down with other people, it is dropped silently. Challenges live in memory: a server restart drops them.

Presence is asked every 1.5 s while you have a challenge out, every 5 s otherwise (`app.js:5770-5777`).

### 4.4 The pill

Drops in from the top where a table invitation does (`app.js:1355-1448`, `app.js:1485-1492`). Only one shows, in this order: a table or tournament invitation, a challenge to you, the challenge you sent. None shows while you are at a table with people.

- **To you**: `Challenge!`, `{from} · {mode name}`, then the mode's line; `Decline` (`xmark.circle.fill` 24) at the right; a blue `Accept` button hanging under the pill.
- **Yours**: `Challenge sent`, `Waiting for {to}`, then the mode's name; `Cancel` at the right; no button below.

Blue pill: width `min(30rem, 100vw - 3.2rem)`, 2.2rem radius, 0.3rem border of 45% `--p1` in `--p1b`, heading 1.6rem, lines 1.2rem at 75%; Accept is 4.6rem tall, 0.8rem below (`style.css:6036-6092`, `style.css:6127-6151`). It sits `max(0.8rem, safe area top)` from the top, over any page (layer 95; a record's pill, §12.5, is at 96). In: from above the screen, 420 ms, `cubic-bezier(0.3, 0.8, 0.25, 1.1)`. Out: the same way, fading, 260 ms, `cubic-bezier(0.4, 0, 0.9, 0.6)`. With reduced motion it just appears and goes.

### 4.5 Answering

- **Accept** while in a game against Golfbot leaves that table first, asking as leaving does (a guest's streak prompt cannot occur here: challenges need an account). Declining that prompt leaves the challenge waiting.
- Accepting: the server takes both out of every queue, gathering race and Golfbot table (a signed-in Play Solo game is saved), seats them, and answers `matched`. The accepter enters at once; the challenger's app enters on its next presence update, wherever it is in the app (`app.js:1493-1507`, `app.js:1545-1559`).
- `ranked` is a Ranked series of 5 for MMR; `quick` is an open-ended Quick Play table; `race` is a Puzzle Rush of only the two.
- The notice is toasted when a presence update brings it.
- Whatever the outcome, an answered challenge is not shown again on this device, even if the request failed (§20).

---

## 5. Profiles

Three things show a player:

| | Opened by | Contents |
|---|---|---|
| **Profile page** `/player/{id}` | a row on PvP, Solo or Puzzles; a record card; a friend's name; a puzzle score; a name in Match history or standings, when not at a table | §5.2-§5.8 |
| **Profile sheet** | a score tag at the table (yours or an opponent's) | the same, rearranged (§5.9) |
| **Player card sheet** | a player's name inside another sheet at the table | §5.10 |

### 5.1 `GET /api/profile?player={id}`

`player` is at most 64 characters (`server.py:3458-3529`). Any id is answered; an unknown one has null names and empty numbers.

| Field | Type | Meaning |
|---|---|---|
| `id` | string | as asked |
| `label` | string or null | display name (`Golfbot`, `PuzzleBot`, a guest's last name played under) |
| `unique_name` | string or null | accounts only |
| `avatar` | string or null | |
| `status` | `in_game`, `puzzle`, `online`, `offline`, null | accounts only |
| `last_seen` | number or null | only when offline |
| `friend` | `none`, `incoming`, `outgoing`, `friend`, `self`, `signin`, null | accounts only; `signin`: you are signed out |
| `self` | bool | it is you |
| `mmr`, `provisional` | number or null, bool | this split's; **null until a Ranked series is finished this split** |
| `last_split` | `{number, mmr, rank, provisional}` or null | the last finished split they played a series in |
| `pvp_streak`, `current_pvp_streak` | number | 1v1 games against people won in a row: best, and now |
| `solo_streak` (also as `best_solo_streak`), `current_solo_streak` | number | Play Solo: best over every patch, and now |
| `seconds_played` | number | §12.2, `most_time` |
| `puzzle_level` | `{level, points, per_level, level_step, levels_per_step}` | F |
| `flags` | string array | names of flags earned |
| `records` | object | the all-time records they hold or were part of, by key (§12) |
| `personal` | object | their own bests by key (§12.4) |
| `mine` | object or null | yours, for comparing; null on your own |
| `puzzle` | `{attempts, players, today}` | PuzzleBot only |

Opening a profile also asks `GET /api/stats?player={id}&opponent={you, or the player chosen}&house_rules=false` (D2 §8) and, if no leaderboards are loaded yet, `GET /api/leaderboards`. Failure of either of these two is ignored (`tabs.js:3653-3663`).

### 5.2 The page

`profilePage` (`tabs.js:3666-3685`): your own id goes to the You tab instead. Back, the Golf logo, no title; `Loading…`, then the profile. Window title `Player · Golf`, then `{name} · Golf`. An error shows the server's message in place of the profile. At most 48rem wide, 3rem free at the foot.

**Back** leads to the home tab it was opened from; to Match history; to the tournament; to the table, when opened from a table's puzzle scores; otherwise Play (`tabs.js:1419-1426`, `tabs.js:3668`).

Parts stand 1.4rem apart, in this order: head, friend button, `Challenge`, numbers, `Compare Players`, `Their Records`, `Their Flags`. Section titles are the arched sticker titles (B), tinted blue.

**Entrance**, once, when it loads: each part, and each number row by itself, takes a turn `p` from the top. It comes in as a list row does, 0.45 s on `--spring`, after `min(p, 14) × 55 + 60` ms. The avatar pops from scale 0.6 over 0.5 s after 60 ms. Cards pop one by one, `min(i, 9) × 45` ms apart from their grid's turn. Nothing enters again when part of the page is redrawn. None of it with reduced motion (`tabs.js:3692-3706`, `style.css:9441-9450`).

### 5.3 Head, friend and Challenge

- Avatar 76 with a 6.5 edge and a deeper shadow (0.5rem right, 0.6rem down), in a box at least 8.4rem tall; `person.fill` 64 without one (`style.css:9398-9429`).
- Name 700 2.8rem in `--ct`, your star or the friend mark before it, the MMR after it (1.8rem, with `?` while settling) when there is one.
- Under it, 700 1.4rem in `--c`: `@{unique name}` and where they are, joined by ` · `: `in a game`, `solving the puzzle`, `online now`, or `active {agoShort}`.

Friend button, full width (`tabs.js:3543-3548`):

| `friend` | Text | Symbol (both sides, the right one mirrored) | |
|---|---|---|---|
| `none` | `Add friend` | `person.fill.badge.plus` 24 | sends a request |
| `incoming` | `Accept friend request` | `person.fill.badge.plus` | accepts it |
| `outgoing` | `Friend request sent` | `hourglass` | disabled |
| `friend` | `Friends` | `person.2.fill` | disabled |
| others | no button | | a signed-out viewer is told nothing |

Both live ones send `POST /api/friends`. The button is disabled at once; on success its words become `Friend request sent` or `Friends`, with the toast `Friend request sent.` or `You're friends now!`. On failure it is enabled again with the message toasted (`tabs.js:3730-3742`). The head's mark and `Challenge` do not appear until the profile is opened again.

`Challenge` (purple, `flag.2.crossed.fill` 24 both sides) is under it for a friend with a unique name (§4).

### 5.4 Numbers

Board rows, one each (`tabs.js:3514-3529`): a tilted sticker 30 in a 4.4rem column, the name 2rem, and the value at the right, 700 2.4rem rounded, its unit 1.3rem at 70%.

| Row | Color | Symbol | Value |
|---|---|---|---|
| `Current MMR` | `c-p3` | `crown.fill` | `{mmr}` + `?` while settling, `MMR`; `—` with no unit when unranked this split |
| `Last Split` | `c-s7` | `clock.arrow.circlepath` | `{mmr}` + `?` if it was settling, `MMR`. Only with a `last_split`; its place and number are not shown |
| `Solo Streak` | `c-s4` | `cpu.fill` | best and now |
| `PvP Streak` | `c-p2` | `person.2.fill` | best and now |
| `Puzzle Level` | `c-p1` | `puzzlepiece.fill` | `{level}`, `LVL` |
| `Flags` | `c-s5` | `checkmark.seal.fill` | `{count}`, `/ 36` |
| `Time Played` | `c-p4` | `hourglass` | `timeParts` |

A **streak** row is on one line: `flame.fill` 24 and the best in the flame's orange, a thin rule, then `now`, a flame 14 and the run in 1.4rem. At zero the second flame is gray and that part is at 50% (`style.css:6733-6757`, `style.css:10756-10772`). Label `Best {n}, now {n}`.

**Golfbot** instead: `Record vs People` (`c-p3`, `person.2.fill`, `recordText`), `Win Rate` (`c-s4`, `trophy.fill`), `Best Win Streak` (`c-p2`, `flame.fill`, `win`/`wins`), `Time Played`; no flags. **PuzzleBot** has only its head and: `Puzzle Attempts` (`c-p1`, `puzzlepiece.fill`, `try`/`tries`), `Attempts Today` (`c-p3`, `calendar`), `Players Faced` (`c-p2`, `person.2.fill`, `player`/`players`) (`tabs.js:3565-3571`).

### 5.5 Compare Players

Not on your own. Two green boxes side by side, 1rem apart: the first labelled with their `@name` (or name), the second `Other Player` with a menu (`chevron.down` 14) of who to compare with: `You` first, then your friends (`@name`), then everyone on the PvP board, nobody twice and not the player themselves (`tabs.js:3487-3500`).

Under them a table: `Stat`, theirs, the other's (`You` is shown by your `@name`, or your label). The Stat column is 30%, cells are centered, rows 0.45rem apart, lines at 30% (`style.css:10375-10402`). A missing number is `—`.

| Row | Value |
|---|---|
| `MMR`, `Game rating` | `{rating}[?] ±{rd}`; signed-in players only |
| `Games played` | |
| `Game record`, `Series record` | `{w}W-{l}L-{d}D` |
| `Win %`, `Series win %` | percent |
| `Avg points per game`, `Avg opponent points` | |
| `Avg point advantage` | two decimals, always |
| `Went first`, `Win % going first`, `Win % not first` | `{percent} ({count}/{games})` |
| `Avg turns per game` | |
| `Avg time per move` | `8.4 s` or `1 min 12 s` |
| `Avg rules in play`, `Total points` | |
| `Best / worst game` | `{best} / {worst}` |

(`tabs.js:3584-3603`.) Choosing someone fetches the stats again and redraws; an error is toasted and the old table stays. The stats are refused (422) for a player with no saved games, and then **both** columns read `—`.

### 5.6 Records

`Their Records`: their personal bests as cards in two columns (§12.4), with **your** best under each card you have one for, marked `Your best`. None: `{name} has no records yet.`

### 5.7 Flags

`Their Flags`: only those earned, with the seal, without what each unlocks (§7.5), in blue. None: `{name} hasn't completed any flags yet.`

### 5.8 Signed out, offline

Signed out, everything shows but the friend button. With no connection the page shows `You're offline.` or `Can't reach Golf. Check your connection.`

### 5.9 The sheet at the table

`playerStatsSheet` (`app.js:3760-3784`): tapping a player's score tag opens a sheet in that player's **seat color**, titled with their name, `Loading…` until it comes; then the title goes, the avatar stands at the sheet's top edge beside Close, and section titles are the smaller kind (2.6rem). A seat with no player id shows only the series card. On an error: the series card and the message.

Order: head (no `Challenge`; the friend button in the seat's color) · **series card** (below) · numbers · `Compare Players` with the table behind `Show comparison` / `Hide comparison` (`person.2.fill` / `chevron.up` 22) · `Their All Time Records`, only when they hold any: the Records board's cards (§12.3), not tappable · `Their Stats` behind `Show stats` / `Hide stats` (`chart.bar.fill` / `chevron.up`), the full table of D2 §8 headed `Every game {name} has played` · `Their Personal Records` · `Their Flags`.

On **your own**: `Your …` throughout, no comparison, `Show my stats`, `Every game you've played`, `You haven't completed any flags yet.`, and under your flags `Flags In Progress`: every flag left to earn with how far along it is, in the Flags tab's order.

**Series card** (`seriesTally`, `app.js:3688-3737`): a pale rounded well (radius 1.8rem, white at 55%; on the dark themes the sheet's color at 55% over black). Heading `Game {n} of {best of}`, or `Game {n}` with no set length. Pills: the kind (`Ranked`, the tournament's name; none otherwise), then the style and length:

| Series | Pills |
|---|---|
| no set length | `Play until you leave`, `No set length` |
| one game | `Single game` |
| total points | `Total points`, `{n} games` |
| best of | `Best of`, `{n} games · first to {k}` |

The last pill is a button with the rules, `House rules`, `{n} rule(s) in play` or `Vanilla`: it closes this sheet and opens that player's rules sheet (C2 §9). Below: for an opponent, `Game {n}` `{points} pts` per finished game (or `No games finished yet`), `Wins` `{n} win(s)`, and `Total` `{points} pts` when points decide it. On your own sheet, and on **everyone's when spectating**, the whole table's games instead, set out as Match history draws a match, with no winner named until there is one. At a puzzle table the card describes the puzzle (F).

### 5.10 The player card sheet

`playerSheet` (`app.js:3789-3841`): yellow, titled `Player` until the name is known. Reached at a table from a name in the series card or a held record. From `GET /api/player-card?player={id}` → `{id, mmr, provisional, pvp_streak, current_pvp_streak, seconds_played, records}`: rows `MMR`, `Best PvP win streak`, `Time played`, then `Records held` with the cards, tappable, or `No records held yet.` A bot shows only records. From `/api/stats`: `Head to head with you`, when you have met, and `Every game`. `Loading…`, `Loading stats…`, `Stats aren't available right now.`, `No saved games yet.`

---

## 6. The You tab

A strip of two at the top switches the page in place (`tabs.js:2676-2773`): `Profile` (`person.crop.circle.fill` 26) and `Your Deck` (`rectangle.stack.fill` 26), on a green card with a blue arrow under the one showing. The arrow slides over 420 ms on `--glide`; the new view fades in from 0.8rem lower over 300 ms. Tapping You on the tab bar while there switches views. The choice lasts until the app is reloaded and starts at `Profile`. The strip itself: I.

**Profile**, top to bottom (`tabs.js:3047-3066`):

1. The avatar wheel (D1 §11).
2. Field `Your Display Name` (`character.cursor.ibeam`, at most 12 characters as a person counts them, so an emoji is one). It saves 700 ms after typing stops, on Return and on leaving the field; an empty name is not saved. The avatar saves as the wheel settles. `Saved` then shows at the field's lower right for 1.8 s (1.3rem). Signed in: `POST /api/name` `{username, avatar}`; signed out, the next presence update carries it (`app.js:5462-5497`).
3. Account button, blue, 4.8rem, its words on two lines: `@{unique name}` / `Your account` (opens the account sheet, D2 §5); `Choose your unique name` / `Your games are kept under it`; or `Sign in` / `Keep your stats and add friends`.
4. The emote bar editor (D1 §3).
5. Your numbers, exactly as §5.4, from `GET /api/profile` for yourself, fetched each time the tab is drawn; nothing until it comes.
6. `Personal Records` (§12.4), from the leaderboards: `Loading your records…`, or `Play a few games and your best moments show up here.`
7. `Your Stats`, under it `Win rates, points and the rules you trigger`: `Show my stats` (`chart.bar.fill`), then the table headed `Every game you've played` (D2 §8) and `Hide stats`. With nothing saved: `No saved games yet. Finish a game to see your stats.`

**Your Deck**: §9.

---

## 7. Flags

Achievements. The server works out who has earned what from saved games, so a flag is earned the moment the game that completes it is saved; nothing is sent by the client. There are **36**. The client keeps its own copy of names, texts and rewards (`tabs.js:3156-3208`); the texts match the server's exactly.

### 7.1 The flags, in the client's order

The order matters: it breaks ties when sorting (§7.4). *Counts*: **PvP** against people only (no bot in any seat, not Pass & Play); **any** every saved game but Pass & Play, so Golfbot, Quick Play and tournaments count; **match** a whole series.

| # | Name | Text | Unlocks | Counts | Needed | Patch |
|---|---|---|---|---|---|---|
| 1 | `Wait for my cue...` | `Win a PvP game where your only moves are flips of your own cards. No swaps. No Go Fish draws.` | emote `Rushing.` | PvP | 1 | 1.5.0 |
| 2 | `Here we go...` | `Win a PvP game where you draw 5 Go Fish cards in a row and discard them all. No swaps. No flips of your own cards.` | emote `Dragging.` | PvP | 1 | 1.5.0 |
| 3 | `Let's go gambling!` | `Activate Angel Numbers' 777s in a game.` | theme Poker | any | 1 | 1.5.0 |
| 4 | `Adult swim` | `Play 50 solo games in a row against Golfbot.` | theme Pool | career | 50 | 1.5.0 |
| 5 | `Black out!` | `Activate Suited Rows and All in Black in the same hand 10 times.` | theme Focus | any | 10 | 1.5.0 |
| 6 | `Just one more game` | `Finish a game between 11pm and 6am.` | theme Night Golf | any | 1 | 1.5.0 |
| 7 | `Cupid's porcelain throne` | `Finish 10 games with a heart flush in your final hand.` | face `giveheart` | any | 10 | 1.5.0 |
| 8 | `Tear it up!` | `Activate the Ripped 5 rule in 3 games.` | card Ripped | any | 3 | 1.5.0 |
| 9 | `1, 2, 3 Fantastic 4s` | `Finish 3 games with Fantastic 4 active in your final hand.` | face `pogcat` | any | 3 | 1.5.0, 3 games since 1.5.1 |
| 10 | `Washed?` | `Lose 100 PvP games.` | face `poop` | PvP | 100 | 1.5.0 |
| 11 | `Take 5!` | `Finish a game with 5 rules in play in your final hand.` | face `crocscreech` | any | 1 | 1.5.0 |
| 12 | `No longer a casual` | `Play 3 Ranked matches.` | emote `Join Ranked!` | match | 3 | 1.5.0 |
| 13 | `Good Sport` | `Play 5 minutes of Golf.` | emote `Good game!` | career | 300 s | 1.5.0 |
| 14 | `Under Pressure` | `Win 3 games with at least 1 spectator watching.` | emote `Is it in you?` | any | 3 | 1.5.0 |
| 15 | `Give me a min` | `Run out of time on a move against another player, or go 90 seconds without making a move against Golfbot.` | emote `Brb!` | any | 1 | 1.5.1 |
| 16 | `Good swap` | `Activate JJ or QQ 50 times.` | emote `Good swap!` | any; JJ and QQ each count once a game | 50 | 1.5.2 |
| 17 | `I'm locked` | `Play a full Ranked series without sending a single emote.` | emote `I'm locked` | match | 1 | 1.5.2 |
| 18 | `Do you know?` | `Win 10 PvP series after being down in overall points going into the last game.` | face `doyouknow` | match | 10 | 1.5.2 |
| 19 | `Rain check` | `Void a Ranked series.` | emote `gtg!` | match | 1 | 1.5.3 |
| 20 | `Under par` | `Finish a Ranked series with a negative total score.` | face `goat` | match | 1 | 1.5.3 |
| 21 | `Chat disabled for 3s.` (**secret**) | `Send the same emote 3 times in a row within 2 seconds while a game is being played.` | emote `What a save!` | any | 1 | 1.5.0 |
| 22 | `I should've known` | `Lose 10 PvP series after being down in overall points going into the last game.` | face `shouldveknown` | match | 10 | 1.5.4 · `2026-12-11` |
| 23 | `Tutorial complete` | `Finish the Tutorial.` | – | milestone | 1 | 1.5.4 · `2026-12-11` |
| 24 | `Golfbot knows best` | `Lose a Tutorial game to Golfbot.` | – | milestone | 1 | 1.5.4 · `2026-12-11` |
| 25 | `Study session` | `Reach Level 10 in Rule Puzzles.` | face `study` | puzzles | level 10 | 1.5.4 · `2026-12-11` |
| 26 | `On the bracket` | `Finish a game in a tournament.` | – | tournament | 1 | 1.5.4 · `2026-12-11` |
| 27 | `Silly Goose` | `Finish 20 PvP games with a Queen in your final hand without activating Q-Q.` | 4 cards, `4 Queen Card Skins` | PvP, J-J / Q-Q on | 20 | 1.6.0 · `2026-12-12` |
| 28 | `Front row seat` | `Spectate 25 games to the end.` | face `popcorn` | watching | 25 | 1.6.0 · `2026-12-14` |
| 29 | `Binge watcher` | `Watch a full Ranked series, from its first game to its last.` | face `tv` | watching | 1 | 1.6.0 · `2026-12-14` |
| 30 | `Called it` | `Find the best move in 10 Rule Puzzles in a row.` | face `crystalball` | puzzles | 10 | 1.6.0 · `2026-12-14` |
| 31 | `Daily grind` | `Finish the Daily Puzzle 7 days in a row.` | face `pencil` | puzzles | 7 | 1.6.0 · `2026-12-14` |
| 32 | `Early bird` | `Finish a game between 5am and 8am.` | – | any | 1 | 1.6.0 · `2026-12-14` |
| 33 | `Masked Bandit` | `Activate J-J 30 times in PvP games.` | 4 cards, `4 Jack Card Skins` | PvP, games since 1.6.0 | 30 | 1.6.0 · `2026-12-14` |
| 34 | `A buck or two` | `Stack a King and a 2 in the same column 30 times in PvP games.` | 4 cards, `4 King Card Skins` | PvP, games since 1.6.0 | 30 | 1.6.0 · `2026-12-14` |
| 35 | `Ace of Clubs` | `Play 50 hours of Golf.` | card Golf Club, `Ace of Clubs Card Skin` | career | 50 h | 1.7.0 · `2026-12-15` |
| 36 | `Puzzle Master` | `Get or tie for first place on the Daily Puzzle on 3 different days.` | one card of your own, `Puzzle Card Skin` | puzzles | 3 | 1.7.0 · `2026-12-15` |

(`flags.py:267-384`.) The date is the flag's `added` day (§7.5); flags 22-36 also have `atEnd`. The dated patches follow the patch notes; several were merged while the version still read the patch before.

### 7.2 How each is judged

Only what a client port could get wrong, since the server decides:

- **Moves**: opening flips are not counted. #1 allows flips, ending a turn, a Beggars guess and a Fantastic 4 arrangement. #2 wants five draw-and-discard pairs in a row and not one swap or flip all game; its progress is the longest run out of five (`flags.py:17-37`).
- **Hours** (#6: 23:00-05:59, #32: 05:00-07:59) are where the player is, as the game ends. The client must tell the server its time zone: `POST /api/clock` `{"zone": "America/New_York"}` at every start, an IANA name; 422 `Unknown time zone`. Kept in memory, so it is sent again after a server restart only at the next start (`server.py:124-136`, `server.py:5026-5032`, `app.js:5753-5757`).
- **#4** is a run: one game against people starts it over, and its progress falls to 0%.
- **Time played** (#13, #35): from each game's deal to its end, at most 30 minutes a game (`flags.py:56-76`).
- **#15**: against people, the 90 s move clock ran out on you; against Golfbot, 90 s passed before a move of yours.
- **#17**: no emote in any game of a Ranked series that was decided, not one given up or voided.
- **#18 and #22**: before the series' last game you had more points than at least one opponent. Not for a one-game series or one that was given up.
- **#19**: either player may have offered. A series voided before its first game ended counts too.
- **#20**: your total over a Ranked series that was played out, below zero.
- **#21**: three sends of one emote, first to third within 2.0 s, while the game is on, not at its results (`server.py:5107-5120`).
- **#28**: a game counts when it is saved and you were connected as a spectator at **any** moment of it, once per game, never one you were seated in. **#29**: the same for every game of a decided Ranked series (`server.py:756`, `server.py:906-916`, `server.py:5246-5251`).
- **#31**'s run is the longest ever. **#36** counts a day only once it is over.
- Games changed with debug tools and games played offline are not saved, so count for nothing. Rule Puzzle and Daily Puzzle hands are not games here.
- A flag earned stays earned: it is worked out from history, which only grows.

### 7.3 `GET /api/flags`

(`server.py:4392-4409`.)

| Field | Type | Meaning |
|---|---|---|
| `earned` | string array | names |
| `emotes`, `themes`, `cards` | string arrays | ids unlocked |
| `puzzle_card` | string | your Puzzle card's design, such as `puzzle-7h`, earned or not |
| `progress` | `{name: 0-100}` | whole percent, rounded down, for every flag |
| `share` | `{name: number}` | percent of players who have it, to a tenth. A player is anyone who has finished a game (not Pass & Play) or has puzzle or watching progress |
| `unclaimed` | string array | earned and not yet claimed, oldest first (§8) |

The client asks at start, whenever Flags or You is drawn afresh, and 700 ms after a game ends at your table (not a spectated one or a Puzzle Rush's puzzle; `app.js:3563-3576`). The answer is kept on the device (`golf-flags`), so themes, emotes and cards are right from the first frame and while offline. If the request fails nothing changes.

**What is locked** until its flag is earned (`ui.js:392-399`): emotes `rushing`, `dragging`, `isit`, `gg`, `brb`, `save`, `ranked`, `giveheart`, `pogcat`, `poop`, `crocscreech`, `goodswap`, `locked`, `doyouknow`, `gtg`, `goat`, `shouldveknown`, `study`, `popcorn`, `tv`, `crystalball`, `pencil`; themes `poker`, `pool`, `focus`, `night`; every card design. `What a save!`, `Join Ranked!`, Poker and Night Golf were free at 1.4.0. A saved theme that is locked falls back to Original; a locked emote on the bar is left out. The server refuses a locked emote with 403 `Earn the flag “{flag}” to use this emote.` (curly quotes).

### 7.4 The Flags tab

(`tabs.js:3470-3472`.) Title `Your Flags`, under it `Complete flags to unlock new items... and bragging rights!`, the cards, and at the foot, centered: `A flag that names a rule only counts games with that rule active.`

**Order** (`tabs.js:3456-3461`), each rule breaking the last one's ties: not earned before earned; then, of those not earned, new ones first; then, earned or not, those with `atEnd` past their week after the rest; then the furthest along first (except among those `atEnd` ones, which keep the list's order); then the list's order.

Cards go into two columns, left then right, 1.6rem apart, 2.2rem between cards in a column, each only as tall as its contents. **Columns are evened out only for 3 to 16 cards** (§18); the tab's 36 simply alternate.

Before the first answer, the copy kept on the device is drawn (on a new device, everything at 0%). There is no loading or error state.

### 7.5 A flag's card

A panel 0.4rem thick, radius 2.4rem, padding 1.6rem, its contents centered 0.6rem apart (`tabs.js:3437-3469`, `style.css:8384-8794`):

1. **Corner badge**, leaned −10°, 2.2rem above and 1.4rem left of the card: `hourglass` 40, and 1.2rem to its right the progress, `{n}%`, as a 2.8rem sticker. Earned: `checkmark.seal.fill` 40 alone.
2. **`NEW`** pill on the upper right corner, orange (`c-s4`), white 700 1.5rem, leaned 8°, when the flag was added less than 7 days ago, counted from midnight UTC of its `added` day. Earned flags keep it too.
3. Name, 700 1.9rem.
4. What it unlocks, if anything, and 0.6rem closer under it the kind in `--c`: `Theme`, `Text Emote`, `Face Emote`, `Individual Card Skin`, or the name given in §7.1.
5. How to earn it, 1.35rem. The secret flag says `???` until earned.
6. `{n}% of players` in `--c`: a whole number from 10 up, one decimal below 10 unless whole. Missing until known.

Color: green; purple once earned; on a profile, the profile's accent. Profiles leave out item 4, and others' profiles the progress.

| Reward | Locked | Earned |
|---|---|---|
| theme | the Golf logo in that theme's colors at 60%, blurred (about 1.2rem as seen), in 13.6 × 6rem | in focus |
| text emote | an empty 10 × 3.6rem bubble: `--paper`, 0.3rem `--ink` edge, radius 1.2rem | the saying, 700 1.6rem, as wide as it needs |
| face emote | the picture at 5.6rem, blurred 1.6rem | in focus |
| card | the back of a card, 4.411 × 6.15rem | its face in the design |

Over each locked one, `lock.fill` 18, drifting. Cards pop in from scale 0.6 over 0.45 s on `--spring`, `min(i, 9) × 45 + 60` ms apart.

---

## 8. Flag Complete!

A flag earned since claims were introduced is announced once per player, on the home screen, on whichever device gets there first. **Claiming gives nothing**: the reward was unlocked when the flag was earned. It only marks the announcement as seen (`claims.py:1-9`).

**When** (`tabs.js:3246-3250`): the home screen is in front, no sheet is open, and `unclaimed` names at least one flag this client knows. Looked at 500 ms after the home screen is opened and each time flags are loaded. Never at a table.

**The sheet** (`tabs.js:3251-3261`): purple, rising as any sheet, with the `win` haptic. No Close button.

- Centered: `flag.2.crossed.fill` 44 and `Flag Complete!` (2.8rem), or `{n} Flags Complete!`.
- `You've earned a new flag.` or `You've earned new flags.` (1.5rem, 80%).
- Each flag's earned card (§7.5), one column, in list order.
- `Claim`, purple, full width, `checkmark.seal.fill` 30.

**Claim** closes it and sends `POST /api/flags/claim` `{"flags": [names]}` (at most 64) → `{claimed: [...], unclaimed: [...]}`. It sends every unclaimed name at once. Names not earned are ignored. A failure is silent, and the sheet comes back when flags are next loaded.

Put away without claiming, by tapping the dimmed area, the sheet returns at the next of the moments above.

Flags earned before claims were kept (before 1.5.2) were all taken as claimed (`server.py:1163-1170`). A debug server hands out every flag but never lists those as unclaimed.

---

## 9. Your Deck

Every card has an ordinary face (`Classic`). A **design** is a different face for one particular card. Designs are unlocked by flags, and Your Deck is where a player chooses which ones their cards wear. How designs are drawn, and whose design a card wears at the table: C1 §2 (in short: a card in a hand wears its owner's, a pile card the viewer's own, a held card its holder's; `board.js:457-473`).

### 9.1 The designs

| Id | Card | Name | Flag |
|---|---|---|---|
| `ripped-5d` | 5♦ | `Ripped` | `Tear it up!` |
| `goose-qs`, `goose-qc` | Q♠ Q♣ | `Canada Goose` | `Silly Goose` |
| `goose-qh`, `goose-qd` | Q♥ Q♦ | `Goose` | `Silly Goose` |
| `raccoon-js`, `raccoon-jc` | J♠ J♣ | `Raccoon` | `Masked Bandit` |
| `raccoon-jh`, `raccoon-jd` | J♥ J♦ | `Cinnamon Raccoon` | `Masked Bandit` |
| `buck-ks`, `buck-kc` | K♠ K♣ | `Melanistic Buck` | `A buck or two` |
| `buck-kh`, `buck-kd` | K♥ K♦ | `Whitetail Buck` | `A buck or two` |
| `club-ac` | A♣ | `Golf Club` | `Ace of Clubs` |
| `puzzle-{card}` | one of 39: A to 10 in every suit but 5♦ | `Puzzle` | `Puzzle Master` |

(`board.js:371-397`.) Each player has **one** puzzle card, always the same, derived by the server from their player id (`flags.py:389-397`) and given as `puzzle_card`; the other 38 are never shown. Signing in changes the id, and so the card. A debug server adds nine plain colored designs that no flag gives (`gold-as`, `midnight-7s`, `rose-ah`, `gold-kh`, `lavender-qd`, `sky-10d`, `mint-jc`, `coral-3c`, `sky-3c`).

### 9.2 The page

Title `Your Deck`, under it `Tap a card, then the card to swap it with, or hold and drag it there`. Then, for Spades, Hearts, Diamonds, Clubs in that order (`tabs.js:2805-2830`, `style.css:10467-10664`):

1. **Heading**: the suit symbol 26 (leaned −6°, 4°, −4°, 6°), in its cards' colors, and `Spades`, `Hearts`, `Diamonds` or `Clubs` (700 2.2rem).

   | | Spades, clubs | Hearts, diamonds | Diamonds, four-color | Clubs, four-color |
   |---|---|---|---|---|
   | edge | `--ink` | `--red` | `#e8782a` | `#3f7fd6` |
   | fill | `#e7e7e7` | `#fce5e5` | `#fcede2` | `#e5f0fc` |
   | edge, dark themes | `--ink` | `#f08a86` (Focus `#c25e59`) | `#f2a061` | `#7fb0f2` |
   | fill, dark themes | `#1e211f` | `#2e1c1c` | `#2e2219` | `#1c242e` |

   Dark themes are Poker, Night Golf and Focus.
2. **The deck**: A, 2 … 10, J, Q, K, five to a row, 1rem between rows, 0.6rem between columns, each card at 62% (5.47 × 7.63rem), in the design it wears.
3. **The box**: a dashed 0.4rem `--fw` outline, radius 2rem, labelled `Collected Spades` and so on. In it, same size and grid, each with its name beneath (700 1.15rem, `--fw`, two lines at most; 3rem kept for it): for each card in turn, `Classic` if it is wearing a design, then every unlocked design it is not wearing. After all of those, each design still **locked**: the back of a card, `lock.fill` 22 over it, named `Locked`, not tappable, read as `A locked {card}: earn the {flag} flag`.

A card in the deck can be tapped only when it has at least one unlocked design. Labels: `{card}, {design}, in your deck`, `{design or Classic} {card}, collected`; `{card}` is like `Queen of hearts`.

### 9.3 Swapping

Two cards are **partners** when they are the same playing card, one in the deck and one in the box (`tabs.js:2876`).

**Tap** (`tabs.js:2892-2910`):

| Picked up | Tap | Result |
|---|---|---|
| nothing | a card | picked up, `tap` haptic |
| a card | the same card | put down |
| a card | its partner | swapped |
| a card | any other card | that one is picked up instead |
| a card | anywhere else | put down |

Scrolling does not put it down, so the box can be scrolled to. It is kept by its key, so it survives the page being redrawn, but not a switch to `Profile`.

**Looks.** Picked up: springs to scale 1.07, lift 0.8, 0.6rem up; a dashed 0.35rem `--p1` outline 0.5rem outside it. Partners: the same outline filled with 14% `--p1`, breathing to 80% over 1.6 s, and a blue pill `Swap` across the middle (white 700 1.2rem, `--p1`, radius 1.2rem). Any other press: scale 0.94.

**Drag** (`tabs.js:2921-3046`). A finger held still for **220 ms** picks the card up; moving more than 8px before then is a scroll. A mouse picks it up after 5px. Picked up: springs overshoot to 1.14 and it is kicked (`scale` +2.4), `grab` haptic, a drop shadow 0.3rem right and 0.5rem down, above everything. It follows the finger on the table's card springs (C2 §0), leaning `clamp(velocity × 0.02, −20, 20)` degrees, velocity smoothed 0.6/0.4 and the lean let go after 70 ms still. Within 3px of a partner: that partner's fill goes to 34%, its outline solid, its `Swap` pill to 1.25, with a `snap` haptic and a kick of 1.2.

Let go over a partner: `drop` haptic and the swap. Let go elsewhere, or interrupted: it springs back and is put down. Picked up and let go without moving: it stays picked up, as after a tap. The page does not scroll while a card is carried.

**The swap**: both cards take each other's place, each sliding from where it was drawn (the carried one from where it was let go), scale 1.08 to 1, over 520 ms, `cubic-bezier(0.34, 1.3, 0.64, 1)`, with a `snap` haptic. Instant with reduced motion.

### 9.4 What is new

A design just unlocked is counted on the You tab's icon and on `Your Deck` in the strip (`tabs.js:2685-2742`): a blue badge, label `{n} new card skin(s)`. Its card wears a small orange `NEW` pill (1rem type, 0.8rem above and 0.9rem right of it) that travels with it. Tapping or picking up that card marks it seen: the pill shrinks to 0.4 and fades over 220 ms, and the counts drop by one. When friend requests show on Play while neither tab is the one in front, the You tab's badge moves to its other corner (`style.css:7521-7526`).

Seen designs are kept on the device (`golf-deck-seen`). A device with nothing kept starts with everything already unlocked as seen, except designs whose flag is still unclaimed.

### 9.5 Data

`deckChoices` is `{"QH": "goose-qh"}`: card label and suit to design id; a card not in it is Classic. It is stored as JSON text in the preference `deck`, which follows the account (E §1), and on the device (`golf-deck`) (`board.js:413-456`).

- A choice for a design that is not unlocked stays stored but is drawn Classic (`board.js:443-446`).
- Signing in: the account's deck wins if it has one; an account with none is given the device's (`app.js:4721-4729`).
- Every swap saves both copies, and tells the server at once.

**`POST /api/deck`** `{"choices": {card: id}}`, at most 52, nothing else in the body → always `{"ok": true}` (`server.py:5034-5061`). Anything malformed, unknown, not unlocked, or a puzzle card not your own is dropped without saying so. The server keeps the result through restarts and sends every table you are at its new state. Each seat's deck is in the table state as `skins[seat]` (`server.py:1544`).

The client sends it at start when it has any choices, after signing in, on each swap, and once for a table whose `skins` for your seat differ from yours (`board.js:474-490`). Failures are ignored. An offline table is given the deck directly (`offline.js:170`; J).

---

## 10. Ranked splits and ratings

### 10.1 The calendar

Ranked runs in **splits of two weeks**, turning at midnight **America/New_York** between a Sunday and a Monday (`splits.py:12-49`). Split 1 was everything before Monday 14 December 2026, 00:00; split 2 runs from then to 28 December, split 3 to 11 January 2027, and so on. They are counted in local days, so daylight saving does not shift them. The server sends times; the client never computes a split.

`GET /api/leaderboards` carries `split: {number, starts_at: number or null, ends_at}`. The PvP board's line under its title: `Split {n} · ends in {d} days`, with `d` the days left rounded up, or `Split {n} · ends tonight` once 24 hours or less remain (`tabs.js:2620-2624`). Before the boards load: `Ranked by MMR from Ranked series`.

### 10.2 What a turn does

At the first look after midnight (`progression.py:185-198`):

- every rating with a result is put away as that split's final one;
- everyone's MMR **and** game rating start over at 1000, unsure (`?`), and every win, draw and loss count at 0;
- the PvP board is empty until someone finishes a Ranked series.

Kept for good: the `Highest MMR` record, streaks, Match history, stats, flags. A patch no longer changes ratings. A result belongs to the split in which it is **finished**: a series begun before midnight and decided after it counts in the new split only.

The client gets no event. The boards and profiles change at their next fetch, the recap (§11) shows at the next visit to the home screen in a new app session, and a notification goes to those who want it (§14).

### 10.3 Ratings

Everyone has two: **MMR**, from Ranked series, and the **game rating**, from the games inside them. The server does all of it; a client shows what it is given.

- Since 1.6.0 a rating is worked out from **all** of the player's results this split together, so their order does not matter, and an unexpected result counts for more (`glicko.py:94-117`, `progression.py:248-323`).
- A win always raises it and a loss always lowers it, by at least half of what that result is worth alone (`LEAST_SHARE`, `progression.py:278-295`).
- It moves only when its own player has a result. Not playing makes it less certain, never lower.
- It is **provisional**, shown with `?`, while its deviation is above 110 (`glicko.py:17`). Profiles, the puzzle board and stats show the `?`; the PvP board, the Friends list and the recap do not.
- A player with no series this split has a rating of 1000 with no results. `/api/friends`, tables and Watch send that as `1000`; profiles send `mmr: null`.
- `forfeit_mmr_loss` in a Ranked table's state is what leaving now would cost (C2 §10).
- Result entry, in a game's `game_rating` and in the deciding game's `mmr`: one per player, `{id, label, before, after, delta, rd}`, whole numbers (`progression.py:297-323`).

Leaving a Ranked series, or being away from it for 180 s, loses the game being played and the series (`server.py:5352-5384`). A voided one changes no series rating, but games already finished in it have moved the game rating.

---

## 11. The split recap

The first time a player opens the home screen after a split has ended, a sheet looks back on it. Once per player and split, on any device.

### 11.1 Contract

`GET /api/split/recap` → `{"recap": null}` (no split has ended, or nobody played in the last one), or (`progression.py:499-525`, `server.py:4446-4461`):

| Field | Type | Meaning |
|---|---|---|
| `number` | number | the split that ended |
| `ended_at` | number | Unix seconds |
| `players` | number | rows on its board, all guests as one |
| `top` | array, at most 3 | board rows: `id, label, avatar, mmr, provisional, wins, draws, losses, game_rating, games {wins, draws, losses}`; the Guest row also has `guests` and `win_rate` |
| `me` | the same and `rank`, or null | you; null if you finished no series in it. A guest's `rank` is their place among the accounts |
| `next` | `{number, starts_at, ends_at}` | the split after it |
| `seen` | bool | you have seen it |
| `preview` | bool | debug servers: `?preview=1` recaps the split under way as if it had just ended |

`POST /api/split/recap/seen` `{"split": n, "csrf_token": "…"}` → `{"seen": true}`; 403 `Refresh the page and try again.` with a bad token. A guest's is kept by browser. If the server's numbers are ever corrected it raises a revision, and everyone sees the recap once more (`progression.py:19-23`).

### 11.2 When

After the home screen is up and any new patch's notes are dealt with, 400 ms later, **once per app session** (`tabs.js:140-141`, `app.js:1679-1702`). While another sheet or dialog is open it waits, looking again every 1.5 s. Nothing shows for a null or seen recap, or on failure. Someone new (signed out, no `me`, and no saved name, avatar or settings on the device) is not shown it: it is marked seen silently. If another sheet opened or the home screen was left during the request, it is asked for again the next time the home screen is opened.

It is marked seen when put away, in **any** way.

### 11.3 The sheet

Green, with no Close button. It may rise higher than other sheets: to 7.4rem below the status bar (or below 1.6rem), just under the logo (`style.css:8454-8456`). With `n` the split that ended:

1. Headline, one line, centered, 2.6rem, and a line under it, 1.5rem at 80%:

| You | Headline | Line |
|---|---|---|
| did not play | `Split {n} is over!` | `Here's how the board finished.` |
| came first | `You won Split {n}!` | `Top of the board, out of {players}. Congratulations!` |
| second or third | `You made the podium!` | `{place} of {players} in Split {n}. Congratulations!` |
| below | `Split {n} is over!` | `You finished {place} of {players}.` |

   Places: `1st`, `2nd`, `3rd`, `4th`, `11th`, `12th`, `13th`, `21st`, `111th` (`app.js:1707-1710`).

2. `Top of Split {n}` (1.7rem, centered) and up to three board rows, not tappable: yellow (`c-p3`), silver, bronze, each with `trophy.fill` 30 in its metal, avatar 16 (`person.fill` without one), your star or the friend mark, name, `Series {w}W–{l}L–{d}D`, `Games {w}W–{l}L–{d}D`, and the MMR in sticker digits over `MMR` (3.8rem for the first, 2.9rem for the others). Silver is `#a7b1bb` on `#eef1f4`, text `#4a545e`; bronze `#d2812f` on `#f9e4cc`, text `#6e421a`, the same in every theme (`style.css:593-603`). Each enters as a list row, 180 ms and then 55 ms apart.

3. If you played, a blue card: your star and `Your split` (1.5rem, 80%); the MMR in 6.4rem digits with `MMR`; `{place} of {players} players` with the place in 2rem bold (`player` for one); two tiles, `{w}W–{l}L–{d}D` over `series` and over `games`. If not, a green card: `You didn't play Ranked in Split {n}. Split {n+1} is on now: finish a Ranked series and you're on the board.`

4. `Split {n+1} has begun · ends {when}`: `tonight` (a day or less), `in a week` (exactly 7 days, rounded up), `in {k} weeks` (other whole weeks), else `in {d} days`.

5. `On to Split {n+1}!`, yellow, full width, `figure.golf` 28: closes it.

A podium place plays the `win` haptic. No `?` is shown anywhere.

### 11.4 Fireworks

Over the sheet and the dimmed screen alike, not in the way of touches, for as long as the sheet is up; none with reduced motion (`app.js:1772-1854`).

- First burst 500 ms after opening, then one every 1.1-2.2 s; 55% of the time a second one follows 250-600 ms later.
- Center: 15-85% of the width, 8-58% of the height. Size factor `s = 1.9 × clamp(min(width, height) / 520, 0.7, 1.3)`, in points.
- 22-33 sparks, evenly around with up to 0.3 rad of jitter, speed `(70 to 180) × s` points a second, radius `(1.6 to 3.2) × s` shrinking to half. Gravity `170 × s`, drag `e^(−2.2 t)`.
- One color a burst: `--p1`, `--p2`, `--p3`, `--p4` or `--fw` of the theme. Life 1.3-1.7 s, opacity `1 − t²`.
- A white flash at the center for the first 140 ms: radius `(4 + ms/10) × s`, opacity from 0.7 to 0.

Paused while the app is in the background.

---

## 12. Records

### 12.1 What they are

All-time bests, worked out from every saved game each time the leaderboards are asked for. **Quick Play and Rule Draft games never count** (`records.py:19-22`); nor do offline, Tutorial, puzzle or debug-edited ones, which are not saved as matches. All of them come in `GET /api/leaderboards` (`server.py:3379-3415`): `{pvp, solo, puzzles, records, personal, patch, split}`. The three boards are Appendix I's and D2 §7's.

`records` maps each key to a record or null. Common fields: `id`, `label`, `at` (Unix seconds or null), `avatar`. `personal` has your own bests by the same keys (and `vs_cpu` for `ai_vs_players`), and `id`.

### 12.2 How each is won

| Key | Rule | Value fields |
|---|---|---|
| `highest_mmr` | highest MMR after any Ranked series, ever, or as it stands now | `mmr` |
| `pvp_streak` | most 1v1 games against people won in a row; a draw or loss ends it; the first to reach it holds it | `streak` |
| `comeback` | most points a winner was ever behind the leader, by the scores showing after each turn | `points, scores, opponents` |
| `games_today` | most games finished since midnight, **server time** | `games` |
| `modifiers_in_game` | most different rules in play for one player in one game | `count, rules` |
| `yapper` | most emotes sent at tables | `emotes` |
| `longest_pvp` | most turns in a 1v1 game between people; not a forfeit | `turns, players, scores, ids` |
| `bogey`, `lowest` | most and fewest points a person finished a game with; not a forfeit | `points, scores` |
| `party` | most signed-in players in one game, at least 2 | `count, players, ids, seats` |
| `most_time` | total time from deal to end, at most 30 minutes a game | `seconds` |
| `ai_vs_players` | Golfbot's points against everyone's, all solo games together | `bot_points, player_points, games` |
| `luck` | largest share of random first turns taken, from 20 such games | `first, games, rate` |
| `gospel` | most sign-ups through one's invite link (§3); since 1.5.2 only those | `count` |
| `connected` | most friends; requests do not count | `count` |
| `daily_streak` | most days in a row with the Daily Puzzle finished | `count` |
| `spectacle` | most spectators at one game | `count, players, scores, ids` |
| `upset` | series won from furthest behind on rating; not a forfeit | `gap, ratings, opponent, points, winner` |
| `recruit` | newest account with a unique name | `unique_name` |
| `most_modifier`, `least_modifier`, `comeback_modifier` | rule brought into play most often; in the smallest share of its games; for winners who had been behind | `key, name` and `activations`, or `rate, active, games`, or `wins` |

(`records.py:25-461`, `records.py:605-626`.) Never counted as most common or as comeback rule: those in `always_in_play`, `["Poisoned Card"]`. A best of one game, or a streak, is held until beaten. `games_today` starts over at midnight; `connected`, `luck`, `gospel`, `yapper`, `most_time` and the rule records are totals or shares worked out afresh each time, so a holder can be overtaken, or fall back, without anyone setting a best.

### 12.3 The record cards

The Records view of Aces (its page: I) and the cards on a player's sheet. 22, in this order, in two columns as §7.4 (22 cards are not evened out). Built by `recordCards` (`app.js:4852-4922`).

`{who}` is the holder's name with its mark. `[· {date}]` shows when `at` is known. Units after a slash are for a count of one / any other.

| # | Title | Color, symbol | Value, unit | Line | When nobody holds it |
|---|---|---|---|---|---|
| 0 | `Highest MMR` | `c-p3` `crown.fill` | `mmr` `MMR` | `[· {date}]` | `No Ranked series finished yet. MMR started with patch 1.4.0.` |
| 1 | `Best PvP win streak` | `c-s4` `flame.fill` | `streak` `win`/`wins` | `won {n} 1v1 game(s) in a row against other players[ · {date}]` | `No 1v1 games won against another player yet.` |
| 2 | `Biggest comeback` | `c-p2` `arrow.up.right` | `points` `pts` | `was {n} pts behind {opponent, or "{k} players"} and won {scores with –}[ · {date}]` | `No comebacks yet. The winner has to have been behind at some point.` |
| 3 | `Most games today` | `c-s7` `clock.arrow.circlepath` | `games` `game`/`games` | `has finished the most games since midnight` | `No games finished today yet.` |
| 4 | `Most common rule` | `c-p1` `star.fill` | `activations` `time`/`times` | **`{rule}`** `has come into play {n} time(s), the most of any rule` | `No rules have come into play yet.` |
| 5 | `Least common rule` | `c-p4` `wand.and.stars` | `rate` percent | **`{rule}`** `came into play in {active} of {n} game(s) it was on` | `Not enough games with rules yet.` |
| 6 | `Comeback rule` | `c-s5` `bolt.fill` | `wins` `win`/`wins` | **`{rule}`** `was in play for the winner in the most comeback wins` | `No comeback wins with a rule yet.` |
| 7 | `Most rules in play on one hand` | `c-s6` `sparkles` | `count` `rule`/`rules` | `had {n} in play in one game: {rules}[ · {date}]` | `No games with rules in play yet.` |
| 8 | `Biggest yapper` | `c-p2` `text.bubble.fill` | `emotes` `emote`/`emotes` | `has sent the most emotes at the table` | `No emotes counted yet. Counting started with this update.` |
| 9 | `Longest 1v1 game` | `c-s7` `clock.arrow.circlepath` | `turns` `turn`/`turns` | **`{a} vs {b}`** `finished {x} to {y} after {n} turns[ · {date}]` | `No 1v1 games between players yet.` |
| 10 | `Bogey monster` | `c-p1` `tortoise.fill` | `points` `pts` | `finished a game on {n} pts, the most ever (scores: {x, y})[ · {date}]` | `No games finished yet.` |
| 11 | `Lowest score` | `c-s5` `bird.fill` | `points` `pts` | `finished a game on {n} pts, the fewest ever (scores: {x, y})[ · {date}]` | `No games finished yet.` |
| 12 | `It's a party` | `c-s4` `person.3.fill` | `count` `signed in` | **`{names}`** `all played in one game[ of {seats}][ · {date}]` | `No game with two signed-in players yet.` |
| 13 | `Most hours played` | `c-s2` `hourglass` | `timeParts` | `has spent {time} in games` | `No games played yet.` |
| 14 | `CPU vs. all players` | `c-s6` `cpu.fill` | difference `pts` | `is ahead of`, `is behind` or `is level with`, then ` everyone put together: {bot} pts to the players' {players} over {n} game(s) of solo play (lowest wins)` | `No solo games against Golfbot yet.` |
| 15 | `Luck of the draw` | `c-p1` `dice.fill` | `rate` percent | `gets to go first {rate} of the time ({first} of {n} game(s))… because of course they do!` | `Nobody has played 20 games with a random first turn yet. Counting started with patch 1.4.0.` |
| 16 | `Spreading the gospel` | `c-s7` `link` | `count` `player`/`players` | `has brought the most people to Golf through invite links` | `Nobody has signed up through an invite link yet. Share yours from the Friends sheet!` |
| 17 | `Quite the spectacle` | `c-p4` `binoculars.fill` | `count` `spectator`/`spectators` | **`{a} vs {b}`** `finished {x} to {y} in front of the biggest crowd[ · {date}]` | `No game has had a spectator yet. Counting started with patch 1.4.0.` |
| 18 | `Newest recruit` | `c-s5` `leaf.fill` | `Today`; `1` `day ago`; `{n}` `days ago`; `New` with no date | `is the newest Golf account[ · joined {date}]` | `No accounts yet.` |
| 19 | `David vs. Goliath` | `c-p2` `arrow.up.right.circle.fill` | `gap` `pts apart` | `({rating}) won a series against {opponent} ({rating}), {x} to {y}: the biggest upset by rating[ · {date}]` | `No rated series has gone to the lower-rated player yet.` |
| 20 | `Well connected` | `c-p1` `person.2.fill` | `count` `friend`/`friends` | `has added the most friends` | `Nobody has added a friend yet.` |
| 21 | `Daily Puzzle streak` | `c-p2` `calendar` | `count` `day`/`days` | `finished the Daily Puzzle the most days in a row[ · {date}]` | `Nobody has finished a Daily Puzzle yet.` |

A small note (1.15rem, 70%) ends card 4, `Leaves out Poisoned Card, which comes into play every game it's on.`, and card 6, `Leaves out Poisoned Card.`

**A held card** (`style.css:6786-6836`, `style.css:10305-10336`): symbol 40 on the upper left corner, title 700 1.9rem, the value in 4.4rem sticker digits with its unit at 1.8rem beside it (under it when they do not fit), then the holder on a line of their own (avatar 22 in the card's color, name 1.5rem bold), then the line, 1.35rem. Cards 9 and 17 name the game's winner there and drop the two players' names from the line; after a draw, and always on card 12, the names stay in the line, there is no holder line and the card cannot be tapped. Tapping a held card opens the holder's profile; pressed, scale 0.97. A new holder since Aces was last looked at wears `NEW` (I).

**Your own best** hangs under the card, 0.8rem below: the card's fill, 0.4rem border at 45% of its color, radius 2.4rem, the value in 3.2rem digits, its unit 1.4rem, and 700 1.25rem text:

| Case | Text |
|---|---|
| you hold it, or were part of it | your star and `You hold this record`, no value |
| your value equals the record | `Ties the record` |
| otherwise | 0 `Your highest` · 1 `Your best streak` · 2 `Your biggest` · 3 `Yours today` · 4, 5, 6 `Yours: {rule}` · 7 `Your most` · 8 `Yours` · 9 `Your longest` · 10 `Your highest` · 11 `Your lowest` · 12 `Your biggest` · 13, 15, 16, 20 `Yours` · 14 `You're ahead of Golfbot`, `You're behind Golfbot`, `You're level with Golfbot` · 17 `Your biggest crowd` · 18 `You joined` · 19 `Your biggest` · 21 `Your longest` |
| you have none | nothing |

### 12.4 Personal records

The cards on the You tab, on a profile and on a player's sheet (`tabs.js:3069-3129`), in this order, only those the player has:

| Title | Color, symbol | Value, unit | Note |
|---|---|---|---|
| `Wins vs people` (Golfbot only) | `c-p3` `person.2.fill` | wins | `{d} draw(s) · {l} loss(es) · {n} games` |
| `Highest MMR` | `c-p3` `crown.fill` | `MMR` | |
| `Best PvP win streak` (Golfbot: `Best win streak vs people`) | `c-s4` `flame.fill` | `win(s)` | |
| `Biggest Comeback` | `c-p2` `arrow.up.right` | `points` | |
| `Most Games Today` | `c-s7` `clock.arrow.circlepath` | `game(s)` | |
| `Lowest score` | `c-s5` `bird.fill` | `pts` | |
| `Highest score` | `c-p1` `tortoise.fill` | `pts` | |
| `Most rules on one hand` | `c-s6` `sparkles` | `rule(s)` | |
| `Longest 1v1 game` (Golfbot: `Longest game`) | `c-s7` `clock.arrow.circlepath` | `turn(s)` | |
| `Favorite rule` | `c-p4` `star.fill` | `time(s)` | `{rule}` |
| `Emotes sent` | `c-p2` `text.bubble.fill` | `emote(s)` | |
| `Biggest party` | `c-s4` `person.3.fill` | `signed in` | |
| `Time played` | `c-s2` `hourglass` | `timeParts` | |
| `Rarest rule` | `c-p4` `wand.and.stars` | percent | `{rule}: in play in {active} of {n} game(s) it was on` |
| `Comeback rule` | `c-s5` `bolt.fill` | `win(s)` | `{rule}, in play in the most comeback wins` |
| `Vs. the CPU` | `c-s6` `cpu.fill` | difference `pts` | `Ahead of Golfbot: {mine} pts to its {bot} over {n} solo game(s) (lowest wins)`; or `Behind`, `Level with` |
| `Went first` | `c-p1` `dice.fill` | percent | `{first} of {n} games` |
| `Players invited` | `c-s7` `link` | `player(s)` | |
| `Friends` | `c-p1` `person.2.fill` | `friend(s)` | |
| `Daily Puzzle streak` | `c-p2` `calendar` | `day(s)` | |
| `Biggest crowd` | `c-p4` `binoculars.fill` | `spectator(s)` | |
| `Biggest upset` | `c-p2` `arrow.up.right.circle.fill` | `pts apart` | `Beat {name}, {mine} to {theirs} on rating` |
| `Joined` | `c-s5` `leaf.fill` | `Today`, or `{n}` `day ago`/`days ago` | |

The date, when there is one, is a line of its own. A best that is also the all-time record ends with a yellow `trophy.fill` 20 and `All time record!`. On someone else's profile your own value hangs under each card with `Your best`.

### 12.5 A record changing hands

**In the app** (`tabs.js:3276-3354`). Each time the leaderboards are fetched, the holders of fourteen records are compared with those this device last saw (`golf-record-holders`). One you now hold, or one you held and someone else now does, drops a pill in from the top:

- `Record broken!`, the record's name, `The record is yours!` (gold, `win` haptic); or `Record lost`, its name, `Taken by {name}` (red, `lose` haptic). Its symbol 44 at the right; `Dismiss` below.
- Several come one after another. It stays until dismissed and can appear at a table. Same motion as §4.4. A device that has never looked only takes the holders in.
- The boards are fetched at start, 900 ms after a game ends at your table, and with Aces and You.

Names: `Highest MMR`, `Best PvP win streak`, `Biggest comeback`, `Most games today`, `Most rules in play on one hand`, `Biggest yapper`, `Bogey monster`, `Lowest score`, `Most hours played`, `Luck of the draw`, `Spreading the gospel`, `Well connected`, `Daily Puzzle streak`, `David vs. Goliath`.

**By notification** (`server.py:2500-2602`): within about 5 s of a game being saved or a friendship made or ended, to both players: `Record broken!`, `You now hold {record}.`, and `Record lost`, `{name} took your {record} record.` (`Someone` without a name), opening Aces. Kept in their Notifications history; pushed unless `Records won or lost` is off. Thirteen records: not `Daily Puzzle streak`.

---

## 13. The solo streak

Games in a row won against Golfbot in Play Solo, whatever the rules, for guests too (`progression.py:534-556`).

- A win adds one. A loss ends it. **One draw leaves it on notice; a second draw in a row ends it.** Leaving a game in play ends a guest's; a signed-in player's game is saved and waits instead (`server.py:5326-5329`).
- A new patch carries the run and its draw on (`progression.py:136-158`). The best is over every patch.
- Signing in during Play Solo moves the guest's streak, record and best to the account, whichever run is stronger (`progression.py:558-590`).
- In a game's state: `streak: {current, best, draws}`; each saved game has the `streak` it left. Match history shows the longest a session reached.
- Alight while above zero and not on notice, gray otherwise, at the table (C1 §7) and on the Solo board. On a profile only zero puts it out.

---

## 14. Drops

When a Ranked split begins or a limited-time mode opens, everyone who asked for it is told once (`drops.py`, `server.py:2558-2588`). Looked at every minute; what has been announced survives a restart.

| | Title | Body |
|---|---|---|
| split | `Split {n} has started!` | `Ranked MMR has reset. Play Ranked to climb the new leaderboard.` |
| Puzzle Rush | `Puzzle Rush is out now!` | `A limited-time mode: Race others to the most puzzle points in a minute.` |
| Rule Draft | `Rule Draft is out now!` | `A limited-time mode: Draft your rules before every game, two at a time.` |

Rule Draft is not released at this commit (`rule_draft.py:21`). Drops go in everyone's Notifications history, from the time each player was first seen on; a push only to devices with `New splits & limited-time modes` on. There is nothing in the app itself when one happens.

---

## 15. Storage, timers and limits

### 15.1 Kept on the device

| Key | Contents | Account copy |
|---|---|---|
| `golf-flags` | the last `/api/flags` answer (§7.3) | no |
| `golf-deck` | `{card: design}` (§9.5) | the preference `deck` |
| `golf-deck-seen` | array of design ids seen (§9.4) | no |
| `golf-record-holders` | `{record: {id, label}}` (§12.5) | no |
| `golf-invited-by` | a unique name, until used (§3) | no |
| `golf-aces-seen` | what was on the boards when last looked at | no; I |

In memory only: friends asked by notification this visit, challenges already answered, whether the recap has been asked for, whether all friends are shown, the You tab's view, the card picked up in Your Deck, the record pills waiting.

### 15.2 Timers

| What | Interval | Source |
|---|---|---|
| friends list, Play in front | 20 s | `tabs.js:877-889` |
| friends beside the table | 20 s | `board.js:573`, `board.js:614-625` |
| presence (challenges, request for an answer) | 5 s; 1.5 s with a challenge out, in a queue or a tournament | `app.js:5770-5777` |
| a friend counts as on | 30 s after their last presence update | `server.py:4009` |
| challenge lifetime | 300 s | `server.py:4122` |
| flags after a game | 700 ms | `app.js:3573` |
| record holders after a game | 900 ms | `app.js:3575-3576` |
| Flag Complete! on opening home | 500 ms | `tabs.js:146` |
| recap on opening home | 400 ms, then every 1.5 s behind another sheet | `tabs.js:141`, `app.js:1681-1684` |
| display name save | 700 ms after typing | `app.js:5489-5493` |
| server: record changes | 5 s | `server.py:2590-2602` |
| server: drops | 60 s | `server.py:2581-2588` |

### 15.3 Limits

| | Limit |
|---|---|
| friends and requests | 200 |
| invitations, notifications to friends and challenges, together | 10 in 60 s |
| challenges out | 1 |
| deck entries in a request | 52 |
| flags in a claim | 64 |
| settings saved to an account, the deck among them | 6000 characters of JSON (`accounts.py:12`) |
| notifications kept per player | 100 (`match_history.py:77`) |

Every request's failure with no connection has the message `You're offline.` (the device says so) or `Can't reach Golf. Check your connection.` (`offline.js:35-39`).

---

## 16. Edge cases

**Signed out.** The Friends box asks to sign in; there are no requests, challenges, friend marks or friends beside the table, and no friend button on profiles. Flags, claims, Your Deck, records, streaks and recaps work, kept under the browser's id.

**Signing in.** Flags and claims are per player id, so a guest's do not move to the account: the account has its own. The exceptions are the solo streak (§13), the running Play Solo game, and the deck on the device when the account has none.

**Signed in with no unique name.** The server treats the player as signed out for friends, and refuses to seat them (409 `Choose your unique name before joining a game.`). The You tab offers the name (§6).

**Offline.** The Play tab becomes the offline page (J), so the Friends box is not seen. Flags, You and Your Deck draw from what is kept; Your Deck can still be changed, is kept on the device, and is told to the server at the next start. A profile shows the error. Nothing done in an offline game counts for flags, records, streaks or ratings.

**Server restart.** Friends, flags, claims, decks, ratings, recaps seen and notifications are kept. Challenges, time zones, who is on and who was watching are not. A lost session is opened again by itself (A).

**Small screens.** Long names are cut with an ellipsis in friend rows, board rows and compare boxes. A record's unit drops under its number. A wide stats table scrolls sideways in a sheet. The recap's headline never wraps.

**Reduced motion** (the system's setting or the app's): no entrance, slide, swap, pill or badge motion and no fireworks; everything is drawn in its final place. Pressed and picked-up states remain.

**A phone running below full frame rate** (Low Power Mode): stickers hold still and rows and cards come in with the page (`style.css:9617-9628`; I).

**Themes.** On Poker, Night Golf and Focus the pale wells (recap tiles, series card) are the sheet's color at 55% over black (`style.css:5641-5650`, `style.css:9501-9503`). Silver and bronze do not change.

**Debug servers** hand every player all flags, add nine designs, demo players on the PvP board with fixed numbers (`server.py:1256-1291`), `Preview the split recap` in Settings (toast `Nobody has finished a Ranked series this split.` when there is nothing) and `Demo flag notification` in a table's menu, which shows a different flag's sheet each time, 600 ms after the menu closes, without claiming anything (`app.js:5226-5231`). None of this belongs in a release build.

---

## 17. Tests worth porting

They state the rules above as examples: `tests/test_friends.py` (the whole friends, invite link and challenge contract), `tests/test_flags.py` (every flag, claims), `tests/test_deck.py`, `tests/test_split_recap.py`, `tests/test_progression.py:483-612` (the calendar, the turn of a split, the recap, places), `tests/test_progression.py:360-454` (ratings), `tests/test_records.py`. Client: `web/frontend.test.cjs:356` (challenge toasts), `web/frontend.test.cjs:599` (a profile), `web/frontend.test.cjs:1364` (Friends), `web/frontend.test.cjs:1389` and `web/frontend.test.cjs:1495` (Flags, `NEW`), `web/frontend.test.cjs:2096` (invite links), `web/frontend.test.cjs:2125-2174` (the recap), `web/frontend.test.cjs:2863` and `web/frontend.test.cjs:3098` (Your Deck), `web/frontend.test.cjs:3566` (the deck and the account).

---

## 18. Porting notes

1. **Two-column cards** (`tabs.js:3362-3405`). Cards start alternating left and right. For 3 to 16 cards, once their heights are known, some are moved across: of every way to split them with the first on the left, take the one whose columns end closest (a difference up to half of the middle card's height counts as even), and among equals the one that moves fewest from alternating. Each column keeps its cards in order. More than 16 cards, or fewer than 3, simply alternate. It is done again when fonts arrive or the grid is redrawn.
2. **Faded offline avatars** are recolored, not made transparent: the web avoids filters because Safari drops them. Reproduce the colors (§2.4), not the method.
3. **Locked art** is the real picture out of focus. Blur it once as a still image; nothing in it moves.
4. **Theme art** draws the Golf logo with another theme's colors while the app is in its own.
5. **Your Deck's drag** must not fight the scroll view: 220 ms still, or it is a scroll. Once carried, the card takes the touch. No text selection, no context menu.
6. **Hover** effects on cards, strip tabs and buttons have no counterpart on iPhone; on iPad with a pointer they may be kept.
7. **Share sheet** for invite links: text and URL as two items, the text exactly `Let's play some golf !`.
8. **Universal links**: `/invite/{name}` and `/player/{id}`, and the tabs `/flags`, `/you` and `/aces`. `/player/{your id}` is the You tab.
9. **Push** opens `lobby/{id}` for an invitation, Aces for a record, home for a challenge or a drop. The Accept of a challenge is in the app only.
10. **Time zone**: send `/api/clock` at start and after signing in, or the two night flags never count for that account (§20).
11. **Menus**: `Other Player` in Compare Players is the system picker laid invisibly over the box. Use a native menu showing the same list in the same order.
12. The client repeats the flag list. If the server ever adds one the app does not know, the web ignores it in lists but still claims it (§20). `/ 36` is the client's count.

---

## 19. Changes since 1.4.0 (`2b39bc0` → `4b87c8f`)

Patch numbers are those players saw: the version a change was announced under, or the next one released when it was not announced.

**Added**

*1.5.0*

- Friends: requests, list with what each is doing, the Friends sheet, the request count on Play (§2.1-§2.6) — `7d97e0a`
- Marks for yourself and friends before names (§1.2) — `7d97e0a`
- Profile page, and a profile in the sheet from a name tag (§5) — `7d97e0a`
- Compare Players, personal records on profiles, Golfbot's own records, `All time record!` (§5.5, §12.4) — `76cd22d`
- Flags, first four, with themes and emotes behind them; Your Deck by tapping; `POST /api/deck` (§7, §9) — `5d84b16`
- `puzzlebot` avatar and PuzzleBot's profile (§1.4, §5.4) — `5d84b16`
- Ten more flags, progress in percent, rewards, the secret flag, the Ripped card, evened columns, `POST /api/clock` (§7, §18) — `96f7b69`
- Accept, Decline, Cancel and Remove as icons beside each card; a friend's points while playing; binoculars to watch (§2.4, §2.5) — `8e88737`
- `Good Sport` flag; a friend's name opens their profile; streaks as best and now (§7.1, §5.4) — `d2ff256`
- A friend's Daily Puzzle: their points, and watching it (§2.3) — `d05207b`
- Your numbers on the You tab (§6) — `2f2aee1`
- Current names and avatars on boards and records (§1.3) — `216ad55`
- `Record broken!` and `Record lost`, in the app and by notification (§12.5) — `616e468`
- `View {n} more` friends; asking a friend who is away to your table (§2.4, §2.8) — `a01a306`
- Notification switches for friend invites and records (D1 §8) — `aa1c616`

*1.5.1*

- Held records and full stats on the sheet at the table (§5.9) — `bf3dfe0`
- A personal best for every record: rarest rule, comeback rule, Vs. the CPU, went first, players invited, biggest crowd, biggest upset, joined (§12.3, §12.4) — `52fc309`
- Percent of players under each flag, the kind of reward, `Give me a min`, `Flags In Progress` (§7.5, §5.9) — `3a03a3e`
- Offline friends' avatars faded by color; wide avatars fitted beside names (§2.4, §1.4) — `01bc02a`
- `Well connected` record; personal records and a hidden comparison on the table sheet (§12, §5.9) — `69d5f46`

*1.5.2*

- Ranked splits, `Last Split` on profiles, the split on the PvP board (§10, §5.4) — `841b1e5`
- Invite links, their welcome and `Invite a friend` (§3) — `841b1e5`
- Claims and the `Flag Complete!` sheet (§8) — `841b1e5`
- `Good swap`, `I'm locked`, `Do you know?` (§7.1) — `841b1e5`
- Invite welcome inside another app's browser; signing in from it at once; sessions opened again by themselves (§3.3) — `1d5ec47`

*1.5.3*

- `Rain check` (§7.1) — `037b0b2`; `Under par` (§7.1) — `cf7c3d3`

*1.5.4*

- `I should've known`, `Tutorial complete`, `Golfbot knows best`, `Study session`, `On the bracket` (§7.1) — `b15ca41`
- Others at the table see your designs, and are told them when the server does not know (§9.5) — `7b45096`

*1.6.0*

- `Silly Goose` and the Goose Queens; whose design a card wears (§7.1, §9) — `31e4301`
- `NEW` on flags for a week, at the head of the list (§7.4, §7.5) — `30c8392`
- New designs counted on You and Your Deck (§9.4) — `4e9c651`
- Puzzle Level on profiles (§5.4) — `3ff4d08`
- The split recap — `e781873`; its podium and fireworks — `daca8fd`, `52c6203`, `d6b79cb`; places as the board gives them, shown again to everyone — `8529900`; a sheet up to the logo — `97322f4` (§11)
- A spectator's sheet has the whole table's games (§5.9) — `b7344fa`
- Your Deck: hold and drag; the deck at offline tables (§9.3, §9.5) — `a7847e2`
- Friends beside the table; the green dot for a friend who is online; a profile's entrance (§2.7, §2.4, §5.2) — `331a4c9`
- Challenges (§4) — `619ddbe`
- `Front row seat`, `Binge watcher`, `Called it`, `Daily grind`, `Early bird`; the `Daily Puzzle streak` record (§7.1, §12) — `619ddbe`
- `Masked Bandit`, `A buck or two`, their cards; locked designs shown in Your Deck (§7.1, §9.2) — `1c4947d`

*1.7.0*

- Drops: notifications of new splits and modes (§14) — `af9c190`
- `Ace of Clubs`, `Puzzle Master` and a puzzle card of one's own (§7.1, §9.1) — `79d1087`
- Your Deck kept with the account and through server restarts; badges that come and go (§9.5, §2.6) — `ac63522`
- Notifications history for records, invitations, challenges and drops; a switch for challenges; the line under the challenge sheet's title; a session's best streak (§4, §12.5, §14) — `57d3aaa`

**Changed**

- Ratings start over every split and no longer grow less certain at a patch (§10) — `841b1e5`, `9b74bb8`
- A rating is worked out from the whole split's results at once (§10.3) — `619ddbe`
- A loss always costs MMR and a win always pays (§10.3) — `2e16ecf`
- `What a save!`, `Join Ranked!`, Poker and Night Golf must now be earned; Focus is no longer a debug theme (§7.3) — `5d84b16`, `96f7b69`
- `Wait for my cue...` and `Here we go...` need a win (§7.1) — `616e468`
- `5 Fantastic 4s` became `1, 2, 3 Fantastic 4s`, 3 games (§7.1) — `69057b2`
- `Give me a min` went from two minutes' wait to running out the 90 s clock (§7.1) — `69d5f46`
- `Masked Bandit` and `A buck or two` need 30 (§7.1) — `af9c190`
- A flag is announced by a sheet to claim, no longer by a pill (§8) — `841b1e5`
- `Spreading the gospel` counts sign-ups through invite links, from nothing, instead of joining a table by its link (§12) — `841b1e5`
- `AI vs. all players` is `CPU vs. all players`; `Quite the spectacle` has binoculars (§12.3) — `7d97e0a`
- Quick Play games count in stats and flags, never in records (§12.1) — `037b0b2`
- Records read wins, losses, draws, in that order, where 1.4.0 had wins, draws, losses — `616e468`; with letters — `a43ef31`, `331a4c9`
- A held record names its holder on a line of their own and opens their profile (§12.3) — `76cd22d`
- Record and personal cards hug their contents in two columns; a unit may drop under its number (§12.3) — `7d97e0a`, `616e468`
- Cards 5, 6, 14 and 15-19 now have your own best (§12.3) — `52fc309`
- Display names: at most 12 characters, emoji allowed. Unique names: 3 to 12, from 3 to 24 (§1.1, §6) — `8e88737`
- A new account's display name starts as its unique name (§3) — `841b1e5`
- Settings an account keeps: from 2000 to 6000 characters (§15.3) — `ac63522`
- The 5 of diamonds is torn only for who wears the Ripped design (§9.1) — `4e9c651`
- Your own row on boards is blue (I) — `a7a9344`
- The challenge toast says when challenge notifications are off (§4.1) — `64aa802`
- Invite a Player is one list that scrolls inside its dialog (§2.8) — `b116f3f`

**Removed**

- The Advanced stats page: its numbers are on the You tab and on profiles (§6, §5.5) — `7d97e0a`
- `Previously:` names under the display name — `51fa888`
- The flag pill at the top of the screen (§8) — `841b1e5`
- Signing in without choosing a unique name was tried and taken back: `c3a473b`, `d86551b`

**In this area but documented in Appendix I** (the boards and Aces pages): the Solo board's current streak and when it is out — `144838f`, `96ae7c5`, `1d3afc7`, `7f05221`; leaders as rows and the Puzzles board — `3ff4d08`, `870a270`; what each number of a record counts — `a43ef31`; what has changed since you last looked, and a record's `NEW` going after 5 s — `7f05221`, `5d2d1a9`; what a Ranked series did to MMR in the Play tab's matches, and a session's streak there — `331a4c9`, `57d3aaa`. Locked emotes in the emote editor: D1 — `1c4947d`.

---

## 20. Open items

### 20.1 Quirks: reproduce, or ask the owner

1. **Quirk**: a friend who has never played Ranked this split shows an MMR of `1,000` in the Friends box, while their profile says `—` (`server.py:3915-3918`, `progression.py:200-212`).
2. **Quirk**: signed in without a unique name, the Friends box shows `Sign in`, and the button does nothing (`tabs.js:1995-1996`, `app.js:4000-4013`).
3. **Quirk**: an answer to a challenge that fails (409, 503, no connection) still hides the pill on that device, while the challenge goes on waiting and the sender sees `Waiting for {name}` (`app.js:1497-1501`).
4. **Quirk**: the notice about an ended challenge is given once, in any answer that carries `challenges`. If it comes with the answer to sending or cancelling a challenge, the client throws it away (`server.py:4147`, `app.js:1471`, `app.js:5239`).
5. **Quirk**: `To a Ranked series. Open Golf to answer.` and its like read oddly as a notification's body (`server.py:4182`).
6. **Quirk**: an invite link followed when either friends list is full still says `You and @{name} are now friends!` (`server.py:3219-3227`).
7. **Quirk**: the time zone is told once at start, for the player of that moment. Someone who signs in afterwards has none under their account until the next start, so `Just one more game` and `Early bird` cannot be earned meanwhile (`app.js:5753-5757`, `server.py:5031`).
8. **Quirk**: `Front row seat` says *to the end*, but a moment's watching counts (§7.2).
9. **Quirk**: right after a patch, a profile's solo streak reads `now 0` until that player's next solo game, while the Solo board still shows the run (`server.py:3478-3484`, `progression.py:627-650`).
10. **Quirk**: after one draw the solo streak is gray at the table and on the board, but alight on a profile (§13).
11. **Quirk**: the `Daily Puzzle streak` record changing hands shows in the app but sends no notification and leaves nothing in the history (`server.py:2501-2506`, `tabs.js:3287-3293`).
12. **Quirk**: `Compare Players` offers the PvP board's `Guest` row, for which no numbers ever come: the column is all `—` (`tabs.js:3498`, `server.py:3354-3361`).
13. **Quirk**: `Claim` also claims flags the client does not know and so never showed (`tabs.js:3263-3269`).
14. **Quirk**: Split headlines say `ends tonight` for the whole last 24 hours, so from midnight on Sunday (`tabs.js:2621-2624`).
15. **Quirk**: any action in the Friends sheet opens it afresh, losing the scroll position and the typed name (`tabs.js:2044-2049`).
16. **Quirk**: `Remove` takes a friend away at once, with no question.
17. **Quirk**: `Most games today` starts over at the server's midnight, not the player's nor Eastern time as splits do (`records.py:190-203`).
18. **Quirk**: a design chosen with no connection reaches the server only at the next start, sign-in or swap, or at a table that disagrees.

### 20.2 Dead code: do not port

- **Dead**: `No custom {suit} collected yet.` Every suit has locked designs to show, so the box is never empty (`tabs.js:2826`).
- **Dead**: the reward art inside a record's pill, from when flags had one (`style.css:6177-6192`).
- **Dead**: `invite_id` on a friend who is online; the client never reads it.
- **Dead**: `best_solo_streak` in a profile repeats `solo_streak`; `current_pvp_streak` in a player card is not shown.
- **Dead**: `GET /api/account/display-names`: no screen asks for it since `51fa888`.
- **Dead**: `rerate_152.py`, and the two one-time re-ratings at start, are repairs of one server's data (`progression.py:99-104`).
- **Dead**: the avatars' `rules`, `bonuses` and `abilities`.

### 20.3 Unverified

- `UNVERIFIED:` which friend's device gets a push when several share an account, on real devices. The code sends to all of them (`server.py:2516-2524`, `server.py:4187-4190`); check against a live push service.
- `UNVERIFIED:` the rendered look of a locked theme's logo: blur 2rem before scaling to 60%. Compare with a screenshot of the Flags tab on a new account.
- `UNVERIFIED:` fireworks density on a 120 Hz screen; the web steps by elapsed time capped at 50 ms a frame, so it should not differ.

### 20.4 For the owner

1. Should a guest's flags and claims follow them into a new account?
2. Should a friend request send a notification? Today only an open Play tab shows it.
3. Should an iOS app's deck be told to the server as soon as the connection returns?
4. The `NEW` pills run on fixed dates in the client and mostly end by 22 December 2026. Should the app carry them at all?
