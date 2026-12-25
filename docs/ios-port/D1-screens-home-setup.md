# Appendix D1 — Screens & flows: home, live banners, settings, match setup, spectate, pass & play

Verified against commit `4b87c8f` (patch 1.7.0).

Scope: `web/app.js:1-3322` — the app's shared helpers, the emote bar and its editor, presence / queue / invitation banners, what's-new, Notifications and its History, Settings and the Theme sheet, debug tools, match setup, watching a table, Pass & Play — plus the parts of the global click / change / input handlers and of boot that belong to those (`app.js:5002-5571, 5717-5793`), the CSS those screens use in `web/style.css`, and the helpers they call in `web/ui.js`. Everything here is transcribed from source; every item carries a `file:line` cite. Inside `app.js:1-3322` these belong to other appendices and are only pointed at: the split recap (`app.js:1671-1864`) and challenges (`app.js:1449-1507`) → H; the puzzle help sheets (`app.js:2306-2360`) → F; the table menu (`app.js:2712-2751`) → C2. The five-tab home screen itself (pager, navigation bar, tab bar, Start a Game, Watch, Aces) is I's.

**Conventions**

- All metrics are CSS `rem`. `1rem = 10 design px × --u`, where `--u: min(1px, 100vw / 402)` outside the table (`style.css:140-142`) and `min(100vw / 402, 100dvh / 880, 1.5px)` at the table (`style.css:200-202`). So `7.2rem` is 72 pt on a 402-pt-wide design. Tokens (`--p1`, `--fw`, `--paper`, `--ink`, `--spring`…) and the sticker primitive are Appendix B's.
- `--spring` = `cubic-bezier(0.34, 1.56, 0.64, 1)` (`style.css:190`); `--glide` = `cubic-bezier(0.22, 1, 0.36, 1)` (`style.css:192`).
- Color classes: `c-fw` fairway green, `c-p1` blue, `c-p2` red, `c-p3` yellow (Ranked), `c-p4` purple, `c-s0…c-s7` seat colors — `c-s4` orange is also Quick Play's, `c-s5` dark blue the limited-time modes' (`style.css:203-207, 491-530, 573-592`). Each sets `--c` (border/primary), `--c2` (fill), `--ct` (text).
- `icon(name, size)` = SF Symbol drawn as a sticker; `tilted(name, size)` = the same rotated −6° (or mirrored); `glyph(name, size)` = flat single-color symbol (`ui.js:231-254, 299-303`). Sizes are design px.
- `padTag("y")` etc. are controller-button badges (Appendix E). They are listed only so the shortcut mapping is not lost.
- "**Reduced motion**" means the device asks for it **or** Settings › Reduce motion is on (`motion.js:5-11`).
- "**Debug server**" = started with `launch.py --debug`; the page's root element then has `data-debug` (`server.py:6077-6082`).
- "A", "B", "C1", "C2", "D2", "E", "F", "G", "H", "I", "J" refer to sibling appendices.

---

---

## 1. Screen inventory

| # | Screen / sheet / banner | Function(s) | Entry points | Endpoints | Web route / `page` |
|---|---|---|---|---|---|
| 1 | Home screen (five tabs: Flags, You, Play, Watch, Aces) | `home(tab = "play")` `app.js:1876` → `homePage(tab)` `tabs.js:121` | boot `route()` fallback; logo tap (`data-nav="home"`); Back on first-level pages; after leaving a table | `POST /api/presence` (immediately), `GET /api/patch-notes` (popup only), then each tab's own (I) | `/`, `/flags`, `/you`, `/watch`, `/aces…` · `page="home"` — layout is **I's**; what D1 keeps of it is §6 |
| 2 | Queue pill — Ranked, Quick Play, Rule Draft, Puzzle Rush (waiting / match found / accepted) | `renderQueueBanner` `:959`, `queuePillHtml` `:1234`, `placeQueuePill` `:1017` | Start a Game's buttons (I); boot data; every presence poll | `POST /api/queue/join`, `/api/queue/leave`, `/api/queue/offers/{id}/respond`, `/api/queue/enter` (Puzzle Rush: `/api/race/*`, F) | global overlay `#queue-banner` |
| 3 | Invitation pill (also carries challenges, H) | `renderInvitePill` `:1409` | presence poll returns an invitation or a challenge | `POST /api/invitations/{id}/respond` | global overlay `#invite-banner` |
| 4 | "Invite a player" dialog | `renderSocial` `:1355` | `data-invite-open` in the waiting room / tournament lobby (D2) | `POST /api/presence`, `GET /api/friends`, `POST /api/lobbies/{id}/invite`, `/api/lobbies/{id}/invite-friend` or `/api/tournaments/{id}/invite` | modal `#social-dialog` |
| 5 | Toast | `toast` `:420`, `dismissToast` `:436` | any error or notice | — | global `#toast` |
| 6 | "Updated to …" chip | `patchChip` `:1865` | Play tab, when the patch changed | — | top of the Play tab |
| 7 | "{n} new notifications" chip | `notesCardHtml` `:2106`, `renderNotesCard` `:2111` | Play tab, while notifications are unread | — | Play tab, under #6 |
| 8 | New-patch popup | `patchPopup` `:1646` | Home, first open on a new patch | `GET /api/patch-notes` | a bottom **sheet** |
| 9 | Settings sheet | `settingsSheet` `:2361`, `settingsBodyHtml` `:2293`, `prefsHtml` `:1892` | gear (`data-settings`) on the home screen's top bar; controller Start | — (prefs sync: `POST /api/account/preferences`, D2) | sheet |
| 10 | Theme sheet | `themeSheet` `:2405` | Settings (or the table menu) → Theme row | — | sheet |
| 11 | Emotes editor | `emoteEditHtml` `:2429` | a part of the **You** tab (`tabs.js:3061`) | — | in the page |
| 12 | Notifications page: Preferences and History | `notificationsPage` `:2230` | Settings → Notifications; the chip (#7); URL | `GET /api/notifications`, `POST /api/notifications/read`, `GET /api/push/key`, `POST /api/push/subscribe`, `POST /api/push/unsubscribe` | `/notifications` · `page="notifications"` |
| 13 | Match setup, step 1 (match) | `setupPage` `:2810` (`draft.step===0`) | Play with Friends → "Host a Table" / "Host a Tournament" (`data-nav="host"`/`"tournament"`, `app.js:3455-3456`) | — | no URL change · `page="setup"` |
| 14 | Match setup, step 2 (avatar + rules) | `setupPage` (`draft.step===1`) | "Continue" on step 1 | `POST /api/lobbies`, `POST /api/solo`, `POST /api/tournaments` | `page="setup"` |
| 15 | Avatar wheel (component) | `avatarPicker` `:2857` | setup step 2, Pass & Play player screens, the You tab (I), join page (D2) | — | component |
| 16 | Rules picker (component) | `rulesPicker` `:3026` | setup step 2, Pass & Play step 0 | — | component |
| 17 | Play Solo | `playSolo` `:3100` | Start a Game → "Play Solo" (I) | `POST /api/solo` | goes straight to `/lobby/{id}` |
| 18 | Watching a table | `watchGame` `:3120`, `enterWatch` `:3124`, `followWatched` `:3136`, `stopWatching` `:3155`, `watchNextSeat` `:2703` | tap a card on the Watch tab (I); a live match on a tournament page (D2) | `POST /api/spectate/{id}`, `POST /api/spectate-follow`, `POST /api/spectate-stop`, WS `/ws/{id}` | URL `/spectate` · `page="room"` |
| 19 | Pass & Play setup, step 0 | `passPlayPage(0)` `:3170` | Play with Friends → "Pass & Play" (`data-nav="passplay"`, `app.js:3457`); offline, Start a Game → "Pass & Play" (`tabs.js:2171`) | — | `page="passplay"` |
| 20 | Pass & Play player screens 1…n | `passPlayPage(k)` | "Choose players" / "Next player" | `POST /api/pass-play` (on Start) | `page="passplay"` |
| 21 | Pass & Play hand-off card | `holdForPass` `:3238`, `passScreen` `:3256`, `showPassCard` `:3275` | every table update at a local table | — | overlay over the table |
| 22 | Debug bar / card picker (debug servers only) | `setDebugTool` `:2638`, `debugCardPicker` `:2649` | table menu (C2) | `POST /api/debug/practice/{id}`, `POST /api/debug/bot-table` | overlay |
| 23 | Lobby rules sheet | `lobbyRulesSheet` `:345`, `openLobbyRules` `:356` | the rules chip on the join page and in the waiting room (D2) | — | sheet |

Removed in 1.5.0 (`7d97e0a`): the stacked Home menu; the sign-in tooltip under the gear; the separate Emotes sheet (its editor is on the You tab); the Spectate page "Active Games" (now the Watch tab, I).

Not in this appendix: the home screen's tabs, Start a Game and Watch (I); the table menu sheet `gameMenuSheet` (`app.js:2728`, C2), `voidOfferButton` (`:2606`, C2); the split recap sheet (`:1671-1864`, H); challenges (`:1449-1507`, H); puzzle help sheets (`:2306-2360`, F); the welcome and the limited-time-mode intro sheets (G); Play with Friends / join / waiting room / account / history / stats / patch notes page / rules page / routing (D2); everything offline (J).

---

## 2. Module state & constants

### 2.1 App-shell globals (`app.js:5-25`)

| Name | Initial | Meaning |
|---|---|---|
| `basePath`, `appPath(path)`, `currentPath()` | from `document.baseURI` | the site may be served under a path prefix; every URL goes through `appPath` (`:5-7`) |
| `emoteVersions`, `emoteSrc(id)` | from boot data | an emote picture's URL: `/static/emotes/{id}.png?v={16-hex content hash}`; without a known hash, no query (`:10-11`; `server.py:101-112, 6088`). A versioned URL is served `Cache-Control: public, max-age=31536000, immutable` (`server.py:87-95`), so replaced artwork shows at once |
| `catalog` | `[]` | rules catalog from `GET /api/rules`: `[{key, name, title, description}]` in server order (`server.py:3284-3296`, order in `game.py:83-106`) — 22 rules |
| `avatars` | `[]` | `GET /api/avatars` → `.avatars` (`app.js:5732`) |
| `matchOptions` | `null` | `GET /api/match-options` → `{house_rules, house_version, first:"random", patch}` (`server.py:3291-3292`); `house_version` is `"14"` (`match_settings.py:4`) |
| `session` | `null` | `GET /api/session` → `{username, room_id, avatar, account, google_client_id, csrf_token, google_nonce, patch, race_window, draft_window, player_id, preferences}` (`server.py:2303-2313`; fields in A) |
| `state` | `null` | the table snapshot on screen |
| `socket`, `heartbeat`, `retry` | `null` | table WebSocket (D2) |
| `busy` | `false` | a move is being sent (C2) |
| `page` | `"home"` | name of the screen showing |
| `tableEpoch` | `0` | bumped when the app is moved to another table by something other than the user's own request; in-flight requests compare it and drop their result |
| `toastTimer` | — | |

### 2.2 `SIDE_PAGES` (`app.js:27`)

Pages that can be read without leaving (or redrawing over) an open table — a table update arriving while one of them is showing updates `state` but does not navigate back to the table (`accept`, `app.js:3592`):

`["history", "stats", "account", "patches", "notifications", "rules", "leaderboard", "cards", "spectate", "passplay", "tournament"]`

(`stats`, `account`, `leaderboard` and `spectate` are no longer pages of their own — they are home tabs, and `page` is never set to them — but the list still names them.)

### 2.3 `starter` — first-player policies (`app.js:29-36`)

| Value | Label |
|---|---|
| `host` | `Host first` |
| `guest` | `Guest first` |
| `alternate` | `Alternate each game` |
| `random` | `Random each game` |
| `winner` | `Previous winner first` |
| `loser` | `Previous loser first` |

### 2.4 `RULE_SHORT` — short rule names used in the one-line rules summary (`app.js:37-60`)

| Rule key | Short name | Full name from the catalog (`game.py:83-106`) | In House rules? | `NEW` tag? |
|---|---|---|---|---|
| `royal_pairs` | `J-J/Q-Q` | `J-J / Q-Q: bonus swap` | yes | |
| `angel_numbers` | `Angels` | `Angel numbers` | yes | |
| `king_queen` | `K-Q Colors` | `King-Queen: color scoring` | yes | |
| `holdem` | `Hold 'em` | `Hold 'em` | no (left in 1.7.0) | |
| `v10` | `V10` | `V10 engine` | yes | |
| `tricky_straights` | `Straights` | `Tricky straights` | no (left in 1.7.0) | |
| `ripped_five` | `Ripped 5` | `Ripped 5` | yes | |
| `roman_fives` | `V2` | `V2` | yes | |
| `beggars` | `Beggars` | `Beggars Will be Choosers` | no | |
| `four_kind` | `Fantastic 4` | `Fantastic 4` | no | |
| `poisoned_card` | `Poison` | `Poisoned Card` | yes | |
| `suited_rows` | `Suited rows` | `Suited rows` | yes | |
| `all_in_color` | `All in` | `All in red/black` | yes | |
| `socialism` | `Socialism` | `Socialism` | no | NEW |
| `capitalism` | `Capitalism` | `Capitalism` | no | NEW |
| `colorblind` | `Colorblind` | `Colorblind` | no | NEW |
| `interlocking_tens` | `Locking 10s` | `Interlocking 10s` | no | NEW |
| `peeking_nines` | `Peeking 9s` | `Peeking 9s` | no | NEW |
| `burn_card` | `Burn` | `Burn a card` | no | NEW |
| `v3` | `V3` | `V3` | no | NEW |
| `royal_rows` | `Royal rows` | `Royal rows` | no | NEW |
| `v_color` | `V-Color` | `V-Color` | no | NEW |

The catalog order above is the order every rule list is drawn in. A key missing from `RULE_SHORT` falls back to the catalog `name` (`app.js:1352`).

### 2.5 `POPULAR_RULES`, `NEW_RULES` (`app.js:61-70`)

- `POPULAR_RULES = ["royal_pairs", "angel_numbers", "king_queen", "v10", "ripped_five", "poisoned_card"]`
- `NEW_RULES = ["socialism", "capitalism", "colorblind", "interlocking_tens", "peeking_nines", "burn_card", "v3", "royal_rows", "v_color"]` — the rules added in 1.7.0; these get a `NEW` tag in the rules picker. (`angel_numbers` no longer does.)

### 2.6 House rules (server data, for reference)

`matchOptions.house_rules` has one boolean per rule (22 keys). It is `true` for exactly nine: `royal_pairs`, `angel_numbers`, `king_queen`, `v10`, `ripped_five`, `roman_fives`, `poisoned_card`, `all_in_color`, `suited_rows`; `false` for the rest (`match_settings.py:4-14`). The rules setting `royal_only` is not in it (it is not an on/off rule). Always read it from the server; do not hard-code.

### 2.7 Emote tables (`app.js:72-126`)

"Flag" = the achievement that unlocks the emote (`ui.js:392`; `flags.FLAG_EMOTES` on the server; the flags themselves are H's). An emote with no flag is everyone's.

| id | Label / text shown (`emoteNames`) | Kind | Flag that unlocks it | On the default bar |
|---|---|---|---|---|
| `unamused` | `Unamused` | face | — | yes |
| `shocked` | `Shocked` | face | — | yes |
| `laughing` | `Laughing` | face | — | yes |
| `cackling` | `Cackling` | face | — | yes |
| `nervous` | `Nervous` | face | — | yes |
| `pogcat` | `Pog cat` | face | `1, 2, 3 Fantastic 4s` | |
| `woah` | `Woah` | face, **hidden** | — (not offered anywhere) | |
| `what` | `What?` | face, **hidden** | — (not offered anywhere) | |
| `giveheart` | `Heart` | face | `Cupid's porcelain throne` | |
| `crocscreech` | `Croc screech` | face | `Take 5!` | |
| `poop` | `Poop` | face | `Washed?` | |
| `thanks` | `Thanks!` | text | — | yes |
| `oops` | `Oops!` | text | — | yes |
| `wow` | `Wow!` | text | — | yes |
| `save` | `What a save!` | text | `Chat disabled for 3s.` | yes, once earned |
| `ofc` | `Ofc!` | text | — | yes |
| `luck` | `Good luck!` | text | — | yes |
| `tempo` | `Not my tempo.` | text | — | yes |
| `ranked` | `Join Ranked!` | text | `No longer a casual` | yes, once earned |
| `wellplayed` | `Well played!` | text | — | yes |
| `rushing` | `Rushing.` | text | `Wait for my cue...` | |
| `dragging` | `Dragging.` | text | `Here we go...` | |
| `isit` | `Is it in you?` | text | `Under Pressure` | |
| `gg` | `Good game!` | text | `Good Sport` | |
| `brb` | `Brb!` | text | `Give me a min` | |
| `goodswap` | `Good swap!` | text | `Good swap` | |
| `locked` | `I'm locked` | text | `I'm locked` | |
| `doyouknow` | `Do you know?` | face | `Do you know?` | |
| `gtg` | `gtg!` | text | `Rain check` | |
| `goat` | `GOAT` | face | `Under par` | |
| `shouldveknown` | `I should've known` | face | `I should've known` | |
| `study` | `Study` | face | `Study session` | |
| `popcorn` | `Popcorn` | face | `Front row seat` | |
| `tv` | `TV` | face | `Binge watcher` | |
| `crystalball` | `Crystal ball` | face | `Called it` | |
| `pencil` | `Pencil` | face | `Daily grind` | |
| `freemmr` | `Free MMR!` | text, **debug servers only** | — | |

- Face art: `web/emotes/{id}.png`, loaded by `emoteSrc` (§2.1). A text emote is its label.
- `TEXT_EMOTES` (canonical order of sayings): `["luck", "thanks", "oops", "wow", "save", "ofc", "tempo", "ranked", "wellplayed", "rushing", "dragging", "isit", "gg", "brb", "goodswap", "locked", "gtg"]`, plus `"freemmr"` at the end on a debug server (`:115-117`).
- `HIDDEN_EMOTES = ["woah", "what"]` — not on any bar or in the editor; one received is still shown (`:121`).
- `FACE_EMOTES` (canonical order of faces) = the keys of `emoteNames` that are neither text, hidden nor debug, in declaration order: `["unamused", "shocked", "laughing", "cackling", "nervous", "pogcat", "giveheart", "crocscreech", "poop", "doyouknow", "goat", "shouldveknown", "study", "popcorn", "tv", "crystalball", "pencil"]` (`:122`).
- `EMOTE_KINDS = { faces: ["emoteFaces", FACE_EMOTES], words: ["emoteWords", TEXT_EMOTES] }` — kind → `[pref key, every id of that kind]` (`:126`).
- The server accepts exactly the 37 ids in the table (`server.py:179-185`), and turns away `freemmr` off a debug server and a locked emote whose flag the sender has not earned (§3.3).

### 2.8 Other top-level tables in range

| Name | Value | Cite |
|---|---|---|
| `QUEUE_NAMES` | `ranked` → `Ranked`, `quick` → `Quick Play`, `race` → `Puzzle Rush`, `draft` → `Rule Draft` | `app.js:869` |
| `RANKED_SUB`, `QUICK_PLAY_SUB` | `Play a series, gain MMR!`, `Nothing at stake!` | `app.js:870-871` |
| `QUEUE_PEEK_MS` | `5000` | `app.js:1086` |
| `SHEET_RISE_MS` | `450` | `app.js:660` |
| `NEW_SETTINGS`, `NEW_PILL_MS` | `{ notifications: ["casualAlerts", "dropAlerts", "challengeAlerts"] }`, `5000` | `app.js:1994-1995` |
| `ALERT_KINDS`, `NOTE_KINDS`, `NOTE_VIEWS` | see §8 | `app.js:2120, 2088-2093, 2201-2204` |
| `DEBUG_TOOLS` | see §10 | `app.js:2616-2622` |
| `ENTRY_STYLE` | see §11.2 | `app.js:2774-2779` |
| `draft` | see §11.1 | `app.js:2754-2773` |
| `TOURNAMENT_FORMATS` (tournament.js, used by setup) | see §11.4 | `tournament.js:9-13` |
| `THEMES` (ui.js) | see §9.3 | `ui.js:375-383` |
| `prefs` defaults (ui.js) | see §9.2 | `ui.js:341-372` |

### 2.9 Small text helpers in range

- `matchLength(match)` (`app.js:325-332`):

| Condition | Text |
|---|---|
| `best_of === null` | `Play until you leave` |
| `best_of === 1` | `Single game` |
| `series_mode === "points"` | `{best_of} games · total pts` |
| otherwise | `Best of {best_of}` |

- `houseBadge(match)` (`:333-336`): if `match.house_rules`, a pill `c-p1` with `house.fill` glyph (14) and `House rules`; else nothing.
- `rulesChip(match)` (`:338-341`): a tappable pill `c-p1` — House rules: `house.fill` glyph (14) + `House rules`; else `list.bullet.clipboard.fill` (14) + `{n} rule` / `{n} rules`; aria-label `Show the rules`; `data-lobby-rules`. Used by D2's join page and waiting room.
- **Lobby rules sheet** — `lobbyRulesSheet` / `openLobbyRules` (`:345-375`): sheet `c-p1`, aria-label `Rules in play`; title = the table's name; Close; `h3` `{n} rule(s) in play` + ` · House rules`; then one rule card (`ruleHelpCard`, C2/D2) per enabled rule in catalog order, or `Base scoring only — no optional rules.` It is drawn once more where it is 510 ms after opening (§4.5). While it is open in the waiting room, a table update redraws it in place: no slide-in, same scroll position, the same rule examples left open (each open example's eye button stays yellow, `c-p3`) (`:354-374, 3492-3504`).
- `avatarIcon(id)` (`:376-378`): the avatar's SF Symbol; unknown id → first avatar's icon → `dog.fill`.
- `avatarFit(id, size, wide)` (`:383-386`): the size to draw an avatar at so it is no more than `wide` rem across and no bigger than `size`: `min(size, floor(wide × 1000 / symbolWidth))`, where `symbolWidth` is the symbol's width in its 100-unit box. Used for avatars set in a column beside names (I, F), so a wide one (tortoise, hare) does not lie over the name.
- `avatarBadge(id, color = "c-fw")` (`:387-388`): a 4.4rem × 4.4rem box holding the avatar sticker at size 24, no idle drift, fill `--c2`, stroke `--c` (`style.css:1651-1660`).
- `rulesSummary(rules)` (`:1349-1354`): the enabled rules' short names (catalog order) joined with `, `; if none, `Base scoring only`. If the table's rules carry `royal_only` (`"J"` or `"Q"`: Rule Draft only, G), J-J/Q-Q reads `J-J` or `Q-Q`.

---

## 3. Emote bar & sending

On-table bubbles (where an emote appears, its animation) are C1's. This section covers the bar, state, limits and sending. The editor of the bar is §9.4.

### 3.1 Which emotes are on the bar — `emoteBar(kind)` (`app.js:128-133`)

`prefs.emoteFaces` / `prefs.emoteWords` are comma-separated id lists. `emoteBar("faces"|"words")` splits the pref, drops ids that are not of that kind, drops repeats (first occurrence wins), and drops any emote whose flag this player has not earned (`flagUnlocked("word", id)`, `ui.js:398-399`). An empty pref is an empty bar. Defaults (`ui.js:370-371`): `emoteFaces = "unamused,shocked,laughing,cackling,nervous"`, `emoteWords = "luck,thanks,oops,wow,save,ofc,tempo,ranked,wellplayed"`.

So a new player's bar shows five faces and **seven** sayings: `save` and `ranked` are in the default but locked, and appear in their places (5th and 8th) when their flags are earned — unless the sayings have been edited before then: saving writes only what is on the bar at that moment, so a still-locked `save` / `ranked` is dropped from the pref and, once earned, waits under Unequipped instead (`app.js:2486-2509`).

An emote added to the game later is **not** added to anyone's bar (`ui.js:367-369`); one unlocked by a flag also starts off the bar. Any emote can still be received.

Migration: a saved `emoteWords` of exactly `"luck,thanks,oops,wow,save"` is discarded and reverts to the default (`ui.js:405-408`).

**Pictures are fetched ahead** (`app.js:142-168`): the faces on your own bar 1500 ms after the page loads; at a table, the rest of the faces three at a time while the app is idle (`warmAllEmotes`, called as the table is drawn, `board.js:628`). Porting note: bundle the art, or preload it, so a face never appears after its bubble.

### 3.2 The bar's composition — `emoteButtons()` (`board.js:2309-2332`)

Shown in the pop-up opened by the chat-bubble button at the table (`data-emotes`, aria-label `Quick emotes`, `board.js:681`), in a drawer under the results and under a finished tournament's standings, and in a lobby's menu (§3.6).

Container `.emote-pop` — `role="group"`, aria-label `Quick emotes` (`board.js:2278`): absolutely placed `left: 7rem; bottom: 12rem` in the board (wide layout `left: 17.2rem; bottom: 26rem`, `style.css:6421-6424`), column, `gap 0.6rem`, `padding 0.8rem`, `border 0.4rem solid --ink`, `border-radius 2.4rem`, background `--paper`, shadow `0.3rem 0.3rem 0 --shadow`, enters with `pop 0.3s --spring` from `transform-origin: 0 100%` (`style.css:3906-3948`); redrawn while already open it does not play again (`.steady`, `style.css:5018-5020`). `max-width: calc(100vw - 8.2rem)`; when at least one saying is on the bar `min-width: min(33.2rem, calc(100vw - 8.2rem))` (`style.css:3955-3962`).

1. **Faces row** `.emote-row` (`gap 0.6rem`): the faces, in the bar's order, in a strip of their own that **scrolls sideways** and is at most four and a half faces wide — `max-width: calc(4.5 × 5.2rem + 4 × 0.6rem + 0.6rem)` — so the half face hints at more. Each is a `5.2rem` square button, `border-radius 1.2rem`, image at 88%, snapping at its start (`scroll-snap-type: x proximity`). The strip's right edge fades over its last `1.2rem` until it is scrolled to the end (within 2 px); with four faces or fewer there is no fade (`style.css:3949-4009`, `board.js:2329-2345`). `data-emote="{id}"`, aria-label `Send {label lowercased} emote` (e.g. `Send unamused emote`), image `emoteSrc(id)`.
2. **Mute bell**, after the strip, pushed to the right end (`margin-left: auto`, `style.css:3963-3965`), `flex 0 1 5.2rem`: `data-emote-mute`, `aria-pressed` = muted, aria-label `Mute opponent emotes` (not muted) / `Unmute opponent emotes` (muted), icon `bell.fill` / `bell.slash.fill` size 28, no idle drift. It does not scroll, and is always present, even with no faces.
3. **Sayings** `.emote-words` (only if at least one saying is on the bar): **two rows that scroll sideways together** — the first `ceil(n/2)` sayings over the rest; one row for a single saying. Each saying: `.emote-word`, `data-emote="{id}"`, aria-label `Say {label}`, text = label; `height 4rem`, `padding 0 0.8rem`, `border 0.3rem solid color-mix(in srgb, --ink 25%, --paper)`, `border-radius 1.2rem`, `font 700 1.5rem/1`, no wrap (`style.css:4049-4058`). Rows: `gap 0.6rem`, `width: max-content`; scroller `gap 0.6rem` between rows, `scroll-snap-type: x proximity` (each saying snaps at its start), no scrollbar, right edge fades over the last `1.2rem` until scrolled to the end (within 2 px) (`style.css:4012-4048`, `board.js:2333-2345`).

**Where it was scrolled to is kept**: the pop-up reopens with both strips where they were left if it was closed less than 3000 ms ago (`EMOTE_SCROLL_KEPT_MS`), else at the start; redrawn while open it keeps its place (`board.js:2282-2308`). A mouse wheel turned up or down over a strip scrolls it sideways (`board.js:2346-2363`; not needed on iOS).

Every emote button is disabled while `state.status === "closed"` (`board.js:2311`).

**The drawer form** (`setEmoteDrawer`, `app.js:169-186`): under the results (C1) and a finished tournament's standings (D2) the same buttons sit in a drawer opened by a tab — `text.bubble.fill` size 22 + a `chevron.down` glyph (14), `chevron.up` when open; aria-label `Show quick emotes` / `Hide quick emotes`, `aria-expanded`. Opening changes the drawer alone, in place (`pop 0.35s --spring`, from its top center, `style.css:4984-5015`); nothing else on screen is redrawn.

### 3.3 Sending (`sendEmote`, `app.js:243-276`; click handler `app.js:5159-5165`)

- Tap an emote: the pop-up closes first (at the table `board.emotesOpen = false`; in a waiting room the lobby menu closes), then `POST /api/lobbies/{state.id}/emote` with `{ "emote": id }`. Nothing is sent if there is neither a game on screen nor a waiting room (`!state?.game && state?.status !== "waiting"`).
- **Your own emote is up at once**: at a table, for a seated player (not a spectator, not in a waiting room), it is shown the moment it is tapped, for 4000 ms from then, with a provisional sequence half a step above the last one seen. The table's own word for it then takes its place and carries on from when it went up (it does not restart). If the request fails it comes down again (`:246-273`).
- The response is a full table snapshot; it is applied (`accept`) only if the same table is still on screen.
- Failure → `toast(error.message)`. Server messages (`server.py:5063-5080`): 403 `You do not have a seat in this lobby.`; 409 `Emotes are available in the lobby and at the game table.`; 403 `That emote is a debug server's only.`; 403 `Earn the flag “{flag}” to use this emote.` (curly quotes).
- **Limits / cooldowns:** none on the client and none in the endpoint (`server.py:5063-5105`). A new emote from a player replaces their previous one. An emote shows for `EMOTE_SECONDS = 4` s (`server.py:62`). (Sending the same emote three times in a row within 2 s of a game in play earns a flag — `server.py:120-122, 5107-5120`, H.)
- In a **Puzzle Rush** an emote reaches everyone in the race, each at their own table (`server.py:5096-5104`, F). At an **offline** table it is answered on the device (J).
- Spectators can send; theirs arrive keyed `spectator:{slot}` with `seat`, `slot`, `name` (`server.py:5081-5095`).
- Tapping anywhere outside the pop-up or its button closes it (`app.js:5445-5456`).

### 3.4 Receiving — `syncEmotes(next)` / `clearEmotes()` (`app.js:187-242`)

State: `activeEmotes` (player key → item + `ends` timestamp), `emoteSeen` (player key → highest `sequence` shown), `emoteTimers`, `emoteTable`, `emoteRound`.

- Called with every table snapshot. If the table id or `round` changed, everything is cleared first.
- **In a waiting room** (no game yet) seats move up when someone leaves, so any emote showing that the snapshot no longer lists with the same `sequence` in the same seat is taken down, and `emoteSeen` is rebuilt from what is left (`:208-218`).
- For each `item` in `next.emotes` (`{id, player, sequence, remaining_ms, …}`, `server.py:1459`): skipped if the id is unknown or `sequence <=` the last seen for that player. Otherwise it is marked seen, and:
  - if opponent emotes are muted and `item.player !== next.viewer` → not shown, and whatever that player had up is dropped;
  - else shown for `remaining = clamp(item.remaining_ms, 0, 4000)` ms — or, when it is the server's word for one this device put up itself, until that one's own end — then removed (only if no newer one from that player replaced it).
- `clearEmotes()` cancels all timers and empties the three maps; `home()` also resets `emoteTable = ""` (`app.js:1880-1881`).

### 3.5 Mute (`app.js:192-195, 5145-5158`)

`opponentEmotesMuted`, persisted in `localStorage["golf-mute-emotes"]` as `"true"` / `"false"` (default not muted). Toggling on immediately removes every showing emote except the viewer's own. Device-only: not part of `golf-prefs`, not synced to the account. The same switch serves the table, the results and the lobbies.

### 3.6 A lobby's emotes (`app.js:277-322`; `style.css:10783-10859`)

Emotes also work while a table is waiting for players (and in a tournament gathering its entrants, or finished: D2).

- **Button:** at the end of your own row in the list of players — `data-lobby-emotes`, `text.bubble.fill` size 30, `4.8rem` square, aria-label `Quick emotes`, `aria-expanded`. It opens the same buttons as §3.2, floating above it: `.emote-pop.lobby-pop`, `right -0.4rem; bottom: calc(100% + 0.2rem)`, popping from its bottom-right corner.
- Sending one closes the menu; so does a tap anywhere else (the menu alone is removed, nothing is redrawn, so that tap still reaches what it was on); so does the game starting (`app.js:3617`).
- **Bubble:** a player's emote shows beside their name in the list as a speech bubble in their seat's color, its tail toward the name, over the row (the row never moves for it): `role="status"`, aria-label `{name}: {label}`. Text emotes as bold words; faces as the picture. It starts `1.4rem` after the name and gives way leftwards over the name when the row is too narrow for both. 4000 ms in all, on the same animation as a spectator's bubble (C1); redrawing the page never restarts or skips it (`sayStyle`, `:318-322`).
- There is no "instant" copy of your own emote here: it appears when the server lists it.

---

## 4. Helpers that define UX

### 4.1 `name()` / `saveName()` / `profileChosen()` / `saveAvatar()` (`app.js:389-419`)

- `name()`: the trimmed value of the on-screen `#username` input if there is one and it is not empty; else `session.username`; else `Player`.
- `saveName(value)`: writes `localStorage["golf-name"] = value` and `session.username = value`. Nothing is sent to the server here — the name travels in the next request that carries `username` (presence, queue join, host, join…).
- `saveAvatar(id)`: writes `localStorage["golf-avatar"] = id` and `session.avatar = id`.
- `profileChosen()`: `true` once **both** `golf-name` and `golf-avatar` exist in storage. Pregame screens (setup step 1's name field, step 2's avatar wheel) are skipped when it is true.
- Default name at boot (`app.js:5739-5746`): signed in with an account display name → that name (and it is saved as `golf-name`); otherwise `localStorage["golf-name"]`, else the server session's name (default `Player`, `server.py:349`). Default avatar: `localStorage["golf-avatar"]` if it is a selectable avatar, else the session's (default `club`, `avatars.py:42`).
- Presence can rename a signed-in player: if the poll's `username` differs from `session.username`, `saveName` is called with it (`app.js:1537-1538`).
- **A display name is at most 12 characters, counted as a person sees them** (grapheme clusters: an emoji of any make is one). Every name field is marked `data-max-chars="12"`: whatever is typed past the 12th is cut at once (`ui.js:799-812`). The server cuts too rather than refusing (`DISPLAY_NAME_LENGTH = 12`, `server.py:1301-1324`); it refuses only an empty name or one with control characters — 422 `Please enter a name without control characters.` (`server.py:1294-1298`) — and, as a validation error, more than 32 code points. (Table and tournament names keep `maxlength="48"`.) Porting note: Swift's `Character` count is the same measure.

### 4.2 Toast (`app.js:420-493`, `style.css:5873-5943`, element `index.html:56`)

One element, `#toast`, `role="status"`. **No stacking**: a new toast replaces the text, restarts the entrance animation and restarts the timer.

| Aspect | Value |
|---|---|
| Content | text + a ✕ button (`data-toast-close`, aria-label `Dismiss`, `xmark.circle.fill` size 20, no idle drift) |
| Placement | fixed, horizontally centered, `bottom: max(2.4rem, env(safe-area-inset-bottom))`, `z-index 200` (above sheets, modal shades, the home screen's dock and the pass card; the native modal dialogs live in the browser's top layer and cover it — §17) |
| Size | `width: max-content`, `max-width: min(46rem, calc(100vw - 3.2rem))`, `padding 0.7rem 1.9rem 0.7rem 1.4rem` |
| Look | `border 0.4rem solid --ink`, `border-radius 1.6rem`, background `--paper`, text `--ink`, `font-size 1.4rem`, `line-height 1.3` (weight 700, `--text` face), left-aligned, shadow `0.3rem 0.3rem 0 --shadow` |
| ✕ | `2.8rem` square at `top -1.2rem; right -1.2rem` (on the corner), fill `--ink`, stroke `--paper`; pressed `scale(0.85)` in 0.08 s |
| Enter | `toast-in 0.4s --spring`: from `translateY(3rem) scale(0.8)`, opacity 0 |
| Lifetime | 4200 ms, then `dismissToast()` |
| Leave | slides down off the screen: `translate → 0px calc(100% + 4rem)` over `0.3s cubic-bezier(0.4, 0, 0.9, 0.6)`, opacity → 0 over `0.18s ease-in` after `0.12s`; hidden 320 ms after the dismissal starts |
| Reduced motion | entrance `animation-duration: 0.01s` (`style.css:6466-6473, 6487-6494`) |

Swipe to dismiss (`app.js:449-493`):

- Press anywhere on the toast except the ✕ starts a drag; the auto-dismiss timer is cancelled for the duration.
- It follows the finger 1:1 sideways and downward, and at ¼ speed upward. Opacity while dragging = `max(0.3, 1 − distance / 260)` (distance in px of the applied offset). No transition while dragging.
- Release with `|dx| > 60` or `dy > 40` (px): it leaves the way it was thrown — sideways if `|dx| > dy`: to `sign(dx) × max(screenWidth, 600)px` horizontally keeping `dy`; otherwise down: `dx, calc(100% + 4rem)`. Same leave timing as above.
- A shorter drag springs back (`translate 0.3s --spring`, `opacity 0.25s`) and the toast then stays another 2500 ms.

All toast strings raised in this appendix's range are collected in §16.

### 4.3 `api(url, method = "GET", body)` (`app.js:494-558`)

| Aspect | Behavior |
|---|---|
| Offline tables | before anything is sent, a request for a table being played on this device is answered on the device (`offlineRoute`); and with no connection — or for the next puzzle at a table already played here — a table that can be dealt here is (`offlineDeal`) (`:502-505`). See J |
| URL | `appPath(url)` — same origin, under the base path |
| Credentials | `same-origin` — the session is the `golf_session` cookie (`server.py:60, 3126-3127`), set by `GET /api/session`; there is no auth header |
| Headers | `Content-Type: application/json` only when a body is given; none otherwise |
| Body | `JSON.stringify(body)` when a body is given. Note `{}` counts as a body and is sent as `{}` |
| Response | parsed as JSON; if parsing fails the data is `{ detail: "The server could not complete the request." }` |
| Non-2xx | throws `Error(message)` with `error.status = HTTP status`; `message` = `data.detail` if it is a string, else `Check the form fields and try again.` (FastAPI validation errors have a list in `detail`) |
| **Session lost** | if the message starts with `Open the home page to create a session.` or `Refresh the page and try again.` (the server was restarted, or another tab started the session over), the app quietly reopens its session — `GET /api/session`, keeping this device's name and avatar (an account's display name wins) — and **repeats the request once**, with the new `csrf_token` if the body carried one. Several requests failing at once share one reopening. The user sees nothing (`:494-499, 535-541, 548-558`) |
| Never reached the site | the app marks itself offline and, if the request is one that can be dealt on the device, does that; else throws `You're offline.` (the device reports no connection) or `Can't reach Golf. Check your connection.`, with `error.offline = true` and no `status` (`:514-522`; `offline.js:26-39`). Any response at all, even an error, marks the site reached again |
| Timeouts / retries | no timeout; no retry but the one above |

Callers decide what to do with an error: the global click handler toasts `error.message` (`app.js:5441-5443`); `pollPresence`, `autoJoinQueue`, `stopWatching` swallow errors silently.

### 4.4 `show(name, html)` — what a page change does (`app.js:569-628`, `style.css:916-967`)

- **Same screen drawn again** (`page === name`, not the first page, and the current page is not the table): the new HTML is **morphed** into the existing page (`morph` / `morphChildren`, `app.js:570-597`): nodes that match stay as they are — their animations, focus, scroll position and any text being typed are kept; an input's value is only overwritten when it is not focused. Two exceptions: a part marked as filled in later (`data-keep`, a long match table) is left alone, and an emote's bubble is never turned into another's (a new one replaces it and comes in as new). No slide-in, no scroll reset. If the page on screen arrived without its slide-in (`.instant`), the patched page keeps that.
- **A different screen**: the page content is replaced, the window scrolls to the top (`scrollTo(0, 0)`), and the new page slides in: `page-in 0.35s --spring`, from `opacity 0; translateY(1.2rem) scale(0.985)` (`style.css:934, 962-967`). The home screen instead plays it on its top bar and tab area only, with `--glide`, so its dock stays put (`style.css:7171-7177`; I).
- **The first page after launch** arrives without the slide-in (class `instant`, `animation: none`) and calls `booted()`, which reveals the backdrop (`ui.js:59-66`).
- Always: `page = name`; the first-puzzle tooltip is hidden unless the page is the table (F); the `in-game` class is removed from the root and `home-tabbed` set only for the home screen and Match history; any open sheet is closed (`closeSheet()`); the queue pill is re-placed (`renderQueueBanner()`).
- Reduced motion: `.page` `animation-duration: 0.01s`.
- Focus: nothing is moved. History/URL: `show()` itself never touches them; each page function calls `history.replaceState` (or `pushState` for a table, `app.js:3600`) and sets `document.title`. In this range: Notifications `/notifications`; watching a table `/spectate`; the home tabs their own (I). Setup and Pass & Play set none.
- Page frame `.page` (`style.css:920-961`): `max-width 48rem`, centered, `min-height 100dvh`, `padding 1.6rem` (top `max(1.6rem, safe-area-inset-top)`, bottom `max(1.6rem, safe-area-inset-bottom)`), column, `gap 2.4rem`, content hangs from the top. On a page **without** `.scroll` the last child is pushed to the bottom (`margin-top: auto`) — this is how the closing row of buttons pins to the foot. `.page.scroll`: `max-width 76rem`, nothing pinned. `.page.top`: nothing pinned.
- On a debug server every title is prefixed `DEBUG · ` (`app.js:559-568`).

### 4.5 Sheets — `openSheet(html, player = "")` / `closeSheet()` (`app.js:629-784`, `style.css:5393-5633, 3865-3895, 6432-6451`)

| Aspect | Value |
|---|---|
| Host | `#sheet.sheet-shade`, fixed full-screen, `z-index 100`; the sheet is aligned to the bottom |
| Scrim | its own layer: `--scrim` = `rgb(20 44 12 / 0.58)` (Poker, Night Golf, Focus: `rgb(0 0 0 / 0.6)`) with `blur(3px)` behind; fades in `0.2s` (`style.css:123-132, 5520-5528`) |
| Sheet frame | full width up to `max-width 48rem`, centered; `max-height 86dvh`; scrolls inside (`overscroll-behavior: contain`); `padding 2rem 1.6rem` with bottom `max(2rem, env(safe-area-inset-bottom))`; `border 0.4rem solid --c` on top and sides, none at the bottom; `border-radius 3.2rem 3.2rem 0 0`; background `--c2`; text `--ct` |
| Enter | `sheet-in 0.45s --spring`: from `translateY(60%)`, opacity 0 (the spring overshoots upward slightly before settling). For 500 ms after opening the sheet has class `entering`, during which its stickers' idle drift is paused |
| Leave | **no exit animation** — `closeSheet()` hides and empties it at once |
| Dismissal | tap on the dimmed area (a click whose target is the shade itself, `app.js:5004`); the Close button (`data-sheet-close`, `:5072`); Escape (`:5531`); any `show()`; controller B (E). **No swipe-to-dismiss** |
| Head | title `h2` (`2.4rem/1.1`) top-left, `max-width: calc(100% - 9rem)`, `margin-bottom 1.4rem`; some have a second line under the title, `.sheet-sub` (`700 1.5rem/1.3`, opacity 0.75, `margin-top 0.4rem`). Close top-right, **sticky** while the sheet scrolls (`z-index 5`, `margin 0 0 1.4rem 1rem`); the title scrolls away |
| Close button | `.close-btn`: `xmark.circle.fill` size 44 over the word `Close` (`font-size 1.6rem`), `gap 0.5rem`; hover `scale(1.14)`, pressed `scale(0.88)`, `0.25s --spring` |
| Section heads | `h3`: `1.6rem`, `margin 1.8rem 0 0.8rem`, opacity 0.7 |
| Wide screens (`min-width: 760px`) | centered card: `border-radius 3.2rem` all round, bottom border restored, enters from `translateY(6rem)` + fade |
| Text selection | allowed inside a sheet (`user-select: text`) |

- **Closing means "seen" for two sheets** (`closeSheet`, `app.js:760-775`): however the new-patch notes are put away (Close, a tap outside, Escape, another page) the patch is marked seen and its chip removed (§7.3); the same for a finished split's recap (H). It also lets the first-puzzle tooltip come back (F).
- `openSheet`'s `player` argument and `rememberRulesScroll` (`app.js:776-784`) belong to the table's rules sheet (C2): a rules sheet remembers its scroll position per table and player. `closeSheet()` also clears `data-player` and `data-lobby-rules`.
- `.sheet.settled` (`animation: none`) is used when a sheet is redrawn in place.
- **Content that loads after the sheet is open** — `fillSheet(holder, html, then)` (`app.js:677-707`): it waits until the sheet has finished rising (450 ms from opening), goes in fading up over 220 ms ease-out, and a bottom sheet that grows by more than 2 px slides up from where its top edge was: `translateY(growth)` → none, 340 ms, `cubic-bezier(0.22, 1, 0.36, 1)`; its stickers hold still meanwhile. With reduced motion, or outside a sheet, it simply appears.
- **The page under a pop-up holds still** (`app.js:708-759`, `style.css:5500-5507`): while a sheet, a dialog or a modal is up, the page behind cannot be scrolled — a vertical swipe scrolls only the pop-up (or a list inside it); at its end, or on the dim around it, the swipe goes nowhere. Sideways swipes are left alone.
- `repaintStickers` (500 ms after opening) and `redrawRisenSheet` (510 ms, rules sheets) redraw a sheet's icons once it has landed, to work around iPhone Safari leaving some unpainted (`app.js:647-676`). Porting note: nothing to reproduce.

The sheet tail (`--sheet-tail`, running the sheet below the screen edge) is a Safari toolbar workaround — see §17.

### 4.6 Top bars

`.topbar` (`style.css:968-974`): row, `justify-content: space-between`, `min-height 6.5rem`.

- `topbar()` — the home screen and nothing else (`app.js:785-787`): **[Settings gear] [queue slot] [Golf logo]**. Gear: `.icon-btn` `5.9rem × 6.5rem`, `gear` icon size 44, `data-settings`, aria-label `Settings`, controller tag `start` hanging under it; hover `scale(1.1)`, pressed `scale(0.9)` (`style.css:975-994`). On its corner a **red dot** while there is something new in Settings or an unread notification (§8.6).
- `pageHead(backAttrs, title = "", extra = "", sub = "")` — every other page (`app.js:788-798`): **[Back sticker] [queue slot] [Golf logo]**, then:
  - with a title: the page's name **on an arch, centered** (below), with `sub` as a line under it; `extra` (e.g. Refresh) does not move it — it sits at the right edge, `top 1.2rem`, label `1.4rem` (`.head-row` / `.head-action`, `style.css:9103-9115`);
  - with `extra` but no title: `extra` alone, centered, pulled up `0.6rem` (`.page-extra`, `style.css:9092-9097`).
- `subHeader(title, back, sub = "")` (`app.js:799-801`): `pageHead` whose Back is `data-nav="{back}"`; **default `back` is `"resume"` when the player has a table (`session.room_id`), else `"home"`**.
- **The arched title** (`tabTitle`, `tabs.js:38-43`; `arcText`, `ui.js:318-338`; `style.css:7292-7325`): sticker letters in SF Pro Rounded bold, `3.6rem/1.1`, fill `--p1b`, outline `--p1` `0.8rem` wide, shadow `0.3rem, 0.35rem`. Each letter `i` of `n` is placed by `x = (i − (n − 1)/2) × 0.58` em: dropped `x² / 60` em and leaned `x / 30` rad, so the middle rides high; each drifts on its own at half strength; a space is `0.3em`. A title of more than 15 characters is set smaller: `max(1.8, 34 / (0.6 × length))` rem (`Host a Tournament`: `3.33rem`). It is read out as one word. Its sub line: `700 1.45rem/1.3`, `margin-top 0.4rem`. Shared with every home tab (I).
- The logo is a link: `data-nav="home"`, aria-label `Golf home` (`ui.js:793`); drawing is B's.
- `.queue-slot` (`style.css:5962-5974`): `flex: 0 1 auto`, centered; holds an invisible copy of the closed queue pill so the real pill has room between the two ends (§5.4).

### 4.7 Form helpers

| Helper | Markup & metrics | Cite |
|---|---|---|
| `field(label, body, iconName, extra)` | A bordered box: `min-height 7.2rem`, `padding 0.8rem 1.2rem`, `border 0.4rem solid --c`, `border-radius 2.4rem`, background `--c2`, `font 700 2.4rem/1`, `gap 0.8rem`. The label sits **on the top border**: `left 2rem; top -1.25rem`, `font 700 1.6rem/1.4`, fill `--c2` with a `0.5rem` outline in `--c` (its edge roughened as a sticker's, B). Optional leading icon `tilted(iconName, 24)`. Inputs inside are borderless, transparent, `line-height 1.4`, ellipsis on overflow. `extra` classes: `grow` (take free width), `hug` (width auto, `padding-right 2.4rem`), `compact` (`min-height 5.6rem`, `font-size 1.8rem`, `border-radius 2rem`), `locked` (`saturate(0.5) opacity(0.7)`), or a color class | `app.js:802-804`; `style.css:1294-1352, 1413-1423, 1953-1957` |
| `selectField(label, attrs, options, iconName, extra)` | A `field` showing the chosen option's text (`.value`), with the platform's native picker laid invisibly over the whole field (`select.cover`, opacity 0). `options` = `[value, text, selected]`; the shown value is the selected option or the first. On change the visible text is updated (`app.js:5507-5509`) | `app.js:805-814`; `style.css:1353-1361` |
| `infoField(key, fieldHtml, text)` | A field with an info sticker on its top border at the right end (`right 1.2rem; top -1.9rem`, `info.circle.fill` size 20, `0.8rem` padding around it for the finger; aria-label `About this setting`, `aria-expanded`). Tapping it unfolds / folds the explanation (`.hint`) under the field. Open state lives in the module-level set `openInfo` keyed by `key`, so it survives redraws of the page. Animation: row height `0fr ↔ 1fr`, `margin-top -1rem ↔ 0`, `translateY(-0.6rem) ↔ 0` over `0.28s ease`; opacity `0.2s ease` closing, `0.24s ease` after `0.06s` opening; none under reduced motion | `app.js:817-822, 5042-5049`; `style.css:1362-1412` |
| `backSticker(attrs)` | `.close-btn.c-fw.back-btn`: `arrowshape.backward.fill` size 40 over the word `Back`; aria-label `Back`; controller tag `b` | `app.js:824-826` |
| `emptyNote(...lines)` | fills the free space of the page, centered both ways; the lines one per row in `.hint` (`1.6rem/1.4`, color `--accent`) | `app.js:828-830`; `style.css:1054-1059, 1087-1091` |
| `refreshButton(target)` | `.close-btn.c-fw.watch-refresh`, `data-nav="{target}"` (re-runs that page), `arrow.clockwise` size 30 over `Refresh`; aria-label `Refresh`; controller tag `x`. Used by Play with Friends (D2) | `app.js:831-833` |

Shared building blocks used below (B owns the full spec): `.btn` — `min-height 7.2rem`, `padding 1rem`, `border 0.4rem solid --c` (on Poker, Night Golf and Focus `color-mix(in srgb, --c 30%, --c2)`, `.chip` too), `border-radius 2.4rem`, background `--c2`, text `--ct`, `font 700 2.4rem/1`, `gap 0.8rem`, pressed `scale(0.96)` in 0.08 s, disabled `saturate(0.35) opacity(0.65)` (`style.css:488-490, 1189-1230`); `.btn.small` — `min-height 4.8rem`, `padding 0.6rem 1.4rem`, `border-radius 1.8rem`, `font-size 1.6rem` (`style.css:1262-1267`); `.stack` column `gap 1rem`, `.stack.wide` `gap 2.4rem`, `.row` `gap 0.8rem`, `.row.split` `gap 1rem` (`style.css:1067-1082`); `.hint` `1.6rem/1.4` in `--accent`, `.hint.dark` in `--on-bg2`, inside a sheet/panel in `--c` (`style.css:1087-1121`); `.list` column `gap 1rem`; `.list-item` `padding 1.2rem 1.4rem`, `border 0.4rem`, `border-radius 2.4rem`, `gap 1.2rem`, `strong` `2rem/1.2`, `small` `1.3rem/1.4` at opacity 0.75 (`style.css:1810-1843`); `.panel` `padding 1.6rem 1.4rem`, `border 0.4rem`, `border-radius 2.4rem`, `h2` `2rem/1.2` (`style.css:1456-1478`); `.pill` `padding 0.2rem 1rem`, `border-radius 1.4rem`, background `--c`, white text, `1.3rem` (`style.css:1509-1519`); `.boxed` — a box with its name on its top edge: `padding 1.8rem 1.4rem 1.2rem`, `border 0.4rem solid --c`, `border-radius 2rem`, background `--c2`; label `left 1.8rem; top -1.3rem`, `700 1.5rem/1.4`, fill `--c2`, outline `0.5rem --c` (`tabs.js:52-55`, `style.css:7327-7351`).

---

## 5. Presence, invitations, the queues

There are four queues. Two are on always: **Ranked** (`mode: "ranked"`, a rated series of five) and **Quick Play** (`"quick"`, casual games one after another). Two belong to limited-time modes: **Rule Draft** (`"draft"`, Quick Play's games with the rules drafted before each, G) and **Puzzle Rush** (`"race"`, F). A player waits in one at a time. The first three share everything below; Puzzle Rush has its own endpoints and one-second poll (F), and only its pill, count and toast are drawn here. Source comments still call the queue "Quickplay".

### 5.1 State (`app.js:835-853`)

| Name | Initial | Meaning |
|---|---|---|
| `presenceState` | `{available_lobbies: 0, spectatable_games: 0, players: [], invitations: [], invited: [], challenges: {incoming: [], outgoing: null}, queue_size: 0}` | replaced wholesale by each poll response (except as in §5.2 step 0); `queue` may be pre-filled from boot data (`app.js:5733`) |
| `presenceBusy` | `false` | a poll is in flight (polls never overlap) |
| `queueMoves` | `0` | counts the player's own joins and leaves, to spot a poll answer from before one (§5.2) |
| `queueSizeSeen` | `undefined` | `queue_size` at the previous poll |
| `casualSizesSeen` | `null` | `{quick, draft, race}`: the casual queues' sizes at the previous poll |
| `autoAccepted`, `autoAcceptFailed` | `null` | the offer last accepted for the player; one that could not be (§5.8) (`:1313-1314`) |
| `socialMode` | `null` | `"players"` while the Invite dialog is open. (`"queue"` is referenced at `:1358, 1601` but never assigned anywhere — vestigial, as are `hiddenQueueOffer`, `data-queue-hide` `:5200`) |
| `socialSignature` | `""` | what the dialog last drew, so an unchanged poll redraws nothing |
| `dismissedInvites` | empty set | invitation and challenge ids already answered on this device |
| `friendsNotified` | empty set | friends asked to a table by notification since the page loaded (`:1407`) |
| `queueEntering` | `false` | guard for `enterQueueMatch` |

### 5.2 The poll — `pollPresence()` (`app.js:1508-1574`) and its cadence (`app.js:5767-5777`)

**Request:** `POST /api/presence` with `{ "username": name(), "avatar": session.avatar, "visible": document.visibilityState === "visible" }`.

**Response** (`server.py:3998-4075`):

| Field | Meaning |
|---|---|
| `available_lobbies` | open multiplayer tables the player is not at |
| `spectatable_games` | games in play the player is not in (a tournament's matches left out) plus tournaments being played |
| `players` | invitable players: `[{id, display_name, avatar, unique_name, solo}]` |
| `invitations` | to me: `[{id, host, lobby}]` or `[{id, host, tournament: {id, name, format_name, ranked, best_of, series_mode, house_rules}}]` |
| `invited` | public ids of players I have invited (pending) |
| `queue` | `{status: "off", notice}` · `{status: "waiting", mode, notice}` · `{status: "offer", id, opponent, mode, accepted, expires_at, lobby}` · `{status: "matched", room_id}` (`server.py:3636-3649`) |
| `challenges` | `{incoming: [item], outgoing: item \| null, notice: string \| null}`, item = `{id, mode, from, to, avatar, expires_at}` (H) |
| `race`, `race_window` | the Puzzle Rush this player is waiting for or in; when the mode is out (F) |
| `draft_window` | when Rule Draft is out (G) |
| `tournament` | `null` or `{id, name, status, room_id}` (D2) |
| `queue_size`, `quick_queue_size`, `draft_queue_size`, `race_waiting` | players waiting for Ranked, Quick Play, Rule Draft and a Puzzle Rush (including me) (`server.py:3572-3577`) |
| `notifications_unread` | notifications in my History not yet read (§8.6) |
| `username` | the session's name as the server has it |

Server side effects worth knowing: the session is "online" for 30 s after each poll (one that lapses is dropped from its queue); with `visible: true` it is "looking" for 15 s, which suppresses server pushes (`server.py:4009, 4017-4020`). A player not at a table has their avatar taken from the poll — and, unless an account display name exists, their name (`:4002-4008`). Friends' "last seen" is written at most once a minute (`:4010-4014`).

**After each response, in order** (`app.js:1523-1569`):

0. If the player joined or left a queue while the poll was out (`queueMoves` changed), what it says about queues is out of date: `queue`, `race` and the four counts are kept as the page has them.
1. If a previous `queue_size` was known and the new one is larger → `queueJoinedToast()`; likewise the casual queues → `casualJoinedToast()` (§5.9).
2. Signed in and `username` differs from mine → `saveName(username)`.
3. `renderQueueBanner()` (and with it every count, §5.3).
4. The unread-notification count is taken in (§8.6); the limited-time modes' windows are taken in (F, G).
5. `followTournament()` (D2: takes the player to a tournament match that is ready).
6. `challenges.notice` present → `toast(notice)` (H). `followRace()` when waiting for a Puzzle Rush, in one while not at a table, or when a friend accepted a Puzzle Rush challenge (F).
7. `queue.notice` present → `toast(notice)` — **except** when the offer it is about was being accepted for the player without their knowing (§5.8 auto-accept) and they are still waiting: then nothing is said.
8. `queue.status === "matched"` and `queue.room_id !== session.room_id` → `enterQueueMatch()`.
9. `autoAcceptOffer()` (§5.8).
10. `queue.status === "offer"` while sitting at a non-solo table of my own that is not closed → the offer is dropped locally (`presenceState.queue = {status: "off"}`).
11. `renderSocial()` (invitation pill + Invite dialog).

Any error is swallowed; the next tick tries again.

**Cadence:** a 500 ms ticker. A poll goes out when at least `5000 − 50` ms have passed since the last ticker-started poll — or `1500 − 50` ms while `queue.status` is `waiting` or `offer`, while `presenceState.tournament` is set, or while a challenge of mine is waiting on a friend. The first poll is sent at boot before the first page is routed.

**Extra polls** outside the ticker: every time the home screen is opened afresh (`tabs.js:139`); opening the Invite dialog (`app.js:5301`); after sending or answering an invitation (`app.js:5259, 5287, 5292`) or answering a challenge (`:1506, 5245`); after a failed leave or queue reply (`:915, 5217`); when the `#username` field changes (`:5527`); a guest saving their name or avatar on the You tab (`:5480`).

**Pause rules:** there is no explicit pause. In a background tab the ticker keeps firing as the browser allows and the request carries `visible: false`. (Natural iOS equivalent: poll only while the scene is active, always sending `visible: true`; see §17.)

### 5.3 Live counts and sub lines — `renderHomeLive()`, `setCount()`, `queueLabel()` (`app.js:861-958`)

The elements sit in Start a Game and the tab bar (I); what they say is decided here, on every poll and whenever the queue pill is drawn.

| Element | Source | Shown | Text | aria-label |
|---|---|---|---|---|
| `#queue-sub` (second line of Play Ranked) | in the Ranked queue: `queueLabel()` | always | `Play a series, gain MMR!`; in its queue `In queue… tap to leave` (waiting) or `Match found!` (offer) | — |
| `#quick-sub` (Quick Play) | | always | `Nothing at stake!`; in its queue as above | — |
| `#draft-sub` (Rule Draft) | | always | `Draft your rules, then play` (`tabs.js:1860`); in its queue as above | — |
| `#queue-count` badge on Play Ranked | `queue_size` | when > 0 | the number | `{n} player in the Ranked queue` / `{n} players …` |
| `#quick-count` on Quick Play | `quick_queue_size` | when > 0 | the number | `{n} player(s) waiting for Quick Play` |
| `#draft-count` on Rule Draft | `draft_queue_size` | when > 0 | the number | `{n} player(s) waiting for Rule Draft` |
| `#race-count` on Puzzle Rush | `race_waiting` | when > 0 | the number | `{n} player(s) waiting to race` |
| `#queue-count-start` on the closed Start a Game button, `#queue-count-tab` on the Play tab's icon | all four counts added up | when > 0 | the number | `{n} player(s) in queue` |
| `#lobby-count` badge on Play with Friends | `available_lobbies` | when > 0 | the number | `{n} open table` / `{n} open tables` |
| `#spectate-count` badge on the Watch tab's icon | `spectatable_games` | when > 0 | the number | `{n} game to watch` / `{n} games to watch` |

(`player(s)` = `player` when the number is 1, else `players`.) While a match is being auto-accepted the label goes on saying `In queue… tap to leave` (§5.8). Start a Game's own sub line while in a queue: `{queue name} · {label}`, e.g. `Quick Play · In queue… tap to leave` (`queueStartLabel`, `:881-885`); for Puzzle Rush, `In queue… tap to leave`.

Badge on a button (`style.css:1274-1293`): on its top-right corner (`top -1rem; right -0.6rem`), `min-width 2.8rem`, `height 2.8rem`, `padding 0 0.7rem`, `border-radius 1.4rem`, background = the button's border color `--c`, number in its fill color `--c2`, `font 700 1.6rem/1`, shadow `0.2rem 0.2rem 0 --shadow`. (Tab-bar badges are I's.)

**How a badge comes and goes** (`showBadge`, `ui.js:592-632`; every count badge in the app): one that appears pops in — scale `0.2` and opacity 0 → `1.2` at 60% → `1`, 420 ms, `--spring`; one whose number changes bumps — scale `1` → `1.28` with a −6° turn at 35% → `1`, 380 ms, `--spring`; one that goes shrinks — `1` → `1.12` at 30% → `0.2` and opacity 0, 260 ms, ease-in, keeping its number as it goes. Drawn afresh with the count it already showed, it does not play. Nothing plays under reduced motion.

**Your own move shows at once** (`adoptQueue`, `app.js:892-918`): tapping Leave takes you out of the queue on screen immediately (pill gone, that queue's count one fewer) before the server is asked; the answer to joining or leaving carries every queue's `counts`, which are taken in. If leaving fails, presence is polled and the error toasted.

### 5.4 The queue pill — states and content (`queuePillHtml`, `app.js:1226-1263`)

One element for the whole app (`#queue-banner`, `z-index 90`), so moving between pages never redraws it.

**Visible when** the queue **as shown to the player** (§5.8 auto-accept) is `waiting` or `offer`, or the player is waiting for a Puzzle Rush, **and** (not at the table **or** it is an offer **or** a peek is running) (`app.js:959-968`). "At the table" = `page === "room"` with a game dealt; the waiting room counts as an ordinary page.

| | Ranked | Quick Play | Rule Draft | Puzzle Rush |
|---|---|---|---|---|
| Colors (border · fill · text) | `--p3` · `--p3b` · `--p3t` | `--s4` · `--s4b` · `--s4t` | `--s5` · `--s5b` · `--s5t` | as Rule Draft |
| Leave / Decline sticker (fill · outline) | `--p3` · `--p3-edge` | `--s4` · `--s4-edge` | `--s5` · `--paper` | as Rule Draft |
| Name | `Ranked` | `Quick Play` | `Rule Draft` | `Puzzle Rush` |
| Offer's aria-label | `Classic match found` | `Quick Play match found` | `Rule Draft match found` | — (there is no offer: the race just starts) |
| Match line | `{matchLength(queue.lobby)}` — in practice `5 games · total pts` — + ` · House rules` | `Casual games · nothing at stake` + ` · House rules` | `Casual games · rules drafted` | — |
| Accept's icons | `sparkles` | `bolt.fill` | `rectangle.stack.fill` | — |
| Leave sends | `data-queue-leave` | same | same | `data-race-leave` (F) |

| State | Markup | Content |
|---|---|---|
| **Searching** (`waiting`) | `.queue-pill` | Left: `role="status"`, aria-label `{name}: In queue` — bold `{name}`, small `In queue`. Right: Leave sticker — aria-label `Leave the {name} queue`, icon `rectangle.portrait.and.arrow.right` size 24 (stroke 3.4), label `Leave` |
| **Offer found** | `.queue-pill.offer.open`, `role="dialog"` | Row: bold `Match found!`; small, two lines: `vs {opponent}` (the name in the pill's full text color) / the match line above (`lobby` is `{name: "Classic golf match", best_of: 5, series_mode: "points", first: "random", house_rules: true}` for Ranked, `server.py:3630-3634`; if `lobby` is missing the fallback is `{best_of: 5, series_mode: "points"}`). Beside it the **Decline** sticker takes Leave's place — `data-queue-reply="decline"`, aria-label `Decline this match and keep looking`, icon `xmark.circle.fill` size 24 (stroke 3.4), label `Decline`. Hanging below the pill: **Accept** — `.btn.queue-accept`, `data-queue-reply="accept"`, an icon (24, stroke 3.4) each side of the word `Accept`, the right one mirrored; controller tag `y` |
| **Accepted, waiting for the other player** (`offer` with `accepted: true`) | same, Accept replaced | the same button, **disabled**, text `Waiting for {opponent}…` between the icons |
| **Declined (by me)** | — | the response is the new queue view: back to **Searching** (declining keeps both players in the queue) |
| **Declined (by them) / called off / expired** | — | back to Searching or off, and the next poll carries a `notice` that is toasted (§5.8) |
| **Compact copy** (`compact = true`) | `.queue-pill` (+ `.offer`) | the invisible placeholder in each top bar: always the closed pill — the name over `In queue` or `Match found!`, with Leave. Never the opened offer |

There is **no countdown** in the UI: `expires_at` is not read by the client for queue offers. The offer expires on the server after 60 s (`server.py:3626-3628`).

Metrics (`style.css:5975-6124, 11806-11830`):

| Part | Value |
|---|---|
| Closed pill | row, `gap 0.6rem`, `padding 0.3rem 0.8rem 0.3rem 1.1rem`, `border 0.3rem solid`, `border-radius 2rem`, shadow `0.25rem 0.25rem 0 --shadow`. Measured on a 402-wide screen: 119 × 52 (Ranked), 139 (Quick Play), 136 (Rule Draft), 151 (Puzzle Rush) |
| Text | bold line `1.3rem`, small line `1.1rem` at opacity 0.75 (opacity 1 in the compact "Match found!" pill); `line-height 1.15`; single line with ellipsis |
| Leave / Decline sticker | icon over label; label `1.05rem/1.1` in the pill's text color; icon box `height 2.8rem`; pressed `scale(0.9)` |
| Open pill | column, `gap 0.7rem`, `width: min(30rem, calc(100vw - 3.2rem))`, `padding 0.8rem 0.9rem 1rem 1.3rem`, `border-radius 2.2rem`, border color a mix of 45% the queue's color and its fill; bold `1.6rem`; small `1.2rem`, wraps, text color at 75%; reserves `5.4rem` below itself for Accept |
| Accept | full pill width, `top: calc(100% + 0.8rem)`, `min-height 4.6rem`, `font-size 1.7rem`, border the queue's full color, shadow `0.25rem 0.25rem 0 --shadow`; icons in the pill's fill, outlined in its color |

### 5.5 Where the pill sits — `placeQueuePill`, `layoutBox`, `pinQueuePill` (`app.js:1001-1078, 1164-1176`)

| Situation | Position |
|---|---|
| Closed pill on a page with a top bar (home: between the gear and the logo; other pages: between Back and the logo) | centered over that page's `.queue-slot`, both axes. On a 402-wide screen that center is at 39% of the width on the home screen and 38% on other pages (measured) |
| Open offer on a page with a top bar | its top edge at the slot's top, hanging down. Horizontally: if the slot's center is left of 30% of the screen width, the pill's left edge lines up with where the closed pill's left edge was (it grows out from that side); right of 70%, its right edge lines up with the closed pill's right edge; otherwise centered on the screen — **which is what always happens today**, the slot being at about 40%. Then clamped to stay 8 px inside each screen edge |
| At the table (any state), or a page with no slot | centered horizontally, `top = max(8px, safe-area-inset-top)` |
| Page scrolled so the pill's spot would go above `max(8px, safe-area-inset-top)` | it **pins**: floats fixed at that top edge, keeping its horizontal place, and settles back into the bar when scrolled up again (re-evaluated on every scroll event) |
| Window resize | re-placed with no animation (`app.js:1222-1225`) |

The pill's place is kept in page coordinates, so it scrolls with the page until pinned.

### 5.6 Pill animations (all skipped under reduced motion)

| Event | Animation | Cite |
|---|---|---|
| Appears (was hidden) | `scale(0.6)`, opacity 0 → normal, 400 ms, `cubic-bezier(0.34, 1.5, 0.64, 1)`. Not played if it is there on the very first page after launch | `app.js:1059-1069` |
| Page change (pill already showing) | glides from where it is on screen now (mid-glide included) to its new spot: `translate(dx, dy)` → none, 450 ms, `cubic-bezier(0.3, 0.7, 0.25, 1)`; skipped if it moved less than 0.5 px | `app.js:1044-1077` |
| Content change within a state | patched in place; nothing replays | `app.js:986-993` |
| Closed ↔ open (offer arrives / goes) — `growQueuePill` | the pill's width and height animate from the old size to the new, 420 ms, `cubic-bezier(0.3, 0.8, 0.25, 1.05)`, clipped while growing; everything inside except Accept fades in (opacity 0 → 1, 260 ms, delay 120 ms, ease-out); then Accept slides down out from under the pill: opacity 0, `translateY(-1.6rem) scale(0.92)` → normal, 380 ms, delay 400 ms, `cubic-bezier(0.34, 1.4, 0.64, 1)`. Skipped if the size changed by less than 1 px | `app.js:1178-1206` |
| Disappears — `hideQueuePill` | opacity 1 → `scale(0.6)` opacity 0, 180 ms, ease-in; instant at the table and after a peek has slid away | `app.js:1207-1221` |

### 5.7 At the table: sparkle, peek, swipe (`app.js:1080-1163`, `board.js:2163-2173`, `style.css:3740-3756, 5953-5957, 11831-11834`)

- While `waiting` at the table the pill is hidden. The board's chrome shows a small button instead (C1 draws it), `3.2rem` square, at `top -0.8rem; left calc(50% + 0.9rem)`, aria-label `Show the {name} queue`, `data-queue-peek`, icon size 22: Ranked `sparkles` (fill `--p3`, stroke `--p3-edge`), Quick Play `bolt.fill` (`--s4`, `--s4-edge`), Rule Draft `rectangle.stack.fill` (`--s5`, `--paper`). With an offer it is `data-queue-view` (which just re-renders the pill — the offer is always showing). Waiting for a Puzzle Rush shows no such button.
- **Peek** (`peekQueuePill`): the closed pill drops in from above — `translateY(calc(-100% - 2rem))` → none, 420 ms, `cubic-bezier(0.3, 0.8, 0.25, 1.1)` — and stays `QUEUE_PEEK_MS = 5000` ms. Tapping the button again while it is down only restarts the 5 s.
- **Peek ends** (`endQueuePeek`): none → `translateY(calc(-100% - 2rem))` with opacity 0, 280 ms, `cubic-bezier(0.4, 0, 0.9, 0.6)`; then it is taken down.
- **Swipe** (only while peeking): a drag starts after 8 px. The pill follows the finger 1:1 sideways and upward, ¼ speed downward. Release with `|dx| > 60` px → it flies off that side (`translateX(±screenWidth)`); with `dy < −24` px → up and out (`translateY(calc(-100% - 4rem))`); both use the peek-end timing. Otherwise it springs back: 300 ms, `cubic-bezier(0.34, 1.4, 0.64, 1)`. A drag never also counts as a tap on Leave.
- **An offer at the table** (possible at a Golfbot or puzzle table, or while spectating) always shows the full offer pill at top center; it cannot be swiped away, and is never auto-accepted.

### 5.8 Queue actions

| Action | Trigger | Request | Result | Errors (toasted) |
|---|---|---|---|---|
| Join — `joinQueue(mode = "ranked")` (`app.js:1264-1277`) | Start a Game's Play Ranked / Quick Play / Rule Draft (`data-queue-toggle="{mode}"`) when not in that queue (`:5166-5185`); a limited-time mode's Play button (G); `autoJoinQueue`; `data-quick-requeue` | out of a Puzzle Rush's queue first, if in it (`leaveRace`, F); `saveName(name())`; then `POST /api/queue/join` `{username: session.username, avatar: session.avatar, mode}` | the queue view + `counts` → pill appears. Already in another queue: this one takes its place (and any offer there is called off) | 409 `Leave your multiplayer table before joining the queue.`; 409 `Rule Draft is not out right now.`; 503 `The queue is full. Try again shortly.` (`server.py:3661-3693`) |
| Leave — `leaveQueue()` (`:907-918`) | the mode's button while it says `In queue…`; the pill's Leave sticker (`data-queue-leave`) | `POST /api/queue/leave` (no body), after the screen already shows it (§5.3) | `{status: "off", counts}` | any error: presence is polled, and the error toasted |
| Tap a mode's button while its offer is showing | same button | none | nothing visible changes (the offer is in the pill) | — |
| Tap Rule Draft before it is out / once it is over | same button | none | its intro sheet (G) / toast `Rule Draft has ended.` | — |
| First tap on Rule Draft (until switched off) | same button | none | its intro sheet first (G) | — |
| Accept / Decline — `answerQueueOffer` (`:1290-1300`; handler `:5206-5220`) | `data-queue-reply` | `POST /api/queue/offers/{queue.id}/respond` `{accept: bool, username: name(), avatar: session.avatar}`; the button is disabled meanwhile | new queue view. Accept alone → `offer` with `accepted: true` (waiting state). Both accepted → `matched` → `enterQueueMatch()`. Decline → `waiting` | 404 `That queue offer is no longer available.`; 503 `The server has too many tables. Try again shortly.` — the button is re-enabled and presence is polled |
| Enter the match — `enterQueueMatch()` (`:1334-1348`) | reply returned `matched`, or a poll shows `matched` with a `room_id` that is not my table | `POST /api/queue/enter` (no body) → table snapshot | `tableEpoch++`, queue set to off, Invite dialog closed, pill hidden, `enterRoom(next)` (D2), then a toast: Ranked `Classic match · 5 games, lowest total score.`; Quick Play `Quick Play · casual games, one after another. Leave whenever you like.`; Rule Draft `Rule Draft · draft your rules before each game.` | 404 `There is no new queue match.` |
| Play again after a Quick Play opponent leaves (`data-quick-requeue`, on the results: C1) | `:5186-5199` | leaves the table (`abandonExisting`), goes Home, then joins that queue (`quick` unless the button names `draft`) | — | join errors toasted |
| Auto-join — `autoJoinQueue()` (`:1278-1289`) | once, after the first poll at boot (`:5784-5785`) | as Join, Ranked | only if `prefs.autoQueue` is on, the page is the home screen (any tab), the player has no table (`session.room_id`), and the queue status is not already `waiting`/`offer`/`matched`; errors are silent | — |

**Auto-accept** (`app.js:1301-1333`; pref `autoAccept`, **on by default**). While the player is in the menus — any page but a table — with Golf in front of them, a match found in any queue is accepted for them, once per offer:

- The match is **never shown**: the pill and Start a Game go on saying `In queue`, with no `Match found!`, no Accept and no `Waiting for …`. The next thing the player sees is the table (once the other player has accepted too), with the toast above.
- If the other player declines or leaves, the player is simply still in the queue, and is told nothing.
- If nobody accepts within the 60 s, both are out of the queue and the `expired` notice below is toasted as usual.
- If the app is in the background the offer is not accepted; it is still not shown, and is accepted by the first poll after the player comes back (within its 60 s).
- If accepting fails, that offer is then shown as an ordinary offer, for its Accept button.
- At a table (`page === "room"`: Golfbot, a puzzle, spectating) the player is asked as in §5.4: accepting would take them from it.
- Tapping Leave (or the mode's button) during those seconds leaves the queue and calls the match off for the other player.

Server rules (`server.py:3541-3628, 3661-3808`): all three queues share a cap of 500; an offer pairs the two longest-waiting players of the same queue (never two sessions of the same account); 60 s to answer; a declined pair is not re-offered for 10 s and until one of them re-joins; accepting from a Golfbot table leaves that table automatically. The match: Ranked — `Classic golf match`, 5 games, total points, House rules, random first player, rated; Quick Play — open-ended, House rules, unrated; Rule Draft — open-ended, no rules but the drafted ones, unrated. On a debug server, joining Rule Draft with nobody else waiting seats you with Golfbot at once (`server.py:3689-3722`).

Notices delivered in `queue.notice` (each is toasted once, `app.js:1553-1554`):

| Cause | Text | Cite |
|---|---|---|
| The other player declined | `Your opponent declined. Still looking for another player.` | `server.py:3786` |
| The other player left the queue / went offline | `Your match was called off. Still looking for another player.` | `server.py:3593` |
| Nobody answered within 60 s (both are removed from the queue) | `The queue offer expired. Join again when you are ready.` | `server.py:3606` |
| Rule Draft's week ended while an offer was open | `Rule Draft has ended.` (told to the other player) | `server.py:3599-3601` |

### 5.9 `queueJoinedToast()` and `casualJoinedToast()` (`app.js:1575-1599`)

When a poll shows a queue grew, a toast:

| Queue | Text | Switch (§8.2) |
|---|---|---|
| Ranked | `Someone joined the Ranked queue. Tap Ranked to play them.` | Someone joins Ranked |
| Quick Play | `Someone joined Quick Play. Tap Quick Play to play them.` | Someone joins Quick Play or an LTM |
| Rule Draft | `Someone joined Rule Draft. Tap Rule Draft to play them.` | same |
| Puzzle Rush | `Someone is waiting for a Puzzle Rush. Tap Puzzle Rush to race them.` | same |

Only if Notifications and that switch are both on (`alertsWanted(prefs).queue` / `.casual`), the page is visible, I am in no queue myself (`queue.status === "off"`; for the casual ones, nor waiting for a Puzzle Rush), and I am not at a non-solo, not-closed table. If several casual queues grew at once only the first is told, in the order Quick Play, Rule Draft, Puzzle Rush (but a Ranked and a casual toast in the same poll replace each other: the casual one is seen).

### 5.10 Invitation pill — `renderInvitePill()` (`app.js:1360-1371, 1401-1448`, `style.css:6126-6151`)

- **What it shows**, only when the player has no table, **or** is playing Golfbot (their own solo, non-tournament table, on screen): the first invitation not in `dismissedInvites`; with none, the first friend's challenge not yet answered; with neither, the challenge the player has sent, for as long as it waits. Challenges' pills are H's. Evaluated after every poll.
- **Placement:** `#invite-banner`, fixed, centered, `top: max(0.8rem, env(safe-area-inset-top))`, `z-index 95` (above the queue pill) — over any page, including the table.
- **Look:** the opened queue pill in blue: border `color-mix(in srgb, --p1 45%, --p1b)`, background `--p1b`, text `--p1t`; Decline sticker fill `--p1` / stroke `--p1-edge`; Accept is `.btn.c-p1`.
- **Content:** `role="dialog"`, aria-label `Table invitation` or `Tournament invitation`.
  - bold: `Table invite!` or `Tournament invite!`
  - small line 1: `{host} · {table or tournament name}` (name fallback `Table` / `Tournament`)
  - small line 2: tournament: `{format_name} · {matchLength}` + ` · Ranked` if ranked, else ` · House rules` if house rules; table: `{matchLength}` + ` · House rules` if house rules
  - Decline sticker: `data-invite-reply="decline"`, aria-label `Decline the invitation`, `xmark.circle.fill` 24, label `Decline`
  - Accept: `data-invite-reply="accept"`, the word `Accept` alone — no icons beside it (there were sparkles in 1.4.0) — controller tag `y`
- **No expandable rule details exist** on this pill in the current source (the match style line is all it shows).
- **Enter:** drops from above, `translateY(calc(-100% - 2rem))` → none, 420 ms, `cubic-bezier(0.3, 0.8, 0.25, 1.1)`. **Leave:** back up with opacity 0, 260 ms, `cubic-bezier(0.4, 0, 0.9, 0.6)`. Redrawn only when the invitation id changes. Reduced motion: appears/disappears at once.
- **Expiry:** an invitation lives 90 s on the server, or until its table fills/starts or its target sits down with others (`server.py:3810-3822, 4264-4266`); it then drops out of the poll and the pill leaves. No countdown is shown.

**Answering** (`app.js:5251-5295`): the tapped button is disabled.

1. Accept while the player has a table (a Golfbot game): `abandonExisting()` first — it may show the leave prompt (D2/C2); if the player backs out, nothing is sent.
2. `POST /api/invitations/{id}/respond` `{accept, username: name(), avatar: session.avatar}`.
3. The id joins `dismissedInvites`; the Invite dialog (if open) closes.
4. Accepted: a tournament invitation → the response is the tournament view → `tournamentBack = "friends"`, `tournamentPage(id)` (D2); a table invitation → `enterRoom(snapshot)` (D2). Decline → `{declined: true}`, nothing else.
5. Presence is polled.
6. Error → toast (404 `That invitation is no longer available.`), button re-enabled, presence polled.

### 5.11 "Invite a player" dialog — `renderSocial()` / `closeSocial()` (`app.js:855-860, 1355-1400, 1600-1608`, `style.css:6193-6259, 4662-4679, 10968-10970`)

- **Opened by** `data-invite-open` — the host's "Invite a Player" button in the waiting room and in a tournament lobby (D2): sets `socialMode = "players"`, polls presence and, when signed in, `GET /api/friends` at the same time, then draws once both are back (`app.js:5296-5303`).
- **Closes itself** when the table is no longer `waiting` and the player is not hosting an open tournament (`:1359`).
- A native modal dialog: `width min(42rem, calc(100vw - 3.2rem))`, `max-height 86dvh`, `padding 2rem 1.6rem`, `border 0.4rem solid --p1`, `border-radius 2.8rem`, background `--p1b`, text `--p1t`, `font 700 1.6rem/1.4`, shadow `0.4rem 0.4rem 0 --shadow`; enters with `pop 0.4s --spring` (from `scale 0.6`, opacity 0); backdrop = scrim + blur.
- **Content, in order:**
  1. ✕ on the top-right corner (`top -1.5rem; right -1.5rem`, `3.4rem` square, `xmark.circle.fill` size 26, fill `--c2`, stroke `--c`), `data-social-close`, aria-label `Close`.
  2. `h2` `Invite a player` (`2.4rem/1.15`, `margin-bottom 0.8rem`).
  3. Hint (color `--p1`): `Players online right now who aren't at a table with someone or in a tournament.`
  4. **Everything below is one list that scrolls inside the dialog** (`.invite-scroll`: `margin-top 1.2rem`, takes what height is left); the title, hint and ✕ stay put. Rows `gap 1rem`. First, one row per `presenceState.players` entry (`gap 1.2rem`):
     - a card (`.list-item.c-p1`, takes the width): avatar badge (blue), **display name**, small line `@{unique_name}` or `Guest`, plus ` · playing Golfbot` when `solo`;
     - a sticker button, fixed `width 6.6rem`: not yet invited → `person.fill.badge.plus` size 30 over `Invite`, `data-invite-player="{id}"`, aria-label `Invite {name}`; already invited (id in `presenceState.invited`) → `checkmark.circle.fill` over `Invited`, disabled, opacity 0.6, aria-label `Invited {name}`.
     - **Empty:** `No one else is online right now. Share the invite link instead.`
  5. **Friends who are not on** (a table's host only — not in a tournament — and only if there are any): heading `Your friends` (`h3`, `margin 1.6rem 0 0.2rem`); hint `Not on Golf right now: they get a notification on their phone to join you.`; then a row per friend who is neither in the list above nor in a game: a green card (`c-fw`) with avatar, display name and `@{unique_name}`, and a blue sticker: `bell.fill` 30 over `Notify`, `data-invite-friend="{unique_name}"`, aria-label `Notify {name}` → once sent, `checkmark.circle.fill` over `Notified`, disabled, aria-label `Notified {name}`.
- **Live:** redrawn after a poll only when the player list, invited list, away friends or notified friends changed.
- **Invite** (`app.js:5251-5259`): `POST /api/lobbies/{state.id}/invite` — or `POST /api/tournaments/{id}/invite` when hosting an open tournament — `{player_id}` → `{sent: true}`; then presence is polled, which flips the row to `Invited`. Errors toasted: 403 `Only the host of an open lobby can invite players.`; 409 `That player is no longer available.`; 429 `Please wait before sending more invitations.` (10 invitations per 60 s) (`server.py:4077-4083, 4251-4267`).
- **Notify a friend** (`app.js:5304-5315`): `POST /api/lobbies/{state.id}/invite-friend` `{unique_name}` → `{sent: true}` → the row turns to `Notified` and toast `Notification sent.` Errors toasted, the button usable again: 403 as above; 403 `Sign in to invite your friends.`; 404 `You can only invite your friends this way.`; 409 `{name} hasn't turned on notifications. They'll see your invite when they next open Golf.` (it is in their History all the same); 429 as above (one limit for both kinds). The notification: title `{my name} invited you to play!`, body `Join them at {table name}.`, opening the table (`server.py:4085-4114`).
- **Dismiss:** the ✕; Escape / system cancel (`cancel` event); controller B. A tap on the backdrop does **not** close this dialog (no handler).

---

## 6. Home — what D1 keeps of it

Since 1.5.0 home is five tabs side by side (Flags, You, Play, Watch, Aces) over a fixed tab bar, with Start a Game above it on Play. The shell, the pager, the tab bar, Start a Game, Watch and Aces are **I's**; the Play tab's Daily Puzzle F's, its Tutorial button G's, its friends H's. This section records what opening home does to the rest of the app, and where the old menu went.

### 6.1 What opening home does — `home(tab = "play")` (`app.js:1875-1885`) → `homePage(tab)` (`tabs.js:121-159`)

In order: clears `leaveAfterSignIn`; `stopWatching()` (§13.4); `setDebugTool(null)`; `clearEmotes()` and `emoteTable = ""`; `state = null`; `closeSocket()`; then `homePage(tab)`: sets the title (`Golf` on Play, else `{Tab} · Golf`) and URL (`/` on Play); and, when coming from another screen, draws the page, `renderQueueBanner()`, `pollPresence()` (so the counts are fresh at once), `patchPopup()` (§7.3) and 400 ms after it the finished split's recap (H), loads the tab's data, and 500 ms later offers any flag just earned (H).

### 6.2 Where the 1.4.0 menu went

| 1.4.0 | Now |
|---|---|
| `Resume your table` | first in Start a Game's list, sub line `Pick up where you left off`; a play mark on the closed button's corner (I) |
| `Updated to …` chip | top of the Play tab (§7.2), followed by the unread-notifications chip (§8.6) |
| `Play with Friends`, `Ranked`, `Play Solo` tiles | Start a Game's list, with Quick Play, Play Puzzles, Rule Draft and Puzzle Rush (I); their live text is §5.3 |
| `Leaderboard` | the Aces tab (I) |
| `Spectate` | the Watch tab (I); watching itself is §13 |
| `Rules` | Settings → `How to play` (§9.1) |
| `Debug: 8-bot table` | last in Start a Game's list on a debug server: `Debug Table`, sub line `You and seven bots` (§10) |
| `Debug: card gallery` | **no button any more**; `navigate("cards")` still opens the page (D2) |
| credit line | foot of the Play tab, unchanged (§6.3) |

Signed-in state: the You tab shows the account or a Sign in button (I/H); the top bar is the same for everyone.

### 6.3 The credit line (`tabs.js:1480, 1705-1709`; `style.css:1169-1186`)

`Designed by Spencer↗ & Alex↗` — `font 700 1.6rem/1` in the rounded face, color `--accent`, centered, `padding-top 0.6rem`. `Spencer` links to `https://spencersteadman.com`, `Alex` to `https://sleptsov.dev`; both open externally (`target="_blank"`), are colored `--on-bg2`, not underlined (underline on hover only), and each is followed by an `arrow.up.right` symbol set like a letter (`width 0.62em`, `margin 0 0.12em 0 0.2em`, `style.css:831-835`). Not shown while offline (J).

### 6.4 Sign-in tooltip

Removed in 1.5.0 (`7d97e0a`): the `Sign in in Settings` tooltip that hung under the gear for guests. (A leftover comment and rule remain at `style.css:3624-3627`.)

---

## 7. What's new

### 7.1 Storage and "seen" logic (`app.js:1611-1631`)

- `seenPatch()`: `localStorage["golf-played-patch"]` if set; otherwise `"earlier"` if any of `golf-name`, `golf-avatar`, `golf-prefs` exists (a device that played before this feature); otherwise `null` (a first visit). Storage errors → `null`.
- `markPatchSeen()`: sets `localStorage["golf-played-patch"] = session.patch`; and, when signed in and `prefs.patchSeen !== session.patch`, `setPref("patchSeen", session.patch)` so other devices on the account do not show the popup again.
- `markPatchSeen()` is called: on a first visit (from `patchChip`); every time a table is entered (`enterRoom`, `app.js:3599`); when the popup closes, however it closes (`:763-766`); when the Patch notes page opens (`:4928`).
- `session.patch` is the server's current version, e.g. `1.7.0` (`patches.py:2`).

### 7.2 The chip — `patchChip()` (`app.js:1865-1874`, `style.css:4620-4632`)

- First visit (`seenPatch()` is `null`): mark seen, no chip. (A newcomer is met by the welcome first: see G.)
- Shown when `session.patch` exists and differs from `seenPatch()`. (The chip consults only this device's storage, not `prefs.patchSeen`.)
- Text: `Updated to {session.patch with a trailing ".0" removed}: see what's new` — e.g. `Updated to 1.7: see what's new`. Purple (`c-p4`), `newspaper.fill` 20 before it, `chevron.right` glyph 12 after.
- Look: a small centered chip, `padding 0.5rem 1.2rem`, `border 0.3rem`, `border-radius 2rem`, `font-size 1.4rem`, `gap 0.6rem`, enters with `pop 0.45s --spring`. Tapping opens the Patch notes page (D2). It is the first thing on the Play tab (`tabs.js:1483`), and is removed when the popup closes.

### 7.3 The popup — `patchPopup()` / `closePatchPopup()` (`app.js:1642-1670`, `style.css:4648-4661`)

- **Appears** as the home screen is drawn (whichever tab), when all hold: not already shown this launch; `session.patch` exists; `seenPatch()` is not `null` (never on a first visit); `seenPatch() !== session.patch`; `prefs.patchSeen !== session.patch`.
- It fetches `GET /api/patch-notes` → `{current, patches: [...]}` (`server.py:3306-3308`) and takes the entry whose `version === session.patch`. If the fetch fails, the entry is missing, or the page is no longer the home screen when it returns, nothing shows and it will try again the next time home is drawn.
- **A bottom sheet** (§4.5) in fairway green (`c-fw`), rising like Settings (it was a blue dialog in 1.4.0). Content in order:
  1. Head: a pill `New update` (`1.4rem`, on a line of its own, `margin-bottom 0.4rem`) over the title `Patch {session.patch}` (the full version, e.g. `Patch 1.7.0`); Close on the right (`data-patch-close`, controller tag `b`).
  2. The notes (`.patch-notes`, paragraphs `margin 0.5rem 0`), which scroll with the sheet.
  3. At the end of them, full width, `margin-top 1.6rem`: `.btn.c-p3` `figure.golf` size 28 + `Start golfing!` — `data-patch-close`.
- **Closing** (Close, the button, a tap outside, Escape, going to another page): `markPatchSeen()` and the chip is removed from the Play tab.
- A finished Ranked split's recap (H) waits for this sheet to be put away.

### 7.4 Notes content shape — `patchNotesHtml(patch)` (`app.js:1632-1641`)

A patch is `{version, intro, rules: {revisions: [], additions: []}, changes: [], sections: [{title, notes: []}], labels: {revisions, additions, changes}}` (all but `version` optional; `patches.py`). Rendered as lists, each a heading `h3` (`margin-top 1.2rem`) followed by one paragraph per note prefixed `• `; a list with no notes is omitted. Order:

0. `patch.intro`, a line of its own above the lists (`700 1.8rem/1.3`, `margin 0.4rem 0 0.2rem`, `style.css:10716-10719`) — e.g. 1.5.0's `New Home Screen UI! I hope you like it 🫡`
1. `patch.labels.revisions` or `Rule revisions` — `patch.rules.revisions`
2. `patch.labels.additions` or `Rule additions` — `patch.rules.additions`
3. each of `patch.sections` under its own `title`
4. `patch.labels.changes` or `Play and interface` — `patch.changes`

The same renderer is used by the Patch notes page (D2).

---

## 8. Notifications

How push works end to end is E's; this section is the page, its switches, its History and every string.

### 8.1 Switch semantics (`app.js:1918-1962, 2119-2123`)

Eight prefs, all **device-only** (never synced to the account, `ui.js:443-445`): `alerts` (the main switch, default `false`) and seven kinds, each default `true`. A kind is wanted only while its own switch **and** the main switch are on (`alertsWanted`).

| Pref | Kind sent to the server | What the server pushes (`server.py`) |
|---|---|---|
| `turnAlerts` | `turn` | title `Your turn in Golf`, body `{table name}: it's your move.` — once per turn, when no page of yours is in front (`2443-2461`) |
| `queueAlerts` | `queue` | `Join a ranked match!` / `{name} joined the Ranked queue. Join now to play them.` — at most one per 10 minutes (`2463-2498`) |
| `casualAlerts` | `casual` | Quick Play: `Join a Quick Play match!` / `{name} joined the Quick Play queue. Join now to play them.`; Rule Draft: `Join a Rule Draft match!` / `{name} joined the Rule Draft queue. Join now to play them.`; Puzzle Rush: `Join a Puzzle Rush!` / `{name} joined a Puzzle Rush. Join now to race them.` — each at most one per 10 minutes, counted separately |
| `inviteAlerts` | `invites` | `{name} invited you to play!` / `Join them at {table name}.` (`4104-4105`) |
| `challengeAlerts` | `challenges` | `{name} challenged you!` / `To {a Ranked series \| Quick Play \| a Puzzle Rush}. Open Golf to answer.` (`4122-4123, 4181-4190`) |
| `recordAlerts` | `records` | `Record broken!` / `You now hold {record}.`; `Record lost` / `{name} took your {record} record.` (`2526-2538`) |
| `dropAlerts` | `drops` | a new split: `Split {n} has started!` / `Ranked MMR has reset. Play Ranked to climb the new leaderboard.`; a limited-time mode: `Puzzle Rush is out now!` / `A limited-time mode: Race others to the most puzzle points in a minute.`, `Rule Draft is out now!` / `A limited-time mode: Draft your rules before every game, two at a time.` (`2558-2579`; `drops.py:21-30`) |

With the app open, a joined queue is a toast instead (§5.9), and a queue's push is not sent to anyone whose app is in front, who is in a queue, or who is playing.

Legacy migration at load (`ui.js:415-427`): if saved prefs have no `alerts` key, `alerts = turnAlerts || queueAlerts`; if that is on, each of those two keeps its saved value (as a boolean); if not, both revert to their defaults (on).

### 8.2 The rows — `alertsHtml()` (`app.js:2145-2157`)

A `.menu-list` of eight switch rows (row look in §9.2):

| # | Icon | Label | Pref | New-setting pill (§8.6) |
|---|---|---|---|---|
| 1 | `bell.fill` | `Notifications` | `alerts` | |
| 2 | `hand.tap.fill` | `Your turn` | `turnAlerts` | |
| 3 | `sparkles` | `Someone joins Ranked` | `queueAlerts` | |
| 4 | `bolt.fill` | `Someone joins Quick Play or an LTM` | `casualAlerts` | yes |
| 5 | `person.fill.badge.plus` | `Friend invites` | `inviteAlerts` | |
| 6 | `flag.2.crossed.fill` (size 18, not 26: it is wide) | `A friend challenges you` | `challengeAlerts` | yes |
| 7 | `trophy.fill` | `Records won or lost` | `recordAlerts` | |
| 8 | `calendar` | `New splits & limited-time modes` | `dropAlerts` | yes |

Value text `On` / `Off` is the row's own stored value. Row 1 is lit when on and never disabled. Rows 2–8 are lit when on **and** the main switch is on, and are disabled (dimmed) while the main switch is off.

### 8.3 Flipping a switch — `toggleAlerts(key)` (`app.js:2124-2144`)

1. Compute the next values: flip `key`. If the main switch was just turned **on** and every kind is off, all seven are turned on.
2. If anything is now wanted → `subscribeAlerts(ask, wanted)` with `ask = true` only when the flipped switch is now on. Otherwise → `dropAlerts()`.
3. On success: all eight prefs are saved; if the main switch was the one flipped and it is now on → toast `Notifications are on.`
4. On failure: `alerts` is set to `false` (the kind switches keep their previous stored values) and the error is toasted.
5. The rows are redrawn in place.

`subscribeAlerts(ask, wanted)` (`app.js:1933-1954`):

| Step | Detail | Failure text |
|---|---|---|
| Capability | needs service worker + PushManager + Notification | `This browser can't show notifications. On iPhone, add Golf to your Home Screen first.` |
| Permission | when `ask`, the system permission prompt; else the current permission | not granted → `Notifications are blocked for Golf. Allow them in your browser's settings.` |
| Key | `GET /api/push/key` → `{key}` | 404 `Notifications are not available on this server.` (`server.py:3021-3022`) |
| Register | `POST /api/push/subscribe` `{subscription, turn, queue, casual, records, invites, challenges, drops}` (all booleans) → `{ok: true}`. One entry per device: any other entry with the same push address is dropped (`server.py:3025-3049`) | 422 `That is not a push subscription.` |

`dropAlerts()` (`:1955-1962`): `POST /api/push/unsubscribe` `{endpoint: string | null}` → `{ok: true}` (the server forgets this session's entry and any other with that address), then the browser's own subscription is cancelled.

**At every launch** the server is told how this device stands (`app.js:5758-5766`): if anything is wanted, `subscribeAlerts(false)` runs silently — failing (permission gone), `alerts` is set to `false` and `dropAlerts()` runs; if nothing is wanted, `dropAlerts()` runs.

### 8.4 In-app "your turn" buzz — `buzzTurnNotification()` (`app.js:1963-1986`)

Called by the board when the turn becomes yours while the page is visible (`board.js:1777`). Only on touch devices with turn alerts wanted and permission granted: shows a local notification — title `Your turn in Golf`, body `{table name}: it's your move.` (or `It's your move.` without a table name), tag `golf-turn`, vibration `[90, 70, 90]` ms — and removes it from the tray 4000 ms later. Its only purpose is to make the phone buzz. (iOS: a haptic; no notification needed.)

Server-pushed notifications default to the same title and body `It's your move.` when the payload omits them (`sw.js:97-99`); tapping one opens or focuses the app at the payload's URL (`sw.js:110-126`).

### 8.5 The page — `notificationsPage(view = null)` (`app.js:2198-2269`)

- Title `Notifications · Golf`; URL `/notifications`; `.page.scroll`; header `subHeader("Notifications")` — Back goes to the table if the player has one, else Home; arched title `Notifications`.
- Below it a strip of two views, then the view. Opened without a view asked for (Settings, the URL): **History if there is anything unread, else Preferences**. The unread chip opens History.
- **The strip** (`role` navigation, aria-label `Notifications`; `style.css:8174-8239, 10455-10461, 10693-10713` — the same strip as the You tab's, I): a green box (`border 0.4rem solid --fw`, `border-radius 2rem`, background `--fw3`, shadow `0.3rem 0.3rem 0`), two equal buttons, each an icon (26) over its label (`700 1.8rem/1.1`): `Preferences` (`gear`, tilted −6°) and `History` (`clock.arrow.circlepath`, +6°). The one showing is drawn in red (`c-p2`), with a small red `chevron.up` (15) sitting on the box's bottom edge under it. `aria-pressed`. Badges: §8.6.
- **Switching** (`setNotesView`): the chevron slides across, 420 ms, `--glide`; the new view fades in from opacity 0 and `0.8rem` below, 300 ms, `--glide` (the slide is skipped under reduced motion). Tapping the view already showing does nothing.

**Preferences:** the eight rows (§8.2), then panels about putting the website on a Home Screen:

| Panel | Shown | Content |
|---|---|---|
| `On Android` (`c-p1`, `house.fill`) | not opened from a Home Screen, and not an iPhone/iPad | `Put Golf on your Home Screen in one tap: it opens like an app, and its notifications reach you there.` and a button `Add to Home Screen` (`plus.circle.fill` 22) |
| `On your Home Screen` (`c-fw`, `checkmark.circle.fill`) | opened from a Home Screen | `Golf is open from your Home Screen, so its notifications can reach you.` |
| `On iPhone` (`c-p3`, `house.fill`) | otherwise | `An iPhone only lets Golf send notifications once Golf is on your Home Screen. It takes a moment:` then three numbered steps, each a line over a screenshot (`web/assets/home-screen-1.png` … `-3.png`): `1. In Safari, tap the ••• button beside the address bar, then Share.` · `2. Tap Add to Home Screen. If you don't see it, tap View More first.` · `3. Leave Open as Web App on and tap Add. Then open Golf from your Home Screen and turn notifications on here.` |

The Android button (`addToHomeScreen`, `app.js:2170-2197`) brings up the browser's install prompt; its toasts: `Golf is already open from your Home Screen.` · `Golf is on your Home Screen.` · `Open your browser's menu and choose Install Golf or Add to Home Screen.`

**Not applicable natively:** all of these panels are about installing the web app. A native app omits them; the eight switches, their strings and History do port.

**History** — `readNotes()`, `notesHistoryHtml()`, `noteRowHtml()` (`app.js:2063-2104`; `style.css:8604-8660`):

- `GET /api/notifications` → `{items: [{id, at, kind, title, body, url, unread}], unread}`, newest first, 50 (the server keeps each player's newest 100) (`server.py:3004-3008`; `match_history.py:77-113`). `at` is unix seconds. It belongs to the account when signed in, else to this browser.
- **What is kept:** records, friend invites, challenges, and new splits and modes — with the titles and bodies of §8.1, **whether or not any push was sent**. "Your turn" and the queues' are not kept. Splits and modes go to everyone, but a player sees only those from after their History was first asked for.
- A box `History` (`c-fw`, §4.7 `.boxed`), one row per item with a thin rule between (`0.2rem`, `--c` at 45%): icon in its kind's color (24) · title (`700 1.7rem/1.25`) over body (`1.4rem`, opacity 0.8) · how long ago (`1.3rem`, `--fw`, top right): `just now`, `{n}m ago`, `{n}h ago`, `{n}d ago` (`agoShort`, `tabs.js:106-115`). An unread row has a `1rem` red dot (`--p2`) on its icon's corner. Rows come in one after another: `0.4s --spring`, 60 ms apart, the 7th on together.

| Kind | Icon | Color |
|---|---|---|
| `records` | `trophy.fill` | `c-p3` |
| `invites` | `person.fill.badge.plus` | `c-p1` |
| `challenges` | `flag.2.crossed.fill` (16) | `c-p4` |
| `drops` | `calendar` | `c-s5` |
| anything else | `bell.fill` | `c-fw` |

- Rows are **not tappable** (`url` is sent but not used).
- **Loading:** `Loading…` in the box (offline: `You're offline.`). A failed fetch leaves it so, silently.
- **Empty:** `Nothing yet. Records you win or lose, friends' invites and challenges, and new splits and modes show up here.`
- **With the main switch off**, a line above the box: `Notifications are off, so these weren't sent to your device. They're all kept here.`
- **Read:** showing History marks everything read — once the list is drawn and if any was unread, `POST /api/notifications/read` → `{unread: 0}`; the badges and the chip go, but the rows' dots stay until the page is next opened. If a new one arrives while History is open (told by a presence poll), the list is fetched, drawn and marked read again.

### 8.6 What is new, marked on the way to it (`app.js:1987-2070, 2105-2118`; `style.css:8532-8601, 8661-8671`)

Two things are marked: **settings added lately** that this player has not seen (`casualAlerts`, `dropAlerts`, `challengeAlerts` at 1.7.0), kept per device in `localStorage["golf-settings-seen"]` (a JSON list of keys); and **unread notifications** (`presence.notifications_unread`, kept by the server).

| Where | Shows |
|---|---|
| Settings gear (home's top bar) | a red dot, no number, if either |
| Settings → `Notifications` | the unread count; with none, a red dot if there are new settings |
| strip → `Preferences` | a red dot if there are new settings |
| strip → `History` | the unread count |
| Play tab | a chip while anything is unread: `1 new notification` / `{n} new notifications`, red (`c-p2`), `bell.fill` 20 before, `chevron.right` 12 after, drawn as the patch chip (§7.2) and `1.2rem` nearer to it than the column's gap when both show. Opens History |

Dot: `1.4rem` round, `--p2`, shadow `0.15rem 0.15rem 0`. aria-label `{n} unread notification(s)`, or `Something new` for a dot. They come and go as §5.3's badges do.

**The NEW pill:** opening Preferences marks its new settings seen (the dots go), and each of those rows wears a tilted orange `NEW` pill on its top-right corner (`c-s4`, white text, `1.2rem`, rotated 8°) for 5000 ms; it then shrinks to `0.4` and fades, 260 ms ease-in. It stays bright even on a dimmed row. It is shown once ever per device and setting.

---

## 9. Settings

### 9.1 Settings sheet — `settingsSheet()`, `settingsBodyHtml()` (`app.js:2281-2305, 2361-2369`)

Opened by the gear on the home screen (`data-settings`, `app.js:5077`) or a controller's Start on a page without one. Sheet color `c-fw`; `role="dialog"`, aria-label `Settings`. Sheet frame and Close button as §4.5 (Close carries controller tag `b`).

**Content in order:**

1. Head: title `Settings`; Close.
2. `Void game & end series early` (`c-p4`, `eject.fill`, `data-void-offer`) in a list of its own, only with a rated table's state in hand (`state.rated`) — C2 (`voidOfferButton`, `app.js:2606-2610`). From the home screen it never shows (opening home clears `state`).
3. Menu list (`.menu-list`: column, `gap 0.8rem`; each button `min-height 5.6rem`, `font-size 2rem`, content left-aligned, `padding 0.8rem 1.6rem`, `gap 1.2rem`, icon `tilted(…, 26)`; `style.css:5793-5804`):

| # | Shown when | Label | Color | Icon | Action |
|---|---|---|---|---|---|
| 1 | the player has a table and the table is not what is on screen (`session.room_id && page !== "room"`) | `Resume your table` | `c-p1` | `play.fill` | `data-nav="resume"` |
| 2 | always | `How to play` | `c-p1` | `list.bullet.clipboard.fill` | `data-nav="rules"` (D2) |
| 3 | always | `Match history` | `c-p3` | `clock.arrow.circlepath` | `data-nav="history"` (D2) |
| 4 | always | `Notifications`, with a count or dot on its corner (§8.6) | `c-p2` | `bell.fill` | `data-nav="notifications"` (§8) |
| 5 | always | `Patch notes` | `c-p4` | `newspaper.fill` | `data-nav="patches"` (D2) |
| 6 | always | `Privacy` | `c-fw` | `lock.fill` | a plain link to `privacy` (the server's static privacy page, `server.py:6102`; file `web/privacy.html`) — it leaves the app shell |

4. Section head `Preferences`, then the preference rows (§9.2).
5. Controller help (`padHelpHtml()`, only while a controller is connected — E; heading `Controller`).
6. Foot note (`.hint.dark.sheet-note`: `margin-top 2rem`, centered, balanced wrap): `This website has been programmed by Claude Fable 5.2. Front-end design was handmade in Figma↗ by Spencer.` — `Figma` is an underlined external link to `https://www.figma.com/design/OtrBljPuG5YggsJYThYGpq/Golf?node-id=114-91&t=EDkY7LXjEWflPbP6-0`, followed by the `arrow.up.right` text symbol (`app.js:2304`; `style.css:5600-5612`).
7. Debug servers only: label `Debug`, then `Preview the split recap` (`c-p3`, `trophy.fill`) and `Show the welcome screen` (`c-p1`, `figure.golf`) (§10).

Every navigation row closes the sheet (through `show()`). `Profile` was removed in 1.5.0: it is the You tab.

**The table menu** (C2) shows items 4–6 of this sheet under its own buttons, and none of the pages in item 3 (`settingsBodyHtml({ pages: false })`, `app.js:2749`). `howToPlayButton` gives it `How to play` — or, at a puzzle's table, `How to play the daily puzzle` / `How puzzles work` (`puzzlepiece.fill`, `data-puzzle-help`, F).

### 9.2 Preference rows — `prefRow`, `prefsHtml()`, `togglePref()` (`app.js:1886-1917, 2270-2280`; `ui.js:340-474`)

Row (`prefRow`): a full-width `c-fw` button, `role="switch"`, `aria-checked` = on, `data-pref="{key}"`; icon `tilted(symbol, 26)`; label left-aligned taking the width (`font-size 1.7rem`, wraps, `line-height 1.15`); at the right a value pill `.pref-value` — `min-width 5.6rem`, `padding 0.2rem 1rem`, `border-radius 99rem`, background `--c`, text `--paper`, `font 700 1.5rem/1.5`, centered; **opacity 0.45 when off, 1 when on** (`style.css:5798-5827`). A disabled row is dimmed like a disabled button.

| # | Label | Icon | Pref key | Default | Value shown | Shown when | Effect |
|---|---|---|---|---|---|---|---|
| 1 | `Theme` | `paintpalette.fill` | `theme` | `"golf"` | the theme's label (always lit) | always | not a switch: opens the Theme sheet (`data-theme-settings`) |
| 2 | `High contrast cards` | `suit.diamond.fill` | `contrastCards` | `false` | `On`/`Off` | always | four-color suits: orange diamonds, blue clubs (root class `contrast-cards`) |
| 3 | `Join Ranked on open` | `sparkles` | `autoQueue` | `false` | `On`/`Off` | always | §5.8 auto-join. Setting it also stores `autoQueueChosen: true`; a stored `autoQueue: true` without `autoQueueChosen` is ignored (`ui.js:411-414, 455, 469`) |
| 4 | `Auto-accept matches` | `checkmark.seal.fill` | `autoAccept` | `true` | `On`/`Off` | always | a match found in a queue is accepted for you while you are in the menus, without being shown (§5.8) |
| 5 | `Confirm moves` | `checkmark.circle.fill` | `confirm` | `true` | `On`/`Off` | always | moves wait for Confirm at the table; turning it **off** cancels any staged move (`cancelStaged()`, C2) |
| 6 | `Show tooltips` | `text.bubble.fill` | `hideTips` (stored inverted) | `false` → shows `On` | `On` when `hideTips` is false | always | off hides the table's move labels and drag notes — except during a bonus move — (root class `no-tips`, `style.css:5828-5833`) |
| 7 | `Show win chances` | `dice.fill` | `showOdds` | `true` | `On`/`Off` | always | spectating: each player's chance of winning under their points (C1) |
| 8 | `Reduce motion` | `tortoise.fill` | `reduceMotion` | `false` | `On`/`Off` | always | everything the system's own setting does in this game: stickers stop drifting, and pages, sheets, pills and cards change without sliding or springing (root class `reduce-motion`, `style.css:6476-6494`; `motion.js:5-11`). It cannot turn motion back on against the system's setting |
| 9 | `Haptics` | `hand.tap.fill` | `haptics` | `true` | `On`/`Off` | only where the device can tick (`hapticsAvailable`, `ui.js:590`) | root class `no-haptics`; `haptic()` does nothing when off |
| 10 | `Controller: trigger drag` | `gamecontroller.fill` | `padDrag` | `"hold"` | `Hold` / `Toggle` (always lit; `aria-checked` = toggle) | a controller is connected, or the device is not a bare touchscreen (`PAD.connected \|\| !touchDevice`) | flips between `"hold"` and `"toggle"` (E) |

The `Emotes` row was removed in 1.5.0: the editor is on the You tab (§9.4).

Other stored prefs with no row here (`ui.js:341-372`): the eight notification switches (§8); `patchSeen` (`""`, §7.1); `emoteFaces`, `emoteWords` (§3.1, §9.4); `autoQueueChosen`; `tutorial` (`0`, percent through the Tutorial: G); `puzzleIntroHidden` (`""`), `raceIntroHidden`, `draftIntroHidden` (`false`): intro sheets switched off (F, G); `deck` (`""`, Your Deck as JSON: H); `puzzleAddons` (`""`, F).

`togglePref(key)`: notification keys go to `toggleAlerts` (§8.3); `padDrag` flips between its two values; anything else flips a boolean. Then: the rows are redrawn in place inside the open sheet (no animation, the sheet does not move), the controller help is redrawn, and the table is redrawn if one is showing.

Persistence (`ui.js:443-473`; `app.js:4705-4730`): `setPref` writes the whole `prefs` object as JSON to `localStorage["golf-prefs"]`, applies it (root classes, theme attribute, browser chrome color), and — for every key except the eight notification keys — schedules a save to the account: 400 ms after the last change, `POST /api/account/preferences` `{preferences: <all prefs but the device-only eight>}` when signed in (failures are silent). At boot a signed-in account's saved preferences are adopted over the device's (only keys this version knows, non-object values); the Tutorial's progress is never lowered by it (the larger of the two is kept). An account with none saved yet is given the device's.

### 9.3 Theme sheet — `themeSheet()`, `themeListHtml()`, `themeTokens()`, `pickTheme()` (`app.js:2370-2417`; `ui.js:373-399, 430-442`; `style.css:4069-4147`)

Sheet `c-fw`, aria-label `Theme`, title `Theme`, Close. Body: a radio group (aria-label `Theme`), column, `gap 1rem`, one row per theme in this order:

| # | Key | Label | Browser-chrome color (`theme[2]`) | Availability |
|---|---|---|---|---|
| 1 | `golf` | `Original` | `#c4efab` | always (the default; no `data-theme` attribute) |
| 2 | `poker` | `Poker` | `#021b14` | flag `Let's go gambling!` |
| 3 | `night` | `Night Golf` | `#0f2018` | flag `Just one more game` |
| 4 | `pool` | `Pool` | `#a8ecea` | flag `Adult swim` |
| 5 | `focus` | `Focus` | `#000000` | flag `Black out!` |

Four of the five are **locked until their flag is earned** (`flagUnlocked("theme", key)`; `tabs.js:3159-3162`; a debug server gives everyone every flag). A saved theme that is locked here falls back to Original in look. What this device last heard it has earned is kept (`localStorage["golf-flags"]`), so an earned theme shows from the first page on.

**Each row is drawn in its own theme's colors**: the row element carries that theme's full set of color tokens inline — every `--*` custom property from the base `:root` rules, overridden by the ones in rules for `:root[data-theme="{key}"]` (including `:root:is(…)` groups that name the key), except `--u` — so everything inside resolves against that theme regardless of the theme in use (`themeTokens`, cached per key). If the stylesheet cannot be read the rows fall back to the theme in use.

Row (`role="radio"`, `aria-checked`, `data-theme-pick="{key}"`): two parts side by side, `gap 0.6rem`, pressed `scale(0.97)`:

1. **Six upright swatches**, `gap 0.4rem`, each a capsule `1.9rem` wide and at least `6.4rem` tall, `border 0.4rem solid`, fully rounded: (border · fill) `--p1 · --p1b`, `--p2 · --p2b`, `--p3 · --p3b`, `--p4 · --p4b`, `--ink · --paper`, `--fw · --bg`.
2. **The name**, on a pill taking the rest of the width: `padding 0.6rem 0.9rem 0.6rem 1.6rem`, `border 0.4rem solid --fw`, `border-radius 2.4rem`, background `--fw3`, text `--fw-text`, `font 700 2rem/1.2`; the chosen row's has a hard shadow `0.3rem 0.3rem 0 --shadow` and, at its end, `checkmark.circle.fill` size 30 (fill `--fw`, stroke `--paper`, no idle drift).

**A locked row:** the whole row at opacity 0.55 in grayscale; in place of the name, small (`700 1.3rem/1.25`), `Earn "{flag}"` — the theme is not named; `lock.fill` size 30 at the end (fill `--paper`, stroke `--ink`); aria-label `A locked theme: earn the flag {flag}`, `aria-disabled`. Tapping it does nothing, and it does not shrink.

`pickTheme(key)`: saves `theme`, which re-themes the whole app at once (root `data-theme`, browser chrome color); the list is redrawn (the checkmark moves); the table is redrawn if showing. The sheet stays open. The theme is also applied before first paint at launch from saved prefs (`index.html:18-24`; that step does not check the lock, the next one does).

### 9.4 Emotes editor — `emoteEditHtml()` and friends (`app.js:2418-2605`; `style.css:4148-4310, 8305-8381, 9126-9141`)

Since 1.5.0 the editor is part of the **You** tab's Profile view, under the name and account (`tabs.js:3047-3066`), not a sheet. `emotePick` (the emote chosen) starts `null` and is not cleared by leaving the tab.

**Layout** (`.emote-compact`, column, `gap 2rem`): two boxes and a note.

| Box | Label on its top edge | Frame | Rows inside (`gap 0.8rem`) |
|---|---|---|---|
| The bar | `Emote Bar` | `border 0.4rem solid --ink`, `border-radius 2rem`, background `--paper`, shadow `0.3rem 0.3rem 0 --shadow`, `padding 1.8rem 1.2rem 1.2rem` | your faces, then your sayings |
| Left off | `Unequipped Emotes` | the same, `0.4rem dashed --fw`, no fill, no shadow | faces not on the bar then locked faces; sayings not on the bar then locked sayings — each in canonical order (§2.7) |

- Labels: `left 1.6rem; top -1.3rem`, `700 1.5rem/1.4`, filled in the box's color with a `0.5rem` outline.
- Items `gap 0.6rem`, **wrapping** in every row. Faces `4.6rem` square, image at 88%; sayings are chips `height 3.6rem`, `padding 0 0.8rem`, `border 0.3rem solid color-mix(in srgb, --ink 25%, --paper)`, `border-radius 1.2rem`, background `--paper`, `700 1.4rem/1`.
- Row aria-labels: `Face emotes on your bar`, `Text emotes on your bar`, `Face emotes not on your bar`, `Text emotes not on your bar`.
- An empty bar row says `No faces on your bar` / `No sayings on your bar` (`1.35rem/1.3`, ink at 55%). An empty row of the left-off box is not drawn; with nothing at all left off or locked the box says `Every emote is on your bar.`
- Note under both (`1.35rem`): `Tap to add or swap, hold and drag to reorder.`
- **Locked emotes** (a flag not yet earned): a face is its own picture blurred beyond recognition (`blur(1.2rem)`) under a `lock.fill` sticker (20); a saying is a blank chip at least `7rem` wide with the lock (18). aria-label `A locked face: earn the {flag} flag` / `A locked saying: earn the {flag} flag`. They cannot be tapped or carried.

**Limits:** none per row. Each bar may hold anything from none to all of its kind. An emote cannot move between kinds.

**Item** (`data-emote-item="{kind}:{id}"`): aria-label on the bar `{label}` — or `{label}, chosen` when selected (with `aria-pressed`); off the bar `Add {label} to your bar`.

**Tap behavior** (`pickEmote`, `dropEmote`):

| Tap on… | With nothing selected | With another emote of the same kind selected | With itself selected |
|---|---|---|---|
| an emote left off the bar | it is added to the **end** of the bar and saved (any selection is cleared) | same | — |
| an emote on the bar | it becomes selected | the two **swap places**; saved; selection cleared | deselected |
| the selected emote's ✕ | — | — | it comes off the bar; saved |

Selected look: `scale(1.12) rotate(-5deg)`, outline `0.4rem solid --p1` offset `0.1rem`; a ✕ sticker appears on its top-right corner (`top -1.4rem; right -1.4rem`, `3.2rem` square with `0.5rem` extra hit area all round, `xmark.circle.fill` size 26, fill `--p2`, stroke `--paper`, enters with `pop 0.25s --spring`, pressed `scale(0.85)`), aria-label `Take {label} off your bar`. Selecting an emote in the other kind moves the selection there.

**Drag to reorder / add / remove:**

| Aspect | Value | Cite |
|---|---|---|
| Start, mouse | after the pointer has moved 5 px | `app.js:2587-2588` |
| Start, touch | hold for 220 ms; moving more than 8 px before that cancels (the page scrolls instead) | `app.js:2576, 2583-2585` |
| Lift | haptic `snap`; the emote scales `1.15`, rotates −5°, gets a drop shadow `0.3rem 0.5rem 0 --shadow`, sits above everything and stops taking touches; the page does not scroll while one is carried, and the tab pager does not turn (I) | `app.js:2521-2527, 2602`; `style.css:4218-4226` |
| Follow | it stays under the pointer at the point it was grabbed | `app.js:2594-2597` |
| Target row | anywhere in the left-off **box** means its own kind's row there; anywhere in the Emote Bar box, its kind's row on the bar; elsewhere, the row it is currently in | `app.js:2529-2538` |
| Position in the bar | before the first emote that the pointer comes ahead of, reading rows in order: pointer above that emote's top, or within its row and left of its horizontal middle; otherwise at the end | `app.js:2546-2552` |
| Position off the bar | its canonical place (while carried, one that belongs last sits after the locked ones, and moves ahead of them when let go) | `app.js:2542-2545` |
| Re-evaluation | on pointer moves, but after a placement that moved it, not again for 140 ms (so emotes still sliding are not measured mid-slide) | `app.js:2592-2593` |
| Others | slide out of the way (see below) | `app.js:2554` |
| Drop | if the bar's order now differs from the saved one, it is saved; then the editor is redrawn and the emote settles from where it was let go. A cancelled drag saves nothing and everything slides back | `app.js:2557-2570` |
| Picked up but not moved | treated as a tap | `app.js:2564` |
| After a drag | taps on emotes are ignored for 400 ms | `app.js:5088` |
| Suppressed | the long-press context menu and the browser's own image drag inside the editor; text selection and the iOS callout | `app.js:2603-2605`; `style.css:8305-8312` |

**Slide animation** (`slideEmotes`, `app.js:2458-2478`): whenever the editor changes, every emote (except the one being carried) animates from where it was — mid-slide included — to where it is now: `translate(dx, dy)` → `0 0`, 420 ms, `cubic-bezier(0.3, 0.75, 0.3, 1.12)`, raised above its neighbors while moving. Skipped under reduced motion.

**Persistence** (`saveEmoteBar`, `app.js:2486-2490`): `setPref("emoteFaces" | "emoteWords", ids.join(","))` — stored in `golf-prefs` and synced to the account like any other pref; the selection is cleared; the bar at the table follows at once.

---

## 10. Debug tools — debug servers only

Everything here exists only when the server was launched in debug mode (the root element has a `data-debug` attribute; `DEBUG`, `app.js:2614`; `server.py:6077-6082`). On iOS these belong in `#if DEBUG` and must not ship.

| Item | Behavior | Cite |
|---|---|---|
| Title prefix | every page title is prefixed `DEBUG · ` | `app.js:559-568` |
| Debug Table | last in Start a Game's list: `Debug Table`, sub line `You and seven bots` (`c-fw`, `ladybug.fill`, `data-debug-bots`): `abandonExisting()`, `saveName(name())`, `POST /api/debug/bot-table` `{}` → `enterRoom` (a table named `Debug: 8 bots`) | `tabs.js:2178`; `app.js:5338-5342`; `server.py:2891-2914` |
| Every flag earned | a debug server treats every player as having every flag, so every emote, theme and card design is unlocked | `server.py:4369-4371` |
| `Free MMR!` emote | §2.7 | `app.js:115` |
| Settings rows | `Preview the split recap` (`data-split-recap-demo`): the recap as if the split under way ended now (H); with nobody on the board, toast `Nobody has finished a Ranked series this split.` `Show the welcome screen` (`data-welcome-demo`, G) | `app.js:2367, 1855-1864, 5079-5080` |
| Table menu entries (`debugMenuHtml`) | at any table with a game, not to spectators: label `Debug`; then, at a Practice, local or debug table only: `End game: flip all cards` (`c-p2`, `flag.pattern.checkered`, `data-debug-end`), `God mode: flip any card` (`c-p1`, `sparkles`, `data-debug-tool="flip"`), `Change a card's suit and value` (`c-p4`, `pencil`, `"edit"`), `Burn a card` (`c-s4`, `flame.fill`, `"burn"`), `Lock or unlock a card` (`c-s6`, `lock.fill`, `"lock"`); and at every one `Demo flag notification` (`c-p4`, `flag.2.crossed.fill`, `data-flag-demo`: closes the menu and 600 ms later shows the Flag Complete! sheet for the next flag in the list, H) | `app.js:2623-2634, 5227-5231` |
| `debugEdit(body)` | `POST /api/debug/practice/{state.id}` with `{op: "end"}`, `{op: "flip", ref: [player, slot]}`, `{op: "set", ref, rank: 1…13, suit: "S"\|"H"\|"D"\|"C"}`, `{op: "burn", ref}` or `{op: "lock", ref}` (these two also take the top discard, `["discard", null]`; locking a locked card unlocks it); the response is the table snapshot. The server never records such a game's result. Errors: 409 `A locked card can't be burned.`, `There is no discard to lock.`, `There is no game in play.` | `app.js:2635-2637`; `server.py:287-293, 2916-2989` |
| `setDebugTool(tool)` | while a tool is on, a bar sits at the top center (`top: calc(0.8rem + safe-area-inset-top)`, `z-index 90`, the queue pill's look): bold tool name, small hint (below), and a `Done` sticker (`checkmark.circle.fill`, aria-label `Done`, `data-debug-done`). `home()` turns any tool off | `app.js:2638-2647`; `style.css:5477-5485` |
| Card presses while a tool is on | a press on a hand's card goes to the tool, not the game; the piles are left alone, but for the top discard with `burn` and `lock`. `edit` opens the picker; the others are sent at once, and stay on | `app.js:2681-2698` |
| `debugCardPicker(ref)` | modal panel `c-p4`, aria-label `Change a card`: corner ✕ (aria-label `Cancel`), heading `Change this card`, text `Now {label} of {suit name}. Pick a suit, then a value.` or `Face down. Pick a suit, then a value.`; four suit buttons S, H, D, C (`5.6rem` squares, aria-labels `spades`/`hearts`/`diamonds`/`clubs`, red for H and D, the chosen one outlined); thirteen rank stickers `A 2 … 10 J Q K` in five columns. Choosing a rank sends `set` with the chosen suit and closes; a tap outside closes | `app.js:2648-2680`; `style.css:5423-5476` |

`DEBUG_TOOLS` (`app.js:2616-2622`):

| Tool | Bar name | Bar hint |
|---|---|---|
| `flip` | `God mode` | `Tap a card to flip it` |
| `edit` | `Change a card` | `Tap a card to pick its suit and value` |
| `burn` | `Burn a card` | `Tap a card or the discard to burn it` |
| `lock` | `Lock a card` | `Tap a card or the discard to lock it (again to unlock)` |

---

## 11. Match setup

### 11.1 The draft (`app.js:2754-2773`) and `startSetup(mode)` (`app.js:2784-2799`)

One module-level `draft` object backs host setup, tournament setup and Pass & Play.

| Field | Module default | Reset by `startSetup`? | Notes |
|---|---|---|---|
| `mode` | `"host"` | set to the mode (`"host"` / `"tournament"`) | Pass & Play sets `"passplay"` |
| `step` | `0` | → `0` | |
| `style` | `"wins"` | → `"wins"` | `single` / `wins` / `points` / `continuous` |
| `length` | `3` | → `3`; **tournament → `1`** | |
| `lobbyName` | `"Friendly Golf"` | **no** — persists for the launch | |
| `gameType` | `"1v1"` | → `"1v1"` | `solo` / `1v1` / `many` |
| `scorePreview` | `"on"` | **no** | |
| `showOdds` | `"on"` | **no** | |
| `preset` | `"house"` | → `"house"` | `house` / `vanilla` / `random` / `custom` |
| `rules` | `{}` | → a copy of `matchOptions.house_rules` | |
| `first` | `"random"` | → `"random"` | |
| `rulesOpen` | `false` | → `false` | |
| `tournamentName` | `"Golf Tournament"` | **no** | |
| `format` | `"single"` | **no** | |
| `seeding` | `"random"` | **no** | |
| `fill` | `"byes"` | **no** | |
| `ranked` | `"off"` | **no** | |

**Entry:** `navigate("host")` / `navigate("tournament")` (`app.js:4997-5000`) from Play with Friends' `Host a Table` / `Host a Tournament` buttons; if a `#username` field is on screen its value is saved first; then `startSetup(mode)` → `setupPage()`.

### 11.2 `ENTRY_STYLE` and `entryButton(attribute, label)` (`app.js:2774-2783`)

The closing button of every setup screen wears its mode's color and icon:

| `draft.mode` | Color class | Icon | Flow |
|---|---|---|---|
| `tournament` | `c-p4` | `trophy.fill` | Host a Tournament |
| `passplay` | `c-s7 c-passplay` — the 8th seat’s dark green on every theme but Original (Pool included); the fairway's light green (`c-fw` colors) on Original (`style.css:566-572`) | `person.2.fill` | Pass & Play |
| `host` | `c-p1` | `figure.2` | Host a Table |
| `solo` | `c-p2` | `dumbbell.fill` | (defined; no screen in the current source sets `draft.mode = "solo"`) |

Button: `.btn.{color}.grow` (full width), icon `tilted(symbol, 33)`, label, controller tag `y`.

### 11.3 Step 1 — the match (`setupPage`, `draft.step === 0`, `app.js:2810-2847`)

Title `Host · Golf`. Page `.page` (tournament: `.page.scroll`). Header `subHeader(heading, "friends")`: Back → Play with Friends; arched page title (§4.6) `Host a Table` or `Host a Tournament`. First arrival slides in; every later redraw (a field changed, Back from step 2) is patched in place (§4.4).

Body `.stack.wide` (`gap 2.4rem`), in order:

| # | Field | Shown when | Control | Details |
|---|---|---|---|---|
| a | `Your Display Name` | `!profileChosen()` | text input `#username` | icon `character.cursor.ibeam`; at most 12 characters (§4.1); initial value `session.username`; autocomplete `nickname`; aria-label `Your display name`. On change: `saveName(value.trim() \|\| "Player")` and a presence poll (`app.js:5525-5528`) |
| b1 | `Tournament Name` | tournament | text input | `data-draft="tournamentName"`; `maxlength 48`; aria-label `Tournament name`; no icon |
| b2 | `Format` | tournament | picker | icon `trophy.fill`; aria-label `Tournament format`; options §11.4; a hint under it with the chosen format's description |
| c | `Table Name` + `Players` (one row) | host | text input (takes the width) + picker (hugs its content) | Table Name: `data-draft="lobbyName"`, `maxlength 48`, aria-label `Table name`. Players: `data-draft="gameType"`, aria-label `Game type`, options `solo` → `Solo`, `1v1` → `1v1`, `many` → `3–32` (en dash). With Solo chosen, a hint under the row: `Just you against Golfbot, with the match and rules you choose here.` |
| d | `Match Style` (+ `Length`) (one row) and a hint under it | always | picker(s) | Match Style: icon `pointer.arrow.rays`, `data-draft="style"`, aria-label `Match style`; hugs its content when Length is showing. Length (only for `wins` / `points`): `data-draft="length"`, aria-label `Match length`, takes the width. Options and hint below |
| e | `Seeding` + `Empty Places` (one row), a hint, then `Ranked` | tournament | pickers | §11.4 |
| f1 | `Score Preview` (info field, key `preview`) | host with Players ≠ Solo, or tournament | picker | icon `eye.fill`; `data-draft="scorePreview"`; aria-label `Score preview`; `on` → `Before Confirm`, `off` → `None`. Info text: on `Players see the score a swap or discard would leave them with before they confirm it.`; off `Scores change only once a move is confirmed.` |
| f2 | `Spectator Odds` (info field, key `odds`) | same as f1 | picker | icon `dice.fill`; `data-draft="showOdds"`; aria-label `Spectator odds`; `on` → `Shown`, `off` → `Hidden`. Info text: on `Spectators see each player's chance of winning.`; off `Spectators see no win chances.` |

Closing row (pinned to the foot on the non-scrolling host page): `entryButton` —

- a Ranked tournament **and** `profileChosen()` → `Create Tournament` (`data-setup-go`): step 2 is skipped entirely;
- otherwise → `Continue` (`data-setup-next`).

**Match Style options**

| Mode | Options (value → label), in order |
|---|---|
| host | `single` → `Single game`; `wins` → `Best of`; `points` → `Total pts`; `continuous` → `Play until you leave` |
| tournament | `wins` → `Best of`; `points` → `Total pts` |

**Length options** (shown only for `wins` / `points`)

| Mode | Values → labels | Default |
|---|---|---|
| host | `3` → `3 games`; `5` → `5 games`; `9` → `9 games` | `3` |
| tournament | `1` → `1 game`; `3` → `3 games`; `5` → `5 games`; `9` → `9 games` | `1` |

**Hint under Match Style — `styleHint()`** (`app.js:2800-2809`)

| Condition | Text |
|---|---|
| style `wins` or `points`, length 1 | `One game. The lowest score wins.` |
| style `wins` | `The first player to win {floor(length / 2) + 1} games, is the overall winner.` (3 → 2, 5 → 3, 9 → 5; the comma is in the source) |
| style `points` | `After {length} games, the player with the lowest sum of game scores is the overall winner.` |
| style `continuous` | `Play as many games as you like. The series is decided when everyone leaves.` |
| style `single` | `One game. The lowest score wins.` |

In a tournament the hint is prefixed and its first letter lower-cased: `Every match-up: one game. The lowest score wins.`, `Every match-up: the first player to win 2 games, is the overall winner.`, `Every match-up: after 3 games, the player with the lowest sum of game scores is the overall winner.` (`app.js:2836`).

**How changes apply** (`app.js:5504-5524`): any field with `data-draft` writes its value into the draft on the control's `change` event (`length` as a number). For `style`, `length`, `scorePreview`, `showOdds`, `gameType`, `format`, `seeding`, `fill`, `ranked` on step 1 the name field is saved (`saveName(name())`) and the page is redrawn in place — which is how Length appears/disappears, hints change, and Solo hides the two info fields. Text fields (`lobbyName`, `tournamentName`) only write the draft (on commit/blur, not per keystroke).

**Validation:** none on the client. Empty names fall back at submit (§11.6). `Continue` → `saveName(name())`, `draft.step = 1`, redraw (`app.js:5351-5355`).

### 11.4 Tournament fields (`tournament.js:9-13, 23-51`)

`Format` (`data-draft="format"`):

| Value | Label | Hint under the field |
|---|---|---|
| `single` | `Single elimination` | `Lose once and you're eliminated.` |
| `double` | `Double elimination` | `Lose twice and you're eliminated.` |
| `round_robin` | `Round robin` | `Everyone plays everyone once.` |

`Seeding` (`data-draft="seeding"`, aria-label `Seeding`): `random` → `Random`; `mmr` → `By MMR`.

`Empty Places` (`data-draft="fill"`, aria-label `Empty places`): `byes` → `Byes`; `ai` → `CPU opponents`. Hint under the row:

| Fill | Format | Hint |
|---|---|---|
| `ai` | round robin | `With an odd number of players, a CPU opponent joins so nobody sits out.` |
| `ai` | single / double | `Empty places in the bracket go to CPU opponents, who can advance and win.` |
| `byes` | round robin | `With an odd number of players, one player sits out each round.` |
| `byes` | single / double | `Empty places in the bracket are byes: whoever meets one goes straight through.` |

`Ranked` (info field key `ranked`; icon `sparkles`; `data-draft="ranked"`; aria-label `Ranked`): `off` → `Off`; `on` → `On`. Info text: on `Matches between players count toward MMR, and are played on House rules. Matches against a CPU never count.`; off `Matches don't affect anyone's MMR.`

### 11.5 Step 2 — avatar and rules (`draft.step === 1`, `app.js:2848-2855`)

Page `.page` (not scrolling: the closing row is pinned to the foot). Header `pageHead("data-setup-back", heading)`: Back returns to step 1 (`draft.step = 0`, redraw — `app.js:5356-5359`); same page title as step 1.

Body `.stack.wide`:

1. The avatar wheel (§11.7) — only if `!profileChosen()`.
2. Rules: for a Ranked tournament, just the hint `A Ranked tournament is played on House rules.`; otherwise the rules picker (§11.8).

Closing row: `entryButton("data-setup-go", …)` labelled `Create Tournament` (tournament) or `Let’s Play!` (host — a typographic apostrophe, tightened with `letter-spacing: -0.55em`, never wrapping).

After drawing, the wheel is centered on the chosen avatar without animation (`centerAvatar(false)`).

Edge: once a name and an avatar have both been stored (the name on `Continue`, the avatar the first time the wheel settles or an avatar is tapped), `profileChosen()` is true — the wheel stays until the page is next redrawn, and from then on neither the name field nor the wheel is shown in any pregame screen.

### 11.6 Submitting — `submitSetup()` (`app.js:3284-3322`; handler `app.js:5360-5368`)

The button is disabled while the request runs. `abandonExisting()` runs first (D2): if the player already has a table it is left, possibly after a leave prompt; backing out of the prompt cancels the submit.

Base request body (`requested`):

| Field | Value |
|---|---|
| `username` | `session.username` |
| `avatar` | `session.avatar` |
| `name` | `draft.lobbyName.trim()` or `Friendly Golf` |
| `best_of` | `continuous` → `null`; `single` → `1`; otherwise `draft.length` |
| `series_mode` | `"points"` when style is `points`, else `"wins"` |
| `game_type` | `draft.gameType` |
| `score_preview` | `draft.scorePreview !== "off"` |
| `show_odds` | `draft.showOdds !== "off"` |
| `house_rules` | `draft.preset === "house"`, or a Ranked tournament |
| `first` | `"random"` when `house_rules`, else `draft.first` |
| `rules` | `{ key: bool }` for **every** rule in the catalog |

| Mode | Request | Then |
|---|---|---|
| Host a Table, Players `1v1` or `3–32` | `POST /api/lobbies` with the base body → table snapshot (`server.py:4306-4326`) | `enterRoom(next)` → the waiting room (D2) |
| Host a Table, Players `Solo` | `POST /api/solo` with the base body + `game_type: "1v1"`, `practice: false` (`server.py:4767`) — a table of your own against Golfbot with the chosen match and rules, named `Solo table` whatever name was typed (`server.py:4792`); **not** the Play Solo streak run | `enterRoom(next)` → the table |
| Host a Tournament | `POST /api/tournaments` with the base body + `game_type: "1v1"` and `name: draft.tournamentName.trim() \|\| "Golf Tournament"`, `format`, `seeding`, `fill`, `ranked: draft.ranked === "on"` (the tournament name replaces the table name) (`server.py:5633-5655`) | `tournamentPage(view.id)` (D2) |

If the app was moved to another table meanwhile (`tableEpoch` changed) the result is dropped. Errors are toasted by the click handler. Server messages that can come back: 409 `Leave your current table before creating or joining another.`; 409 `Your Classic match is starting. Please wait a moment.`; 503 `The server has too many tables. Try again later.` (lobbies) / `The server has too many tables.` (solo); 409 `Leave your current tournament before hosting another.`; 503 `The server has too many tournaments. Try again later.` (30 at once); 422 `Please enter a name without control characters.`; any other 422 → `Check the form fields and try again.`

Server-side notes: `best_of` must be odd, 1–9, or `null` (tournament: never `null`); a `many` table or House rules always uses a random first player whatever `first` says; a table seats up to 32; hosting takes you out of any queue (`server.py:191-238, 4315-4317`).

### 11.7 Avatar wheel — `avatarPicker`, `paintWheel`, `stepWheel`, `layoutWheel`, `centerAvatar`, `pickAvatar` (`app.js:2856-3025`; `style.css:1533-1650`)

**Data:** the selectable avatars from `GET /api/avatars`, in server order (`avatars.py:25-41`): `tree` Tree `tree.fill` · `bird` Bird `bird.fill` · `dog` Dog `dog.fill` · `cup` Cup `cup.and.heat.waves.fill` · `fork` Fork `fork.knife` · `club` Golfer `figure.golf` (the default) · `cat` Cat `cat.fill` · `fish` Fish `fish.fill` · `hare` Hare `hare.fill` · `tortoise` Tortoise `tortoise.fill` · `ladybug` Ladybug `ladybug.fill`. (`golfbot` Golfbot `gamecontroller.fill` and `puzzlebot` PuzzleBot `puzzlepiece.fill` are not selectable.) The art is the SF Symbol drawn as a sticker at size 44; there are no image files.

**`avatarPicker(seat = 0, chosen = null)`:** `seat` picks the color the centered avatar wears (`c-s{seat % 8}`: seat 0 = player 1's blue, 1 = red, …). `chosen` overrides the selection (Pass & Play); without it the selection is `session.avatar`, and if that is not selectable the first avatar is saved as the device's avatar.

**Layout, top to bottom** (`.avatar-pick`: column, centered, `gap 0.4rem`, `padding 2.4rem 0`):

1. Pointer: `chevron.down` size 30, stroke width 4, fill `--fw3`, stroke `--fw`, no idle drift, bobbing `translateY(0 → 0.4rem)` over 1.4 s, ease-in-out, back and forth forever (off under reduced motion).
2. The strip (`role="radiogroup"`, aria-label `Avatar`): full page width plus the page's side padding (`width: calc(100% + 3.2rem); margin: 0 -1.6rem`); the stage inside is `7.2rem` tall with `1.6rem` above and `6.4rem` below for the arc (total `15.2rem`), clipped; both ends fade out — fully transparent at the edges, fully opaque between 24% and 76% of the width.
3. Caption `Select Your Avatar` (`font 700 2.4rem/1`, centered, pulled up `3.6rem` into the stage's bottom room).

Each avatar is a `7.2rem × 7.2rem` button (`role="radio"`, `aria-checked`, aria-label = the avatar's name, `data-avatar="{id}"`), all stacked at the stage's horizontal center, `1.6rem` from its top, and moved by a transform. Default colors: fill `--fw3`, stroke `--fw`. Under each sticker is a flat black copy at opacity 0.25 that serves as its shadow.

**Geometry** (`paintWheel`). Let `pitch = 8.8rem` (the distance between snap stops, in px), `position` = the drawn scroll offset in px, and for avatar `i`: `away = i − position / pitch`, `steps = |away|`, `turn = 5.2` (wheel radius in avatar spacings).

| Property | Formula |
|---|---|
| angle | `clamp(away / 5.2, −1.2, 1.2)` rad |
| x offset | `pitch × 5.2 × sin(angle)` |
| y offset (downward) | `pitch × 5.2 × (1 − cos(angle))` |
| rotation | `angle` (the avatar leans along the rim) |
| scale | `(1 + max(0, 1 − steps) × 0.35) × (1 − min(0.35, steps × 0.08))` — 1.35 at the center, 0.92 one step away, 0.84 two away, floor 0.65 |
| opacity | `0` if `steps > 6.24`; else `clamp(1 − (steps − 1.7) × 0.45, 0.25, 1)` — full within 1.7 steps, fading to 0.25 |
| blur | `max(0, steps − 1.2) × 1.4` px (applied when above 0.05 px) |
| stacking | `50 − round(steps × 10)` (nearer the center is on top) |
| shadow offset | `(0.3 × (cos a + sin a), 0.3 × (cos a − sin a))` rem — counter-rotated so the shadow always falls down-right on screen |
| "near" | the avatar with `i === round(position / pitch)` wears the seat color (fill `--c2`, stroke `--c`); the color cross-fades over 0.18 s as the wheel turns, well before it comes to rest |

**Scrolling physics:**

- The strip is a native horizontal scroller with **mandatory snap**, one stop per avatar, `pitch` apart; stop `i` is at offset `i × pitch`. Overscroll is contained. Native momentum and snapping apply.
- The drawn wheel eases toward the real scroll offset each frame (`stepWheel`): `shown += (target − shown) × (1 − e^(−dt / 28))` with `dt` clamped to 4–50 ms; it locks on when within 0.25 px. Under reduced motion the wheel is drawn at the scroll offset directly.
- **Haptic:** a `snap` tick each time `round(shown / pitch)` changes (each avatar passing under the pointer), not on the first paint.
- **Selection by scrolling:** 90 ms after the last scroll event, the avatar at `clamp(round(scrollLeft / pitch), 0, n − 1)` becomes the selection if it is not already (`pickAvatar(id, false)` — no extra scrolling).
- **Tap an avatar:** it is selected and the wheel scrolls smoothly to it.
- **Mouse wheel / trackpad vertical scroll over the strip:** one avatar per step — deltas accumulate (line-mode deltas ×40) and each time the total passes ±40 the wheel moves one avatar in that direction (down = right) with a smooth scroll; a pause of more than 250 ms starts a fresh gesture. Sideways scrolling is native.
- **Keyboard focus** on an avatar selects it and turns the wheel to it.
- On first draw and on window resize the wheel is centered on the selection instantly.
- Controller: LB/RB change the avatar (E).

**`pickAvatar(id, scroll = true)`** (`app.js:2962-2972`): on a Pass & Play player screen the pick goes to that player only; everywhere else it is saved as the device's avatar (`saveAvatar`). On the You tab (I) it also saves the profile: for a guest with a presence poll, signed in with `POST /api/name` (`app.js:5457-5488`, D2). All avatars' checked state is updated; with `scroll` the wheel centers on it smoothly.

### 11.8 Rules picker — `rulesPicker`, `toggleRulesPicker`, `refreshRulesPicker`, `applyPreset` (`app.js:3026-3095`; `style.css:1662-1807`)

A box (`.rules-box`: `border 0.4rem solid --fw`, `border-radius 2.4rem`, background `--fw3`) with the label `Rules in Play` on its top border (as a field's label), holding a header and an expanding body; under the box, a collapsed-state summary. Exactly one of body / summary is open.

**Header** (`data-rules-toggle`, `aria-expanded`): `min-height 6.4rem`, `padding 0.8rem 1.2rem`, `font 700 2.4rem/1`, color `--fw-text`. Left: `checklist` icon (24) + `{n} rule in play` / `{n} rules in play` (`n` = rules on). Right: `chevron.right` glyph (20), `margin-right 1.3rem`, which turns 90° (and steps `0.3rem` left) when open, `0.3s --spring`.

**Collapsed (default):** under the box, `padding 1rem 0 0.6rem`, `gap 1rem`:

1. Three preset chips sharing the row equally (`gap 0.6rem`; each `min-height 6.4rem`, `padding 1.2rem 0.4rem`, `font-size 1.5rem`, `border 0.4rem`, `border-radius 2.4rem`, icon `tilted(…, 24)` + label, `gap 0.5rem`; pressed `scale(0.94)`): `Random` (`dice.fill`), `House` (`house.fill`), `Vanilla` (`checkmark.seal.text.page.fill`) — `data-preset`, `aria-pressed` on the current preset, which is drawn in blue (`--p1` / `--p1b` / `--p1t`).
2. A hint with the one-line summary: `rulesSummary(draft.rules)` — House rules read `J-J/Q-Q, Angels, K-Q Colors, V10, Ripped 5, V2, Poison, Suited rows, All in`; no rules, `Base scoring only`.

**Expanded:** inside the box (`.rules-body`: column, `gap 2.4rem`, `padding 1.4rem 1.2rem 1.6rem`):

1. The three presets as large stickers, spread evenly (`justify-content: space-around`): each a column, `gap 1.4rem`, text color `--fw-text`, icon size **52** — tilted +6° for House, −6° for the others — over its label: `Random`, `House Rules`, `Vanilla`. The current preset's icon is blue (fill `--p1b`, stroke `--p1`); the others are fairway green.
2. Rule groups, each a heading (`h4`, `1.6rem`) over its rows (`gap 1.2rem`), in catalog order within a group; an empty group is omitted:
   - `In-Play` — every rule that is on;
   - `Popular` — rules that are off and in `POPULAR_RULES`;
   - `Others` — rules that are off and not popular.
3. `Who goes first` — a compact picker (`data-draft="first"`, aria-label `Who goes first?`). Options from `starter` (§2.3) in order; **in a tournament `host` and `guest` are left out**; **against Golfbot** (`draft.mode === "solo"` or Players = Solo) `host` reads `You first` and `guest` reads `Golfbot first`.
4. When locked, a hint (`.hint.dark`): `Turn order is shuffled each game at big tables.` (Players `3–32` / more than two Pass & Play players) or `House rules always pick a random first player.` (House preset).

**Rule row** (`role="checkbox"`, `aria-checked`, `data-draft-rule="{key}"`, hover tooltip = the rule's `description` followed by a sentence for each of its variants, `ruleHoverText`, `app.js:4644-4648`): `gap 1rem`, `font-size 1.6rem`. On: `checkmark.circle.fill` (24, stroke 2.5) in blue (fill `--p1b`, stroke `--p1`), text `--fw-text`. Off: `circle.fill` in fairway green lying flat (no drop shadow), text `--fw`. The rule's full name, followed by a `NEW` tag for rules in `NEW_RULES` — the nine of 1.7.0 — (white on `--p2`, `font-size 0.8rem`, `padding 0.3rem`, `border-radius 0.4rem`). Icons do not idle-drift.

**"Who goes first" lock:** locked (disabled, dimmed `saturate(0.5) opacity(0.7)`, showing `Random each game`) when `draft.gameType === "many"` **or** the preset is `house`. Otherwise it shows and edits `draft.first`.

**Presets — exact semantics (`applyPreset`):**

| Preset | Rules become | Sent as |
|---|---|---|
| `house` | a copy of `matchOptions.house_rules` (nine rules on, §2.6) | `house_rules: true`, `first: "random"` (the server then uses its own House set and version) |
| `vanilla` | only `royal_pairs` on; everything else off | `house_rules: false`, the rules map, `draft.first` |
| `random` | each of the 22 catalog rules independently on with probability **0.45**; if that leaves none on, one rule chosen uniformly at random is turned on. Tapping Random again re-rolls | `house_rules: false`, the rules map, `draft.first` |
| `custom` | (not a button) set whenever a single rule is toggled: that rule flips, and no preset is highlighted any more | `house_rules: false` |

Toggling a rule **always** leaves House rules — even toggling back to the exact House set stays `custom`; only tapping House returns to it. Leaving House also unlocks "Who goes first" (unless it is a big table).

After a preset or a rule toggle the picker's contents are replaced at once (`refreshRulesPicker`) with no animation; rows move between `In-Play` / `Popular` / `Others` immediately; the open/closed state is kept.

**Expand / collapse animation** (`toggleRulesPicker`; `style.css:1707-1723, 1751-1760`): the two parts swap by animating their height (a grid row `0fr ↔ 1fr`) over `0.45s cubic-bezier(0.3, 1, 0.3, 1)` with opacity over `0.3s`; the hidden part is inert. On opening, every row inside the box — the three preset stickers first, then the rule rows, in document order with index `i` — cascades in: `row-in 0.4s --spring` from opacity 0, `translateX(-1.2rem) scale(0.9)`, delayed `i × 22ms + 80ms`; the cascade is armed for 900 ms.

Because the body only pushes what is below it, and the page's closing button is pinned to the foot, opening the list on step 2 of host setup grows the page downward.

---

## 12. Play Solo — `playSolo()` (`app.js:3096-3112`)

`Play Solo` (Start a Game's list, I) has no setup screen: it goes straight to a table against Golfbot.

- Request: `POST /api/solo` with `{ "practice": true, "best_of": null, "username": session.username, "avatar": session.avatar, "house_rules": true }`. (If a `#username` field happened to be on screen its value would be saved first; the home screen has none.)
- Server (`server.py:4767-4808, 4893-4936`): a signed-in player with a saved Practice game **resumes it** (the avatar just sent applies to it, and the account's display name as it is now); otherwise a new open-ended House-rules run is created (`Solo table`, random first player, `practice: true`). If the saved game was made on an older patch it is reset and the snapshot carries `resume_notice` = `Your saved game was reset for this update. Your solo streak is preserved.`, which `enterRoom` toasts (`app.js:3603`).
- On success: `enterRoom(next)` (D2) unless the app was moved to another table meanwhile.
- There is no loading state — the home screen stays as it is until the table arrives.
- **With no connection** the run kept on this device is picked up, or a new one dealt there (J). Offline errors are toasted: `Offline play isn't set up on this device yet. Open Golf with a connection first.`
- `abandonExisting()` is **not** called here. If the player is seated at another live table the server answers 409 `Leave your current table before creating or joining another.` (toasted); Start a Game offers `Resume your table` in that situation. Other errors: 503 `The server has too many tables.`

---

## 13. Spectate

Any game in play can be watched, with no moves. Puzzles are never listed or followed, nor is a Tutorial while it is played (`server.py:5123-5129, 5177-5184`). Two exceptions: a friend's Daily Puzzle or other puzzle can be watched from their row in Friends while they play it (`server.py:3876-3880`, H), and a Tutorial that has just finished is listed like any finished table for its last 60 s (I §13, quirk 13; A27.2, quirk 6). A spectator can send emotes. When the table closes, the spectator follows its players to the next game they start (`app.js:3113-3119`).

State: `watching` (the table id being watched, or `null`), `watchSeat` (whose seat the table is seen from; 0 = first seat), `followTimer`.

### 13.1 The list

Removed in 1.5.0 (`7d97e0a`): the `Active Games` page (`spectatePage`) with its `Refresh`, its rows of scores and its streak flame. Games to watch are the **Watch tab's** cards (I), and tournaments in play its tournament cards. `/spectate` and `/watch` both open that tab (`app.js:5668`), as does `data-nav="spectate"` (`:4989`).

Entry points to watching, all `data-watch="{room id}"`: a Watch card (`tabs.js:2324`), a friend who is playing (`tabs.js:2007`, H), a live match on a tournament's page (`tournament.js:225, 451`, D2).

`GET /api/spectate` (`server.py:5131-5156`) — every table in play, between the games of a series, or just finished (for 60 s, with its winner); friends' games first, then the most recent move first. Each is the public table plus `round`, `turns`, `scores` (the scores showing, or `null` between games), `finished`, `champion`, `ended_at`, `watchers`, `streak` (`{current, draws}` for a game against Golfbot), `started_at`, `active_at`, `moved_at`, `wins`, `points`, `mmr` (per seat), `friends` (per seat: is this one of mine), `mine`.

### 13.2 Entering — `watchGame(id)`, `enterWatch(next)` (`app.js:3120-3134`)

- `POST /api/spectate/{id}` with `{}` → the table snapshot as a spectator (`spectator: true`). Errors toasted: 409 `You're playing at this table.`; 409 `That game has ended.`; 404 `That lobby is no longer available.` (`server.py:5212-5222, 2340-2344`).
- `enterWatch`: the seat resets to 0 when it is a different table than last watched; `page = "room"`; the URL becomes `/spectate`; the snapshot is applied and the table's WebSocket is opened (`connectRoom`, D2). On open the socket sends `visible`/`hidden` and then `seat:{watchSeat}` (`app.js:3527-3530`).
- For a spectator every snapshot's `viewer` is overridden locally with `min(watchSeat, players − 1)`; `session.room_id` is **not** set (`app.js:3586-3591`), so a spectator has no "Resume your table".

### 13.3 Seat cycle — `watchNextSeat()` (`app.js:2699-2711`)

The table's cycle button (C2, `board.js:4577-4580`) turns the whole table for a spectator: `watchSeat = (viewer + 1) % players`; the next player's hand comes to the bottom and the one that was there goes up top (`board.viewedOpponent = previous`); `seat:{watchSeat}` is sent on the socket if it is open; the table is redrawn.

### 13.4 Following and leaving — `followWatched()`, `stopWatching()` (`app.js:3135-3162`)

- **When:** a snapshot arrives with `status === "closed"` (`app.js:3590`), or the socket drops (retry after 1800 ms, `app.js:3543-3546`).
- `POST /api/spectate-follow` with `{}`:
  - the same table, still open → the snapshot is applied; the socket is reconnected if it is not open;
  - the same table, closed → look again in 4000 ms;
  - a different table (the watched players sat down again somewhere) → toast `Following {names} to their next game` — the names joined with ` & `, leaving out Golfbot (seat 1 of a solo table) — then `enterWatch(next)`;
  - error (404 `The players haven't started another game yet.`) → silently look again in 4000 ms.
- All of it stops as soon as `watching` changes.
- `stopWatching()`: cancels the timer; if watching: clears `watching`, closes the socket, clears `state`, and fires `POST /api/spectate-stop` `{}` (errors ignored). Called by `home()`, opening a tournament page, being taken to a tournament match, and starting a rule puzzle while watching (`tabs.js:1780`).
- **Leaving the table:** the table menu's `Stop watching` (`data-leave` while `state.spectator`, `app.js:5390`) → `home("watch")`: the Watch tab.

---

## 14. Pass & Play

Everyone takes turns on this one device: the table always shows whoever is up, with a hand-off card between turns. Nothing is saved or rated (`app.js:3163-3165`).

State: `passPlayers` (one `{name, avatar}` per player; `null` until first opened, then kept for the rest of the launch), `passStep` (0 = count and rules; 1…n = each player's screen), `passTimer`, `passShown` (`{table, seat}` whose hand is at the bottom now), `passPending` (the seat the device is about to be handed to).

### 14.1 Setup — `passPlayPage(step)` (`app.js:3163-3214`)

On every call: `page = "passplay"`; title `Pass & Play · Golf`; any sheet closed. First time only: `passPlayers = [{name: session.username || "Player 1", avatar: session.avatar}, {name: "Player 2", avatar: null}]` and the shared draft gets `mode: "passplay"`, `preset: "house"`, `rules: house`, `first: "random"`, `rulesOpen: false`. Always: `draft.mode = "passplay"`, `draft.gameType = "many"` with more than two players else `"1v1"`; the step is clamped to `0…n`. No URL is set. Like Spectate, the page is patched in place rather than slid in (§18).

**Step 0** — `.page.scroll`; header `subHeader("Pass & Play", "friends")` (Back → Play with Friends — or Home while offline, where Play with Friends cannot be reached; arched title `Pass & Play`). Body `.stack.wide`:

1. `Players` picker — icon `person.2.fill`, `data-pass-count`, aria-label `Number of players`; options `2`…`8` labelled `2 players` … `8 players`. Changing it resizes the list — existing players keep their name and avatar, new ones are `{name: "Player {k}", avatar: null}` — and redraws step 0 (`app.js:5510-5514`).
2. The rules picker (§11.8). With three or more players "Who goes first" is locked with `Turn order is shuffled each game at big tables.`
3. `Choose players` — `entryButton("data-pass-next", …)` in the Pass & Play color with `person.2.fill`.
4. Hint (`.hint.dark`): `Take turns on this device: the table shows whoever is up. These games aren't saved and don't count toward stats, streaks or MMR.`

**Steps 1…n** (player `p = step − 1`) — `.page`; header `pageHead("data-pass-back")` with **no title row** (Back → the previous step; from player 1 back to step 0). Body `.stack.wide`:

1. Heading `Player {p + 1} of {n}`, an arched title (§4.6) **in the seat's colors** (letters filled `--c2`, outlined `--c`: `.tab-title.seat`, `style.css:9087-9090`).
2. The avatar wheel for that seat: `avatarPicker(p, player.avatar)` — the centered avatar wears seat `p`'s color. A player with no avatar yet starts on the first selectable avatar nobody else at the table has.
3. `Display Name` field in the seat's color (`c-s{p % 8}`), icon `character.cursor.ibeam`: at most 12 characters (§4.1), value = the player's name, autocomplete off, aria-label `Player {p + 1} display name`. Every keystroke writes the player's name (`app.js:5500-5503`).

Closing row (pinned to the foot): `Next player` (`data-pass-next`) — or `Start` (`data-pass-start`) on the last player.

A pick on the wheel here sets that player's avatar only; the device's own avatar is not changed (`app.js:2963-2965`).

Limits: 2–8 players (the picker's options; the server enforces 2–8 names, `server.py:215-221`).

### 14.2 Starting — `startPassPlay()` (`app.js:3215-3228`)

1. `abandonExisting()` (may prompt; backing out cancels).
2. `POST /api/pass-play` with:

| Field | Value |
|---|---|
| `names` | each player's trimmed name, or `Player {k}` if empty |
| `avatars` | each player's avatar id (never `null` in practice: every player's screen has been drawn, and so given an avatar, before Start can be reached) |
| `house_rules` | `draft.preset === "house"` |
| `first` | `"random"` when House rules, else `draft.first` |
| `rules` | `{ key: bool }` for every catalog rule |

3. → table snapshot (`local: true`, name `Pass & play`, open-ended) → `enterRoom(next)`.

With no connection the same request is dealt on the device instead (J), with the toast `Setting up the table on this device…` the first time.

The Start button is not disabled while the request runs. Errors are toasted (409 leave-your-table, 503 `The server has too many tables.`, 422 `Choose one of the available avatars.`). Server (`server.py:2857-2889`): a table of three or more always shuffles its turn order; an avatars list shorter than the names is filled with avatars nobody has; any queue entry is cancelled.

### 14.3 The hand-off between turns — `holdForPass`, `passScreen`, `showPassCard` (`app.js:3229-3283`; `style.css:5133-5154, 5393-5422`)

At a local table the server's snapshot always has `viewer` = the seat that is up (`server.py:1529`). `holdForPass(next)` runs on every snapshot of a local table, before it is drawn:

| Situation | What happens |
|---|---|
| The table is not `playing`, or has no game | hand-off state is reset; any pending cover is removed |
| The seat that is up is the one already showing | nothing |
| First deal at this table (nothing shown yet) | the table shows the first player's hand at once, and their card comes up after the beat |
| The turn moved to another seat | the snapshot's `viewer` is put back to the seat that was showing, so **the table keeps showing the player who just moved** and their move is seen landing; then the hand-off is scheduled (once per pending seat) |

`passScreen(seat)` — the beat: any card or cover is removed; an **invisible full-screen cover** goes up (`position: fixed; inset: 0; z-index 120`) so nobody plays the next turn early; after **750 ms** the cover is removed and — if this is still the same local table and it is still `playing` — the table turns to `seat` (redrawn from that seat) and the card is shown, both together.

`showPassCard(seat)` — the card:

- A scrim over the table (`--scrim` + `blur(3px)`, fade-in 0.2 s, `z-index 120`, content centered, `padding 1.6rem`).
- A panel in the seat's color (`c-s{seat % 8}`): `width 100%`, `max-width 37rem`, panel frame (§4.7), shadow `0.4rem 0.4rem 0 --shadow`, enters with `pop 0.4s --spring`; contents centered in a column, `gap 0.8rem`; `role="dialog"`, aria-label `Pass to {name}`:
  1. the player's avatar as a sticker, size 64 (fill `--c`, outline `--paper`);
  2. heading `Pass to {name}` (`2.6rem`);
  3. text: `Flip two of your cards to start.` while the game is in its opening (`phase === "setup"`), otherwise `It's your turn.`;
  4. a full-width button in the seat's color: `I'm {name}` (`data-pass-ready`, controller tag `y`).
- **Only the button dismisses it** (it removes the card; `app.js:5395`). Tapping the scrim does nothing (the scrim carries `data-pass-ready` too, but the click handler only acts on buttons).
- Arriving at any other table while a hand-off is pending or its card is up takes the card away and forgets the hand-off (`app.js:3578-3585`).

---

## 15. Action attributes emitted in this range → what they do

All taps go through one document-level click handler (`app.js:5002-5444`): it acts only on a `<button>` or `a[data-nav]`, ignores disabled buttons, offers the tap first to the tournament page (`tournamentClick`, D2) and the home screen (`homeClick`, `tabs.js:1311`, I), and **toasts the message of any error thrown** by the action. (Before that, `ui.js:492-554` discards a click unless the press began and ended on the same control without travelling more than 12 px. A control redrawn under the finger meanwhile counts as the same one if its replacement does the same thing — same tag, same `data-*` — so a tap is not lost to a table update.)

| Attribute | Emitted by | Handler | Behavior |
|---|---|---|---|
| `data-nav="home"` | logo, Back | `navigate` `:4976` | `home()` |
| `data-nav="resume"` | Start a Game, Settings, Back on side pages | `:4991-4995` | sheet closed, `page = "room"`, `resume()` (D2) |
| `data-nav="flags" \| "you" \| "play" \| "watch" \| "aces"` | home (I) | `:4982` | that home tab |
| `data-nav="leaderboard"`, `"stats"`, `"account"`, `"spectate"` | old names, kept | `:4980-4989` | the Aces, You, You, Watch tab |
| `data-nav="friends" \| "rules" \| "history" \| "patches" \| "cards"` | Start a Game, Settings, chip | `:4977-4988` | D2 pages |
| `data-nav="notifications"` | Settings | `:4984` | §8.5 |
| `data-nav="solo"` | Start a Game | `:4996` | §12 |
| `data-nav="host" \| "tournament"` | Play with Friends (D2) | `:4997-5000` | save `#username` if present; `startSetup(mode)` |
| `data-nav="passplay"` | Play with Friends (D2); Start a Game while offline | `:4990` | `passPlayPage(0)` |
| any `data-nav` | — | `:4975` | also clears `leaveAfterSignIn` (D2) |
| `data-settings` | home's gear | `:5077` | `settingsSheet()` |
| `data-sheet-close` | every sheet's Close | `:5072` | `closeSheet()` |
| `data-pref="{key}"` | pref rows | `:5076` | `togglePref(key)` |
| `data-theme-settings` | Theme row | `:5084` | `themeSheet()` |
| `data-theme-pick="{key}"` | theme rows | `:5086` | `pickTheme(key)` |
| `data-notes-view="prefs" \| "history"` | Notifications' strip | `:5032` | `setNotesView(view)` (§8.5) |
| `data-notes-open` | the unread chip | `:5033` | `notificationsPage("history")` |
| `data-home-screen` | Notifications' Android panel | `:5085` | `addToHomeScreen()` (web only) |
| `data-emote-pick="{kind}:{id}"`, `data-emote-drop="{kind}:{id}"` | Emotes editor | `:5087-5090` | `pickEmote` / `dropEmote`; ignored within 400 ms of a drag ending |
| `data-emote-item` | Emotes editor | pointer listeners `:2571-2605` | drag (§9.4) |
| `data-info="{key}"` | info stickers | `:5042-5049` | fold / unfold `#info-{key}` |
| `data-queue-toggle="ranked" \| "quick" \| "draft"` | Start a Game | `:5166-5185` | §5.8 |
| `data-quick-requeue` | results, the opponent gone (C1) | `:5186-5199` | §5.8 |
| `data-queue-leave`, `data-queue-reply="accept" \| "decline"` | queue pill | `:5206-5220` | §5.8 |
| `data-race-leave` | queue pill, Puzzle Rush | `tabs.js:1380` | `leaveRace()` (F) |
| `data-queue-peek`, `data-queue-view` | table's queue button (C1) | `:5204-5205` | `peekQueuePill()` / re-render the pill |
| `data-queue-hide` | nothing (vestigial) | `:5200-5203` | — |
| `data-invite-open` | waiting room, tournament lobby (D2) | `:5296-5303` | §5.11 |
| `data-invite-player="{id}"` | Invite dialog | `:5251-5260` | §5.11 |
| `data-invite-friend="{unique_name}"` | Invite dialog | `:5304-5315` | §5.11 |
| `data-invite-reply`, `data-invitation="{id}"` | invitation pill | `:5251-5295` | §5.10 |
| `data-challenge…` | challenge sheet and pill | `:5232-5250` | H |
| `data-social-close` | Invite dialog ✕ | `:5221` | `closeSocial()` |
| `data-patch-close` | patch popup | `:5222` | `closePatchPopup()` |
| `data-toast-close` | toast ✕ | own listener `:454-456` | `dismissToast()` |
| `data-lobby-rules` | rules chip (D2) | `:5073` | `openLobbyRules()` (§2.9) |
| `data-avatar="{id}"` | avatar wheel | `:5343` | `pickAvatar(id)` |
| `data-preset="{key}"` | rules picker | `:5344` | `applyPreset(key)` |
| `data-draft-rule="{key}"` | rules picker | `:5345-5349` | flip the rule; `preset = "custom"`; refresh |
| `data-rules-toggle` | rules picker header | `:5350` | `toggleRulesPicker()` |
| `data-draft="{field}"` | setup fields | `change` listener `:5515-5524` | §11.3 |
| `data-setup-next` / `data-setup-back` / `data-setup-go` | setup | `:5351-5368` | §11.3, §11.5, §11.6 |
| `data-watch="{id}"` | Watch cards, friends, tournament matches | `:5391` | `watchGame(id)` |
| `data-leave` (spectating) | table menu (C2) | `:5390` | `home("watch")` |
| `data-pass-count` | Pass & Play step 0 | `change` listener `:5510-5514` | §14.1 |
| `data-pass-name="{p}"` | player screens | `input` listener `:5500-5503` | §14.1 |
| `data-pass-next` / `data-pass-back` / `data-pass-start` | Pass & Play | `:5392-5394` | step ± 1 / `startPassPlay()` |
| `data-pass-ready` | hand-off card | `:5395` | remove the card |
| `data-emotes`, `data-emote="{id}"`, `data-emote-mute` | table (C1), results, waiting room | `:5137-5165` | open/close the bar; §3.3; §3.5 |
| `data-lobby-emotes` | waiting room, tournament lobby | `:5141-5144` | open/close the lobby's menu (§3.6) |
| `data-summary-emotes` | results (C1) | `:5119-5124` | open/close the drawer (§3.2) |
| `data-void-offer` | Settings / table menu | `:5062-5071` | C2 |
| `data-debug-bots`, `data-debug-end`, `data-debug-tool`, `data-debug-done`, `data-flag-demo`, `data-split-recap-demo`, `data-welcome-demo` | debug | `:5328-5342, 5227-5231, 5079-5080` | §10 |
| `data-max-chars="12"` | every display-name field | `input` listener `ui.js:806-812` | cuts past the 12th character (§4.1) |
| `#username` (change) | setup step 1, join page (D2) | `:5525-5528` | `saveName(value.trim() \|\| "Player")`; presence poll |
| any native picker (change) | every `selectField` | `:5507-5509` | the visible value text follows the selection |

Removed since 1.4.0: `data-signin-tip`, `data-emote-settings`.

Keyboard: Escape closes an open sheet (`app.js:5531`).

---

## 16. Toast catalogue (this range)

| Text | When | Cite |
|---|---|---|
| `{error.message}` | any failed action from a tap (the server's `detail`, or one of the four strings below) | `app.js:5441-5443` |
| `Check the form fields and try again.` | an error whose `detail` is not a string (validation) | `app.js:534` |
| `The server could not complete the request.` | an error response that is not JSON | `app.js:528` |
| `You're offline.` / `Can't reach Golf. Check your connection.` | the request never reached the site (§4.3) | `offline.js:36` |
| `Setting up the table on this device…` | the first table dealt on the device (J) | `offline.js:225` |
| `Classic match · 5 games, lowest total score.` | entering a Ranked match | `app.js:1344` |
| `Quick Play · casual games, one after another. Leave whenever you like.` | entering a Quick Play match | `app.js:1344` |
| `Rule Draft · draft your rules before each game.` | entering a Rule Draft match | `app.js:1344` |
| `{queue.notice}` — `Your opponent declined. Still looking for another player.` / `Your match was called off. Still looking for another player.` / `The queue offer expired. Join again when you are ready.` / `Rule Draft has ended.` | presence poll (§5.8; not told after a quiet auto-accept) | `app.js:1553-1554` |
| `Rule Draft has ended.` | its button tapped once its week is over | `app.js:5174` |
| `Someone joined the Ranked queue. Tap Ranked to play them.` | §5.9 | `app.js:1598` |
| `Someone joined Quick Play. Tap Quick Play to play them.` / `Someone joined Rule Draft. Tap Rule Draft to play them.` / `Someone is waiting for a Puzzle Rush. Tap Puzzle Rush to race them.` | §5.9 | `app.js:1580-1584` |
| `Notification sent.` | a friend not on Golf was asked to the table (§5.11) | `app.js:5309` |
| `Notifications are on.` | main notifications switch turned on | `app.js:2137` |
| `This browser can't show notifications. On iPhone, add Golf to your Home Screen first.` | web-only capability failure | `app.js:1935` |
| `Notifications are blocked for Golf. Allow them in your browser's settings.` | permission not granted | `app.js:1937` |
| `Golf is already open from your Home Screen.` / `Golf is on your Home Screen.` / `Open your browser's menu and choose Install Golf or Add to Home Screen.` | web only: Add to Home Screen | `app.js:2184, 2191, 2196` |
| `Following {names} to their next game` | spectator follows players to a new table | `app.js:3144` |
| `{resume_notice}` — `Your saved game was reset for this update. Your solo streak is preserved.` | entering a table whose snapshot carries a notice | `app.js:3603`; `server.py:4774` |
| emote send error (§3.3) | | `app.js:274` |
| debug: `Nobody has finished a Ranked series this split.`; tool errors | debug servers only | `app.js:1859, 2675, 2695` |

Related toasts owned by siblings but triggered from code next to these: challenges (`app.js:1475-1481, 1549`; H); `Invite link copied.` / `Copy the lobby link from the address bar.` (`data-copy`, `app.js:5403-5410`; D2/C2); `Reconnecting to the table…` (`app.js:3542`; D2); `Your solo game and streak are saved.` (`app.js:3397`; D2); friend-invite-link toasts (`app.js:5601, 5629, 5638, 5650-5652`; H); `{tournament name} · {match label}` (`tournament.js:101`; D2).

---

## 17. Porting notes — browser-specific behavior in this range

| Web behavior (exact) | Where | Natural iOS equivalent |
|---|---|---|
| **`localStorage` keys** written in this range: `golf-name` (display name string) · `golf-avatar` (avatar id) · `golf-prefs` (JSON of the whole `prefs` object, incl. `autoQueueChosen`) · `golf-mute-emotes` (`"true"`/`"false"`) · `golf-played-patch` (version string, e.g. `1.7.0`) · `golf-settings-seen` (JSON list of setting keys, §8.6). Read here: `golf-flags` (what this player has unlocked, H). Every access is wrapped in try/catch; a failure behaves as "not set". Other keys: E | `app.js:194, 398, 409, 416, 1616-1627, 1998, 2041, 5148`; `ui.js:395, 410, 449` | `UserDefaults` (same keys/semantics); keep the three load-time migrations in `ui.js:405-427` only if importing web data — a fresh native install needs none |
| **Session identity** is the HttpOnly cookie `golf_session` (365 days), set by `GET /api/session`; all requests are same-origin with cookies. A lost session is reopened by itself and the request repeated once (§4.3) | `app.js:499, 510, 538-558`; `server.py:3126-3127` | a persistent `HTTPCookieStorage` on the app's `URLSession` (A); keep the reopen-and-retry |
| **Boot data**: the server inlines `session`, `rules`, `matchOptions`, `avatars`, `queue`, `emoteVersions` in the HTML (`#boot-data`); anything missing is fetched (but the emote versions) | `app.js:5710-5733`; `server.py:6083-6093` | fetch the four endpoints at launch; the first presence poll supplies the queue |
| **Base path**: every URL is prefixed with the page's base path | `app.js:5-7` | a configurable base URL |
| **URL / history**: `replaceState` to the home tabs' paths (I), `/notifications`, `/spectate`; `pushState` to `/lobby/{id}` on entering a table; `popstate` re-routes; setup and Pass & Play have no URL | `tabs.js:130`; `app.js:2232, 3129, 3600, 5657-5698` | a navigation stack; map `/lobby/{id}`, `/tournament/{id}` and `/invite/{name}` to universal links (D2, H) |
| **`document.title`** per screen: `Golf` and the tabs' (I), `Notifications · Golf`, `Host · Golf`, `Pass & Play · Golf` | `tabs.js:129`; `app.js:2231, 2811, 3172` | not shown natively; drop |
| **In-place redraw** (`morph`) keeps focus, scroll, typed text and running animations | `app.js:570-597` | SwiftUI's state-driven diffing gives this by default; make sure identity is stable so fields keep focus while a picker elsewhere changes, and give each emote bubble its own identity |
| **Page change** scrolls the window to the top and slides the page in | `app.js:618-628` | a custom transition matching `page-in` (0.35 s spring, 12 pt rise, scale 0.985 → 1, fade) |
| **Native `<select>` laid invisibly over a styled field** | `app.js:805-814` | a `Menu` / `Picker` whose label is the styled field |
| **Native `<dialog>` modals** (Invite): Escape / system cancel closes; they sit in the browser's top layer, so a toast raised while one is open is drawn **under** its scrim and cannot be tapped (checked in Chromium: the point over the toast belongs to the dialog) | `app.js:1399`; `style.css:6244-6251` | a custom centered modal; show toasts above it |
| **Sheets** are not system sheets: no drag-to-dismiss, instant close, tap-outside closes; the page behind cannot scroll | §4.5 | a custom bottom sheet to match; do not use the system detent sheet unless the owner accepts the gesture difference |
| **Safari sheet tail**: the sheet extends `max(10rem, 7dvh)` below the screen so no gap opens when Safari's toolbar moves, and to hide the spring's overshoot | `style.css:5544-5556` | not needed; extend the sheet's background into the bottom safe area and let the spring overshoot over it |
| **Stickers redrawn after a sheet lands** (Safari paint bug) | `app.js:647-676` | n/a |
| **Toast drawn on its own layer** (`will-change`, no idle drift on its ✕) to stop Safari flicker | `style.css:5895-5900` | n/a |
| **`visibilitychange` / `document.visibilityState`**: the presence poll sends `visible`; the queue toasts, auto-accept and the in-app turn buzz need a visible page | `app.js:1323, 1521, 1586, 1595`; `board.js:1777` | scene phase: poll only while active (send `visible: true`); when backgrounded stop polling so the server's 15 s "looking" window lapses and pushes resume. **Note:** 30 s without a poll takes the player out of the queue |
| **Poll timer** is a 500 ms `setInterval` that keeps running in the background as the browser allows | `app.js:5767-5777` | a foreground timer with the same 5 s / 1.5 s cadence |
| **Reduced motion** = `matchMedia("(prefers-reduced-motion: reduce)")` **or** the `reduceMotion` pref; gates every scripted animation in this range (pill, invitation pill, badges, emote slides, NEW pills, wheel easing, wheel smooth scroll) and CSS shortens page/sheet/toast/modal entrances to 0.01 s | `motion.js:5-11`; `style.css:1404-1412, 6452-6494` | `accessibilityReduceMotion \|\| prefs.reduceMotion` |
| **`matchMedia("(pointer: coarse)")`** = `touchDevice`: hides the controller pref row on bare touchscreens; enables haptics and the in-app turn buzz | `ui.js:574`; `app.js:1912, 1969` | always "touch"; show the controller row only when a `GCController` is connected |
| **Notification / PushManager / service worker** (`sw.js`), VAPID key from `/api/push/key`, subscription JSON to `/api/push/subscribe` | `app.js:1918-1962`; `sw.js` | APNs via `UNUserNotificationCenter` — the server contract must change (E/A). The two web-only error strings are replaced by the iOS permission flow; keep `Notifications are on.` and the seven kinds |
| **Add to Home Screen** panels, the install prompt and its toasts | `app.js:2158-2222` | not applicable — omit |
| **In-app turn "notification"** used only to make a phone buzz | `app.js:1968-1986` | a haptic (`UINotificationFeedbackGenerator`); no notification |
| **Haptics**: Android `navigator.vibrate`; iOS Safari by overlaying an invisible native switch on every button, or toggling a hidden one | `ui.js:556-765` | `UIImpactFeedbackGenerator` etc. (E); the "Haptics" row is always shown on iPhone |
| **Clipboard**: `navigator.clipboard.writeText` with a fallback toast | `app.js:5403-5410` | `UIPasteboard` / `ShareLink` (D2/C2) |
| **Hover tooltips**: each rule row's `title` is the rule's full explanation; controller badges have a `title` | `app.js:3035, 4645-4648`; `gamepad.js:120` | no hover on iPhone — the web shows nothing on touch either; optionally a long-press preview |
| **Hover / active styles**: `:hover` lifts and scales exist only under `(hover: hover)`; pressed states (`scale(0.96)` buttons, `0.94` chips, `0.88` Close, `0.85` ✕, `0.9` icon buttons, `0.97` theme rows) apply to touch | `style.css:989-994, 1211-1224, 1448-1450, 4086-4088, 5626-5631` | a pressed `ButtonStyle` per control type |
| **Tap guard**: a click counts only if the press began and ended on the same control (or its identical replacement) and moved ≤ 12 px | `ui.js:492-554` | default `Button` behavior is close enough; keep button identity stable across table updates |
| **Keyboard focus rings** only after a key press; Escape closes sheets | `ui.js:476-490`; `app.js:5531` | hardware-keyboard support is optional |
| **Window `resize`**: the wheel re-centers instantly; the queue pill is re-placed without animation | `app.js:1222-1225, 5572` | on size / orientation change |
| **Window `scroll`** pins the queue pill | `app.js:1176` | track the page scroll offset |
| **Avatar wheel is a native scroller with CSS scroll-snap**, drawn from the scroll offset each frame; mouse-wheel stepping | `app.js:2869-3016`; `style.css:1551-1598` | a `ScrollView` with paging-by-item snap (`scrollTargetBehavior`) or a drag gesture with the same pitch; reproduce the per-item transform table in §11.7 from the content offset; the mouse-wheel path is not needed. On the You tab the wheel's sideways swipes must not turn the tab (I) |
| **Emote editor**: suppresses the long-press context menu, native image drag, text selection and the iOS callout; touch drag needs a 220 ms hold | `app.js:2571-2605`; `style.css:8305-8312` | a long-press-then-drag gesture (0.22 s) inside a scrolling page |
| **External links** open in a new tab (`target="_blank" rel="noopener"`): the two credit links, the Figma link; `Privacy` is a same-site page | `tabs.js:1706-1709`; `app.js:2300, 2304` | `openURL` / `SFSafariViewController` |
| **Theme color meta** follows the theme | `ui.js:441` | status-bar style / background per theme |
| **Theme rows read their tokens from the live stylesheet** | `app.js:2374-2391` | each row uses that theme's palette struct directly |
| **Wide layout** (`min-width: 760px`, touch or mouse — no longer only with a mouse): sheets become centered cards; the board widens | `style.css:6272-6451` | applies to iPad, and to an iPhone on its side if that is ever supported |
| **Controller badges** (`padTag`) inside labels and the "Controller" help block | `gamepad.js:109-111, 760-789` | E |
| **DEBUG** switches on a `data-debug` attribute the server adds | `app.js:2614` | compile-time `#if DEBUG` |

---

## 18. Quirks, dead code and open questions

Things the implementer (or the main doc's author) should decide on rather than discover. Numbers are kept from 1.4.0; new ones follow at 19.

1. **Quirk — Pass & Play never slides in from a menu page.** It sets `page` before calling `show()`, so `show()` takes the "same screen" path: patched in place, no `page-in`, no scroll-to-top (`app.js:603, 3171`). Coming from the table it does slide in (the table forces a full replace). This looks unintentional; porting "exactly" means it appears without the slide. Flag for an owner decision. (The Spectate page, which did the same, is gone.)
2. **No countdowns anywhere in this range.** Queue offers (60 s), invitations (90 s) and challenges (300 s) expire on the server with no timer shown; `queue.expires_at` is sent but unused (`server.py:3644`).
3. **No expandable rule details on the invitation pill or queue offer** in the current source; `rulesSummary` is used by the rules picker's collapsed state (`app.js:3051`).
4. **Dead — queue-dialog code:** `socialMode === "queue"`, `hiddenQueueOffer`, `data-queue-hide`, and a mode button's handler while its offer is showing (`app.js:1358, 1601-1606, 5177-5181, 5200-5203`) — the offer moved into the pill. Do not port.
5. **Dead — `ENTRY_STYLE.solo`** (no flow sets `draft.mode = "solo"`), though `rulesPicker` still checks for it (`app.js:2778, 3048`).
6. Resolved in 1.5.0: the Pass & Play heading now does wear the seat's color (`style.css:9087-9090`).
7. Removed with the Spectate page in 1.5.0: the list's unread `--heat`.
8. **Quirk — the shared `draft`:** `startSetup` does not reset `lobbyName`, `tournamentName`, `scorePreview`, `showOdds`, `format`, `seeding`, `fill`, `ranked`; and Pass & Play initializes its rules only the first time it is opened in a launch, so afterwards it inherits whatever preset/rules the host or tournament setup last left in the draft (`app.js:2784-2799, 3174-3180`).
9. **Pass & Play avatars are never `null` at Start.** A player's avatar is assigned when their screen is first drawn, and Start is only on the last screen, reached by stepping through every player (changing the count returns to step 0). (A `null` would be rejected with 422 — the request model wants strings, `server.py:215-221`.)
10. **"Who goes first" can be stale for big tables:** the picker shows Random locked, but `draft.first` is sent as last set (when not House rules); the server forces random for `many` tables anyway (`app.js:3303`; `server.py:4317`).
11. **Play Solo does not leave an existing table first** (unlike host / join / Pass & Play): the server's 409 is toasted (§12).
12. **Quirk — Pass & Play's Start is not disabled during its request** (host setup's button is) — a double tap can send twice; the second gets a 409.
13. **`autoJoinQueue` runs once, at boot** — not each time Home is shown, despite the pref's name "Join Ranked on open" (`app.js:5784-5785`).
14. **Toast vs. the Invite dialog:** see §17 — on the web a toast raised while it is open sits under the dialog's scrim (confirmed in Chromium). It affects `Notification sent.` and every error raised from inside that dialog, which a player can barely read. Recommend drawing toasts above on iOS.
15. **Settings foot note** reads `This website has been programmed by Claude Fable 5.2. …` — "website" wording; owner to confirm the native text.
16. **Notifications error state leaves the kind switches untouched** but turns the main switch off (`app.js:2138-2141`).
17. **Quirk — other devices' Pass & Play tables are listed on Watch** like any other game in play, under Casual PvP (and counted in its badge): neither `on_watch` nor `in_play` excludes local tables (`server.py:5123-5129, 5177-5184, 4049-4051`).
18. Resolved: the opened offer pill on the home screen is **centered on the screen** — the slot's center measures 39% of the width on a 402-wide screen (38% on other pages, 41% on a 500-wide one), inside the 30–70% band (§5.5).
19. **Quirk — a saved theme whose flag is not earned** (the account's, adopted on another server or before the flags loaded) shows its name in Settings' Theme row while the game wears Original (`app.js:1894` does not check the lock; `ui.js:437` does).
20. **Quirk — muting also hides a spectator's own emote.** `syncEmotes` drops any emote whose `player` is not the viewer's seat, and a spectator's is `spectator:{slot}` (`app.js:224-227`); `spectatorEmote` means to show it (`board.js:2398`) but never gets it.
21. **Quirk — editing the sayings before earning their flags loses `What a save!` and `Join Ranked!` from the bar's defaults** (§3.1).
22. **Quirk — a server History row has a `url`** (a record's `aces`, an invite's `lobby/{id}`), but nothing on the page uses it: rows cannot be tapped (§8.5).
23. **Dead — CSS for the old sheets:** `.emote-edit`, `.emote-bar-name` and the rest of the 1.4.0 Emotes sheet (`style.css:4152-4208, 4244-4255`), `.btn.tile` and `.page.home > .stack` (`style.css:944-950, 1241-1253`). `.page-title` is no longer drawn by `pageHead`.
24. **Dead — the card gallery has no way in**: no button carries `data-nav="cards"` any more (`app.js:4987`).
25. **Quirk — one 409 is a half success:** notifying a friend who has no notifications on toasts an error, but the invitation is kept in their History, and `Notify` can be pressed again, keeping another (`server.py:4106-4109`).

---

## 19. Changes since 1.4.0 (`2b39bc0` → `4b87c8f`)

### Added

- The home screen's five tabs replace the Home menu: `home(tab)`, old routes and `data-nav` names redirect to tabs (§6, §15; shell, pager and tab bar are **I's**) — `7d97e0a`, `5d84b16`.
- Arched sticker page titles on every page, with a sub line, and Refresh at the right (§4.6) — `7d97e0a`.
- **Quick Play**, a second queue: `mode` in join and in every queue view, its own orange pill, count, toast on entering, `Play again` requeue, table button (§5) — `037b0b2`, `5583d5d`.
- **Rule Draft** and **Puzzle Rush** in the queue pill, counts, table button and toasts (§5.3–§5.9; the modes are G's and F's) — `6248e92`, `b9f7f89`, `af9c190`, `79d1087`.
- **Auto-accept matches**, on by default; the match is not shown at all (§5.8, §9.2) — `5583d5d`, made quiet in `4e9c651`.
- Leaving or joining a queue shows at once; join/leave answers carry `counts`; a poll out of date is not believed (§5.2, §5.3) — `ac63522`.
- Badges pop in, bump and shrink out (§5.3) — `ac63522`.
- Presence response: `challenges`, `race`, `race_window`, `draft_window`, `quick_queue_size`, `draft_queue_size`, `race_waiting`, `notifications_unread`; faster polling while a challenge waits (§5.2) — `037b0b2`, `6248e92`, `619ddbe`, `af9c190`, `57d3aaa`.
- Challenges share the invitation pill's place (§5.10; **H's**) — `619ddbe`.
- Invite dialog: `Your friends` who are not on, with `Notify` (§5.11) — `a01a306`.
- Notifications: five more switches — Quick Play or an LTM, friend invites, challenges, records, new splits & modes (§8.1, §8.2) — `aa1c616`, `af9c190`, `79d1087`, `57d3aaa`.
- Notifications **History**, its two-view strip, unread counts, and the home screen's chip (§8.5, §8.6) — `57d3aaa`.
- Red dots and NEW pills for new settings, `golf-settings-seen` (§8.6) — `57d3aaa`.
- "On Android" panel and Add to Home Screen (§8.5, web only) — `619ddbe`.
- `Reduce motion` setting (§9.2) — `7d97e0a`.
- Theme **Pool**; Focus on every server, not only debug ones; four themes locked behind flags (§9.3) — `5d84b16`, `96f7b69`, `69057b2`.
- Settings → `How to play` (§9.1) — `96f7b69`, `d2ff256`.
- 24 more emotes: 14 faces (two of them hidden) and 10 sayings (one, `Free MMR!`, for debug servers only), most unlocked by flags (§2.7) — `5d84b16`, `96f7b69`, `d2ff256`, `3a03a3e`, `6c379ed`, `841b1e5`, `037b0b2`, `cf7c3d3`, `b15ca41`, `619ddbe`.
- Emotes in a table's waiting room and a tournament's lobby (§3.6) — `3a03a3e`.
- Your own emote shows the moment it is tapped (§3.3); emote pictures fetched ahead (§3.1); the bar reopens where it was scrolled (§3.2) — `31e4301`.
- Emote pictures by versioned URL; boot data gains `emoteVersions` (§2.1) — `12f1884`.
- Nine new rules in the catalog and the rules picker, tagged NEW (§2.4, §2.5, §11.8) — `79d1087`.
- A lost session is reopened and the request repeated (§4.3) — `1d5ec47`.
- Play with no connection: `api()` answers on the device; two new error strings (§4.3, §12, §14.2; **J's**) — `a7847e2`.
- The page behind a sheet or dialog holds still (§4.5) — `57e7948`; content loading into a sheet waits for it and glides (§4.5) — `5d84b16`.
- A patch may open with an `intro` line (§7.4) — `57e7948`.
- Debug: burn and lock tools, flag demo, split recap preview, welcome screen (§10) — `96f7b69`, `79d1087`, `e781873`, `5d2d1a9`.

### Changed

- Display names: at most 12 characters as a person counts them, cut rather than refused (§4.1) — `8e88737`.
- **House rules are version 14**: Hold 'em and Tricky straights left; nine rules (§2.6) — `79d1087`.
- Rule names: `The ripped 5` → `Ripped 5` (`8c55dae`); `4 of a Kind` → `Fantastic 4` (`96f7b69`) (§2.4).
- Tables seat up to 32: `3–30` → `3–32` (§11.3) — `8a4e759`.
- Tournament setup says `CPU opponents`, not `AI opponents` (§11.4) — `7d97e0a`.
- A rule row's hover text includes its variants (§11.8) — `69d5f46`.
- Each player's Pass & Play heading is in their seat's color; Back goes Home while offline (§14.1) — `7d97e0a`, `a7847e2`.
- The emote bar's faces scroll sideways in a strip four and a half wide; fades are `1.2rem`; the bar is at least `33.2rem` wide, not `36.6rem` (§3.2) — `96f7b69`.
- The default bar gains `Well played!` (`841b1e5`); `What a save!` and `Join Ranked!` must now be earned (§2.7, §3.1) — `96f7b69`, `3a03a3e`.
- Emote errors reworded; emotes are refused if their flag is not earned (§3.3) — `5d84b16`, `3a03a3e`.
- The Emotes editor moved from Settings to the You tab: one `Emote Bar` box and one `Unequipped Emotes` box, smaller items, locked emotes shown, new texts (§9.4) — `7d97e0a`, `1c4947d`.
- The new-patch popup is a green bottom sheet, not a blue dialog; any way of closing it counts as seen (§7.3) — `57e7948`.
- The theme rows: six swatches and the name on a pill, replacing the small table preview (§9.3) — `57e7948`.
- The Accept button on an invitation has no sparkles (§5.10) — `69057b2`.
- The Invite dialog's whole list scrolls inside it (§5.11) — `b116f3f`.
- Watching: a closed table's `Stop watching` leads to the Watch tab; `GET /api/spectate` has many more fields and another order; Tutorials in play are never offered, puzzles only from a friend's row (§13) — `7d97e0a`, `8a4e759`, `d05207b`, `5d2d1a9`.
- `spectatable_games` counts tournaments, not their matches (§5.2) — `7d97e0a`.
- `POST /api/push/subscribe` takes seven kinds; `unsubscribe` takes `endpoint`; one or the other is sent at every launch (§8.3) — `aa1c616`, `57d3aaa`, `64aa802`.
- Device-only prefs are eight, not three (§9.2).
- The table menu shows only the preferences of Settings, none of its pages (§9.1) — `79d1087`.
- The wide layout applies to any screen at least 760 px wide, touch included (§4.5, §17) — `8a4e759`.
- A tap is not lost when its button is redrawn under the finger (§15) — `9a4c3aa`.
- Arriving at another table clears a pending Pass & Play hand-off (§14.3) — `a7847e2`.

### Removed

- The Home menu; its `Leaderboard`, `Spectate` and `Rules` tiles; `Debug: card gallery` (§6.2) — `7d97e0a`.
- The sign-in tooltip under the gear (§6.4) — `7d97e0a`.
- The Spectate page "Active Games" (§13.1; now Watch, I) — `7d97e0a`.
- Settings' `Profile` and `Emotes` rows and the Emotes sheet (§9) — `7d97e0a`.
- `angel_numbers`' NEW tag (§2.5).

---

## 20. Open items

Quirks and dead code are numbered in §18. What is left:

**For the game's owner**

1. Should Pass & Play slide in like every other page (§18.1)?
2. The native wording of Settings' foot note (§18.15), and whether `Privacy` opens in the app or in Safari.
3. Should toasts be drawn over the Invite dialog (§18.14)? Recommended.
4. Should a History row lead where its `url` points (§18.22)? On the web it does not.
5. Auto-accept is on by default and hides the match entirely. On iOS the app stops polling in the background, so an offer made then is neither shown nor accepted until the app is in front again; after 30 s without a poll the server takes the player out of the queue. Confirm that is wanted, or plan a push for a match found (there is none today).
6. Which switches of §8.2 mean anything before the server can send to APNs, and what the page shows if permission is refused (the web's two error strings name the browser).

**`UNVERIFIED`**

- `UNVERIFIED:` the exact look of a locked face under its blur (`blur(1.2rem)` on a picture inset 6% in a `4.6rem` square, §9.4): measured from the CSS, not compared on an iPhone, where Safari's blur radius and edge clipping may differ. Check: You tab as a guest, Safari on an iPhone.
