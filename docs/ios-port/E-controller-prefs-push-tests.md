# Appendix E — Controller, preferences, haptics, notifications, and the existing test suite

Verified against commit **`4b87c8f` (patch 1.7.0)**. What changed since 1.4.0 (`2b39bc0`) is listed in §12.

Scope: `web/gamepad.js` (all, 789 lines), `web/ui.js` (812 lines; everything except the sticker, icon and rough-edge builders, which Appendix B owns), `web/sw.js` (126 lines; its push role, and its offline role in brief: Appendix J owns that), `web/privacy.html`, the push and notification code in `server.py` and `drops.py`, every test in `tests/*.py` (48 files) and `web/frontend.test.cjs` (3625 lines) as a parity checklist, the controller / haptics / focus CSS in `web/style.css`, and every `prefs` / storage / haptic / `navigator.*` use in `web/app.js`, `web/board.js`, `web/tabs.js`, `web/tournament.js` and `web/offline.js`.

Conventions used here:

- Every item carries a `file:line` cite. Paths are relative to the repo root.
- Strings in backticks are verbatim from the source.
- `rem`: the root font size is `calc(var(--u) * 10)` with `--u: min(1px, 100vw / 402)` on pages (`web/style.css:140-142`), `min(100vw / 402, 100dvh / 880, 1.5px)` at the table (`:200-202`) and `min(100vw / 620, 100dvh / 860, 1.6px)` at a table 760 px wide or more (`:6280-6283`). So `1rem` = 10 design px, scaled with the viewport. Appendix B owns the token details.
- `UNVERIFIED:` marks anything not confirmed from source, with what to check.
- Items marked **Finding** or **Quirk** are places where the code does something a reader would not expect; **Dead** marks code nothing uses.

Contents

1. Preferences and client storage
2. Haptics
3. Device and feature detection
4. Everything else in `ui.js`
5. Controller support
6. Service worker and web push
7. Privacy page
8. Existing automated tests as a parity checklist
9. Accessibility affordances in the web client
10. Porting notes: browser API → iOS equivalent
11. Findings
12. Changes since 1.4.0 (`2b39bc0` → `4b87c8f`)
13. Open items

---

## 1. Preferences and client storage

### 1.1 Every client storage key

Four browser stores are used at 1.7.0: `localStorage` (settings, identity, "seen" marks, the offline game), `sessionStorage` (one key, the Tutorial's place), the **Cache API** (one cache, the offline kit; §6.1) and the push subscription the browser itself holds (§6.5). There is no IndexedDB and no `document.cookie` use in `web/`. Every access is wrapped in `try/catch`, so a blocked store never breaks the page.

`localStorage`, always present in the client's own code paths:

| Key | Value shape | Written by | Read by | Lifetime / notes |
|---|---|---|---|---|
| `golf-prefs` | JSON object: the whole `prefs` object (§1.2), plus `autoQueueChosen: true` once "Join Ranked on open" has been toggled | `storePrefs()` `web/ui.js:447-452` (called by `setPref` `:453-458` and `adoptPrefs` `:464-473`) | Module load `web/ui.js:409-429`; inline pre-paint theme script `web/index.html:18-24` and `web/privacy.html:9-15` (reads only `.theme`); existence only: `seenPatch()` `web/app.js:1619`, `offerSplitRecap()` `web/app.js:1694`, `NEW_HERE` `web/tabs.js:1693` | Forever, per origin. Whole object rewritten on every change |
| `golf-name` | String: display name | `saveName(value)` `web/app.js:396-401`. Callers: `web/app.js:1268` (join queue), `:1538` (name changed on another device, from presence), `:3102`, `:4097` (after Google sign-in), `:4155` (after choosing a unique name), `:4998`, `:5340`, `:5352`, `:5379`, `:5469`/`:5476` (`saveProfile`), `:5519`, `:5526` (typing in `#username`; empty saves `Player`), `:5741` (boot, account display name), `web/tabs.js:1764`, `web/tournament.js:898` | Boot `web/app.js:5742`; `profileChosen()` `:407-413`; `seenPatch()` `:1619`; `saveProfile()` `:5468` | Forever. At boot a signed-in account's `display_name` overwrites it (`:5741`); otherwise the stored name replaces `session.username` (`:5742`) |
| `golf-avatar` | String: avatar id | `saveAvatar(id)` `web/app.js:414-419`. Callers: `:2859` (the stored one is not selectable: the first that is), `:2965` (`pickAvatar`), `:5470` | Boot `web/app.js:5743-5745` (adopted only if that id exists in the catalog and is `selectable`); `profileChosen()`; `seenPatch()`; `saveProfile()` | Forever |
| `golf-mute-emotes` | String `"true"` / `"false"` | Emote mute button handler `web/app.js:5145-5149` | Module load `web/app.js:192-195` (`=== "true"`) | Forever. Device-local; **not** part of `prefs`, never synced to the account |
| `golf-played-patch` | String: patch version, e.g. `1.7.0` | `markPatchSeen()` `web/app.js:1625-1631` | `seenPatch()` `web/app.js:1614-1624`; `NEW_HERE` `web/tabs.js:1693` | Forever. See §1.6 |
| `golf-deck` | JSON object `{ "<card>": "<design id>" }`, e.g. `{"QH":"goose-qh"}`; `{}` when none | `loadDeck()` `web/board.js:437`, `equipSkin()` `:452` | `loadDeck()` `web/board.js:429`, only when `prefs.deck` is empty | Forever. The device's own copy of Your Deck; `prefs.deck` is the one that counts (§1.8) |
| `golf-flags` | JSON: the last `GET /api/flags` answer (`earned`, `emotes`, `themes`, `cards`, `progress`, `share`, `unclaimed`, `puzzle_card`) | `loadMyFlags()` `web/tabs.js:3229`, `claimFlags()` `:3273` | Module load `web/ui.js:393-396`, over the empty default | A cache, so an earned theme, emote or card design shows from the first paint. Replaced on every boot (`web/app.js:5748`) |
| `golf-settings-seen` | JSON array of pref keys whose "new setting" mark has been seen | `seeNewSettings()` `web/app.js:2041` | Module load `web/app.js:1996-2002` | Forever. See §1.9 |
| `golf-aces-seen` | JSON `{ records: {record: holderId}, pvp: [ids], solo: [ids], puzzles: [ids] }` | `acesCheck()` `web/tabs.js:2578` | Module load `web/tabs.js:2479` | What Aces looked like when last looked at: drives its change counts and `+1` / `NEW` pills (Appendix I). A device with nothing kept starts from the boards as they are, nothing marked (`web/tabs.js:2581-2584`) |
| `golf-deck-seen` | JSON array of card-design ids | `keepDeckSeen()` `web/tabs.js:2706` | Module load `web/tabs.js:2695` | Which unlocked designs have been tapped in Your Deck: drives the You tab's count and NEW pills (`web/tabs.js:2685-2715`) |
| `golf-record-holders` | JSON `{ "<record>": {id, label} }` | `checkRecords()` `web/tabs.js:3304` | same `:3301` | The record holders this device last saw. Compared on every leaderboard fetch to announce `Record broken!` / `Record lost` (§6.7) |
| `golf-invited-by` | String: the inviter's unique name | `setInvitedBy(name)` `web/app.js:5587-5592` (from `arriveByInvite`, `:5604`) | `invitedBy()` `web/app.js:5580-5586` | Until used: sent as `invited_by` when the unique name is chosen (`:4150`), then removed (`:4110`, `:4153`, `:5626`) |
| `golf-welcomed` | `"1"` | `leaveWelcome()` `web/tabs.js:1744` | `NEW_HERE` `web/tabs.js:1691-1697` | Forever. The newcomer's welcome has been left (Appendix G) |
| `golf-puzzle-help-seen`, `golf-rule-puzzle-help-seen` | `"1"` | `markPuzzleHelpSeen()` `web/board.js:4742-4747`; `renderPuzzleTip()` `:4751-4755` when a puzzle of that kind ends | `puzzleHelpSeen()` `web/board.js:4735-4741`. The key is the second one at a Rule Puzzle, else the first (`:4734`) | Forever. While unset, the `New to puzzles? Tap here to read how to play` tooltip points at the table's gear (`:4769`; hidden when `prefs.hideTips`, in a Puzzle Rush, while spectating, or once the puzzle is over, `:4757`) |
| `golf-offline` | JSON `{ version, engine, python }` | `keepForOffline()` `web/offline.js:101`, once everything has been fetched | `offlineKit()` `web/offline.js:61-67` | Its presence means "this device can deal a game with no connection" (Appendix J) |
| `golf-offline-table` | String: the offline game as it stands (opaque to the page; `kind` is `solo` or `passplay`) | `offlineKept()` `web/offline.js:117` | `offlineSaved()` `:172-178` | Until the table is left, or a resume finds it is from another patch (`:187-200`) |

`sessionStorage` (per tab, survives a reload, not a close):

| Key | Value shape | Written by | Read by |
|---|---|---|---|
| `golf-tutor` | JSON `{ key, step }`: which Tutorial deal the coach is at, and the step reached | `tutorReached(step)` `web/board.js:5158-5164` | `tutorResume(key)` `web/board.js:5166-5173`: the step, only for the same `key` and `0 < step <= steps.length`; else 0 |

Cache API: one cache, `golf-offline-v1`, filled by the page (`web/offline.js:78-105`) and by the service worker (`web/sw.js`), read by the service worker. Contents: the page's files at their versioned addresses, the game's Python bundle, the Pyodide engine files, and the page's own HTML under the key `offline-shell`.

`NEW_HERE` (`web/tabs.js:1691-1697`) is the one test of "has this device ever played": none of `golf-welcomed`, `golf-name`, `golf-avatar`, `golf-prefs`, `golf-played-patch`, `golf-flags`, `golf-deck` exists. It is asked once, as the scripts load, before anything is written. A store that throws reads as **not** new.

Server-set cookies (HttpOnly, not readable by the page; Appendix A owns them): `golf_session` (`server.py:60`, `max_age=365 * 86400`, `samesite="lax"`, `server.py:3126-3127`) and `golf_account` (`accounts.py:10`, `LOGIN_DAYS = 30`, `accounts.py:9`, `server.py:3177-3178`).

Guest streaks: nothing is stored on the client. The table snapshot carries `streak`: `{current, best, draws}` for a Practice run (`server.py:1558-1560`), a plain number for another solo table (`server.py:1545`). A guest's progression is kept on the server against their browser id (a hash of the session token, `server.py:2315-2316`); a guest who leaves a Practice game part-way has the streak reset (`server.py:5328-5329`), where a signed-in player's run is saved (`:5326-5327`). `history.solo_streak(token)` counts back through this browser's saved solo games until one not won (`match_history.py:229-243`).

In-memory only (lost on reload): `patchPopupDone` (`web/app.js:1645`), `splitRecapChecked` (`:1677`), `emotePick` (`:2424`), `rulesScroll` (`:777`), `openInfo` (`:817`), `themeTokenCache` (`:2374`), `freshSettings` / `notesUnread` / `notesList` (`:2003-2005`), `installPrompt` (`:2175`), `lastTurnBuzz` (`web/board.js:1764`), `acesBase` (`web/tabs.js:2482`), `warmedEmotes` (`web/app.js:142`), the emote menu's scroll place (kept 3000 ms after it closes, `web/board.js:2286-2287`).

Removed in 1.5.0: the guest sign-in tip (`signInTip`, shown once per load) and its `signInTipShown` flag.

### 1.2 The `prefs` object

Defined at `web/ui.js:341-372`. Defaults below are the literal initial values. Rows in the Settings sheet are listed in the order they are drawn (`prefsHtml`, `web/app.js:1892-1917`).

| Key | Type | Default | Settings label (verbatim) | Row icon | What it changes | Synced to account? |
|---|---|---|---|---|---|---|
| `theme` | string | `"golf"` | `Theme` (row value = theme name; opens the Theme sheet, not a switch) `web/app.js:1897` | `paintpalette.fill` | `data-theme` on `<html>` and `<meta name="theme-color">` (§1.4) | Yes |
| `contrastCards` | bool | `false` | `High contrast cards` `web/app.js:1898` | `suit.diamond.fill` | `html.contrast-cards`: diamonds orange, clubs blue (§1.5) | Yes |
| `autoQueue` | bool | `false` | `Join Ranked on open` `web/app.js:1899` | `sparkles` | `autoJoinQueue()` `web/app.js:1283-1289`: after boot's first presence poll (`:5784-5785`), joins the Ranked queue if `page === "home"`, no `session.room_id`, and queue status is not `waiting`/`offer`/`matched` | Yes |
| `autoQueueChosen` | bool (hidden) | absent | none | — | Set `true` by `setPref("autoQueue", …)` (`web/ui.js:455`). Marks that `autoQueue` was a deliberate choice (§1.3) | Yes (it is an entry of `prefs`, and `adoptPrefs` accepts it by name `web/ui.js:468`) |
| `autoAccept` | bool | `true` | `Auto-accept matches` `web/app.js:1901` | `checkmark.seal.fill` | A match found in either queue is accepted for a player in the menus with Golf in front, and never shown to them as an offer (§1.10) | Yes |
| `confirm` | bool | `true` | `Confirm moves` `web/app.js:1902` | `checkmark.circle.fill` | `wantsConfirm()` `web/board.js:3924`: moves are staged and wait for the Confirm button. Turning it off cancels any staged move (`web/app.js:2274`). Also changes one controller help string (§5.12) and adds ` Then tap Confirm.` to the Tutorial's lines (`web/board.js:4815`) | Yes |
| `hideTips` | bool | `false` | `Show tooltips` — shown inverted: value is `onOff(!prefs.hideTips)` `web/app.js:1903-1904` | `text.bubble.fill` | `html.no-tips` hides `.move-label` and `.drag-note`, except during a bonus move (`web/style.css:5828-5833`); own-turn prompts suppressed except as below (`web/board.js:1959-1969`); opening-flip callout anchor (`web/board.js:2134`); first-puzzle tooltip (`web/board.js:4757`) | Yes |
| `showOdds` | bool | `true` | `Show win chances` `web/app.js:1905` | `dice.fill` | Spectators only: each player's win chance under their points (`web/board.js:1850`) | Yes |
| `reduceMotion` | bool | `false` | `Reduce motion` `web/app.js:1906-1907` | `tortoise.fill` | `html.reduce-motion` (`web/ui.js:435`) and `reducedMotion.matches` (`web/motion.js:5-11`): the same effect as the device's own setting, without needing it (§9.5) | Yes |
| `haptics` | bool | `true` | `Haptics` `web/app.js:1909-1910` — row shown only when `hapticsAvailable` (§3) | `hand.tap.fill` | Gates `haptic()` and `hapticFlurry()` (`web/ui.js:636`, `:663`), including controller rumble; `html.no-haptics` hides the iOS switch overlays (`web/style.css:5862-5865`) | Yes (**Finding F3**) |
| `padDrag` | `"hold"` \| `"toggle"` | `"hold"` | `Controller: trigger drag` `web/app.js:1912-1915` — row shown only when `PAD.connected \|\| !touchDevice`; value text `Toggle` / `Hold`; `aria-checked` is true for toggle; the value pill is always lit | `gamecontroller.fill` | RT behavior (§5.9) and one help string (§5.12) | Yes |
| `tutorial` | number 0–100 | `0` | none | — | How far through the Tutorial the coach has got, in percent. Home's Tutorial button reads `Learn the basics in a few turns` at 0, then `{n}% Completed`, and is gone at 100 (`web/tabs.js:1561-1567`); How to Play's button reads `Play tutorial` / `Replay tutorial` (`web/app.js:4956-4957`). Only ever raised (`web/board.js:5163`, `:5183`) | Yes, and merged as the larger of the two (§1.6) |
| `puzzleIntroHidden` | string, a day `"2026-11-27"` | `""` | `Don't show again today` on the Daily Puzzle's intro sheet `web/tabs.js:1597-1598` | `eye.fill` | The intro sheet is skipped while this equals the puzzle's `day` (`web/tabs.js:1593-1596`); the switch toggles between that day and `""` (`:1390`) | Yes |
| `raceIntroHidden` | bool | `false` | `Don't show again` on the sheet before Puzzle Rush | `eye.fill` | That sheet is skipped (`web/tabs.js:1639-1644`; toggled at `:1394-1399`) | Yes |
| `draftIntroHidden` | bool | `false` | the same, before Rule Draft | `eye.fill` | That sheet is skipped | Yes |
| `deck` | string: JSON `{"AS":"hole-in-one"}` | `""` | none (Your Deck, on You) | — | The custom design each card wears (§1.8) | Yes |
| `puzzleAddons` | string, comma-separated rule keys (`"v3,colorblind"`) | `""` | the `Add-ons` checkboxes under `Puzzle rules`, in a rule puzzle's rules sheet `web/board.js:4668-4680` | — | Which rules besides the House rules your rule puzzles may be about, from the next puzzle on; sent as `addons` with each new puzzle | Yes |
| `emoteFaces` | string, comma-separated ids | `"unamused,shocked,laughing,cackling,nervous"` | Edited on the You tab (Appendix I); no row in Settings | — | Face emotes on the bar, in order | Yes |
| `emoteWords` | string, comma-separated ids | `"luck,thanks,oops,wow,save,ofc,tempo,ranked,wellplayed"` | same | — | Text emotes on the bar, in order | Yes |
| `patchSeen` | string | `""` | none | — | Newest patch whose notes this player has been shown; suppresses the patch popup on other devices (§1.6) | Yes |
| `alerts` | bool | `false` | `Notifications` `web/app.js:2148` (Notifications page) | `bell.fill` | Main notification switch (§6.5) | **No** (device) |
| `turnAlerts` | bool | `true` | `Your turn` `web/app.js:2149` | `hand.tap.fill` | Turn notifications, only while `alerts` is on (as are all below) | **No** (device) |
| `queueAlerts` | bool | `true` | `Someone joins Ranked` `web/app.js:2150` | `sparkles` | Ranked-queue notifications and the in-page toast | **No** (device) |
| `casualAlerts` | bool | `true` | `Someone joins Quick Play or an LTM` `web/app.js:2151` | `bolt.fill` | The same for Quick Play, Rule Draft and Puzzle Rush | **No** (device) |
| `inviteAlerts` | bool | `true` | `Friend invites` `web/app.js:2152` | `person.fill.badge.plus` | A friend invites you to their table | **No** (device) |
| `challengeAlerts` | bool | `true` | `A friend challenges you` `web/app.js:2153` | `flag.2.crossed.fill` (drawn at 18, not 26: it is wide) | A friend's challenge | **No** (device) |
| `recordAlerts` | bool | `true` | `Records won or lost` `web/app.js:2154` | `trophy.fill` | A record taken, or lost | **No** (device) |
| `dropAlerts` | bool | `true` | `New splits & limited-time modes` `web/app.js:2155` | `calendar` | A Ranked split begins, or a limited-time mode comes out | **No** (device) |

Tooltips off (`hideTips`), exactly: your own prompts go, but three things stay (`web/board.js:1959-1997`):

1. Whose turn it is for an opponent, always; and `Final turn` on your own final turn.
2. A **bonus move**'s prompt and drag labels (phases `bonus`, `guess_trade`, `socialism`, `peek`, `lock`, `burn`; the page gets `html.bonus-move`).
3. A rule puzzle's prompt, with its difficulty and hint, for **5000 ms** from when the puzzle is dealt, then a **320 ms** fade.

Row construction: `prefRow(key, symbol, label, value, on, lit = on, disabled = false, size = 26)` `web/app.js:1888-1889` emits `<button type="button" class="btn c-fw pref" role="switch" aria-checked="${on}" data-pref="${key}">` with the icon via `tilted(symbol, size)`, the label in `<span class="grow">`, and the value in `<b class="pref-value[ on]">`. Value text is `On` / `Off` (`onOff`, `web/app.js:1890`). Section heading: `<h3>Preferences</h3>` (`web/app.js:1916`). Row order as rendered: Theme, High contrast cards, Join Ranked on open, Auto-accept matches, Confirm moves, Show tooltips, Show win chances, Reduce motion, [Haptics], [Controller: trigger drag]. The same `prefsHtml()` block appears in the Settings sheet and the table menu sheet: both draw `settingsBodyHtml()` (`web/app.js:2293-2305`), the table menu with `pages: false` (`:2749`).

**Quirk:** the Theme row names the saved theme (`web/app.js:1894`) without checking its lock, so a saved theme whose flag is not earned reads, say, `Poker` there while the page wears Original.

Value pill CSS (`web/style.css:5805-5827`): `.menu-list .pref { font-size: 1.7rem }`; `.pref .grow { min-width: 0; text-align: left; white-space: normal; line-height: 1.15 }`; `.pref-value { flex: none; min-width: 5.6rem; padding: 0.2rem 1rem; border-radius: 99rem; background: var(--c); color: var(--paper); font: 700 1.5rem/1.5 var(--text); text-align: center; opacity: 0.45 }`; `.pref-value.on { opacity: 1 }`.

Toggling (`togglePref(key)` `web/app.js:2270-2280`): notification keys go to `toggleAlerts`; `padDrag` flips between `"hold"` and `"toggle"`; everything else is `setPref(key, !prefs[key])`. After a change the prefs block and the controller help block in an open sheet are re-rendered in place, and the board re-renders if a game is on screen.

Emote bar details:

- Names: `emoteNames` `web/app.js:73-113`. `TEXT_EMOTES = ["luck","thanks","oops","wow","save","ofc","tempo","ranked","wellplayed","rushing","dragging","isit","gg","brb","goodswap","locked","gtg"]`, plus `"freemmr"` on a debug server (`:114-117`). `HIDDEN_EMOTES = ["woah","what"]` are never offered, but one received is still drawn (`:121`). `FACE_EMOTES` = every other key (`:122`).
- `emoteBar(kind)` (`web/app.js:128-133`): splits the pref on `,`, keeps only known ids, drops duplicates (first occurrence wins) and drops any a flag still holds back (`flagUnlocked("word", id)`, `web/ui.js:398-399`). An empty string is a valid, empty bar.
- So a new player's bar shows **12** emotes, not 14: `save` (`What a save!`) and `ranked` (`Join Ranked!`) are in the default string but are flag rewards (`web/ui.js:392`); they appear in place once earned. Pinned by `web/frontend.test.cjs:1446`.
- An emote added to the game later is **not** added to any bar automatically, for new players or old (`web/ui.js:367-369`; pinned by `web/frontend.test.cjs:1724`).
- Editing: `pickEmote` / `dropEmote` / `saveEmoteBar` (`web/app.js:2486-2509`) and the drag code after `:2510` — on the You tab (Appendix I owns the page). Removed in 1.5.0: the `Emotes` row in Settings and its own sheet.
- Mute opponents' emotes is **not** a pref: it is `golf-mute-emotes` (§1.1). Button `aria-label` is `Mute opponent emotes` / `Unmute opponent emotes`, with `aria-pressed`, icon `bell.fill` / `bell.slash.fill` (`web/board.js:2331`).

### 1.3 Load-time migration and defaulting (`web/ui.js:405-429`)

Run once at module load on the parsed `golf-prefs` object (`{}` if absent or unparseable), in this order:

1. `unchosenEmotes(saved)` (`web/ui.js:405-408`): if `saved.emoteWords === "luck,thanks,oops,wow,save"` (the bar that briefly shipped with five sayings), delete it so the default (all nine) applies.
2. If `saved.autoQueue` is truthy and `saved.autoQueueChosen` is not, delete `saved.autoQueue` (it used to default on; only a choice made since counts). A saved `false` is kept (`web/ui.js:411-414`).
3. If `"alerts"` is not in `saved`: `saved.alerts = !!(saved.turnAlerts || saved.queueAlerts)`. If that is true, coerce `turnAlerts` and `queueAlerts` to booleans as they were. If false, delete both so they take their defaults (`true`, `true`) under the off main switch (`web/ui.js:415-427`). The five kinds added since are not touched: they take their default, `true`.
4. `Object.assign(prefs, saved)` — unknown keys in storage are carried along (`web/ui.js:428`).

Then `applyPrefs()` runs (`web/ui.js:474`), and, once `board.js` loads, `loadDeck()` moves a deck kept only in `golf-deck` into `prefs.deck` (§1.8).

### 1.4 `applyPrefs()` and themes

`applyPrefs()` (`web/ui.js:430-442`) sets on `<html>`: class `no-haptics` = `!prefs.haptics`; class `no-tips` = `prefs.hideTips`; class `contrast-cards` = `!!prefs.contrastCards`; class `reduce-motion` = `!!prefs.reduceMotion`; `data-theme` = the theme key, or no attribute for the first theme; and sets `<meta name="theme-color">` content to the theme's color. It runs again when the flags arrive (`web/tabs.js:3231`), as a theme may have been earned, or may no longer be.

`THEMES` (`web/ui.js:375-383`), each `[key, name, theme-color]`:

| Key | Name (verbatim) | `theme-color` | Availability |
|---|---|---|---|
| `golf` | `Original` | `#c4efab` | Always. No `data-theme` attribute |
| `poker` | `Poker` | `#021b14` | Once the flag `Let's go gambling!` is earned (`web/tabs.js:3159`) |
| `night` | `Night Golf` | `#0f2018` | Once `Just one more game` is earned (`web/tabs.js:3162`) |
| `pool` | `Pool` | `#a8ecea` | Once `Adult swim` is earned (`web/tabs.js:3160`) |
| `focus` | `Focus` | `#000000` | Once `Black out!` is earned (`web/tabs.js:3161`) |

**Dead:** a fourth entry `"debug"` would offer a theme only on a debug server (`web/ui.js:381-383`); no theme carries it now (Focus did at 1.4.0).

A saved theme that is unknown or still locked falls back to `Original` at apply time (`web/ui.js:437`); `pickTheme(key)` ignores unknown and locked keys (`web/app.js:2411-2417`). The inline script in `index.html` sets `data-theme` from storage before first paint without that check (`web/index.html:18-24`), and so does the privacy page's; `applyPrefs` corrects the first once `ui.js` runs, and nothing corrects the second (**Finding F12**). The theme sheet (`themeSheet`, `themeListHtml`, `themeTokens`, `web/app.js:2374-2410`) is Appendix D1's; theme tokens are Appendix B's (`web/style.css:292`, `:346`, `:365`, `:417`).

### 1.5 High-contrast cards (`web/style.css:2846-2881`)

| Theme | Diamonds (`.suit-D`) | Clubs (`.suit-C`) |
|---|---|---|
| Original, Pool | `card-face-orange.png`, rim `card-rim-orange.png`, `--card-1: #f4a467`, `--card-2: #fdeee3` | `card-face-blue.png`, rim `card-rim-blue.png`, `--card-1: #79b2f4`, `--card-2: #e6f1fd` |
| Poker, Night, Focus | `card-face-orange-dark.png`, rim `card-rim-orange-dark.png`, `#9c6840`, `#2f2319` | `card-face-blue-dark.png`, rim `card-rim-blue-dark.png`, `#4c719c`, `#1c252f` |
| Night (override) | `card-face-orange-night.png`, rim `card-rim-orange-night.png`, `--card-1: #d48b53` | `card-face-blue-night.png`, rim `card-rim-blue-night.png`, `--card-1: #6498d4` |

The setting reaches every place a suit's color is used:

- The ripped five: `card-face-orange-ripped.png`, `-orange-dark-ripped.png`, `-orange-night-ripped.png` (`web/style.css:2899-2907`).
- The puzzle card, diamonds and clubs, per theme (`web/style.css:2938-2961`).
- The Ace of Clubs' golf club (`web/style.css:3207-3215`).
- Your Deck's suit headings (`web/style.css:10502-10517`) and a rule puzzle's inline cards (`.pz-card`, `web/style.css:11113-11128`).

Assets are in `web/assets/`. Appendix B and C1 own the faces.

### 1.6 Account sync

| Step | Behavior | Cite |
|---|---|---|
| Device-only keys | `DEVICE_PREFS = ["alerts", "turnAlerts", "queueAlerts", "casualAlerts", "recordAlerts", "inviteAlerts", "challengeAlerts", "dropAlerts"]` | `web/ui.js:443-445` |
| What is sent | `accountPrefs()`: every entry of `prefs` except `DEVICE_PREFS` (so it includes `patchSeen`, `autoQueueChosen`, `deck`, `tutorial`, and any unknown keys carried from storage) | `web/ui.js:460-462` |
| When a change is sent | `setPref(key, value)` stores locally, applies, and calls `onPrefsSaved` unless the key is device-only | `web/ui.js:453-458` |
| Sender | `pushPrefs()`: no-op for guests; debounced 400 ms; `POST /api/account/preferences` with `{ preferences }`; on success sets `session.preferences`; failures are swallowed (still saved locally) | `web/app.js:4708-4720`, hook at `:4730` |
| Reconcile | `syncPrefs()`: guests do nothing. If `session.preferences` exists, the account wins (`adoptPrefs`); otherwise this device's settings are pushed up. Then the deck: `loadDeck()` reads the settled `prefs.deck`, and if it changed and is not empty the tables are told (`syncDeck`); and if the account has settings but a different deck from the one now in force, the settings are pushed | `web/app.js:4721-4729` |
| When reconcile runs | Boot (`web/app.js:5747`) and right after Google sign-in (`web/app.js:4098`) | |
| `adoptPrefs(saved)` | Runs `unchosenEmotes` on a copy; takes a key only if it is a known `prefs` key or `autoQueueChosen`, is not device-only, and its value is not an object; then forces `autoQueue = false` if `autoQueueChosen` is not set; then sets `tutorial` to the **larger** of the device's and the account's; stores and applies. It does **not** push back | `web/ui.js:464-473` |
| Server | `POST /api/account/preferences` body `{preferences: dict}`; `401` `Sign in to save your settings to your account.` for guests; returns `{'saved': True}` | `server.py:332-333`, `:3961-3971` |
| Server validation | Flat dict; keys strings; values `str`/`int`/`float`/`bool` only, else `422` `Settings must be simple values.`; JSON longer than `PREFERENCE_LIMIT = 6000` characters → `422` `Too many settings to save.` (raised from 2000 to make room for `deck`) | `accounts.py:12`, `:105-116` |
| Server read | `GET /api/session` returns `preferences` (the saved dict, or `None` if never saved / guest) | `server.py:2303-2313`, `accounts.py:118-122` |

Pinned by `web/frontend.test.cjs:134`, `:1566` and `tests/test_table_extras.py:91`.

Patch-seen logic (touches two stores):

- `seenPatch()` (`web/app.js:1614-1624`): returns `golf-played-patch`; if absent but any of `golf-name` / `golf-avatar` / `golf-prefs` exists, returns `"earlier"`; else `null`.
- `markPatchSeen()` (`web/app.js:1625-1631`): writes `golf-played-patch = session.patch`; if signed in and `prefs.patchSeen !== session.patch`, `setPref("patchSeen", session.patch)`.
- `patchPopup()` shows only if none of these hold: already done this load, no `session.patch`, `seenPatch()` is null, `seenPatch() === session.patch`, `prefs.patchSeen === session.patch` (`web/app.js:1646-1649`). It is a sheet now, and putting it away in **any** way (Close, the shade, Escape, the controller's B) marks the patch seen (`closeSheet`, `web/app.js:760-766`). Pinned by `web/frontend.test.cjs:1189`.
- `patchChip()` (`web/app.js:1865-1874`): a first visit marks the patch seen and shows nothing. Chip text: `Updated to ${patch without trailing ".0"}: see what's new`.
- The Ranked split's recap is a "seen once" mark of the same kind but kept on the **server** (`POST /api/split/recap/seen`, `web/app.js:1703-1705`), so it is not shown again on another device (Appendix H).

### 1.7 Name and avatar

- Not part of `prefs`. Stored in `golf-name` / `golf-avatar` (§1.1) and mirrored on `session.username` / `session.avatar`.
- `name()` (`web/app.js:389-395`): the `#username` field's trimmed value, else `session.username`, else `Player`.
- `profileChosen()` (`web/app.js:407-413`): true once both keys exist; pregame screens then skip asking.
- Signed-in save goes to `POST /api/name` with `{ username, avatar }` and re-saves the returned name (`web/app.js:5472-5476`). Appendix A / I own the endpoint and the You tab, where the name is edited; it saves 700 ms after typing stops (`web/app.js:5489-5493`).
- A display name is at most **12** characters, counted as a person sees them (grapheme clusters: an emoji is one). Any field with `data-max-chars` is cut to its count as it is typed (`web/ui.js:799-812`). The server holds names to the same count (`tests/test_flags.py:429`).

### 1.8 Your Deck's storage (`web/board.js:414-456`)

`deckChoices` is `{ "<card>": "<design id>" }`. It is kept twice: in `prefs.deck` as a JSON **string** (so it passes the server's "simple values" rule and follows the account) and in `golf-deck` on the device.

- `loadDeck()`: if `prefs.deck` is not empty, that is the deck; else `golf-deck` is. If `prefs.deck` was empty and the device had one, it is moved into the settings with `setPref("deck", …)`. Then `golf-deck` is rewritten. Returns whether the deck changed.
- `equipSkin(card, id)`: sets or deletes the card's entry, writes both copies, and tells the server's tables (`syncDeck`).
- A design is worn only if it is for that card and its flag is earned (`equippedSkin`, `:443-446`); a choice that is not is kept, not erased.
- An account's deck wins over the device's when both exist. Pinned by `web/frontend.test.cjs:1566`.

### 1.9 "New setting" marks (`web/app.js:1987-2053`)

`NEW_SETTINGS = { notifications: ["casualAlerts", "dropAlerts", "challengeAlerts"] }`. A key in that list and not in `golf-settings-seen` is *new*. Marks, at each step of the way:

| Spot | Shows | Cite |
|---|---|---|
| The gear in the top bar | A red dot (no number) if anything is new **or** any notification is unread | `newBadgeState("gear")` `web/app.js:2012` |
| `Notifications` in Settings | The number of unread notifications; with none, a dot if a setting is new | `:2013` |
| `Preferences` tab of the Notifications page | A dot while a setting there is new | `:2014` |
| `History` tab | The number unread | `:2015` |

Opening Preferences marks all its new settings seen at once (the dots go) and puts a `NEW` pill on each of those rows for `NEW_PILL_MS = 5000` ms, after which the pill shrinks out (`scale 1 → 0.4`, `opacity 1 → 0`, 260 ms `ease-in`; at once with reduced motion). The pill sits **beside** the row, not in it, so a row greyed out by the main switch leaves it bright. Badge `aria-label`: `{n} unread notification(s)` or `Something new`; the pill is `aria-hidden`.

CSS: `.badge.new-dot` is a `1.4rem` circle, `top: 0.6rem; right: 0.4rem` on the gear, `top: -0.4rem; right: -0.2rem` on a button, `top: 0.1rem; right: calc(50% - 3rem)` on the strip, shadow `0.15rem 0.15rem 0 var(--shadow)` (`web/style.css:8574-8601`); `.flag-new.pref-new` `top: -1rem; right: -0.6rem; padding: 0.15rem 0.6rem 0.05rem; border-width: 0.25rem; font-size: 1.2rem` (`:8561-8573`). Pinned by `web/frontend.test.cjs:2754`.

Counts come and go through `showBadge` (§4.4).

### 1.10 Auto-accept (`web/app.js:1301-1333`)

With `prefs.autoAccept` on, a match found is *quiet* while `page !== "room"`: `shownQueue()` rewrites its status from `offer` to `waiting`, so the pill and Start a Game go on saying `In queue`, with no `Match found!`, no Accept and no `Waiting for …`. `autoAcceptOffer()` runs after each presence poll and posts the acceptance once per offer, only if the player is in the menus **and** the page is visible. If that request fails, the offer is shown after all, for its Accept button (`autoAcceptFailed`). If the other player declines, or the offer is called off, nothing is said: as far as the player knew, they were in the queue all along (`web/app.js:1551-1554`). At a table (a game against Golfbot, a puzzle, spectating) the offer is put to them as ever. Pinned by `web/frontend.test.cjs:2231` and `:2913`.

---

## 2. Haptics

### 2.1 API (`web/ui.js:556-765`)

| Function | Behavior | Cite |
|---|---|---|
| `haptic(kind = "tap")` | Returns if `!prefs.haptics`. Calls `padHaptic(kind)` (controller rumble, §5.11) **before** checking phone support. Returns if `!hapticsAvailable`. With the Vibration API: `navigator.vibrate(HAPTIC_PATTERNS[kind] \|\| HAPTIC_PATTERNS.tap)` in `try/catch`. Without it (iOS): `kind === "tap"` does nothing here (the tap is played by the native switch under the finger); every other kind calls `probeTick()` | `web/ui.js:635-650` |
| `probeTick()` | Lazily appends `<label class="haptic-probe" aria-hidden="true"><input type="checkbox" switch tabindex="-1"></label>` to `<body>` and calls `.click()` on the label, toggling the hidden switch from script | `web/ui.js:651-660` |
| `hapticFlurry(count, gap, delay = 0)` | Returns if `!prefs.haptics`. Calls `padDealRumble(count, gap, delay)`. Returns if `!hapticsAvailable`. After `delay` ms: with Vibration API, one call with the pattern `[7, max(1, gap − 7)]` repeated `count` times; on iOS, `count` calls of `haptic("snap")` spaced `gap` ms apart | `web/ui.js:662-675` |

### 2.2 Patterns (`HAPTIC_PATTERNS`, `web/ui.js:562-573`)

Values are `navigator.vibrate` arguments: a number is one vibration in ms; an array alternates vibrate, pause, vibrate, …

| Kind | Pattern (ms) | Meaning in source comments |
|---|---|---|
| `tap` | `8` | a button |
| `grab` | `12` | a card picked up |
| `snap` | `6` | a card notches onto a place it can go |
| `point` | `12` | a point going into the Rule Puzzle level's bar (added in 1.6.0) |
| `drop` | `14` | set down |
| `flip` | `10` | a card turned over |
| `turn` | `[18, 70, 18]` | your turn |
| `win` | `[14, 50, 14, 50, 30]` | |
| `lose` | `[40]` | |
| `tie` | `[16, 90, 16]` | |
| deal flurry | `[7, gap − 7] × count`; the deal uses `gap = 45`, `delay = 380` → 7 on, 38 off per card | `web/ui.js:668-669`, `web/board.js:1461` |
| level flurry | the same with `gap = 190`, `delay = 620`, one per point earned; only with motion reduced | `web/board.js:3266-3272` |
| notification | `[90, 70, 90]` (passed to `showNotification`, not `haptic`) | `web/sw.js:102`, `web/app.js:1977` |

An unknown kind falls back to `tap` (`web/ui.js:642`).

### 2.3 Event → pattern → call site (complete)

At the table:

| Event | Kind | Call site |
|---|---|---|
| Any click on `button, a.btn, summary` (Android path only) | `tap` | capture-phase click listener `web/ui.js:725-731` |
| Any button tap (iOS path) | system switch tick, no `haptic()` call | overlay `web/ui.js:702-722`; fallback `probeTick()` for buttons without an overlay `web/ui.js:754-762` |
| Controller picks a card up | `grab` | `grabCard` `web/board.js:4078` |
| Pointer drag lifts a card | `grab` | `beginDrag` `web/board.js:4259` |
| A move is staged (confirm step on) | `snap` | `stageMove` `web/board.js:4017` |
| Carried card (controller) snaps onto a target | `snap` | `carryBy` `web/board.js:4121` |
| Dragged card (pointer) enters a hot target | `snap` | `onBoardPointerMove` `web/board.js:4338` |
| Staged move confirmed | `drop` | `confirmStaged` `web/board.js:4035` |
| Carried card dropped on a target, confirm off | `drop` | `dropCarry` `web/board.js:4146` |
| Dragged card dropped, confirm off | `drop` | `onBoardPointerUp` `web/board.js:4399` |
| A flip is requested | `flip` | `flipMove` `web/board.js:3783` |
| Your turn begins, or you are asked for a Beggars guess; once per key `${state.id}\|${state.round}\|${g.turns}\|${g.phase === "setup"}\|${guessing}` | `turn` | `renderTags` `web/board.js:1766-1778` |
| Result title first shown for its key (by default `${state.id}\|${state.round}\|${state.status}`; a puzzle's and a race's results pass their own key) | `win` / `lose` / `tie` (mood `draw` → `tie`), or the caller's choice, which may be none | `resultTitle` `web/board.js:2604-2612`; callers `:2735`, `:2842`, `:3196`, `:3593-3594` |
| Cards dealt | flurry `(keys.length, 45, 380)` | `dealIn` `web/board.js:1461` |
| The Tutorial's lesson turns a move away (its bubble shakes, 360 ms) | `lose` | `tutorRefuses` `web/board.js:5141` |
| Beggars guess: the `save` switch is flipped | `snap` | `web/app.js:5414` |
| Rule Draft: a rule is picked | `snap` | `web/app.js:5432` |
| Puzzle rules: an add-on is ticked or unticked | `snap` | `web/app.js:5109` |

Rule puzzles and Puzzle Rush:

| Event | Kind | Call site |
|---|---|---|
| Each point earned lands in the level bar, one after another | `point` | `playPuzzleLevel` `web/board.js:3363` |
| The same with motion reduced (nothing flies) | flurry `(earned, 190, 620)` | `web/board.js:3272` |
| The level goes up | `win` | `web/board.js:3328` |
| Race countdown: each whole second | `tap` | `tickRace` `web/board.js:3028` |
| The race is on (the countdown goes; not with motion reduced) | `win` | `renderRace` `web/board.js:2960` |
| A race puzzle is marked: points earned / none | `snap` / `tap` | `renderRacePuzzle` `web/board.js:3178` |
| Race points land on your score | `snap` | `playRacePoints` `web/board.js:3128` |
| They put you into first place (two or more racing) | `win` | `web/board.js:3137` |

Menus and pages:

| Event | Kind | Call site |
|---|---|---|
| A home tab is arrived at by a swipe | `snap` | `adoptHomePage` `web/tabs.js:1096` |
| A Match history list is arrived at by a swipe | `snap` | `adoptHistoryList` `web/app.js:4500` |
| Start a Game opens (not on closing; not with motion reduced) | `snap` | `setStartOpen` `web/tabs.js:2239` |
| Your Deck: a card is picked up with a tap | `tap` | `deckTap` `web/tabs.js:2909` |
| Your Deck: a card is lifted to carry | `grab` | `liftDeckCard` `web/tabs.js:2947` |
| Your Deck: the carried card comes over one it can swap with | `snap` | `web/tabs.js:3036` |
| Your Deck: let go over one (then the swap's own `snap`) | `drop` | `deckDragEnd` `web/tabs.js:2983` |
| Your Deck: two cards swap | `snap` | `swapDeckCard` `web/tabs.js:2845` |
| Emote lifted in the emote editor | `snap` | `liftEmote` `web/app.js:2526` |
| Avatar wheel passes a notch (not the first paint) | `snap` | `stepWheel` `web/app.js:2925` |
| `Flag Complete!` sheet opens | `win` | `claimSheet` `web/tabs.js:3260` |
| A record changes hands: taken by you / from you | `win` / `lose` | `showRecordNews` `web/tabs.js:3335` |
| A finished split's recap opens, and you made its top three | `win` | `splitRecapSheet` `web/app.js:1763` |
| An emote is sent in a tournament's lobby or at its end | `tap` | `web/tournament.js:849`, `:856` |
| Debug card gallery double-tap flip | `flip` | `endGalleryDrag` `web/app.js:3981` |

With confirm on, a drop that stages a move plays `snap` (from `stageMove`), and `drop` plays later on Confirm.

### 2.4 The iOS Safari workaround, exactly as coded

iOS Safari has no `navigator.vibrate`. The source comment (`web/ui.js:557-561`) states that toggling a native switch (`<input type="checkbox" switch>`) makes the system play a tick, "and since iOS 26.5 only when a finger toggles it directly".

- Detection: `switchHaptics = !canVibrate && touchDevice && ("switch" in document.createElement("input") of type checkbox)` (`web/ui.js:582-589`).
- `hapticsInstall()` runs at load only when `touchDevice` (`web/ui.js:765`).
  - Vibration API present: installs the capture click listener in §2.3 and stops (`web/ui.js:724-733`).
  - Otherwise, if `switchHaptics`: sweeps the page with `hapticOverlay()` now, on the next animation frame after any DOM mutation (`MutationObserver` on `body`, `childList + subtree`), again 500 ms after the last mutation, on `resize`, and on any `toggle` event (`web/ui.js:735-751`, `:763`).
- `hapticOverlay(scope)` (`web/ui.js:702-722`): for every `button[type=button]:not(.avatar):not(.emote-choice)`:
  - If `inScroller(button)` → remove any existing overlay (a native switch would claim the touch and block scrolling).
  - Else append, as the button's last child: `<input type="checkbox" switch class="haptic-switch" tabindex="-1" aria-hidden="true">` with inline `clip-path: inset(0 round <the button's computed border-radius>)`.
- `inScroller(element)` (`web/ui.js:681-697`) walks ancestors up to `body`, at each one in this order: true if it has `overflow-y` `auto`/`scroll` and `scrollHeight > clientHeight + 1`, or the same for `overflow-x`; **false** if it is `position: fixed` (the home screen's dock, pinned and not scrolling itself); false at `.board` ("the table never scrolls"). With none of those met: true for anything inside a `.page`, **whether or not that page scrolls just now**, else true if the document itself scrolls (`scrollHeight > innerHeight + 1`). So on every page, only the dock's buttons carry an overlay; the page's own tick through `probeTick()`.
- Overlay CSS (`web/style.css:5835-5872`): `.haptic-switch { position: absolute; top: 0; left: 0; z-index: 6; width: 100%; height: 100%; margin: 0; opacity: 0; cursor: pointer; -webkit-tap-highlight-color: transparent; touch-action: manipulation }`; `.slot > .haptic-switch, .home-dock .haptic-switch { touch-action: none }` (a card is dragged; the dock is swiped sideways to turn the page); hidden (`display: none`) under `.no-haptics` and inside disabled buttons; `.haptic-probe { position: fixed; left: -99rem; top: 0; opacity: 0; pointer-events: none }`. The comment requires the switch to keep its native appearance (opacity, not `display`/`appearance`) or the tick is lost.
- Buttons left without an overlay tick on click through `probeTick()` if `prefs.haptics` (`web/ui.js:754-762`).
- Non-tap kinds on iOS all call `probeTick()` — one identical system tick each. The duration arrays in §2.2 have no effect on iOS.
- The tap guard in §4.2 exists partly because of these switches ("the haptic switches would otherwise toggle when a finger is dragged across them", `web/ui.js:493-496`). The document click handler treats a click with `event.detail === 0` on a slot as keyboard activation, and notes that a tap on the haptic switch also clicks with no detail (`web/app.js:5025-5030`). Your Deck ignores the probe's scripted clicks, which would otherwise put down the card just picked up (`web/tabs.js:2911-2915`).

---

## 3. Device and feature detection

Two places read the user agent now (`navigator.userAgent`): `safariEngine` (`web/ui.js:575-579`) and `inAppBrowser()` (`web/app.js:4014-4032`). Nothing uses `navigator.platform`, `maxTouchPoints` or `ontouchstart`.

| Check | Expression | Gates | Cite |
|---|---|---|---|
| Touch device | `touchDevice = matchMedia("(pointer: coarse)").matches` (evaluated once at load) | `hapticsInstall()`; `hapticsAvailable`; the `Controller: trigger drag` row (`PAD.connected \|\| !touchDevice`); `buzzTurnNotification()`; the `On Android` panel | `web/ui.js:574`, `:765`; `web/app.js:1912`, `:1969`, `:2217` |
| Safari's engine | `safariEngine`: the agent matches `/AppleWebKit/` and either no `/Chrome\|Chromium\|Edg\//`, or `/iPhone\|iPad\|iPod/` | No `On Android` panel on an iPhone; a home page fades in without the blur other engines get (`blur(6px) → 0`) | `web/ui.js:575-580`; `web/app.js:2217`; `web/tabs.js:413-439` |
| Vibration API | `canVibrate = typeof navigator.vibrate === "function"` | Android vs iOS haptic path | `web/ui.js:581` |
| Native switch | `"switch" in <input type=checkbox>` | `switchHaptics` (§2.4) | `web/ui.js:582-589` |
| Haptics available | `hapticsAvailable = (canVibrate && touchDevice) \|\| switchHaptics` | The `Haptics` settings row; phone vibration (not controller rumble) | `web/ui.js:590`, `web/app.js:1909` |
| Keyboard in use | A `keydown` without meta/ctrl/alt adds `html.keyboard`; any `pointerdown` removes it (both capture phase) | Focus rings: `:root.keyboard :focus-visible { outline: 0.3rem solid var(--p1); outline-offset: 0.3rem }`; `:root:not(.keyboard) :focus-visible { outline: none }`; `:root.keyboard .field:focus-within { outline: 0.3rem solid var(--p1); outline-offset: 0.2rem }` | `web/ui.js:476-490`; `web/style.css:775-784`, `:1341-1344` |
| Debug server | `document.documentElement.dataset.debug !== undefined` | The `freemmr` emote, extra Your Deck designs, the Debug rows in Settings, the table's debug menu | `web/app.js:117`, `:2367`, `:2614`; `web/board.js:398-411` |
| Display font ready | `document.fonts.load('700 64px "Golf Rough Seurat 56"', "Gof")` raced against 4000 ms | `logoReady`; removes `.pending` from `.logo` | `web/ui.js:771-783` |
| First-page fonts ready | The two type faces and seven of the stickers' rough cuts, raced against 1500 ms | The first page is not drawn before | `web/app.js:5704-5709` |
| Standalone / PWA | `homeScreenApp = () => navigator.standalone === true \|\| matchMedia("(display-mode: standalone)").matches` | Which panels the Notifications page shows (§6.6); `inAppBrowser()` is null | `web/app.js:2159`, `:4021` |
| Install offer | `beforeinstallprompt` is caught and kept; `appinstalled` clears it | The `Add to Home Screen` button (§6.6) | `web/app.js:2175-2182` |
| Another app's browser | `inAppBrowser()`: the agent names Messenger, Facebook, Instagram, Snapchat, TikTok, LINE, X, LinkedIn or Pinterest, or is an iPhone web view with no browser's name (`this app`) | Google sign-in is refused there, so the player is sent to Safari or Chrome (Appendix D2 / H) | `web/app.js:4014-4032`; pinned by `web/frontend.test.cjs:2096` |
| Connection | `offlineNow = () => navigator.onLine === false \|\| siteOut` (`siteOut`: the last request never reached the site) | Everything offline (Appendix J) | `web/offline.js:25-33` |
| Data saver | `navigator.connection?.saveData` | The offline kit is not downloaded | `web/app.js:5787`; `web/offline.js:56` |
| Reduced motion | `reducedMotion.matches` = the device's `(prefers-reduced-motion: reduce)` **or** `prefs.reduceMotion` (live) | Springs jump to target; kicks, flyers, glides and tear animation skipped (§9.5) | `web/motion.js:5-11` |
| A phone saving its battery | The median of 24 frame gaps `> 24` ms, in two readings running; measured 1.5 s and 3 s after load, every 20 s, and 600 ms after the page is shown again, only while nothing moves | `html.low-fps`: stickers stop drifting, cards do not pop in (`web/style.css:9617-9628`) | `web/tabs.js:199-231` |
| Push support | `pushSupported = () => "serviceWorker" in navigator && "PushManager" in window && "Notification" in window` | `subscribeAlerts`, `dropAlerts`, `buzzTurnNotification` | `web/app.js:1928` |
| Share sheet | `navigator.share` | Invite links are shared, else copied | `web/app.js:5640-5649` |
| Page away | `pageAway = () => document.visibilityState === "hidden" \|\| !document.hasFocus()` | `hidden` / `visible` messages on the table socket (§6.4) | `web/app.js:3552` |
| Narrow screen | `matchMedia("(max-width: 699px)")` | Spectator emote bubbles: one per side | `web/board.js:2235` |
| Room beside the table | `(min-width: 900px) and (min-aspect-ratio: 1/1)` | The friends panel at the table is drawn and refreshed (every 20 s) | `web/board.js:572-574`, `:614-626`; `web/style.css:9297` |
| Mouse pointer | `event.pointerType === "mouse"` | Controller hand-back (§5.2); Appendix C2 owns the board uses | `web/gamepad.js:753` |
| Wheel over an emote strip | A vertical `wheel` scrolls it sideways and adds `html.wheeled` (its snapping off) until the screen is next touched | Emote menus | `web/board.js:2346-2363`; `web/style.css:4033-4034` |
| Hover-capable | CSS `@media (hover: hover)` (2 blocks) and `(hover: hover) and (pointer: fine)` (2 blocks) | Hover styles only | `web/style.css:1211`, `:8206`; `:3936`, `:4060` |
| Wide screen | CSS `@media (min-width: 760px)`, **by width alone** | The wide table and its action bar: a tablet, or a phone on its side, has it too (at 1.4.0 it also needed `hover`) | `web/style.css:6272-6283` |
| Finger | CSS `@media (pointer: coarse)` | The page under a pop-up cannot scroll | `web/style.css:5503-5508` |

**Dead:** the class `safari-touch` is put on `<html>` (`web/ui.js:580`) and no stylesheet rule or script uses it.

---

## 4. Everything else in `ui.js`

### 4.1 Function inventory

| Symbol | One-line behavior | Owner | Cite |
|---|---|---|---|
| `dateLabel(at, options)` | `at` is unix seconds. `ago = max(1, floor(now − at))`. If `ago <= 86400`: `"{n} second(s) ago"` under 60 s, `"{n} min(s) ago"` under 3600 s, else `"{n} hour(s) ago"` (plural `s` unless `n === 1`; 86400 s reads `24 hours ago`). Older: `new Date(at * 1000).toLocaleDateString(undefined, options)` | E | `web/ui.js:8-15`; test `web/frontend.test.cjs:1437` |
| `e(value)` | HTML-escapes `& < > " '` to `&amp; &lt; &gt; &quot; &#39;`; `null`/`undefined` → `""` | E (not needed natively) | `web/ui.js:17-24` |
| `idleEpoch`, `idleSeen`, `idleStyle(seed)` | Per-sticker idle drift variables from a seeded generator | **B** | `web/ui.js:31-51` |
| `booted()` | Removes class `booting` from `<html>`, revealing `#backdrop` (`:root.booting #backdrop { visibility: hidden }`, `web/style.css:913-915`). Called on the first page shown (`web/app.js:627`), on board mount (`web/board.js:632`), after 800 ms regardless (`web/app.js:5719`), and on boot failure (`web/app.js:5790`) | E | `web/ui.js:64-66` |
| `GRAIN`, `grainHash`, `grainNoise`, `roughPath`, `roughLayers`, `ROUGH_CUTS`, `ROUGH_TEXT`, `roughCut`, `roughCuts` + observer | The stickers' rough paper edge, on icons and sticker text | **B** | `web/ui.js:67-230` |
| `icon(name, size, opts)` | SF Symbol as a sticker SVG | **B** | `web/ui.js:231-249` |
| `glyph(name, size)` | Plain single-color symbol | **B** | `web/ui.js:252-254` |
| `textSymbol(name, cls, label)` | Symbol sized in ems in the text color; with a label it gets `role="img" aria-label`, otherwise `aria-hidden="true"` | **B** | `web/ui.js:261-271` |
| `youStar()` | `textSymbol("star.fill", "you-star", "you")` — the star before your own name; accessible name `you` | **B** (a11y note in §9) | `web/ui.js:273` |
| `friendMark()` | `textSymbol("figure.2", "you-star friend-mark", "friend")` — the two figures before a friend's name; accessible name `friend` | **B** | `web/ui.js:275` |
| `isFriendId(id)`, `nameMark(id, self)` | What goes before a player's name: the star if it is you, the two figures if a friend (by player id, against the friends list already fetched), else nothing | H | `web/ui.js:277-283` |
| `shadowVars(degrees, mirrored)` | Counter-rotated shadow offsets | **B** | `web/ui.js:290-296` |
| `tilted(name, size, opts)` | Icon with the design's static tilt | **B** | `web/ui.js:299-303` |
| `stickerText(text, opts)` | Sticker text, optionally per character | **B** | `web/ui.js:306-316` |
| `arcText(text, key)` | Sticker letters on a gentle arch (every title on the same circle, radius 30 em); the letters are `aria-hidden`, so the heading that holds them carries the words as `aria-label` | **B** | `web/ui.js:323-338` |
| `prefs`, `THEMES`, `unchosenEmotes`, `applyPrefs`, `DEVICE_PREFS`, `onPrefsSaved`, `storePrefs`, `setPref`, `accountPrefs`, `adoptPrefs` | Preferences | E, §1 | `web/ui.js:340-474` |
| `PUZZLE_CARDS`, `PUZZLE_SKINS`, `FLAG_LOCKED`, `myFlags`, `flagUnlocked(kind, id)` | What a flag holds back (emotes as `word`, themes, card designs) and whether it is yours. Unknown to the list = free | H; used in §1 | `web/ui.js:384-399` |
| Keyboard-vs-pointer listeners | `html.keyboard` class | E, §3 | `web/ui.js:476-490` |
| Tap guard (`lastPress`, `pressControl`, `controlDoes`, `pressedControl`, four listeners) | See §4.2 | E | `web/ui.js:492-554` |
| `HAPTIC_PATTERNS`, `touchDevice`, `safariEngine`, `canVibrate`, `switchHaptics`, `hapticsAvailable`, `haptic`, `probeTick`, `hapticFlurry`, `inScroller`, `hapticOverlay`, `hapticsInstall` | Haptics | E, §2 | `web/ui.js:556-765` |
| `showBadge(badge, count, key)` | See §4.4 | E | `web/ui.js:592-632` |
| `logoReady` + font IIFE | Logo hidden (`.pending`) until the display font loads or 4000 ms pass | E, §3 | `web/ui.js:767-783` |
| `LOGO_CLUB` | Inline SVG of the golf club standing in for the logo's "l"; `viewBox="0 0 39 138"`; head-down (`rotate(180 17.7 67.4)`); colors `--club-fill` / `--club-stroke`, with a wider 20-unit outline under the design's own | **B** (asset) | `web/ui.js:784-789` |
| `logoHtml()` | `<a class="logo[ pending]" href="." data-nav="home" aria-label="Golf home">` with letters `G` (width `62.797` design px, fill `var(--p1b)`, stroke `var(--p1)`, tilt `−4°`), `o` (`45`, `var(--p3b)`/`var(--p3)`, `0°`), the club, `f` (`42.571`, `var(--fw3)`/`var(--fw)`, `8°`). Widths are divided by 10 to give rem. Tapping it navigates home | **B** for drawing; note the tap target and label here | `web/ui.js:790-794` |
| `puzzleMargin(n)` | A margin with its sign: `-5`, `0`, `+3` | F | `web/ui.js:797` |
| `graphemes(text)` + `input` listener | The 12-character name limit (§1.7) | E | `web/ui.js:799-812` |

### 4.2 Tap guard (`web/ui.js:492-554`)

A click activates a control only if the press began and ended on the same control without traveling.

- `pressControl(target)` = `target.closest("button, a, summary, label")`.
- `pointerdown` (capture): records `{ id, control, x, y, moved: false, ended: 0 }`.
- `pointermove` (capture): for the same pointer, before it ends, `moved = true` once it has traveled more than **12 px** (Euclidean) from the press point.
- `pointerup` / `pointercancel` (capture): records `ended = performance.now()`; `pointercancel` also sets `moved = true` ("it turned into a scroll").
- `click` (capture): ignored when there is no recorded press or the event is not trusted (keyboard and scripted clicks pass). If the press ended more than **700 ms** ago, the click passes. Otherwise, if `moved`, or the click's control is not the press's, → `stopImmediatePropagation()` + `preventDefault()`.
- **The same control** (`pressedControl`, `:502-506`): the very element; or, when the pressed one has been drawn again under the finger (it is no longer in the page), one of the same tag with the same `data-*` attributes. So a tap on Rematch counts though the other player readied up in that instant and the button became Accept rematch. Pinned by `web/frontend.test.cjs:2293`.

Porting note: what must be reproduced is the last point: an update that replaces a control mid-press must not lose the tap if the control still does the same thing, and must drop it if it does not.

### 4.3 Pop-ups hold the page still

`popupOpen()` is true while a sheet, a `<dialog>` or a `.modal-shade` is up (`web/app.js:716-717`). Then a vertical touch or wheel scrolls only what is inside the pop-up that can still move that way; anything else, including a swipe on the dim around it, goes nowhere (`web/app.js:729-759`). Sideways swipes are left alone.

### 4.4 Badges that count (`showBadge`, `web/ui.js:592-632`)

Used for the queue counts on Play and Start a Game, friend requests, Watch's count, Aces' changes, Your Deck's new designs and the notification marks. `key` names the count, so a badge drawn afresh with the number it already showed does not animate.

| Change | Motion | Duration / easing |
|---|---|---|
| Comes up (was hidden, or on its way out) | `scale 0.2 → 1.2 (60%) → 1`, `opacity 0 → 1` | 420 ms `cubic-bezier(0.34, 1.56, 0.64, 1)` |
| The number changes | `scale 1 → 1.28` and `rotate −6deg` at 35%, back | 380 ms, same easing |
| Goes to zero | keeps its old number: `scale 1 → 1.12 (30%) → 0.2`, `opacity → 0`, then hidden | 260 ms `ease-in` |

With motion reduced, or on the first paint at zero, it changes at once.

---

## 5. Controller support (`web/gamepad.js`)

The controller's own code is almost untouched since 1.4.0 (one line: B closes a lobby's emote menu). What changed is the pages it walks: the home screen is five tabs now, and most of its quick-action stickers are gone (§5.7, §5.15).

### 5.1 Model

"A controller drives the same elements a finger does. A cursor glides between everything on screen that can be pressed; on the table it rides the cards, so picking a card up and placing it works exactly like tap-then-tap." (`web/gamepad.js:2-21`).

State object `PAD` (`web/gamepad.js:23-39`):

| Field | Meaning |
|---|---|
| `connected` | Any controller is connected. Drives `html.pad-on` |
| `active` | The controller is the input method in use right now. Drives `html.pad` and the cursor |
| `focus` | The element under the cursor |
| `key` | Identity string of the focused control, to find it again after a re-render (§5.5) |
| `rect` | Last on-screen rect of the focus |
| `scope` | The top-most layer the cursor is confined to (§5.4) |
| `page` | Page name when focus was set |
| `memory` | `WeakMap` scope → control last focused in it |
| `buttons` | Last polled down-state per button name |
| `repeat` | Next repeat time per direction |
| `family` | `"xbox"` (default) \| `"playstation"` \| `"nintendo"` |
| `held` | Whether the "you are holding a drawn card" auto-select has run for this hold (§5.8) |
| `frame` | `requestAnimationFrame` handle of the poll loop; `0` when stopped |
| `placed` | Last cursor geometry string; `""` when the cursor is not shown |
| `back` | Where the cursor was before it jumped to Confirm |
| `gap`, `clock`, `wakeLock` | Set lazily: cursor padding in px; last poll time; screen wake lock |

Two root classes:

| Class | When | Effect |
|---|---|---|
| `html.pad-on` | `PAD.connected` (`padConnected`, `web/gamepad.js:705-710`) | `.pad-key` badges become visible. **Dead:** `:root.pad-on .split .btn.tile { font-size: 1.85rem }` (`web/style.css:1251-1253`), as no page draws a `.tile` button any more, and the page-width variables at `web/style.css:3838-3845`, used only by the dead `.nav-float` rules (F1) |
| `html.pad` | `PAD.active` (`padEnter` / `padLeave`, `web/gamepad.js:494-512`) | `:root.pad, :root.pad * { cursor: none }` (`web/style.css:3789-3792`); the cursor is drawn |

### 5.2 Connection, activation, hand-back

| Event | Behavior | Cite |
|---|---|---|
| `gamepadconnected` | `PAD.family = padFamily(event.gamepad.id)`; `padStart()` → `padConnected(true)` and start the poll loop if not running; toast `Controller connected.` | `web/gamepad.js:733-741` |
| `gamepaddisconnected` | If no pad remains connected: `padConnected(false)`; `padLeave()` | `web/gamepad.js:742-747` |
| Poll finds no connected pads | `PAD.frame = 0` (loop stops); `padConnected(false)`; `padLeave()` | `web/gamepad.js:629-634` |
| First button press or direction while not active | `padEnter()` then `padTrack()` and return: "the first press only wakes the cursor, so nothing is pressed by surprise" | `web/gamepad.js:669-674` |
| `padEnter()` | `active = true`; `scope = null` (focus is re-picked for what is on screen); add `html.pad`; `padLabelKeys()` | `web/gamepad.js:494-500` |
| `padLeave()` | `active = false`; remove `html.pad`; un-highlight a focused slot (`scale: 1, lift: 0`); `cancelCarry()` if a board exists; `focus = null`, `back = null`, `placed = ""`; hide the cursor | `web/gamepad.js:501-512` |
| Any `pointerdown` (capture) | `padLeave()` | `web/gamepad.js:749` |
| `pointermove` with `pointerType === "mouse"` and `abs(movementX) + abs(movementY) > 2` (capture) | `padLeave()` | `web/gamepad.js:750-757` |
| Page hidden | The loop keeps scheduling but does nothing (`if (document.hidden) return`) | `web/gamepad.js:635-636` |
| Screen wake lock | While `PAD.connected && document.visibilityState === "visible"`: `navigator.wakeLock.request("screen")`; released otherwise; re-taken on `visibilitychange`; refusal is ignored | `web/gamepad.js:717-732` |

`padConnected(true)` is only reached from `gamepadconnected`; there is no scan for already-connected pads at page load.

### 5.3 Polling loop (`padPoll`, `web/gamepad.js:628-703`)

Runs once per animation frame while a pad is connected. Per frame:

1. `gamepads` = all connected pads. All pads are merged: `held(i)` is true if **any** pad has `buttons[i].pressed` or `buttons[i].value > 0.5`; `axis(i)` is the value with the largest magnitude across pads.
2. Buttons (`PAD_BUTTONS`, §5.6): a press is the rising edge (`down && !PAD.buttons[name]`). The falling edge of `rt` is recorded; if active, `padTrigger(false)` is called.
3. Directions (`PAD_DIRECTIONS`, §5.6): down if the D-pad button is held or the left-stick axis exceeds **0.6** in that direction. On first down: emit a move and set the next repeat to `now + 360` ms (`PAD_FIRST_REPEAT`). While held: emit again whenever `now >= repeat`, then `repeat = now + 130` ms (`PAD_REPEAT`). Released: `repeat = 0`. (`web/gamepad.js:89-90`, `:651-661`)
4. If anything was pressed or moved:
   - Family: `user` = the first pad with any button pressed, else `gamepads[0]`; if `padFamily(user.id)` differs from `PAD.family`, switch and redraw badges.
   - If not active: wake only (§5.2).
   - Else: `moves.forEach(padMove)` then `presses.forEach(padPress)` (moves first).
5. If not active, stop here.
6. `seconds = min(0.05, (now − PAD.clock) / 1000)`.
7. If on the table, a card is carried, and scope is `document.body`: `padCarry(clamp(axis(0) + right − left, −1, 1), clamp(axis(1) + down − up, −1, 1), seconds)` where `right/left/down/up` are 1 when D-pad buttons 15/14/13/12 are held (§5.9).
8. Scroll: `scroll = axis(3)` (right stick vertical). If `abs(scroll) > 0.2`: `scroller.scrollBy(0, scroll * 18)` per frame. Scroller: the `.sheet` inside the sheet root when the scope is the sheet; the dialog when the scope is a dialog; `.summary` when on the table; otherwise `document.scrollingElement`.
9. `padTrack()` (§5.8).

Thresholds in one place:

| Quantity | Value | Cite |
|---|---|---|
| Analog button "pressed" | `value > 0.5` | `web/gamepad.js:638` |
| Left stick as a direction | `> 0.6` | `web/gamepad.js:652` |
| First repeat delay | `360` ms | `web/gamepad.js:89` |
| Repeat interval | `130` ms | `web/gamepad.js:90` |
| Carry dead zone | `0.18` (radial) | `web/gamepad.js:325` |
| Carry speed at full tilt | `48 rem` per second | `web/gamepad.js:329` |
| Frame time cap | `0.05` s | `web/gamepad.js:680` |
| Right-stick scroll dead zone | `0.2` | `web/gamepad.js:691` |
| Scroll speed | `axis × 18` px per frame | `web/gamepad.js:700` |
| Mouse movement that hands control back | `> 2` px (Manhattan, per event) | `web/gamepad.js:753` |

### 5.4 Scope: the layer the cursor stays inside (`padScope`, `web/gamepad.js:180-191`)

First match wins:

1. `dialog[open]` (invitations, the leave prompt, void offers, the patch popup)
2. `.modal-shade`
3. the sheet root `#sheet`, if not hidden
4. `.emote-pop:not(.summary-emotes)` (the table's emote menu, and a lobby's)
5. `.summary`
6. `document.body`

`padOnTable()` = `page === "room" && !!state?.game && !!board.el?.isConnected` (`web/gamepad.js:209-210`). Throughout §5, "at the table" means `padOnTable() && PAD.scope === document.body`. With the results summary showing, the scope is `.summary`, so table button rules do not apply and the summary's own tagged buttons do.

### 5.5 What can be focused

- Selector: `PAD_FOCUSABLE = "button, a[href], input:not([type=hidden]), select, summary"` (`web/gamepad.js:88`).
- `padBox(el)`: the enclosing `label.field` if any, else the element — a field's whole pill is the target (`web/gamepad.js:134-136`).
- `padUsable(el)` (`web/gamepad.js:167-178`) — all must hold: connected to the document; not `disabled`; not inside `[inert]` or `[hidden]`; not a `.haptic-switch`; if it is a `.slot`, not `.empty` and its `data-ref` does not start with `["under"`; its box is at least `2 × 2` px; computed `visibility` is not `hidden`.
- `padCandidates(scope)` (`web/gamepad.js:192-198`): all usable focusables in the scope; if any is `.slot.held` (a drawn card is in hand), slots whose ref starts with `["draw"` are removed ("a drawn card lies on top of the go-fish pile, so the pile is out of reach").
- `padKey(el)` (`web/gamepad.js:199-208`): `[tagName, JSON.stringify(dataset), id, name, href, aria-label].join("|")`.
- `padWheel(el)` (`web/gamepad.js:212-215`): an avatar reached from elsewhere resolves to the avatar with `aria-checked='true'` in the same wheel.
- `padDefault(scope)` (`web/gamepad.js:216-233`): at the table, your own hand's first slot with class `can-act`, else your first slot. Otherwise the first candidate that is not inside `.topbar` / `.sheet-head` and is not `[aria-label='Back']` / `[data-setup-back]`; else the first candidate; passed through `padWheel`.
- `padRecover(scope)` (`web/gamepad.js:235-249`), used when the focused element is gone: (1) a candidate with the same `padKey`; (2) if still on the same page and a last rect is known, the candidate whose center is nearest the old center (through `padWheel`); (3) `padDefault`.
- Scope memory: on a scope change, the control remembered for that scope is used if still usable, else `padRecover` (`web/gamepad.js:572-576`).

### 5.6 Raw input mapping

`PAD_BUTTONS` (`web/gamepad.js:40`) — W3C "standard" gamepad indices:

| Name | Index | Xbox label | PlayStation label | Nintendo label |
|---|---|---|---|---|
| `a` | 0 (bottom face) | `A` | `✕` | `B` |
| `b` | 1 (right face) | `B` | `○` | `A` |
| `x` | 2 (left face) | `X` | `□` | `Y` |
| `y` | 3 (top face) | `Y` | `△` | `X` |
| `lb` | 4 | `LB` | `L1` | `L` |
| `rb` | 5 | `RB` | `R1` | `R` |
| `lt` | 6 | `LT` | `L2` | `ZL` |
| `rt` | 7 | `RT` | `R2` | `ZR` |
| `select` | 8 | `View` | `Create` | `−` |
| `start` | 9 | `Menu` | `Options` | `+` |

Labels are `PAD_GLYPHS` (`web/gamepad.js:42-47`); they are used as the badge `title` and as `aria-label` in the help list. Nintendo pads "report by position too, so the bottom button is their B".

`PAD_DIRECTIONS` (`web/gamepad.js:41`) — `[D-pad button, stick axis, sign]`:

| Direction | D-pad button | Left-stick axis × sign |
|---|---|---|
| `up` | 12 | axis 1 × −1 |
| `down` | 13 | axis 1 × +1 |
| `left` | 14 | axis 0 × −1 |
| `right` | 15 | axis 0 × +1 |

Other axes: axis 3 = right stick vertical (scroll). Axis 2 (right stick horizontal) is unused. Buttons 10, 11 (stick clicks) and 16 (home) are unused.

### 5.7 Button → action, by context

Order of evaluation in `padPress(name)` (`web/gamepad.js:412-491`):

1. At the table with a card carried or a move staged: only `a`, `b`, `rt`, `select` act; everything else is ignored.
2. At the table with a staged move that is not `ready`: everything but `b` is ignored. (`stageMove` sets `ready: true` at once, `web/board.js:3981`.)
3. **Not** at the table, for any button except `a` and `b`, and unless the focus is a `<select>` and the button is `lb`/`rb`: if the scope contains a quick-action tag for this button whose control is usable (`padShortcut`, first in document order), the cursor moves to that control and activates it. Done.
4. Otherwise the per-button rule below.

| Button | At the table (no carry, nothing staged) | Card carried | Move staged | Menus, pages, sheets, dialogs, results |
|---|---|---|---|---|
| D-pad / left stick | Move the cursor (§5.8) | Steers the card freely (§5.9); cursor does not move | **Any direction cancels the staged move** (`padUnstage`) | Move the cursor |
| Right stick (vertical) | Nothing (the table does not scroll; with the results showing, the scope is `.summary`, which is the last column) | nothing | nothing | Scrolls the sheet's `.sheet`, the dialog, the results `.summary`, or the page (§5.3) |
| `a` | `padActivate(focus)` | Drop the card (`padDrop`) | Cursor is on Confirm (§5.8), so this confirms | `padActivate(focus)` |
| `b` | Clear the selection, if any | `cancelCarry()` — card returns | `padUnstage()` | See "Back" below |
| `x` | If `legal.discard && !busy`: `playMove("discard", {}, { from: ["held", null], to: ["discard", null], label: "discard" })` | ignored | ignored | Tagged control if one exists (step 3); else nothing |
| `y` | If `legal.draw && !busy`: `move("draw")` | ignored | ignored | Tagged control; else nothing |
| `lb` | Flip the card under the cursor: if the focus is a slot and `canFlip(ref) && !busy` → clear selection, `flipMove(ref)`; if it cannot flip → `popSlot(el, 0.3)`; focus not a slot → nothing | ignored | ignored | Tagged control; else focused `<select>` steps −1; else previous avatar |
| `rb` | `padSwap()` if `!busy` (below) | ignored | ignored | Tagged control; else focused `<select>` steps +1; else next avatar |
| `lt` | `cycleOpponent(1)` | ignored | ignored | Tagged control; else nothing |
| `rt` | Pick up the focused card (`grabCard`) if the focus is a slot | hold mode: release drops; toggle mode: next press drops | ignored | Nothing (requires the table and body scope) |
| `select` | Opens the rules sheet for the viewer (`openRulesSheet(state.viewer)`) | same | same | Nothing carries its tag now (at 1.4.0, home's Resume did). While a game exists on the page, toggles the rules sheet (open if the sheet is hidden, close if a sheet is showing); else nothing |
| `start` | Clicks `[data-game-menu]` (table menu) | ignored | ignored | Tagged control (the gear on the home screen); else: sheet open → `closeSheet()`; else click `[data-game-menu], [data-settings]` if present; else `settingsSheet()` ("pages with Back in the corner have no gear: Start still opens Settings") |

`padActivate(el)` (`web/gamepad.js:384-389`):

| Focus | Action |
|---|---|
| `.slot` | `tapSlot(JSON.parse(el.dataset.ref), el)` — identical to a tap |
| `<select>` | Step to the next option, wrapping, and dispatch a bubbling `change` (`padCycleSelect`, `web/gamepad.js:378-383`) |
| `<input>` that is not a checkbox or radio | `el.focus()` (brings up the keyboard) |
| anything else | `el.click()` |

Back (`padBack`, `web/gamepad.js:390-411`), first match wins:

| Situation | Action |
|---|---|
| Scope is a `<dialog>` | Click the `b`-tagged control in it; else `[data-social-close], [data-queue-hide]`; else nothing |
| Scope is `.modal-shade` | Nothing ("a choice the game is waiting on") |
| A sheet is open | `closeSheet()` |
| A lobby's emote menu is open (a table's waiting room, or a tournament's lobby) | `closeLobbyEmotes()` (`web/gamepad.js:396`; `web/app.js:295`) |
| On the table with the emote pop open | Close it (`board.emotesOpen = false; renderEmotes()`) |
| On the table | Staged → `padUnstage()`; else carried → `cancelCarry()`; else clear a non-empty selection; then stop |
| Elsewhere | Click the `b`-tagged control in scope; else `[aria-label='Back'], [data-setup-back]` inside `#app` |

Swap (`padSwap`, `web/gamepad.js:364-377`):

1. If `actionAllowed("swap")` with the current selection → `barAction("swap")`.
2. Else take the card under the cursor. If the focus is not a slot → nothing. If it is a slot that is not the viewer's own (`ref[0] !== state.viewer`) → `popSlot(el, 0.3)`.
3. Else try a selection: if exactly one card is already selected and it is a different card → `[selected, this]`; otherwise `[this]`. If `actionAllowed("swap")` now → paint the selection and `barAction("swap")`. If not → restore the old selection and `popSlot(el, 0.3)`.

`popSlot(slot, 0.3)` is the refusal wiggle: a spring kick of `scale: 2.6 × 0.3` and `lean: (random − 0.5) × 90 × 0.3` (`web/motion.js:243-248`).

Avatar stepping with `lb` / `rb` (`web/gamepad.js:467-474`): takes the checked avatar's previous / next sibling; at either end nothing happens; `pickAvatar(next.dataset.avatar)`; the cursor follows only if it was resting on an avatar. Pinned by `web/frontend.test.cjs:478`. **Quirk:** the wheel is looked for anywhere in the page (`root.querySelector(".avatar[aria-checked='true']")`), and the home screen keeps its other tabs built but unseen (`web/tabs.js:234-260`, `web/style.css:7203-7218`). So with the You tab built, LB / RB on any other home tab (and with no tagged control for them there) change your avatar with nothing on screen to show it, and save it (`pickAvatar`, `web/app.js:2962-2972`).

Text fields: there is **no** explicit suspension of controller input while a field has focus. `a` focuses a text input; moving the cursor to any other element blurs whatever has DOM focus (`web/gamepad.js:257-258`); directions and buttons keep acting on the cursor throughout. Touching the screen hands control back (§5.2).

Quick-action tags present in the UI (`padTag(key, place)`, `web/gamepad.js:109-111`, emits `<kbd class="pad-key pad-tag[ under]" data-key="…" aria-hidden="true">`):

| Screen | Button → control (label verbatim) | Cite |
|---|---|---|
| Home (every tab) | `start` (under the gear) → `Settings`. Nothing else: Start a Game's buttons, the tab bar, the daily puzzle and the rest carry no tag | `web/app.js:786` |
| Every sub-page | `b` → `Back`; `x` → `Refresh` where present | `web/app.js:825`, `:832` |
| Every sheet | `b` → `Close`: rules, Settings, Theme, table menu, How puzzles work, How to play the daily puzzle, player sheets, unique name, account, challenge, invitation, patch notes; and on the home screen Daily Puzzle, Puzzle Rush / Rule Draft, Best margins, Friends, match details | `web/app.js:348`, `:1465`, `:1662`, `:2323`, `:2351`, `:2364`, `:2407`, `:2733`, `:3765`, `:3792`, `:4127`, `:4137`, `:5617`; `web/board.js:4707`; `web/tabs.js:1601`, `:1669`, `:1983`, `:2036`, `:2148` |
| `Flag Complete!` | `y` → `Claim` (it has no Close) | `web/tabs.js:3258` |
| A finished split's recap | `y` → `On to Split {n}!` (it has no Close) | `web/app.js:1761` |
| Before Puzzle Rush / Rule Draft | `y` → `Play Puzzle Rush!` / `Play Rule Draft!` | `web/tabs.js:1667` |
| Match offer, table or tournament invite, a friend's challenge | `y` → `Accept` (Decline has no tag) | `web/app.js:1258`, `:1441`, `:1490` |
| A record won or lost | `y` → `Dismiss` | `web/tabs.js:3333` |
| Setup steps | `y` → the step's main button | `web/app.js:2782` |
| Pass & Play handover | `y` → `I'm {name}` | `web/app.js:3281` |
| Leave prompt | `x` → `Leave`; `y` → `Sign in`; `b` → `Keep playing` | `web/app.js:3368-3371` |
| Play with Friends | `y` → `Host a Table`; `y` → `Join Table` | `web/app.js:3455`, `:3478` |
| Waiting room | `x` → `Invite a Player`; `y` → `Start Game` | `web/app.js:3502` |
| Void offer | `x` → `Decline`; `y` → `Accept` | `web/app.js:4698` |
| Table | `start` (under the gear) → `Table menu` | `web/board.js:680` |
| Results of a game | `y` → whichever is shown of `Return` (to the tournament), `Next game`, `Play again`, `Play Again`, `Accept rematch`, `Rematch`, `Ready` | `web/board.js:3552-3589` |
| A Quick Play or Rule Draft lobby closed | `y` → `Play again` | `web/board.js:3509` |
| Results of the Daily Puzzle / a rule puzzle / a Puzzle Rush | `y` → `Try again` / `Next puzzle` / `Race again` | `web/board.js:2730`, `:2812`, `:3202` |
| Tournament | `x` → `Invite a Player`; `y` → `Start Tournament` / `Join Tournament` / `Play your match` | `web/tournament.js:189-193`, `:472` |

A pill that drops in from the top (offer, invitation, challenge, record) is in the page's own scope, so its `y` is the first tagged `y` in document order: a page's own main button wins over it (F10). On the home screen nothing else wears a `y`, so there it answers the pill. At the table `y` draws, and the pill has to be walked to.

The table's action buttons carry untagged badges (`PAD_ACTION_KEY = { flip: "lb", swap: "rb", draw: "y", discard: "x" }`, `web/board.js:547-549`); End Turn has none ("move to it and press A").

### 5.8 The cursor

Setting focus (`padSetFocus(el)`, `web/gamepad.js:252-275`):

- The previous focus, if a slot that is not being dragged, springs back to `{ scale: 1, lift: 0 }`.
- Any element holding DOM focus is blurred.
- Records `key`, `page`, and scope memory.
- `PAD.gap = 0.5rem` in px (root font size × 0.5; fallback root size 10).
- Cursor `border-radius` = `min(target radius, 400) + gap` px, where the target radius is the computed radius of the card `.face` for a slot, else of the control's box.
- Then, by kind of target:
  - Slot not `.selected` / `.dragging`: spring to `{ scale: 1.06, lift: 0.5 }`.
  - Avatar not already checked: `pickAvatar(el.dataset.avatar)` — resting on an avatar chooses it.
  - Anything outside `.board`: `scrollIntoView({ block: "nearest", inline: "nearest", behavior: "smooth" })` on its box.

Spatial navigation (`padNext(from, direction, list)`, `web/gamepad.js:277-311`). Rects are `padRect`: for a slot, its `.card`'s rect (unless dragging); otherwise the control's box.

1. Avatar special case: from an avatar, left/right go to the previous/next sibling if it is an avatar.
2. `across` = direction is left or right. `sign` = +1 for right/down, −1 for left/up.
3. For each candidate `el` with rect `b` (current rect `a`):
   - Skip `from` itself and anything sharing its box.
   - From an avatar, skip other avatars ("the wheel is one stop: up and down leave it").
   - Skip unless the candidate's center is at least **4 px** ahead on the travel axis: `(center(b) − center(a)) × sign >= 4`.
   - `travel` = gap between facing edges on the travel axis, floored at 0: `max(0, sign > 0 ? bNear − aFar : aNear − bFar)`.
   - `miss` = gap between the two spans on the cross axis, 0 when they overlap: `max(0, b0 − a1, a0 − b1)`.
   - `drift` = distance between cross-axis centers: `abs((a0 + a1)/2 − (b0 + b1)/2)`.
   - **`score = travel + miss × 3 + drift × 0.15 + (miss > 0 ? 30 : 0)`**.
4. Lowest score wins; ties keep the earlier candidate in DOM order (strict `<`).
5. From an avatar the winner is returned as is; otherwise it goes through `padWheel`.

There is **no wrap-around**: with no candidate ahead, the cursor stays put (`web/gamepad.js:319-320`).

`padMove(direction)` (`web/gamepad.js:312-321`): no focus yet → focus the default; at the table with a staged move → `padUnstage()`; at the table with a carried card → nothing (the stick steers the card); else `padNext`.

Keeping the cursor live (`padTrack`, `web/gamepad.js:564-627`), every frame while active:

1. Compute the scope. On the table, if the scope is no longer the body (a sheet or dialog opened) → `cancelCarry()`.
2. On a scope change: restore that scope's remembered control or recover.
3. Confirm: at the table, with `board.staged?.ready` and body scope, the cursor is moved to `[data-confirm]`, remembering the prior focus in `PAD.back` (only if not already set). When no Confirm applies and `PAD.back` is set, the cursor returns there (if usable). `padUnstage()` (`web/gamepad.js:340-344`) cancels the staged move and sets `PAD.back` to the staged move's origin slot, so Undo returns the cursor to the card that was moved.
4. If the focus is no longer usable → recover.
5. Drawn card: the first frame `state.game.held` is truthy (body scope, not busy), if nothing is selected / carried / staged and `movesFrom(["held", null])` is non-empty → `board.selected = [["held", null]]` and repaint. "A card you just drew is already in hand: move to a card and press to place it."
6. Draw any still-empty badges.
7. Geometry (`padShape`, `web/gamepad.js:143-166`):
   - Slot: center and angle from `poseOf(slot)`; size = the card's `offsetWidth/Height × pose.scale`. Angle normalized to `[0, 180)`; if `> 135` subtract 180; else if `> 45` subtract 90 and swap width/height ("a card lying on its side gets a sideways box rather than a spun one").
   - Other controls: the box rect, angle 0.
   - Cursor box = shape grown by `gap` on every side; position = center − half size.
8. The five numbers `[x, y, width, height, angle]` are each rounded with `toFixed(1)`; if unchanged since last frame, nothing is written.
9. Class `jump` is set when the cursor was not shown before ("appear in place; glide only between controls").
10. Writes `transform: translate(${x}px, ${y}px) rotate(${angle}deg)`, `width`, `height`; adds class `on`.
11. The cursor element lives in `<body>`, or inside the open `<dialog>` when that is the scope ("a `<dialog>` sits in the top layer, so the cursor has to live inside it").

Cursor element: `<div id="pad-cursor" aria-hidden="true">` (`web/gamepad.js:92-94`). CSS (`web/style.css:3763-3788`):

| Property | Value |
|---|---|
| `position` / origin | `fixed`; `left: 0; top: 0` (placed by transform) |
| `z-index` | `400` |
| `box-sizing` | `border-box` |
| `border` | `0.4rem solid var(--paper)` |
| `border-radius` | `2rem` default; overwritten inline per target |
| `box-shadow` | `0 0 0 0.3rem var(--ink), 0.4rem 0.4rem 0 0.3rem var(--shadow)` |
| `opacity` | `0`; `1` with `.on` |
| `pointer-events` | `none` |
| Glide | `transform 0.16s cubic-bezier(0.3, 1, 0.4, 1)`, `width` and `height` the same, `border-radius 0.16s`, `opacity 0.15s` |
| `.jump` | `transition: opacity 0.15s` only (no glide) |

### 5.9 Trigger-drag (RT)

Appendix C2 owns `grabCard` / `carryBy` / `dropCarry` / `cancelCarry` (`web/board.js:4059-4156`). The controller side:

| Step | Behavior | Cite |
|---|---|---|
| Preconditions | At the table, body scope | `web/gamepad.js:347` |
| Pick up | RT pressed, no carry, nothing staged, focus is a slot → `grabCard(el)`. It refuses (with `popSlot(slot, 0.3)`) when the card has no move whose target slot exists and is not empty; it does nothing when `busy`, or a carry / staged move / pointer drag is in progress. On success: selection cleared; card springs to `{ scale: 1.14, lift: 1 }` with a `scale: 2.4` kick; targets highlighted; `haptic("grab")` | `web/gamepad.js:353-355`; `web/board.js:4059-4080` |
| Steer | Each frame: `x = clamp(axis0 + dpadRight − dpadLeft, −1, 1)`, `y` likewise with axis 1. `strength = hypot(x, y)`. Below `0.18` → `carryBy(0, 0)`. Else `scale = min(1, (strength − 0.18) / 0.82) / strength`; step = `x × scale × 48rem × seconds` (same for `y`) | `web/gamepad.js:323-331`, `:682-689` |
| Snap | (`carryBy`) position clamped to the board's rect. Each target has `pull = max(width, height) × 0.5` of its slot rect. Free card: the nearest target with `distance < pull` becomes hot, and the free position jumps to its center. Snapped card: released only once `distance > pull × 1.3`. On a new hot target: class `hot`, `scale: 1.2` kick, `haptic("snap")`. Lean while free: `clamp(dx × 1.6, −18, 18)`°; 0 when snapped | `web/board.js:4085-4131` |
| Drop — `prefs.padDrag === "hold"` (default) | Releasing RT drops | `web/gamepad.js:348-351` |
| Drop — `"toggle"` | The next RT press drops | same (`pressed === (prefs.padDrag === "toggle")`) |
| Drop — `a` | Drops in either mode | `web/gamepad.js:434` |
| `padDrop()` | `dropCarry()`, then the cursor lands on the slot it was dropped on (if usable). `dropCarry`: no hot target or `busy` → card returns; confirm on → `stageMove`; confirm off → `haptic("drop")` and play the move | `web/gamepad.js:333-338`; `web/board.js:4133-4149` |
| Cancel | `b`; a sheet or dialog opening; controller hand-back | `web/gamepad.js:403`, `:567`, `:507` |
| While carrying | Only `a`, `b`, `rt`, `select` act; directions steer the card | `web/gamepad.js:419-420`, `:318` |

### 5.10 The confirm step with a controller

With `prefs.confirm` on (default), any move from the controller (`a` tap-then-tap, `x` discard, `rb` swap, a trigger-drag drop) is staged through `playMove` / `stageMove`. Then: the cursor jumps to the Confirm button (§5.8 step 3); `a` confirms; `b` or **any direction** undoes and returns the cursor to the origin card; `x`, `y`, `lb`, `rb`, `lt`, `start` are ignored; `select` still opens the rules. Flips (`lb`) and draws (`y`) are never staged — they reveal a card (`web/board.js:3931-3934`).

### 5.11 Rumble (`web/gamepad.js:513-562`)

`PAD_RUMBLE` — each pulse is `[start ms, length ms, heavy motor, light motor]`. "The heavy (low) motor reads as weight, a thud; the light (high) one as a click."

| Kind | Pulses | Source comment |
|---|---|---|
| `tap` | `[0, 22, 0, 0.22]` | a button: a dry click |
| `grab` | `[0, 45, 0.12, 0.45]` | a card lifts off the felt |
| `snap` | `[0, 16, 0, 0.32]` | the carried card notches onto a place it can go |
| `drop` | `[0, 70, 0.5, 0.2]` | set down: a soft, heavy thud |
| `flip` | `[0, 30, 0.08, 0.55]`, `[65, 40, 0.3, 0.15]` | the flick, then the card slaps down |
| `turn` | `[0, 90, 0.35, 0.45]`, `[170, 90, 0.35, 0.45]` | your turn: two firm knocks |
| `win` | `[0, 80, 0.2, 0.6]`, `[140, 80, 0.3, 0.75]`, `[280, 260, 0.55, 1]` | rising, then a long cheer |
| `lose` | `[0, 420, 0.6, 0]` | one long, low slump |
| `tie` | `[0, 90, 0.3, 0.3]`, `[200, 90, 0.3, 0.3]` | |

- Playback (`padPulses`, `web/gamepad.js:531-542`): every connected pad that has `vibrationActuator.playEffect`. Each pulse is its own effect, started with `setTimeout(delay + start)`: `playEffect("dual-rumble", { duration, strongMagnitude: heavy, weakMagnitude: light })`. Errors are swallowed.
- Gating (`padHaptic(kind)`, `web/gamepad.js:549-554`): requires `PAD.connected`. "News" kinds (`turn`, `win`, `lose`, `tie`) play whenever a controller is connected. The others (`tap`, `grab`, `snap`, `drop`, `flip`) play only while `PAD.active`. Unknown kind → `tap`. It is called only from `haptic()`, so `prefs.haptics` off silences rumble too.
- Deal (`padDealRumble(count, gap, delay)`, `web/gamepad.js:556-562`): requires `PAD.connected` only. For `i` in `0 … count − 1`: `[i × gap, 18, 0.05 + 0.25 × i / count, 0.3 + 0.3 × i / count]`; then a settle pulse `[count × gap + 60, 110, 0.45, 0.25]`. Called from `hapticFlurry` (`gap = 45`, `delay = 380` at the one call site).

### 5.12 Glyphs, badges, and the help list

Family detection (`padFamily(id)`, `web/gamepad.js:98-103`), on the lower-cased `Gamepad.id`:

| Test (regex, verbatim) | Family |
|---|---|
| `/054c\|dualsense\|dualshock\|playstation\|ps[345]/` | `playstation` |
| `/057e\|nintendo\|switch\|joy-con/` | `nintendo` |
| otherwise | `xbox` |

Re-evaluated on every press/move from the pad that has a button down (§5.3 step 4).

SF Symbol per button (`PAD_SYMBOLS`, `web/gamepad.js:49-86`; all present in `web/icons.js`):

| Button | Xbox | PlayStation | Nintendo |
|---|---|---|---|
| `a` | `a.circle.fill` | `xmark.circle.fill` | `b.circle.fill` |
| `b` | `b.circle.fill` | `circle.circle.fill` | `a.circle.fill` |
| `x` | `x.circle.fill` | `square.circle.fill` | `y.circle.fill` |
| `y` | `y.circle.fill` | `triangle.circle.fill` | `x.circle.fill` |
| `lb` | `lb.rectangle.roundedbottom.fill` | `l1.rectangle.roundedbottom.fill` | `l.rectangle.roundedbottom.fill` |
| `rb` | `rb.rectangle.roundedbottom.fill` | `r1.rectangle.roundedbottom.fill` | `r.rectangle.roundedbottom.fill` |
| `lt` | `lt.rectangle.roundedtop.fill` | `l2.rectangle.roundedtop.fill` | `zl.rectangle.roundedtop.fill` |
| `rt` | `rt.rectangle.roundedtop.fill` | `r2.rectangle.roundedtop.fill` | `zr.rectangle.roundedtop.fill` |
| `select` | `rectangle.fill.on.rectangle.fill.circle` | `capsule.portrait.fill` | `minus.circle.fill` |
| `start` | `line.3.horizontal.circle.fill` | `line.3.horizontal.circle.fill` | `plus.circle.fill` |

Shared (`PAD_SHARED`, `web/gamepad.js:87`): `dpad` → `dpad.fill`, label `D-pad`; `rstick` → `r.joystick.fill`, label `Right stick`.

Drawing (`padLabelKeys`, `web/gamepad.js:113-122`): every `.pad-key[data-key]` gets `icon(symbol, 30, { idle: false, sw: 3, cls: "pad-ico" })` and `title` = the text label; redrawn only when family or key changes (`data-drawn`). Runs on activation, on connection, on family change, each frame while any badge is empty, and in a microtask after the help list renders.

Badge CSS:

| Selector | Rules | Cite |
|---|---|---|
| `.pad-key` | `display: none; align-items: center; justify-content: center; flex: none; height: 2.6rem; font: inherit; --fill: var(--ink); --stroke: var(--paper)` | `web/style.css:3796-3805` |
| `:root.pad-on .pad-key` | `display: inline-flex` | `web/style.css:3806-3808` |
| `.pad-key .ico.pad-ico` | `width: auto !important; height: 100% !important; margin: 0 !important` | `web/style.css:3809-3813` |
| `.pad-tag` (beside a button's words) | `height: 1.15em; margin-right: 0.45em; vertical-align: -0.2em; pointer-events: none` | `web/style.css:3814-3820` |
| `.pad-tag.under` (icon-only buttons) | `position: absolute; left: 50%; bottom: -1rem; z-index: 2; height: 2.8rem; margin: 0; translate: -50% 0`; inside `.icon-btn`: `bottom: -0.2rem` | `web/style.css:3821-3836` |
| `.act.side-act .pad-key` (phone side actions) | `height: 2rem` | `web/style.css:3725-3727` |
| `.act-ico .pad-key` (the wide table's action bar, inside `@media (min-width: 760px)`) | `position: absolute; left: 50%; bottom: -0.6rem; z-index: 1; height: 2.6rem; translate: -50% 0` | `web/style.css:6274`, `:6402-6409` |

Help list (`padHelpHtml`, `web/gamepad.js:760-789`): returns `""` unless a controller is connected. Shown near the bottom of the Settings sheet and of the table menu sheet, under the preferences and above the credit note (`settingsBodyHtml`, `web/app.js:2302-2304`); re-rendered when a pref is toggled (`web/app.js:2277-2278`). Heading `<h3>Controller</h3>`; body `.pad-help` is a two-column grid (`grid-template-columns: auto 1fr; gap: 0.8rem 1.2rem; align-items: center; font-size: 1.4rem`; `.keys { display: flex; gap: 0.4rem }`, `web/style.css:3895-3905`). Each badge here carries `aria-label` = the text label.

At the table (verbatim):

| Badges | Text |
|---|---|
| `dpad` | `Move between cards` |
| `a` | `Pick up, place, and confirm` when `prefs.confirm`; else `Pick up a card, then place it` |
| `b` | `Undo / put the card down / close` |
| `rt` | `Grab a card and steer it; press again to drop` when `prefs.padDrag === "toggle"`; else `Hold and steer a card; let go to drop it` |
| `y` | `Draw` |
| `rb` | `Swap the card under the cursor` |
| `x` | `Discard` |
| `lb` | `Flip the card or the go-fish pile` |
| `lt` | `Next opponent` |
| `select` | `Rules & scores` |

Everywhere else (verbatim):

| Badges | Text |
|---|---|
| `dpad` | `Move` |
| `a` | `Select` |
| `b` | `Back` |
| `lb` + `rb` | `Change avatar or option` |
| `rstick` | `Scroll` |
| `x` + `y` | `Quick actions: the buttons wearing a sticker` |
| `start` | `Settings` |

### 5.13 Interplay with `prefs`

| Pref | Effect on the controller | Cite |
|---|---|---|
| `padDrag` | Hold vs toggle for RT; help text | `web/gamepad.js:350`, `:769` |
| `confirm` | Whether controller moves stage first; help text | `web/board.js:3924`; `web/gamepad.js:767` |
| `haptics` | Off silences all rumble | `web/ui.js:636-638`, `:663-664` |
| Settings row visibility | `Controller: trigger drag` shows when `PAD.connected \|\| !touchDevice` | `web/app.js:1912` |

### 5.14 Porting table: Gamepad API → `GameController`

Facts and mapping only.

| Web concept (as used) | `GameController` equivalent | Notes |
|---|---|---|
| `navigator.getGamepads()` | `GCController.controllers()` | |
| `gamepadconnected` / `gamepaddisconnected` | `Notification.Name.GCControllerDidConnect` / `.GCControllerDidDisconnect` | Call `GCController.startWirelessControllerDiscovery` only if pairing UI is wanted |
| "the pad with a button down" (family choice) | `GCController.current`, `.GCControllerDidBecomeCurrent` / `.GCControllerDidStopBeingCurrent` | |
| Standard mapping profile | `controller.extendedGamepad` (`GCExtendedGamepad`) | |
| Button 0 / 1 / 2 / 3 | `buttonA` / `buttonB` / `buttonX` / `buttonY` | UNVERIFIED: whether `buttonA` on a Nintendo pad is the bottom button (as the web's positional index 0 is) or the one printed "A". Check on a Switch Pro Controller before reusing the web's Nintendo relabeling table |
| Button 4 / 5 | `leftShoulder` / `rightShoulder` | |
| Button 6 / 7 (analog) | `leftTrigger` / `rightTrigger` — `.value` (0…1), `.isPressed` | Web threshold is `pressed \|\| value > 0.5` |
| Button 8 | `buttonOptions` (optional; `nil` on some controllers) | |
| Button 9 | `buttonMenu` | |
| Buttons 12–15 | `dpad.up` / `.down` / `.left` / `.right` | |
| Axes 0, 1 | `leftThumbstick.xAxis.value`, `leftThumbstick.yAxis.value` | **Sign differs**: web axis 1 is positive **down**; `GCControllerAxisInput` y is positive **up** |
| Axis 3 | `rightThumbstick.yAxis.value` | Same sign inversion |
| Per-frame polling in `requestAnimationFrame` | Read the profile's current values from a `CADisplayLink` tick, or use `valueChangedHandler` / `pressedChangedHandler` for edges | The repeat timings (360 / 130 ms) and the per-frame scroll (`× 18` px/frame, tied to display refresh on the web) need a time base |
| `Gamepad.id` regex → family | `controller.productCategory` (string), or the profile type: `GCDualSenseGamepad`, `GCDualShockGamepad`, `GCXboxGamepad` | |
| `PAD_SYMBOLS` table | `GCControllerElement.sfSymbolsName` (and `unmappedSfSymbolsName`), `localizedName` | UNVERIFIED: whether the system returns the `.fill` variants the web draws. Compare on device; the table in §5.12 is the parity reference |
| `vibrationActuator.playEffect("dual-rumble", { duration, strongMagnitude, weakMagnitude })` | `controller.haptics` (`GCDeviceHaptics`): `supportedLocalities`, `createEngine(withLocality:)` → `CHHapticEngine`; play `CHHapticPattern`s | Web "strong" = low-frequency heavy motor, "weak" = high-frequency light motor. `GCHapticsLocality` offers `.default`, `.all`, `.handles`, `.leftHandle`, `.rightHandle`, `.triggers`, `.leftTrigger`, `.rightTrigger`. UNVERIFIED: which handle is the heavy motor per controller model |
| `navigator.wakeLock.request("screen")` while connected and visible | `UIApplication.shared.isIdleTimerDisabled = true` | |
| `document.hidden` pause | `scenePhase != .active` | |
| `pointerdown` / mouse-move hand-back | Any touch, or pointer movement on iPad | |
| DOM query for focusables + rect scoring | No DOM: the port needs its own registry of focusable frames per layer to reproduce §5.5 and the §5.8 score. The system focus engine uses a different heuristic | |
| `el.click()` / `tapSlot` | Invoke the same action closure a tap would | |
| `scrollIntoView({ block: "nearest", behavior: "smooth" })` | `ScrollViewReader.scrollTo` | |

### 5.15 What the new pages and modes do with a controller

Nothing in `gamepad.js` knows about the features added since 1.4.0: they work, or do not, by the general rules above. What follows is read from the code and was not tried on a device.

| Where | Result |
|---|---|
| Changing home tabs | No button turns the page. The cursor has to go to the tab bar (its buttons and its `Previous tab` / `Next tab` arrows) and press `a`. RB / LB do not do it (and see the avatar quirk, §5.7) |
| The home pages in waiting | **Quirk:** the tabs either side of the one showing stand ready off the screen's edge, drawn and not `inert` (`web/tabs.js:286-301`), and `padUsable` only asks for a size and `visibility` (`web/gamepad.js:167-178`). So from a control at the page's edge, left or right can send the cursor off the screen onto the next tab's controls, where `a` does nothing (their clicks are turned away, `web/tabs.js:1298-1307`) |
| The Tutorial's coach | **Quirk:** its "tap anywhere" steps end only on a click in the coach's layer (`web/board.js:731`, `:5205`), which holds no button for it. A controller cannot tap them away (nor can the keyboard); a finger or a mouse must. In a house-rule lesson the one thing it can reach is the door that leaves the lessons. Steps that ask for a move go on as the move is made, and steps with buttons work |
| Rule Draft | The two rules on offer are buttons in the page (`web/app.js:5429-5435`), so they are walked to and pressed; with the draft over the table, `x`, `y`, `lb` and `rb` keep their table meanings |
| New moves at the table (burn, lock, peek, Socialism's swap) | Made on the cards themselves, so `a` on a card does what a tap does |
| The emote editor and Your Deck | By tapping only: `a` picks and swaps; there is no controller drag |
| A pop-up over the table | `b` closes a sheet; the Beggars and four-of-a-kind panels refuse `b` ("a choice the game is waiting on"), as before. The Beggars panel has no pass any more, so a rank has to be chosen |

---

## 6. Service worker and web push

### 6.1 `web/sw.js`

Served at `/sw.js` from the app's own root "so it can cover every page", with `Cache-Control: no-cache` (`server.py:3065-3069`). It has two roles: notifications (below), and handing back kept files when the site cannot be reached (Appendix J; summarized in §6.1.1).

It is registered from two places: by turning notifications on (`web/app.js:1938`), and, for everyone, about 3 s after boot by `keepForOffline()` (`web/app.js:5786-5788`, `web/offline.js:78-81`), unless offline or the browser asks to save data.

| Event | Behavior | Cite |
|---|---|---|
| `install` | `self.skipWaiting()` | `web/sw.js:8` |
| `activate` | `self.clients.claim()` | `web/sw.js:9` |
| `fetch` | §6.1.1 | `web/sw.js:73-89` |
| `push` | Parse `event.data.json()` (failures → `{}`). Show a notification (table below) | `web/sw.js:91-108` |
| `notificationclick` | Close the notification. Target `url` = `notification.data.url`, else the registration scope. Look at all window clients (including uncontrolled). If one's URL starts with the scope: focus it, and if its URL does not start with the target, navigate it there (errors ignored). Otherwise `clients.openWindow(url)` | `web/sw.js:110-126` |

Notification built on `push`:

| Option | Value |
|---|---|
| title | `message.title`, default `Your turn in Golf` |
| `body` | `message.body`, default `It's your move.` |
| `tag` | `message.tag`, default `golf-turn` |
| `renotify` | `true` ("a new turn buzzes again, even over the last one") |
| `vibrate` | `[90, 70, 90]` ("two knocks, like the in-game your-turn haptic") |
| `icon`, `badge` | `static/assets/icon.png` resolved against the scope |
| `data.url` | `new URL(message.url \|\| "./", scope).href` |

Same-tag notifications replace each other, and each replacement alerts again.

**Quirk:** a notification whose `url` is `''` targets the app root, and every Golf page's address starts with the app root. So tapping a queue, challenge, split or mode notification with Golf already open only brings it forward, on whatever page it was; the home screen is opened only when no Golf window exists.

#### 6.1.1 The offline role, in brief (`web/sw.js:11-89`)

One cache, `golf-offline-v1`. Only `GET` is looked at; only the app's own scope and Pyodide's files (`cdn.jsdelivr.net/pyodide/`); `/privacy`, `/api/*` and other navigations to `static/` are left to the network.

| Request | Answer |
|---|---|
| A page (navigation) | The network's, kept as `offline-shell` if it is a whole `200` HTML page. If it fails, **or takes over 8000 ms while one is kept**, the kept page, marked `<html data-offline-shell>` |
| A file with `?v=` (its address names its version), the Python bundle with `?v=`, Pyodide | The kept copy first; else the network's, then kept; else any kept version |
| Any other `static/` file | The network's; the kept copy, whatever its version, only if that fails |

Porting note: a native app ships its own files, so none of this exists there. What it must match is the *outcome*: opened with no connection, it still opens, says it is offline, and can deal Solo, rule puzzles and Pass & Play (Appendix J). Pinned by `web/frontend.test.cjs:3255`.

### 6.2 Server endpoints (`server.py:2991-3063`)

Appendix A owns the API; these are reproduced because they define the push contract.

| Endpoint | Request | Response / errors |
|---|---|---|
| `GET /api/push/key` | — | `{ "key": <VAPID public key, base64url, unpadded> }`; `404` `Notifications are not available on this server.` when `pywebpush` is not installed |
| `POST /api/push/subscribe` | `{ subscription: { endpoint, keys: {…} }, turn: bool = true, queue: bool = false, casual: bool = false, records: bool = true, invites: bool = true, challenges: bool = true, drops: bool = false }` | `{ "ok": true }`; `422` `That is not a push subscription.` unless `endpoint` is a string starting `https://` and `keys` is a dict |
| `POST /api/push/unsubscribe` | Optional `{ endpoint: string \| null }`: this device's push address | `{ "ok": true }` |
| `GET /api/notifications?limit=50` | `limit` is held to 1–100 | `{ items: [{ id, at, kind, title, body, url, unread }], unread }`, newest first (§6.9) |
| `POST /api/notifications/read` | — | `{ "unread": 0 }` |

- One subscription per **session token** (the `golf_session` cookie): `store.push_subscriptions[token] = { endpoint, keys, turn, queue, records, invites, challenges, drops, casual, player }` (`server.py:3037-3043`). Subscribing again overwrites.
- **One entry a device.** Subscribing deletes any *other* session's entry with the same push address; unsubscribing with `endpoint` does the same (`server.py:3032-3036`, `:3056-3061`). Otherwise an entry left from an earlier sign-in, with the switches it had then, would go on being sent to.
- `player` is whose device it is (`account:<id>` or `browser:<hash>`), kept so that records, invites and challenges can find it after a restart, when no session is in memory. Each presence poll corrects it if someone else has signed in on the device (`server.py:4021-4025`).
- Persisted to `push-subscriptions.json` beside the history database (`server.py:1186-1203`, `:2407-2412`); VAPID keys in `data/push-keys.json`, generated on first use (`server.py:2382-2405`).
- Sending (`send_push`, `server.py:2414-2432`): `webpush(..., data=json.dumps(payload), ttl=120, ...)`; VAPID `sub` = `https://<request host>` (or `https://localhost` when the host has no `.` or `:`), `server.py:3045-3048`. A `404` / `410` from the push service deletes the subscription; other failures are logged.

### 6.3 When the server sends each notification

Seven kinds, each with its switch. Strings verbatim.

| Kind (subscription flag) | Title | Body | Tag | `url` |
|---|---|---|---|---|
| Your turn (`turn`) | `Your turn in Golf` | `{room.name}: it's your move.` | `golf-turn` | `lobby/{room.id}` |
| Ranked queue (`queue`) | `Join a ranked match!` | `{name} joined the Ranked queue. Join now to play them.` | `golf-queue` | `''` |
| Quick Play (`casual`) | `Join a Quick Play match!` | `{name} joined the Quick Play queue. Join now to play them.` | `golf-queue-quick` | `''` |
| Rule Draft (`casual`) | `Join a Rule Draft match!` | `{name} joined the Rule Draft queue. Join now to play them.` | `golf-queue-draft` | `''` |
| Puzzle Rush (`casual`) | `Join a Puzzle Rush!` | `{name} joined a Puzzle Rush. Join now to race them.` | `golf-queue-race` | `''` |
| Friend invite (`invites`) | `{name} invited you to play!` | `Join them at {room.name}.` | `golf-invite-{room.id}` | `lobby/{room.id}` |
| Challenge (`challenges`) | `{name} challenged you!` | `To a Ranked series. Open Golf to answer.` / `To Quick Play. …` / `To a Puzzle Rush. …` | `golf-challenge` | `''` |
| Record taken (`records`) | `Record broken!` | `You now hold {record}.` | `golf-record-{record}` | `aces` |
| Record lost (`records`) | `Record lost` | `{taker or "Someone"} took your {record} record.` | `golf-record-{record}` | `aces` |
| New split (`drops`) | `{split} has started!` (`Split 3 has started!`) | `Ranked MMR has reset. Play Ranked to climb the new leaderboard.` | `golf-split` | `''` |
| Puzzle Rush is out (`drops`) | `Puzzle Rush is out now!` | `A limited-time mode: Race others to the most puzzle points in a minute.` | `golf-ltm-puzzle_rush` | `''` |
| Rule Draft is out (`drops`) | `Rule Draft is out now!` | `A limited-time mode: Draft your rules before every game, two at a time.` | `golf-ltm-rule_draft` | `''` |

Payloads: `server.py:2459-2460`, `:2465-2472` with `:2496-2497`, `:4104-4105`, `:4181-4182`, `:2530-2532`; `drops.py:19-31`.

**Your turn** — `notify_turn(room)` (`server.py:2443-2461`), called at the end of every `broadcast(room)` (`server.py:2372`). All of these must hold, in this order:

1. A game exists, `room.status == 'playing'`, and `game.phase` is not `'setup'` or `'over'` (no push for opening flips).
2. `seat = game.decision_player`; the seat's token has a stored subscription whose `turn` is not false (default true); the seat is not a bot seat.
3. De-duplication: key `{room.id}|{len(room.history)}|{game.turns}|{seat}`. If it equals the last key recorded for that token, stop. Otherwise record it. **The key is recorded before the next check**, so a player who is looking at the table when their turn starts gets no push for that turn even if they leave during it.
4. Not looking: stop if any of the token's sockets in the room is **not** in `room.away`. So the push goes out only when the player has no socket in the room, or every one of them has reported `hidden`.

**Someone joined a queue** — `notify_queue(joiner, mode)` (`server.py:2474-2498`), called from `POST /api/queue/join` only when the caller was not already queued (`server.py:3682-3688`), and from `POST /api/race/join` (`server.py:4746`). Ranked is the `queue` kind; Quick Play, Rule Draft and Puzzle Rush are `casual`. Sent to every stored subscription that has that kind, except:

1. the joiner themself, anyone in any queue, or anyone in a race that can still be joined (gathering, or counting down);
2. if the recipient's session is known: one for whom `queue_allowed` is false (at a table that is neither solo nor closed, `server.py:3541-3545`), one whose `looking_until > now` (a page of theirs reported `visible: true` within the last 15 s, `server.py:4017-4020`), or one signed in to the same account as the joiner;
3. anyone told of **this queue** in the last `QUEUE_ALERT_GAP = 600` seconds (`server.py:2463`, `:2491-2495`). Each queue has its own throttle. In memory only (`store.queue_alerted`, `server.py:1205-1207`).

**A friend's invitation** — `POST /api/lobbies/{id}/invite-friend` `{unique_name}` (`server.py:4085-4114`), for a friend who is **not** on Golf. To each of their devices whose `invites` is not false. With no such device: `409` `{name} hasn't turned on notifications. They'll see your invite when they next open Golf.` (it is in their History all the same). Other errors: `403` `Only the host of an open lobby can invite players.` / `Sign in to invite your friends.`; `404` `You can only invite your friends this way.`; `429` `Please wait before sending more invitations.` after 10 in 60 s (invites and challenges share the count).

**A challenge** — `POST /api/challenges` (`server.py:4149-4191`; Appendix H owns the flow). Pushed only if **no** page of theirs is in front; to each device whose `challenges` is not false. The answer's `online` and `notified` choose the challenger's toast (`web/app.js:1474-1481`): `Challenge sent to {name}.`; `{name} isn't on Golf right now: they've been sent a notification.`; `{name} has challenge notifications off, so they'll only see your challenge the next time they open Golf.`

**A record changing hands** — `check_records()` (`server.py:2540-2556`), run within 5 s of a match being saved or a friendship changing (`server.py:2590-2600`). The first look after a start only takes the holders in. The player who took it and the one it was taken from are each told, unless their `records` is false; only accounts and browsers (never Golfbot). Thirteen records, named as pushed (`server.py:2500-2506`): `Highest MMR`, `Best PvP win streak`, `Biggest comeback`, `Most games today`, `Most rules in play on one hand`, `Biggest yapper`, `Bogey monster`, `Lowest score`, `Most hours played`, `Luck of the draw`, `Spreading the gospel`, `David vs. Goliath`, `Well connected`. **Quirk:** the page's own list has a fourteenth, `Daily Puzzle streak` (`web/tabs.js:3287-3293`), which is announced on screen but never pushed nor kept in History.

**A drop** — `announce_drops()` (`server.py:2558-2579`), once a minute (`:2581-2588`): a Ranked split begun, or a limited-time mode released, not yet announced. Sent to every subscription with `drops` true. What has been told is kept in `drops-announced.json`, so a restart neither repeats one nor sends old ones; the first look ever sends nothing. Rule Draft is not released (`rule_draft.py:21`), so nothing is told of it.

Pinned by `tests/test_push.py`, `tests/test_queue_alerts.py`, `tests/test_notification_history.py`, `tests/test_friends.py:128`, `:240`, `tests/test_rule_draft.py:202-250`, `tests/test_flags.py:392`.

### 6.4 What the client tells the server about visibility

| Channel | Message | When | Cite |
|---|---|---|---|
| Table WebSocket | text `hidden` or `visible`, per `pageAway()` (`visibilityState === "hidden" \|\| !document.hasFocus()`) | On socket open; on `visibilitychange`, window `focus`, window `blur` | `web/app.js:3527-3528`, `:3552-3562` |
| Presence poll | `visible: document.visibilityState === "visible"` in `POST /api/presence` | Every 5000 ms; every 1500 ms while queue status is `waiting`/`offer`, in a tournament, or with a challenge of yours waiting on a friend (500 ms timer with a 50 ms tolerance) | `web/app.js:1517-1522`, `:5767-5777` |

Server side: `hidden` adds the socket to `room.away` and, if the seat is then not present, drops the turn timer; `visible` removes it; a closed socket is removed (`server.py:6038-6059`). A returning page that finds its socket closed reconnects at once (`web/app.js:3555-3558`). `hidden` also stops turn timing (`tests/test_update_batch.py:79`).

The presence answer carries `notifications_unread` (`server.py:4072-4073`), which is how the marks of §1.9 and the home screen's chip stay current.

### 6.5 Subscribing and the switches

| Function | Behavior | Cite |
|---|---|---|
| `alertsWanted(choice)` | For each of `ALERT_KINDS` (`turnAlerts → turn`, `queueAlerts → queue`, `casualAlerts → casual`, `recordAlerts → records`, `inviteAlerts → invites`, `challengeAlerts → challenges`, `dropAlerts → drops`): `!!(alerts && that pref)` | `web/app.js:2119-2123` |
| `subscribeAlerts(ask, wanted)` | Not `pushSupported()` → throws `This browser can't show notifications. On iPhone, add Golf to your Home Screen first.` Permission (requested when `ask`, else read) not `granted` → throws `Notifications are blocked for Golf. Allow them in your browser's settings.` Registers `/sw.js`, waits until ready, fetches the key, reuses the existing `PushSubscription` or creates one with `{ userVisibleOnly: true, applicationServerKey }`, then `POST /api/push/subscribe` with `{ subscription, turn, queue, casual, records, invites, challenges, drops }` | `web/app.js:1933-1954` |
| `dropAlerts()` | `POST /api/push/unsubscribe` with `{ endpoint }` (the browser's push address, or `null`), then unsubscribes the browser's `PushSubscription` | `web/app.js:1955-1962` |
| `toggleAlerts(key)` | Flips the key on a copy of the eight values. Turning the main switch on with **every** kind off turns all seven on. If anything is wanted → `subscribeAlerts(!!next[key], wanted)` (permission is asked only when the flipped switch ends up on); else `dropAlerts()`. On success: store all eight, and toast `Notifications are on.` only when the main switch was turned on. On any error: `setPref("alerts", false)` and toast the error message. Re-renders the rows | `web/app.js:2124-2144` |
| Boot | If anything is wanted: `subscribeAlerts(false)`; on failure `setPref("alerts", false)` and `dropAlerts()`. **If nothing is wanted and push is supported: `dropAlerts()` all the same**, so the server never goes on sending to a device that has turned them off | `web/app.js:5758-5766` |
| Rows | In this order: `Notifications`, `Your turn`, `Someone joins Ranked`, `Someone joins Quick Play or an LTM`, `Friend invites`, `A friend challenges you`, `Records won or lost`, `New splits & limited-time modes`. All but the first are `disabled`, unlit and `aria-checked="false"` while the main switch is off, though each still reads its own `On` / `Off` | `web/app.js:2145-2157` |

### 6.6 The Notifications page (`notificationsPage`, `web/app.js:2198-2269`)

Title `Notifications · Golf`; URL `/notifications`; header `Notifications`; then a strip of two tabs: `Preferences` (`gear`) and `History` (`clock.arrow.circlepath`), with the marks of §1.9. It opens on **History** while something there is unread, else on Preferences. Changing tab slides the strip's arrow across (420 ms `cubic-bezier(0.22, 1, 0.36, 1)`) and brings the view in (`opacity 0 → 1`, `translate 0 0.8rem → 0`, 300 ms, same easing). Appendix D1 owns the layout.

Preferences: the eight rows, then:

| Panel | When | Content |
|---|---|---|
| `On Android` (`house.fill`, `c-p1`) | Not from the Home Screen, and not Safari's engine on a touch screen | `Put Golf on your Home Screen in one tap: it opens like an app, and its notifications reach you there.` and a button `Add to Home Screen` (`plus.circle.fill`) |
| `On iPhone` (`house.fill`, `c-p3`) | Not from the Home Screen | `An iPhone only lets Golf send notifications once Golf is on your Home Screen. It takes a moment:` and three steps with screenshots `home-screen-1.png`, `-2.png`, `-3.png` (`width="540"`, lazy) |
| `On your Home Screen` (`checkmark.circle.fill`, `c-fw`) | Opened from the Home Screen (in place of both) | `Golf is open from your Home Screen, so its notifications can reach you.` |

The three steps (`homeScreenSteps`, `web/app.js:2160-2169`):

1. `In Safari, tap the <b>•••</b> button beside the address bar, then <b>Share</b>.` — alt `Safari's menu, with Share near the top`
2. `Tap <b>Add to Home Screen</b>. If you don't see it, tap <b>View More</b> first.` — alt `The share sheet, with Add to Home Screen at the bottom of its list`
3. `Leave <b>Open as Web App</b> on and tap <b>Add</b>. Then open Golf from your Home Screen and turn notifications on here.` — alt `Add to Home Screen, with Open as Web App switched on and the Add button`

`Add to Home Screen` (`addToHomeScreen`, `web/app.js:2183-2197`): already there → toast `Golf is already open from your Home Screen.`; with the browser's install offer kept → shows its prompt, and on acceptance toasts `Golf is on your Home Screen.`; with none → toast `Open your browser's menu and choose Install Golf or Add to Home Screen.`

Porting note: all three panels are about installing the web app; none applies to a native app. What replaces them natively is the state of the system's permission.

### 6.7 What the page does when it is in front

| Event | Behavior | Cite |
|---|---|---|
| Your turn (or a Beggars guess), once per turn key (§2.3) | `haptic("turn")`. Then, if `document.visibilityState === "visible"`: `buzzTurnNotification()` | `web/board.js:1766-1778` |
| `buzzTurnNotification()` | Only if turn alerts are wanted, `touchDevice`, push is supported, and permission is `granted`. Shows a **local** notification through the registration: title `Your turn in Golf`; body `${state.name}: it's your move.` or `It's your move.` when the table has no name; `tag: "golf-turn"`; `renotify: true`; `vibrate: [90, 70, 90]`; icon; `data.url = location.href`. After **4000 ms** it closes every notification tagged `golf-turn` ("it has done its job once it buzzed: don't leave it lying in the tray"). Purpose stated in source: the phone buzzes with its own alert, "the only buzz some phones allow a web page" | `web/app.js:1963-1986` |
| The Ranked queue grew between two presence polls | `queueJoinedToast()`: toast `Someone joined the Ranked queue. Tap Ranked to play them.` — only if queue alerts are wanted, the page is visible, the viewer's own queue status is `off`, and they are not at a non-solo, non-closed table. Not on the first poll | `web/app.js:1532-1533`, `:1592-1599` |
| A casual queue grew | `casualJoinedToast()`: the first that grew of `Someone joined Quick Play. Tap Quick Play to play them.` / `Someone joined Rule Draft. Tap Rule Draft to play them.` / `Someone is waiting for a Puzzle Rush. Tap Puzzle Rush to race them.` Same conditions with `casual`, and not while waiting for a race | `web/app.js:1534-1535`, `:1575-1591` |
| A challenge to you | A pill drops in (Appendix H); one that ended: toast `{name} declined your challenge.` / `{name} didn't answer your challenge.` | `web/app.js:1484-1492`, `:1549`; `server.py:4137`, `:4212` |
| A record of yours won or lost | Seen by comparing the leaderboards just fetched with `golf-record-holders` (§1.1), whatever the notification switches say: a gold pill from the top, `Record broken!` / `Record lost`, the record's name, `The record is yours!` / `Taken by {name}`, and `Dismiss`; haptic `win` / `lose`; several come one after another. In 420 ms `cubic-bezier(0.3, 0.8, 0.25, 1.1)`, out 260 ms | `web/tabs.js:3276-3354` |
| Unread notifications | A chip on the home screen, `1 new notification` / `{n} new notifications` (`bell.fill`, `c-p2`), opening History | `web/app.js:2105-2118` |
| Socket dropped while visible on the table | toast `Reconnecting to the table…` | `web/app.js:3542` |

### 6.8 What an APNs-based equivalent must replicate

Facts the port has to match; no design is implied.

| Aspect | Web behavior to match |
|---|---|
| Transport today | The server speaks Web Push only (VAPID through `pywebpush`); `/api/push/subscribe` rejects anything without an `https://` endpoint and a `keys` dict. APNs delivery needs a server addition (a device-token registration and an APNs sender). The stored record is seven flags and `player` per session token |
| The events | Twelve payloads in seven kinds: the first table of §6.3, with the conditions under it |
| Collapse | One of each tag at most in the tray; a newer one replaces the older and alerts again: one turn, one per queue, one challenge, one per inviting table, one per record, one split, one per mode |
| Expiry | `ttl=120`: undelivered after 120 s, the push is dropped (for every kind, a new split included) |
| Deep link | Turn and invite → the table (`lobby/{room.id}`). Record → Aces (`aces`). The rest → the app, brought forward as it was (the §6.1 quirk), or home if it was not running |
| Suppression while looking (server side) | Turn: no push while any of the player's table sockets is not `hidden`. Queues: no push within 15 s of a presence poll carrying `visible: true`, nor to anyone queued, racing or at a table with people. Challenge: none while any page of the account is in front. Invite, record and drop: sent whether or not they are looking. The client must therefore keep sending `visible` / `hidden` on the table socket and `visible` in presence, tied to the app being frontmost |
| Suppression while looking (client side) | In front, the web shows no banner for queue joins (a toast instead) and, for turns, a haptic plus a self-dismissing 4 s local notification on phones |
| Opt-in | Main switch plus one per kind; device-local, never synced; permission is requested only when a switch is turned on; a failure or refusal turns the main switch off and toasts the message; re-registered silently at every launch when wanted, and **de-registered at every launch when not**; turning everything off unsubscribes on the server |
| Buzz | Notification vibration `[90, 70, 90]`; in-app turn haptic `[18, 70, 18]` |
| Per-install identity | The subscription is keyed by the session cookie, one entry per push address, and carries the player it belongs to. Records, invites and challenges go to **every** device of the player; turns go only to the session seated at the table. Signing in or out on a device re-points it at the next presence poll |

### 6.9 Notification History

Kept on the server whether or not any device is sent anything (`keep_notification`, `server.py:2434-2441`): records, friend invites, challenges and drops. **Not** kept: your turn, and the queues'.

| Fact | Value | Cite |
|---|---|---|
| Whose | A player id: an account on all its devices, or a guest's browser. A drop is kept once, for everyone (`'*'`) | `match_history.py:79-91` |
| How many | Each player's newest 100; the page asks for 50 | `match_history.py:77`; `server.py:3005` |
| Drops from before | A player sees only the ones since they were first looked for | `match_history.py:88-103` |
| Unread | `at > read_at`; `POST /api/notifications/read` moves `read_at` to now | `match_history.py:103-120` |
| When read | Opening the History tab: it fetches, shows the rows as they were (unread ones still marked), then marks all read. One arriving while History is open is fetched, shown and read | `web/app.js:2054-2086` |
| A late presence answer | A count asked for before History was read is ignored (`notesMoves`) | `web/app.js:2006`, `:2055-2056` |

Row: the kind's symbol and color (`records` `trophy.fill` `c-p3`; `invites` `person.fill.badge.plus` `c-p1`; `challenges` `flag.2.crossed.fill` `c-p4`, drawn at 16; `drops` `calendar` `c-s5`; anything else `bell.fill` `c-fw`, at 24), the title, the body, and how long ago (`web/app.js:2087-2097`). Rows are not buttons: nothing happens on a tap, though each has a `url`. Empty: `Nothing yet. Records you win or lose, friends' invites and challenges, and new splits and modes show up here.` With notifications off, above them: `Notifications are off, so these weren't sent to your device. They're all kept here.` Loading: `Loading…`, or `You're offline.` (`web/app.js:2098-2104`). Pinned by `web/frontend.test.cjs:2773` and `tests/test_notification_history.py`.

---

## 7. Privacy page (`web/privacy.html`)

Served at `/privacy` (`server.py:6102-6104`); linked from the Settings sheet as `Privacy` with icon `lock.fill` (`web/app.js:2300`; not in the table's menu). It is a static page, not drawn by `app.js`. It loads only `static/style.css` and an inline script that applies the saved theme from `golf-prefs` (`web/privacy.html:9-15`).

Structure (verbatim text):

| Element | Content | Lines |
|---|---|---|
| `<title>` | `Privacy · Golf` | 7 |
| Header `.topbar` | `<a class="brand" href=".">Golf</a>` and `<a href=".">Back to game</a>` | 19-21 |
| `<h1>` | `Privacy` | 23 |
| Intro `<p>` | `Golf is a self-hosted card game. Google sign-in is optional; you can also play as a guest.` | 25-28 |
| `<h2>` | `Accounts and game results` | 29 |
| `<p>` | `When you sign in, the server verifies your Google identity and stores Google's account identifier, an internal account ID, and the unique name you choose. It does not store your Google email address, photo, password, or Google access tokens. Display names can change between games.` | 30-36 |
| `<p>` | `Saved game summaries include player identifiers, unique and display names, scores, winners, rules selected, and rules activated. Match history and player stats are visible to everyone with access to this game server. Guest results are grouped by display name. Hidden card layouts are not stored in match history.` | 37-43 |
| `<h2>` | `Cookies` | 44 |
| `<p>` | `The game uses a browser session cookie for your table and a separate cookie to remember Google sign-in for up to 30 days. Signing out revokes that login session. Login tokens are stored as hashes on the server. Emote and display-name preferences are saved in your browser.` | 45-50 |
| `<h2>` | `Playing offline` (added in 1.6.0) | 51 |
| `<p>` | `So that solo games, puzzles and Pass & Play can be played with no connection, your browser keeps a copy of the game's files on your device, and the game you are playing offline. An offline game stays on your device: nothing about it is sent to the server. One of those files, the software that runs the game in your browser (Pyodide), is downloaded from the jsDelivr content delivery network, which receives that request as any website does. Clearing this site's data in your browser removes everything kept.` | 52-61 |
| `<h2>` | `Hosting and retention` | 62 |
| `<p>` | `The host stores accounts and results in a local database until they are deleted. Network and hosting services, including Cloudflare when used, process requests to deliver the game. Google processes sign-in under its own privacy policy. Contact the person hosting this game to request deletion of your account or results.` | 63-69 |
| Link | `Google Privacy Policy` → `https://policies.google.com/privacy` | 70-74 |

Statements that are browser-specific or no longer match what the code stores:

| Statement | Fact |
|---|---|
| Heading `Cookies`; `browser session cookie` | A native client holds the same two server cookies (`golf_session`, `golf_account`) in its own HTTP cookie store, not a browser |
| `Emote and display-name preferences are saved in your browser.` | On the web, the keys of §1.1 are saved: all settings, display name, avatar, emote mute, Your Deck, what has been seen, and more. A native app would hold these in app storage |
| (absent) | The page does not mention that a signed-in account's settings are stored on the server (`account_preferences`, `accounts.py:41`) |
| (absent) | The page does not mention notifications: the server stores each push subscription (endpoint, keys and whose it is) in `push-subscriptions.json`, and each player's newest 100 notifications in its database (§6.9). An APNs port would store a device token instead |
| (absent) | Nor friends, the time each account was last seen (`server.py:4010-4016`), or the time zone each browser sends at boot (`web/app.js:5753-5757`) |
| `Playing offline` | Written for a browser. A native app keeps no Pyodide and asks nothing of jsDelivr: this paragraph has to be rewritten, not copied |
| `Guest results are grouped by display name.` | UNVERIFIED against current code: guests have per-browser profiles (`player_id` `browser:<hash>`, `server.py:2311`, `:2315-2316`; `tests/test_update_batch.py:145`, `:173`). Check before reusing this sentence |
| `Back to game` link, `<a class="brand">` | Web navigation; a native screen has its own back affordance |
| `Network and hosting services, including Cloudflare when used` | Unchanged for a native client talking to the same server; Apple's push service would be an additional processor |

---

## 8. Existing automated tests as a parity checklist

### 8.1 CI (`.github/workflows/`)

`tests.yml`, on `push` and `pull_request`:

| Job | Runner / matrix | Steps |
|---|---|---|
| `test` | `ubuntu-latest`, Python `3.11` and `3.14`, 5-minute timeout | `python -m pip install -r requirements-dev.txt`; `python -m unittest discover -s tests -v`; `for file in web/*.js; do node --check "$file"; done`; `node --test web/frontend.test.cjs` |
| `windows-launcher` | `windows-latest`, Python `3.14`, 5-minute timeout | `python -m unittest discover -s tests -p test_bootstrap.py -v` |

`deploy.yml`, after `Tests` succeeds for a push to `main` (or by hand): asks the server to update itself and waits up to 40 minutes for `/health` to report the new commit. It matters to the port in one way: **the server changes whenever `main` does**, with no versioned API, so an installed app will meet servers newer than itself.

`requirements-dev.txt` = `requirements.txt` + `httpx==0.28.1`. `requirements.txt`: `fastapi==0.143.0`, `uvicorn==0.54.0`, `websockets==17.2`, `google-auth[requests]==2.62.0`, `pywebpush==2.5.0`, `tzdata==2026.6`. There is no browser, end-to-end, visual, or accessibility test in CI.

### 8.2 `web/frontend.test.cjs` — 141 tests

Verified at `4b87c8f` by running `node --test web/frontend.test.cjs` read-only: 141 tests, 141 pass (60 at 1.4.0; 50 of those names remain, and 91 are new or renamed, marked **new**).

Harness (`web/frontend.test.cjs:7-45`): loads `icons.js`, `ui.js`, `board.js`, `gamepad.js`, `tournament.js`, `tabs.js`, `offline.js`, `app.js` (minus its boot IIFE) into a Node `vm` context with stub DOM, `localStorage` (returns `null`), `matchMedia` (never matches), timers and animation frames that never fire, a `fetch` that records requests, and base URI `https://example.test/golf/` (so API paths appear as `/golf/api/…`). `motion.js` is not loaded. Session starts as `{ username: "Alice", avatar: "a", account: { id: "42" } }`. Tests assert on generated HTML strings, recorded requests, and, more than before, on the text of the source and the stylesheet — so they pin **copy, structure, ARIA attributes, request payloads and a few CSS rules**, not layout.

| # | Line | Test name | What it pins down | Source |
|---|---|---|---|---|
| 1 | 48 | **new** Aces PvP ranks by MMR, escapes names, formats fractional win rate; it loads the leaderboards | The PvP board: title `PvP Rankings`, `Split 1 · ends in 10 days`; the leader a yellow row (`c-p3 leader-row`) with a trophy for a place, the rest green from `2`; big sticker MMR; `Series 3W–2L–1D`, `Games 11W–9L–2D`; no win rate, no `?`, never "Elo"; names escaped; a guest's row is not a button; request `/api/leaderboards`; `No solo streaks yet` | `acesPaneHtml`, `acesTabsHtml` |
| 2 | 79 | Play solo starts a House rules game straight away, with no lobby, without abandoning a saved game | One request only, `POST /api/solo` with `practice: true`, `house_rules: true`, `best_of: null`, the saved avatar, and no `rules` key; no rules picker shown | `navigate("solo")` |
| 3 | 89 | **new** Your stats (once Advanced stats) are yours against everyone, over every game | The stats query: `player=account:42`, an empty `opponent`, `house_rules=false`, no `patch` | `loadMyStats` |
| 4 | 96 | PVP ranks by MMR from series, with games counted apart; Solo is all time | The same board in detail: rows are buttons to the player's profile with an `aria-label` of place, MMR, series and games; `Finish a Ranked series to get on the board`; your own row blue (`c-p1 mine`) on PvP, Solo and Puzzles, but yellow when you lead | `leaderboardBody` |
| 5 | 125 | records show the biggest yapper, the longest 1v1 game, the bogey monster and the party | Record cards and copy: `Biggest yapper`, `has sent the most emotes`, `Longest 1v1 game`, `It's a party`, `… all played in one game of 4`, `after 41 turns`, `Bogey monster`, `57 pts, the most ever`; empty `No emotes counted yet` | `recordsBody` |
| 6 | 134 | settings follow a signed-in account, except this device's own | Account prefs are adopted; `turnAlerts` stays local; unknown keys ignored; no request on adopt; a change posts `/api/account/preferences` without device keys; a guest's change sends nothing | `syncPrefs`, `setPref`, `adoptPrefs`, `accountPrefs`, `pushPrefs` |
| 7 | 155 | void offer blocks actions and shows timed reply UI | Void dialog opens with `data-void-reply="accept"`, `Completed rounds are preserved`, `NO RATING CHANGE`; `actionAllowed("draw")` false and `move("draw")` sends nothing while an offer is open; dialog closes when the offer clears | `renderVoidOffer`, `actionAllowed`, `move` |
| 8 | 166 | rated exit uses an in-game dialog with the MMR the server says it costs | No native `confirm`; leave dialog text `Leaving loses this game and the series, and costs you 37 MMR`; "stay" resolves false with no request | `abandonExisting`, `resolveLeavePrompt` |
| 9 | 178 | between ranked games everyone is told that leaving loses the series, and what it costs | Signed-in and guest alike: `Leaving loses the series and costs you 8 MMR. Completed games are kept` | `abandonExisting` |
| 10 | 189 | leaving a tournament match warns that the opponent gets it | `Leaving gives this tournament match to your opponent` | `abandonExisting` |
| 11 | 197 | guest exit offers sign-in, and No leaves through the API | Guest in Practice: `Sign in to keep your streak`, `Save your streak by signing in, otherwise it will be lost.`; Leave precedes Sign in; "leave" posts `/api/lobbies/room/leave` | `abandonExisting` |
| 12 | 210 | **new** Sign in goes straight to Google where it can, and says why where it cannot; there is no account page | Sign in is our own button with a cover for Google's over it; `not available on this server`; `Leave your current table`; signed in, the You tab shows `@ann` / `Your account`, whose sheet has Sign out; no unique name yet → a button and a form to choose it; there is no account page | `signInButton`, `signIn`, `canSignIn`, `youPaneHtml`, `accountSheet`, `uniqueNameSheet` |
| 13 | 231 | **new** guest sign-in choice retains the table while starting sign-in | "signin" resolves false, starts sign-in, keeps `session.room_id`, sends nothing | `abandonExisting`, `signIn` |
| 14 | 241 | every selectable rule has examples, hidden by default, with only necessary cards | **22** rules have examples; card counts per example (v3 3, colorblind 6, royal_pairs 2, roman_fives 3, all_in_color 6, angel_numbers[2] 3); each starts `aria-expanded="false"` and `hidden` | `RULE_EXAMPLES`, `ruleHelpCard` |
| 15 | 255 | rated labels show MMR, modifier totals come from each player, Practice alone shows flame | Rated name tag `Alice (1234)`; opponent bar `4 Rules`; streak hidden unless Practice; Practice shows `class="digits streak-count" data-count="7"` and no rating | `renderTags` |
| 16 | 266 | tables of three mark who is up next on their score tag: yours, or that of the opponent showing | Labels `Up next` / `Your turn` / `Their turn`; aria `Alice: 8 points, up next`, `Bob: 10 points, their turn.`; cycle button aria `Show Cy's cards. Swipe to browse opponents.`; fallback when `next_up` is absent; none when `ending`, when the round ends this turn, or at two players | `renderTags` |
| 17 | 294 | the turn tooltip points up at the opponent on show when the turn is theirs, and down at the cycle button when it is not | Callout text / class / anchor: `["Bob's turn", "callout c-s1 up", "turn"]`, `down` with `data-goto="1"` when Bob is off screen; `Final turn · Bob's turn`; own turn `c-p1 down`. At a rule puzzle: a second line `Hint: only "Hold 'em" is in play`, and the difficulty before the prompt (`Impossible • Your turn`) in its color. Tooltips off: that prompt still shows for 5 s from the deal, then fades (`tip-out`), until the next puzzle | `renderChrome`, `puzzleHint`, `puzzleTipShowing`, `difficultyPill` |
| 18 | 356 | **new** a challenge tells the challenger whether their friend was sent a notification, as the friend's settings have it | The three toasts of §6.3: `Challenge sent to Bo.`, `Bo isn't on Golf right now: they've been sent a notification.`, `Bo has challenge notifications off, …` | `sendChallenge` |
| 19 | 371 | **new** a table's menu has its actions, How to play and the preferences, and none of the other pages | `Game 181 · Play until you leave`; buttons `Rules & scores`, `How to play`, (`Copy invite link`), `Leave table`, then Preferences; at a puzzle `How puzzles work`, `Skip to another puzzle`; watching `Stop watching`; none of Match history, Notifications, Patch notes, Privacy. Settings on the home screen keeps them all. `Play tutorial` / `Replay tutorial` on How to Play | `gameMenuSheet`, `settingsBodyHtml`, `tutorialAgainButton` |
| 20 | 403 | **new** people playing each other see the move clock: the last 15 seconds on the tag, and always on the wide action bar | The band counts the last 15 s (`15s left!`) and flashes; the wide bar's clock always runs, or stands at `90` and faint when it is not your move; paused during a void offer; none with nobody kept waiting or the game over; `Out of time: your move was made for you`, once, to you alone; `role="timer"`, `63 seconds left for your move`; flash off with reduced motion | `renderClock`, `tellForced`, `renderChrome` |
| 21 | 459 | a reaction from a player who is off screen is a tooltip by the cycle button with their avatar and name in their color | Off-screen emote markup `player-emote other c-s2` with avatar and escaped name; the opponent showing reacts beside their cards with no label; mute clears others; on results each reaction sits on its own tile | `renderEmotes` |
| 22 | 478 | controller bumpers take the cursor along with the avatar they choose when it rests on the wheel | RB/LB step the checked avatar; the cursor follows only when it rests on the wheel; nothing moves at the ends | `padPress` (`web/gamepad.js:467-474`) |
| 23 | 496 | Settings ends with the credit note and a link to the Figma designs | Exact closing paragraph: `This website has been programmed by Claude Fable 5.2. Front-end design was handmade in` [Figma link] `by Spencer.` and it is the last element of the sheet | `settingsSheet` |
| 24 | 502 | an open rules sheet is redrawn in place by a table update, not closed or slid in again | A table update re-renders an open rules sheet with new values, keeps its scroll position (140), adds class `settled`; other sheets are untouched | `openRulesSheet`, `closeSheetIfStale` |
| 25 | 515 | **new** a rules sheet is drawn again in place once it has risen, so nothing the rise left unpainted stays unseen | 450 + 60 ms after it opens, an open rules sheet (and a lobby's) is drawn once more where it is, scrolled where it was; not if it was closed or replaced meanwhile | `redrawRisenSheet` |
| 26 | 544 | the player popup lists that player's points for each finished game of a series and their sum | `Game 1` / `12 pts`, `Wins` / `1 win`; `Total` only in points mode; `No games finished yet`; your own sheet (and, watching, anyone's) has the whole table side by side; a single game shows `Game 1 of 1` / `Single game`; a series says `Best of`, `5 games · first to 3`, `House rules`; endless: `Play until you leave`, `No set length` | `seriesTally`, `wholeTable` |
| 27 | 576 | **new** rows on the board open that player (the combined Guest row opens nothing), and times read as seconds | Rows are buttons; the guests' row is not; `statSeconds`: `8.4 s`, `1 min 12 s`, `—`; a guest's id is `session.player_id`; `emoteNames.ofc === "Ofc!"` | `leaderboardBody`, `statSeconds`, `myPlayerId` |
| 28 | 586 | **new** a name tag at the table opens that player's profile in a sheet of their color, loading their profile and how they compare | The sheet is in the player's color; requests `/api/profile?player=…` and `/api/stats?player=…`; a seat with no player id asks for nothing | `playerStatsSheet` |
| 29 | 599 | **new** a profile shows who the player is, their numbers, how they compare with you, their bests with yours under them, and their flags | The whole profile: name with MMR, `@nathan · active 3m ago`, Add friend / Friends / Challenge (friends only, not over a table; Puzzle Rush only while it is out), the numbers, `Best 8, now 3`, flags out of all there are, comparison, records held, personal records with yours under them; your own also lists flags in progress, nearest first; over the table `Show stats` / `Show comparison` open the rest | `profileHtml`, `profileNumbersHtml`, `personalRecordsHtml`, `challengeSheet`, `challengePillHtml` |
| 30 | 683 | void action posts corrected lobby endpoint and reply payload | `POST /api/lobbies/room/void-offer`; `POST /api/lobbies/room/void-reply` with `{ accept: true }` | document click handler |
| 31 | 691 | a signed-in player leaves an unfinished Practice game without a popup | No dialog; `POST /api/lobbies/room/leave` at once | `abandonExisting` |
| 32 | 699 | **new** a rule's explanation is one short paragraph; its sub rules are told by their stickers, and a hover has both | One paragraph, no list; sub-rules are stickers (`666: opponents ×6`); a hover's text joins both | `ruleHelpCard`, `ruleHoverText` |
| 33 | 709 | rule eyes sit on the right of the card, outside description copy | Markup order: `rule-help-copy` (containing `rule-example`) then `rule-eye`, labelled `View`, `aria-label="Show examples for K-Q"`; it pulses until opened, not with reduced motion | `ruleHelpCard` |
| 34 | 722 | examples reuse game card markup and front/back flip structure | Example cards use `example-card is-face`, `card-flip`, `face front red`, `face back`; CSS never overrides the card art for examples | `exampleHand`, `web/style.css` |
| 35 | 733 | streak count is an explicit badge beside flame, including zero | `data-count="0"` renders | `renderTags` |
| 36 | 738 | successful sign-in saves and leaves without asking a second time | After sign-in from the leave prompt: posts leave, clears `room_id` and `leaveAfterSignIn` | `finishPracticeSignIn` |
| 37 | 746 | returning to play cancels the sign-in exit detour | `navigate("resume")` clears `leaveAfterSignIn` | `navigate` |
| 38 | 752 | stale sign-in finish cannot clear a replacement table | A finish for an old table leaves the new `room_id`, sends nothing, does not go home | `finishPracticeSignIn` |
| 39 | 760 | table replacement during saved-practice exit keeps the new table | A table change during the leave request (`tableEpoch`) is respected | `finishPracticeSignIn` |
| 40 | 777 | match rules reuse eye controls and place source-active rules first | Rules sheet order: active, then `one move away`, then the rest; chips `active` and `one move away`; "one move away" only on your own sheet | `rulesSheet`, `activeRules` |
| 41 | 797 | active match example uses actual contributing cards with every other slot hidden | `Your current cards`; `aria-label="KH, face down, face down, QD, face down, face down"`; exactly 2 face-up example cards; inactive rules show the stock example (`Five-card flush`) | `ruleHelpCard` |
| 42 | 808 | match preview never reveals a hidden card even if a stale mask includes it | A hidden card named in `rule_previews` indices is still rendered face down | `ruleHelpCard` |
| 43 | 816 | earned modifier with no remaining contributing cards stays active without invented cards | Shows the server note (`Earned earlier…`), zero face cards, chip `active` | `ruleHelpCard` |
| 44 | 825 | match eye toggles remain open across live updates and are isolated by player | An opened example stays `aria-expanded="true"` across re-renders; per player; resets on a different match id | click handler, `rulesSheet`, `ruleHelpCard` |
| 45 | 840 | **new** Solo shows best streak with W-L-D (no win rate), and the current streak under it | Best streak in big numerals by a flame, `now: 2` under it with a flame lit while the run is alive (out at 0, or after a draw); `6W–2L–2D`; aria `best streak 8, currently 3, 6–2–2`; `All time best win streaks against GolfBot`; no win rate | `leaderboardBody("solo")` |
| 46 | 864 | **new** Aces has a Puzzles tab: everyone by Rule Puzzle level, with how many puzzles they have played and their best move score | Four views (`records`, `pvp`, `solo`, `puzzles`), path `/aces/puzzles`; `Loading…`; `No puzzle levels yet.`; rows `120 puzzles`, `Best move 59%`, the level badge exactly as on a puzzle's result; guests one row; a profile's `Puzzle Level`, 1 with no points | `acesPaneHtml`, `acesTabsHtml`, `puzzleLevelBadgeHtml` |
| 47 | 903 | the modifiers bar counts points against the face value of the cards, and previews a staged move | Bar HTML `0 Rules in<br>play (-16pts)`, `1 Rule in<br>play (0pts)`; aria `0 rules in play, -16 points against the cards' face value`; staged preview `<b class="new-score">New score: 9pts</b><br>2 Rules (-5pts)`; opponent's bar changes only if their score would; tag aria `Alice: 9 points once this move is confirmed`; Poisoned Card sticker leads; cancel restores | `renderTags`, `cancelStaged` |
| 48 | 926 | a staged move can be confirmed at once, and asks the server what the score would be | `board.staged.ready === true` immediately; `POST /api/lobbies/t1/preview` with `{ action: "swap", version: 7, index: 2 }` | `playMove`, `stageMove`, `previewScore` |
| 49 | 934 | with a move staged, Enter confirms it even from a focused card, and Escape, Delete or Backspace undo it | Key handling with a staged move; `preventDefault` on each; typing in an `INPUT` keeps its own keys | document `keydown` (`web/app.js:5530-5571`) |
| 50 | 949 | a double-tap flips whatever else has happened at the table, and waits its turn behind a move in flight | Double-tap survives a version bump; expires after `DOUBLE_TAP_MS` (400) + 50; a flip requested while `busy` is queued, sent as `POST /api/lobbies/t1/action` `{ action: "flip", version: 8, index: 4 }` when free, and dropped if no longer legal | `secondTap`, `flipMove`, `drainFlip` |
| 51 | 970 | **new** settings offer the Original, Poker, Night Golf, Pool and Focus themes on their own sheet, and the choice re-skins the page | Locked themes are listed with `Earn "…"`, unnamed, `aria-disabled`, and `pickTheme` ignores them; earned: 5 themes with 6 swatches each, `role="radio"`, exactly one checked; the Settings row names the theme; `data-theme` follows (absent for Original); every theme has its block in the CSS | `themeListHtml`, `pickTheme`, `themeSheet`, `settingsSheet` |
| 52 | 1007 | at a table of three or more, a tag counts down to its turn: Up in 3, Up in 2, Up next | Labels from `up_in`; aria `Alice: 8 points, up in 3 turns`; `turnsUntil(0) === null` at two players | `renderTags`, `turnsUntil` |
| 53 | 1024 | solo results have two graphs, a table between people keeps all three | `chartViews()` → `["game", "series"]` solo, `["game", "games", "series"]` otherwise | `chartViews` |
| 54 | 1031 | **new** the results graph opens on what the table is at: the game, or in a series past its halfway, the total through the series | The graph opens on the game just played, or on the series total once half the series (rounded down) is done: best of 5 from the 2nd game, of 7 from the 3rd, of 3 from the 1st; a single game has only the one view; a view picked by hand holds for those results only | `chartView`, `chartViews`, `chartPoints` |
| 55 | 1052 | the records added in 1.4.0 each have a card | Copy for `CPU vs. all players`, `Luck of the draw` (`… gets to go first 66.7% of the time (14 of 21 games)… because of course they do!`), `Spreading the gospel` (`through invite links`), `Quite the spectacle`, `Newest recruit`, `David vs. Goliath`, `Leaves out Poisoned Card.`, `Highest MMR`, `Well connected` (`has added the most friends`, `Nobody has added a friend yet.`) | `recordsBody`, `recordCards` |
| 56 | 1084 | advanced stats show both ratings and the first-turn rows | `MMR (series rating)` `1,162? <small>±290 · 1W-0L-0D</small>`; `Game rating`; `Game record` `6W-3L-1D`; `Went first` `62.5% (5 of 8)`; win rates going first / not; rule activations in a card of their own; no ratings in head-to-head | `statsTable`, `recordText` |
| 57 | 1104 | Host a Table offers Solo, which starts a custom match against Golfbot | `Solo` option; `Just you against Golfbot`; no `Spectator Odds`; submit posts `/api/solo` with `practice: false`, `game_type: "1v1"`, `best_of: 3`, `series_mode: "points"` | `startSetup`, `setupPage`, `submitSetup` |
| 58 | 1117 | **new** Watch shows tournaments being played as cards of their own, then Ranked PvP, Casual PvP and Solo games (a tournament's matches only in its card) | Watch: tournaments in play as cards, then `Ranked PvP`, `Casual PvP`, `Solo Games`; a tournament's matches and your own game not listed; empty notes for each; `Game 2 of 3 · Best of…`, `Live` within 90 s of a move, else `1m ago`; `1 spectating now`, `Tap to spectate!`; tall card for long scores | `watchPaneHtml`, `watchCardHtml` |
| 59 | 1165 | Match history has the same three lists, with finished tournaments under Tournaments | Requests `/api/history?kind=pvp&limit=12&offset=0` first and the others only when turned to; `/api/tournament-history`; `games between players`; `Round robin · 3 players · … · Bob <b> won` (escaped); `Tournament Matches` | `historyPage`, `historyPaneHtml` |
| 60 | 1189 | the notes of a new patch pop up once, with an x and Start golfing! | A sheet when `golf-played-patch` is older; `data-patch-close`; `Patch 1.4.0`; only the current patch's notes, escaped; `Start golfing!`; closing it writes the key; not shown again; never on a first visit | `patchPopup`, `closePatchPopup`, `markPatchSeen` |
| 61 | 1213 | a patch can sort its notes under headings of its own | `sections` render as `<h3>` + `<p>• note</p>`; empty sections omitted; legacy heading `Play and interface` | `patchNotesHtml` |
| 62 | 1223 | Host a Tournament sends the format, seeding, fill and ranked choices with the match settings | Page copy (`Host a Tournament`, `Lose once and you're eliminated.`, `Every match-up: one game.`, `Everyone plays everyone once.`, `a CPU opponent joins so nobody sits out`, `count toward MMR, and are played on House rules`); field order; defaults `style: "wins"`, `length: 1`; `POST /api/tournaments` body fields; opens the new tournament | `startSetup("tournament")`, `setupPage`, `submitSetup` |
| 63 | 1248 | the tournament page is a lobby before the start and a bracket with standings after | Lobby: host controls and their order, `CPU opponent`, invite link; non-member sees Join only; live: `Your match is on`, bracket columns, `To be decided`, `Match finished`, `Still Seeding`, `Standings` (each player a button to their profile), `Out`; spectator `2 spectating now`; finished `Wins the Tournament!` | `renderTournament` |
| 64 | 1293 | a tournament host invites players as a table host does, and the invitation says what it is to | `hostedLobby()` is the open tournament for its host; `POST /api/tournaments/cup1/invite` with `player_id`; invite pill `Tournament invite!`, `Ann · Friday Cup`, `Double elimination · `, `Ranked`; no `tournamentChip` | `hostedLobby`, click handler, `renderInvitePill` |
| 65 | 1309 | **new** a player card shows every record they are part of; Golfbot's only its records | `Records held` includes records they took part in and `Best PvP win streak`; Golfbot's card has only its records | `loadPlayerCard` |
| 66 | 1326 | **new** the home screen has five tabs, Play in the middle; the one showing is lifted with arrows to its neighbors | Tabs `flags, you, play, watch, aces`; `aria-current="page"`; one pair of arrows, the one with nowhere to go disabled; paths `/watch`, `/aces/pvp`; Start a Game's four ways; Pass & Play is reached through Play with Friends (`or Pass & Play`) | `tabBarHtml`, `startGameHtml`, `tabPath` |
| 67 | 1349 | **new** the Daily Puzzle shows its starting hand, every score fetched in a scrolling list, and your best | `Daily Puzzle #7`; the hand with two cards up; every score fetched; the star only on your row; first time `In 5 moves, get the lowest margin vs PuzzleBot`, `No score yet!`, `No scores yet` | `puzzleHtml` |
| 68 | 1364 | **new** Friends: a guest is asked to sign in; friends show what they are up to, with a way to watch a game | `Sign in to add friends`; `Watch Ann`, MMR; `In-game`, `Solving the puzzle`, `Online`, `Active 2h ago`, `Offline`, `Friend requests (1)`; one mark at each row's end: binoculars, a green dot, or nothing | `friendsHtml` |
| 69 | 1389 | **new** Flags: each flag is locked for now, with what it would unlock; You has the emote editor in one Emote Bar box | Every flag a card with what it unlocks under its picture, how it is earned and `{n}% of players`; order: to do (nearest first), then completed; the `Free MMR!` emote is a debug server's; the emote editor on You, with a place for each locked emote | `flagsPaneHtml`, `emoteEditHtml`, `flagUnlocked` |
| 70 | 1437 | dates within the last 24 hours read as how long ago | `1 second ago`, `45 seconds ago`, `1 min ago`, `59 mins ago`, `1 hour ago`, `24 hours ago`; older → locale date | `dateLabel` |
| 71 | 1446 | the emote bar shows the emotes chosen in Settings > Emotes, in their order, with the sayings in two rows | Default bars (locked ones left out until earned: 12 buttons, 14 with `save` and `ranked`); sayings split in two rows (first half on top; an odd count puts the extra on top); tap-to-choose, swap, remove, add-to-end; aria labels `Take Join Ranked! off your bar`, `Add Not my tempo. to your bar`; a kind can be emptied; Settings has no way into the editor; unknown and duplicate ids are dropped | `emoteBar`, `emoteButtons`, `emoteEditHtml`, `pickEmote`, `dropEmote` |
| 72 | 1495 | **new** a flag is new for a week: still to do it heads the list, and it wears a NEW pill; completed ones are at the bottom | New = 7 days from `added`; new ones still to do come first; `NEW` pill, also on a completed one; Silly Goose, Masked Bandit, A buck or two: copy, rewards (`4 Queen Card Skins`…), designs hidden and unwearable until earned; Your Deck and the emote editor show locked ones face down with the flag to earn in their label | `flagsPaneHtml`, `flagIsNew`, `equippedSkin`, `deckHtml`, `emoteEditHtml` |
| 73 | 1586 | **new** a lobby has the chat button in your own name card, its emotes float from it, and each emote shows beside its sender's name | The chat button in your own row; `emote-pop lobby-pop` with the same menu; a bubble beside the sender's name, `role="status"`, that keeps its timing over redraws and is replaced by their next; seats moving up carry emotes; mute; the same in a tournament's lobby, four seconds each | `renderRoom`, `redrawLobby`, `morph`, `renderTournament` |
| 74 | 1657 | **new** at a finished tournament each emote has a holder of its own in the standings, and the one you send is up at once | A holder per player in the standings; your own emote is up before the server answers, and its answer takes the same bubble on | `standingsHtml`, `cupEmoteOf` |
| 75 | 1685 | **new** your own emote at a table is up at once, and the table's word for it carries the same bubble on | Your emote shows for 4000 ms from the tap; the table's copy keeps the first one's end; a spectator's waits for the table | `sendEmote`, `syncEmotes` |
| 76 | 1704 | **new** a mouse wheel turned up or down scrolls an emote strip sideways | The wheel handler of §3: 1:1 pixels, 32 px a line; `html.wheeled`; pinch, sideways scrolls and strips with nothing more to show are left alone | `wheel` listener `web/board.js:2346-2363` |
| 77 | 1724 | an emote added to the game later starts off the bar, for a new player and for one with a saved bar | New emotes are off the bar by default; the five-saying bar migrates to all sayings, locally and when adopted from an account | `emoteBar`, `unchosenEmotes`, `syncPrefs` |
| 78 | 1741 | **new** Settings has a Reduce motion switch, off unless chosen | The `Reduce motion` row, `Off` by default | `prefsHtml` |
| 79 | 1747 | **new** the Play tab's matches show what a Ranked series did to each player's MMR | `+12 MMR` / `−9 MMR` by each name; nothing for 0 or unknown; never the rating itself | `mmrChange`, `matchesHtml` |
| 80 | 1756 | **new** a session against Golfbot shows the longest streak it reached, in place of the mode's icon | The longest streak of the session (from each game's saved `streak`, or counted), in the mode icon's place; aria `Solo, best streak 5, you won` | `sessionStreak`, `matchesHtml` |
| 81 | 1771 | **new** the Play tab's matches: the mode's icon, a trophy by whoever is ahead as the series is counted, yellow only when that is you | Six mode icons and names; the icon yellow for your win, purple for your loss, blue otherwise; who is ahead (games won, or points where points decide); the trophy in place of the leader's avatar, yellow only for you | `modeIcon`, `matchLeader`, `matchesHtml` |
| 82 | 1812 | **new** every match on the Match history page is drawn as a whole card, not only the first | Every match is a whole card | `matchArticleHtml` |
| 83 | 1819 | **new** Match history draws a card's table lazily: its head at once, its games a part at a time as it nears the screen | Short tables whole; a long one, or one further down, holds its room (`Loading games…`) and fills 20 rows at a time, the last part with the totals; a redraw leaves a filled table alone | `historyPaneHtml`, `fillMatchRows`, `morph` |
| 84 | 1858 | **new** a rule's parts in the stats tables are marked in the table itself (no :has() rule that restyles the whole page) | `has-parts`, `sub-rule`, `sub-last` classes; no `:has()` of that kind in the CSS | `ruleActivationsHtml` |
| 85 | 1868 | **new** Pool's caustics drift inside a still sheet the size of the screen, and the emote bar sits over any lifted card | `#caustics` is fixed, still and clipped; only its layers move; `z-index`: emote menu over a dragged card, under one in flight | `web/style.css` |
| 86 | 1881 | **new** an offline friend is greyed in its colors, not by a filter, and a wide avatar is drawn to fit beside a name | An offline friend's avatar has colors of its own, no filter or opacity; a wide avatar is drawn smaller to fit its column | `avatarFit`, `friendsHtml` |
| 87 | 1903 | **new** Puzzle Rush: only its player asks for the next puzzle, never someone watching their table | Only the player of a race table asks for the next puzzle | `renderRacePuzzle` |
| 88 | 1914 | **new** Rule Puzzle levels take 2 more points each 10 levels: the server's curve, worked out the same way here | Level curve: 10 points a level for 1–10, 12 for 11–20, 14 from 21; `7 more points to level up!`; the bar's `progressbar` values | `pzLevelAt`, `puzzleLevelHtml` |
| 89 | 1927 | **new** Rule Puzzle progress: the points earned take the verdict's place, the level and its bar are drawn as they stand, and each result plays once | `+3pts` `Earned` (or `0pts` in red) where the verdict was; level badge and bar; each result plays once; haptics `snap`, `win`, `lose` as each is first shown; with no points kept, the verdict stands | `renderRulePuzzle` |
| 90 | 1967 | **new** a rule puzzle result lists the best three moves by margin against PuzzleBot (lower is better), each by its place, and marks yours | The best three moves with margins, your own marked by a tick, a dash or a cross; `Correct!` / `Almost!` / `Incorrect!`; `Your move · #7 of 9`; cards named as little hands with suits (words kept in `aria-label`); `Judged on average margin vs PuzzleBot, so luck is ruled out. Lower is better!`; `Best move 38%`, `Top 3 move 75%`; `Puzzle 3 · Hold 'em`; How puzzles work and its points table | `renderRulePuzzle`, `moveWords`, `rulePuzzleHelpSheet` |
| 91 | 2079 | **new** the results leaderboard ranks each player, tied margins sharing a place, and more rows load after the first | Places shared by equal margins (1, 2, 2, 4); `3 tries` / `1 try`; a further page is only the new rows | `puzzleRowsHtml` |
| 92 | 2096 | **new** an invite link welcomes the player with Google's button laid over Sign in at once, and says what to do inside another app's browser | `@nathan invited you to play Golf`; Google's button over Sign in at once; inside another app's browser: `Google doesn't allow signing in from inside Instagram. Copy the link and open it in Safari or Chrome`, with a copy button; which agents count | `arriveByInvite`, `inAppBrowser`, `canSignIn` |
| 93 | 2125 | **new** a finished split's recap: the podium, your place, MMR and records, then on to the next; seen once it is put away | `You made the podium!`, `You won Split 1!`, `Split 1 is over!`; gold, silver and bronze rows; `3rd of 9 players`; `Split 2 has begun · ends in 2 weeks`; putting it away posts `/api/split/recap/seen` once; a preview never does; `ordinal` | `offerSplitRecap`, `splitRecapSheet` |
| 94 | 2164 | **new** a split recap already seen, or none, opens nothing; someone new who sat it out is spared it | Nothing opens for a seen or missing recap; a newcomer's is marked seen unshown | `offerSplitRecap` |
| 95 | 2177 | **new** a page whose session the server has lost (it was restarted) opens one again and asks once more, with Google's button laid out for the new nonce | On `Open the home page to create a session.` or `Refresh the page and try again.`: `GET /api/session`, then the request once more with the new token, keeping this device's name and avatar; once only | `api`, `reopenSession` |
| 96 | 2199 | **new** Quick Play sits under Play Ranked in Start a Game, with a queue, count and sub line of its own | `Quick Play` / `Nothing at stake!` in orange under `Play Ranked` / `Play a series, gain MMR!`; counts; `In queue… tap to leave`; the pill's name, color and offer text | `startGameHtml`, `queuePillHtml` |
| 97 | 2231 | **new** a match found is accepted for a player in the menus; not at a table, in the background, or with the setting off | §1.10: accepted once, only in the menus, in front, with the setting on; matched at once → `/api/queue/enter` | `autoAcceptOffer`, `prefsHtml` |
| 98 | 2256 | **new** joining Quick Play posts its queue, and the match found is told as casual games | `POST /api/queue/join` with `mode`; toast `Quick Play · casual games…` | `joinQueue`, `enterQueueMatch` |
| 99 | 2269 | **new** between Quick Play games the next is asked for and accepted as a Ranked rematch is; a lobby closed offers another opponent | `Rematch`, `Accept rematch`, `Waiting…`; `Quick Play · 2 games played`; running totals; `Lobby closed` with `Exit` and `Play again` | `renderSummary` |
| 100 | 2293 | **new** a tap on a button drawn again under the finger still counts; one that slides onto another control does not | §4.2's "same control" rule, both ways | tap guard `web/ui.js:492-554` |
| 101 | 2314 | **new** the results' Play again answers at once, waits for a move still on its way, and can be pressed again if turned away | Pressed in at once, waits for the last move to land, then sends; turned away, the button is as it was | `resultsMove` |
| 102 | 2338 | **new** the results fade out as the next game is dealt, and are fitted to the screen by their laid-out size | The results fade as the next game is dealt and take no taps; the graph is fitted by laid-out size | `leaveSummary`, `fitSummary` |
| 103 | 2359 | **new** Watch cards carry no chip for the kind of game (their list says it); Match history says it with the mode's icon, and no chip | No mode chip on Watch cards or Match history; `Play until you leave`, `Abandoned`, `5 games · total pts`, `Voided` | `watchCardHtml`, `matchMetaHtml` |
| 104 | 2374 | **new** Rain check unlocks the "gtg!" saying, held back until it is earned | `Rain check` unlocks `gtg!`; held back until earned | `FLAGS`, `flagUnlocked` |
| 105 | 2382 | **new** The Tutorial sits under Solve Daily, and starts a game of its own against Golfbot | The button's place and words; `POST /api/tutorial` | `tutorialButtonHtml`, `startTutorial` |
| 106 | 2396 | **new** A hand shows its owner's designs on every screen, the piles show the designs of whoever is looking, and a card picked up shows its holder's | Whose design a card wears: a hand its owner's, the piles the viewer's, a held card its holder's; not one still locked; a table that does not know yours is told once (`POST /api/deck`) | `tableSkin`, `boardView`, `tellTableDeck` |
| 107 | 2443 | **new** The Tutorial button says how far through you are, and is gone once the Tutorial is done | `{n}% Completed`; gone at 100; a new deal starts the coach over but keeps the furthest; an account never lowers it; a game played out is 100 | `tutorStep`, `tutorReached`, `adoptPrefs` |
| 108 | 2475 | **new** The Tutorial's coach keeps clear of what it points at, leaves Golfbot's turn in view, and says only what was played | The bubble's placing; card faces' layers (torn 5 only in its design; 6 and 9 underlined; pictured cards); the values row; the coach's words after a pair, or none | `tutorBubbleTop`, `faceHtml`, `tutorValuesHtml`, `tutorStep` |
| 109 | 2555 | **new** The Tutorial's coach steps through the flips, the pair (the one move it takes there), going fish and a flip, then leaves the game to the player | The Tutorial step by step, verbatim lines; the pair lesson takes one move alone, and any other shakes the coach with haptic `lose`; Golfbot held (`/tutorial-hold`) until the line is read; no line over 175 characters | `TUTOR_STEPS`, `tutorRefuses`, `tutorTakes` |
| 110 | 2632 | **new** Once the Tutorial's game is over, the house rules are offered before its results, and taught a move each | `Learn the house rules?`; the page has 13 lessons (the server now deals only the 9 whose rules are House rules, `server.py:1880`), `House Rule 1 of 13`; the one move each takes; leaving part-way keeps the lesson (`pause`); Beggars' lesson; no line over 175 characters | `lessonSteps`, `lessonGo`, `OFFER_STEPS` |
| 111 | 2694 | **new** with tooltips off, a bonus move (a swap, trade, peek, lock or burn) still says what to do | The six bonus phases keep their prompts with tooltips hidden; `html.bonus-move` | `promptText` |
| 112 | 2712 | **new** before a limited-time mode, a sheet says what it is, with Play and "Don't show again" | `Play Puzzle Rush!`, `Play Rule Draft!`, `Don't show again` per mode; before release `Unlocks in 2 hrs`, no Play and no switch; `Don't show again today` | `ltmIntroSheet`, `ltmIntroWanted`, `ltmUnlockShort` |
| 113 | 2738 | **new** a friend's challenge: a notification switch of its own, on unless turned off; the sheet says they are told | On by default, device-only, sent as `challenges`, off with the main switch; the sheet's `Lily will get a notification that you challenged them!` | `alertsHtml`, `alertsWanted`, `challengeSheet` |
| 114 | 2754 | **new** new settings: a red dot with no number on the gear and on their page's button until Preferences is opened, then NEW on each for five seconds | §1.9 in full: the dots, `golf-settings-seen`, three `NEW` pills beside their rows for 5000 ms, once | `unseenSettings`, `topbar`, `notesTabsHtml`, `notesViewHtml` |
| 115 | 2773 | **new** notifications not yet read: counted on the way to History, a dot on the gear, marked in History, and a chip on the home screen | §6.9: counts, the gear's dot, unread rows, the notifications-off note, the home chip, a stale count ignored, opening on History | `notesHistoryHtml`, `notesCardHtml`, `notesTold` |
| 116 | 2800 | **new** someone joining Quick Play, Rule Draft or a Puzzle Rush: a switch of its own, and a toast with Golf open | The casual switch and its toasts; not while queued, nor with it off | `casualJoinedToast`, `alertsWanted` |
| 117 | 2820 | **new** Puzzle Master's puzzle card: one card of your own, shown and worn alone, cut into puzzle pieces | 39 possible cards; only yours (`myFlags.puzzle_card`) is offered; drawn cut into pieces | `deckOffers`, `faceHtml` |
| 118 | 2838 | **new** Ace of Clubs: 50 hours of Golf unlocks the Ace of Clubs with the golf club across it, in the card's own colors | `Play 50 hours of Golf.`; six pictures, one per card color | `FLAGS`, `faceHtml` |
| 119 | 2851 | **new** an emote picture is asked for by its versioned URL, so new artwork replaces the browser's copy at once | `…/emotes/laughing.png?v=<hash>`; every emote drawn through one function | `emoteSrc` |
| 120 | 2863 | **new** A newly unlocked card skin is counted on the You tab and on Your Deck's button, and has a NEW pill in Your Deck, until its card is tapped | Counts on You and Your Deck, `4 new card skins`, until each card is tapped; a first device starts with none new; a flag not yet claimed counts | `newSkins`, `settleDeckSeen`, `seeDeckCard` |
| 121 | 2913 | **new** with auto-accept on, a match found is never put to a player in the menus: they stay "In queue" until the table opens | §1.10's silence: `In queue` throughout; shown if accepting failed; a decline is not told, an expired offer is | `quietOffer`, `shownQueue`, `pollPresence` |
| 122 | 2958 | **new** Aces marks what has changed since it was last looked at: counts on its tab and its views, and how far each player has moved | Counts of climbs, newcomers and new record holders; pills `+2`, `−1`, `NEW` with spoken equivalents; seen on looking, pills kept while in front; a record's pill goes 5 s after it has been on screen | `acesCheck`, `acesNewCount`, `tendRecordPills` |
| 123 | 3028 | **new** Puzzle Rush: a limited-time button, a queue pill like the other queues, and helpers for the table | Its button, days left, countdown before release (`05:42:10`), `4 hrs and 20 mins`; queue pill; counts; clock `1:30`; places `1st`; points in flight not yet counted; emotes on the result; cards face down until the start | `racePillHtml`, `followRace`, `raceShown`, `boardView` |
| 124 | 3098 | **new** a card of Your Deck is carried onto the card it swaps with; let go anywhere else, or called off, it goes back | `Tap a card, then the card to swap it with, or hold and drag it there`; drop targets; springs and lean (at most 20°); a cancelled carry goes back; no text selection meanwhile | `deckDropAt`, `deckDragEnd`, pointer listeners |
| 125 | 3157 | **new** with no connection Play Solo is dealt on this device, and its table answers the page as the server would | `You're offline.`, `Can't reach Golf. Check your connection.`; what is dimmed; Solo, Pass & Play and rule puzzles dealt on the device; the same addresses answered there; kept, resumed, left; nothing else offered | `api`, `offlineDeal`, `offlineRoute`, `offlineBoot` |
| 126 | 3255 | **new** the service worker hands back what was kept when the site cannot be reached, and nothing but the network's when it can | §6.1.1, request by request | `web/sw.js` `fetch` |
| 127 | 3302 | **new** a profile just opened gives everything on it a turn to come in: each number a row at a time, cards from their grid's turn | A profile's parts come in one by one (55 ms apart); none with motion reduced | `profileEnter` |
| 128 | 3327 | **new** a profile writes a record as its wins, losses and draws each with its letter, Golfbot's too | `12W-7L-1D` everywhere on a profile | `profileHtml` |
| 129 | 3338 | **new** beside the table, on a large screen: your friends, slim, with no MMR and one mark each | The friends panel beside a wide table: rows, spoken states, one dot; as tall as the action bar; none in the Tutorial or with no friends; asked for only where shown | `boardFriendsHtml`, `refreshBoardFriends` |
| 130 | 3389 | **new** a player's page is as wide as the home screen; Match History's "ago" is the size of the Friends box's | `48rem` page width; `1.3rem` "ago" | `web/style.css` |
| 131 | 3397 | **new** someone new to Golf is welcomed first: Learn to Play! goes to the Tutorial, skip to the home screen, and it is not shown again | Who is welcomed; `Welcome to Golf`, `Skip`, `Learn to Play!`; `golf-welcomed`; where each leads; motion, and none when reduced | `welcomeDue`, `welcomeHtml`, `leaveWelcome` |
| 132 | 3458 | **new** Rule Draft has a button of its own in Start a Game, locked until it is out, and a lavender queue pill | Its button (`Draft your rules, then play`), locked or absent; pill in the limited-time blue; `Casual games · rules drafted` | `startGameHtml`, `queuePillHtml` |
| 133 | 3482 | **new** the draft: two rules to keep one of, your picks under them, your opponent's over them, smaller | `Keep Hold em: Poker`; drafted rules small, with empty places for those to come | `draftRuleHtml`, `draftRowHtml` |
| 134 | 3493 | **new** notifications: a switch for new splits and limited-time modes, sent with the subscription | The drops switch, device-only, sent as `drops` | `alertsHtml`, `alertsWanted` |
| 135 | 3502 | **new** Rule Draft deals J-J and Q-Q as two rules; a table with one of them names and draws that pair alone | `J-J: bonus swap` and `Q-Q: bonus swap`; a table with one shows that pair's words and sticker only | `draftRuleHtml`, `ruleAsPlayed`, `variantsHtml` |
| 136 | 3518 | **new** Beggars: the guess card has no way to pass, and a switch to save the guess for the rest of the game | 13 ranks, no pass; `Save choice and don't show again`, `Just for this game.`, `role="switch"` | `renderModal` |
| 137 | 3534 | **new** Beggars: a saved guess made without asking is told, to the guesser too | `Beggars: your saved guess, Queen, was right for Cy's card!`; the other player told too; a guess you made yourself is not told back | `reportGuess` |
| 138 | 3548 | **new** a rule puzzle's rules tag: the House rules always in, padlocked; the add-ons chosen with a checkbox, kept for the next puzzle | `Puzzle rules`: House rules padlocked (`V10 engine: always in`), add-ons with checkboxes from `prefs.puzzleAddons`; not in a race or a Daily Puzzle | `puzzleRulesHtml`, `puzzleAddons` |
| 139 | 3566 | **new** Your Deck is kept with the settings: a device's deck from before moves into them, and the account's wins | §1.8 in full; an unreadable deck is an empty one | `loadDeck`, `equipSkin` |
| 140 | 3584 | **new** Leaving a queue takes you and your count off its badges at once, and a presence update from before it does not bring them back | Off the queue and one fewer at once, then the answer's `counts`; a poll asked for before is not believed | `leaveQueue`, `adoptQueue`, `pollPresence` |
| 141 | 3611 | **new** a card burning burns over the table, out of its slot: nothing the slot does next hides or cuts it short | Drawn on a layer over the table; the results wait for it (`BURN_MS + 60`); clip-path, not a mask | `burnCard` (source text) |

Behaviors in this appendix's scope that have **no** frontend test: the haptics' patterns and the iOS overlay, the tap guard's 12 px and 700 ms, cursor navigation scoring, trigger-drag, rumble, the controller help list's strings, `toggleAlerts` / `subscribeAlerts` / `dropAlerts`, `buzzTurnNotification`, the record pill, the badges' motion, `low-fps`, and `sw.js`'s `push` and `notificationclick`.

### 8.3 `tests/*.py` — 663 tests in 48 files

Run at `4b87c8f` from an exported copy of the commit (Python 3.14): 663 tests, all pass, in 90 s. (388 in 29 files at 1.4.0.) Summaries below come from the files' docstrings, test names and, for the push, notification, queue, challenge, move clock, Beggars, deck, Quick Play, Rule Draft, Puzzle Rush, recap and Tutorial files, from their bodies. For exact field names and payloads, read the test body or Appendix A. `:n` is a line of the row's file. Files that are new since 1.4.0 are marked **new**. Removed since: `test_cloudflare.py` (the PC hosting scripts went with it, `ba07da4`).

"Client-observable" = affects what a client must render or send.

| File | Tests | Covers | Client-observable behaviors |
|---|---|---|---|
| `tests/test_accounts.py` | 12 | Google sign-in verification, account persistence, unique names, display-name history | Login requires CSRF token, a valid Google credential and a fresh nonce (`:84`); the nonce stays good while the page is open (`:99`). Boards show a signed-in player under their current name and avatar (`:116`). Display name follows the account to every device (`:135`). Previously used names are listed newest first (`:159`; the page no longer shows them). Sign-in is optional; unconfigured hosts reject credentials (`:227`). Popup / referrer headers for Google (`:236`) |
| `tests/test_avatars.py` | 13 | Avatar catalog, seat assignment, validation, page assets | `/api/avatars` catalog and session default (`:44`). Only `selectable` avatars can be chosen; unknown or reserved ids are rejected (`:25`, `:82`). Omitting the avatar keeps the previous choice (`:88`). Two players may wear the same one (`:63`). Presence lists avatars and queue size (`:93`). `/notifications` and its three `home-screen-N.png` images (`:103`). Every script and stylesheet (`:111`) and every emote picture (`:122`) has a version in its address |
| `tests/test_beggars.py` | 5 | **new.** Beggars Will be Choosers: ties, no passing, a saved guess | A tie goes to whoever showed the card first (`:19`); a tie from the opening flips means no guess until one is alone at the top (`:39`). A guess has to be made: no pass (`:80`). `save` makes the same guess, unasked, for the rest of that game, and says so (`last_guess.saved`, `:89`) |
| `tests/test_bootstrap.py` | 9 | Launcher environment recovery | None (host tooling) |
| `tests/test_bot.py` | 7 | Bot search tactics and information boundaries | None (engine). The bot never reads hidden cards |
| `tests/test_bot_workers.py` | 5 | Bot CPU isolation, capacity, deadlines (async) | None directly (bot turns complete promptly) |
| `tests/test_deck.py` | 6 | **new.** Your Deck: each player's card designs at the table | `POST /api/deck` `{choices}`; the snapshot's `skins`, one map per seat, and `discard_owner` (`:43`). Debug designs refused elsewhere (`:55`); a flag's design only once earned (`:61`). A debug server hands out every flag (`:74`). Kept through a restart (`:107`) |
| `tests/test_demo.py` | 5 | **new.** A debug server's demo games, players and tournament | Debug only, but pins the Watch list: friends' games first, then the latest move (`:64`); a finished series stays a minute with its winner (`:50`) |
| `tests/test_features.py` | 28 | Rule scoring (Roman Fives, Hold'em, straights, ripped five, four of a kind, Beggars) | Mostly engine. Client-facing: both Vs of 10 stack V2 (`:97`). Four-of-a-kind arrangement choices, including declining (`:249`, `:268`, `:280`). Beggars: correct guess and trade, no passing, ties, and at a big table only the next player guesses (`:320`, `:340`, `:353`, `:369`). Help text for every rule comes from one rules file (`:401`). Multiple effects each report a numeric value (`:422`). Visible effect totals apply only proven divisions (`:432`) |
| `tests/test_flags.py` | 50 | **new.** The flags: how each is earned and what it unlocks | One test per flag for its condition. Client-facing: `share` (`:329`), `progress` (`:345`), what each unlocks (`:355`). A record changing hands pushes to both players (`:392`). Display names: emoji allowed, 12 characters as seen (`:429`); unique names `[a-z0-9_]{3,12}` (`:436`). `POST /api/clock` gives the hour a game ends where the player is (`:445`). A flag's emote is refused until earned (`:605`). The same emote 3 times in 2 s counts as spam (`:577`). Puzzle Master's card is one per player (`:786`) |
| `tests/test_friends.py` | 14 | **new.** Friends, challenges, invite links, profiles | Request, accept, remove, and statuses `online` / `offline` / `puzzle` / `in_game` (`:85`). The whole challenge exchange: one at a time, cancel, decline told once, accept seats both, from a solo game too; `notified` follows the friend's own switch (`:128`). A Puzzle Rush challenge is private (`:184`). `invite-friend`: `404`, `409`, `403`, `{sent: true}` (`:240`). Puzzle levels board with one guests' row (`:105`). Profile's `friend` is `none` / `outgoing` / `incoming` / `friend` / `self` / `signin` (`:265`). Invite links make friends, and count sign-ups only (`:297`) |
| `tests/test_game.py` | 36 | Core turn engine | Engine. Client-facing consequences: which actions are legal after flip / draw / discard; hidden cards replaced without being revealed (`:138`); the final turn waits for an action (`:222`); a previewed move shows exactly what the move played does (`:363`); what the final reveal does and does not earn (`:302`, `:331`, `:347`); bonus swaps queue separately (`:575`) |
| `tests/test_history.py` | 15 | Saved match history and persistence | History entries carry each game, ties, winner and summed points (`:29`). Series winner is by wins, not points (`:46`). "Yours" follows the account, whichever browser it was played in (`:68`). No card or session secrets (`:91`). Solo and multiplayer both appear with the correct `viewer` (`:110`). Pagination; unauthenticated access rejected (`:183`). Session cookie and history survive a restart (`:235`) |
| `tests/test_hosting.py` | 8 | **new.** Backups, the server log, `/health`, deploys | None for the client, but the log leaves out frequent requests (presence, push, moves, previews, emotes: `:139`) |
| `tests/test_house_lobbies.py` | 13 | House-rules presets, continuous play, presence, invitations, queue declines | A declined pair meets again only after 10 s and a fresh join (`:60`, `:77`). Host can turn off score previews (`:92`) and hide win chances from spectators (`:100`). House preset overrides tampered settings (`:107`). Continuous play has no win target (`:144`). Lobby count, invites, accept; private identities not leaked (`:190`). Decline, expiry, offline and busy players (`:217`) |
| `tests/test_lifecycle120.py` | 14 | Practice / solo lifecycle, forfeits, void offers, timeouts | Play Solo is always House rules and counts toward the streak (`:42`); each saved game keeps the streak it left (`:59`). Guest leave resets the streak and discards the game (`:76`). Forfeit counts once (`:85`). Void pauses play, discards only the current game (`:108`); each player may decline once per game (`:123`). Account game survives restart and a new browser (`:135`). Timeout forfeit and reconnect grace (`:173`). Offer timeout (`:192`). Private lobbies cannot offer a void or gain rating (`:204`). Legacy URL redirect (`:210`) |
| `tests/test_modifier_counts.py` | 9 | `modifier_counts` per player | The rules-in-play counts on the tag bar: instances per rule, what stacks, never exposing hidden patterns (`:49`), counts belong to the causer (`:54`), each rule's parts recorded with it (`:67`) |
| `tests/test_move_clock.py` | 10 | **new.** The 90-second move clock between people | `clock: {seats, left, paused}` and `move_seconds` in the snapshot (`:144`). Out of time: a card is drawn and discarded (`:54`), a turn ends where it stands (`:80`), opening flips are made (`:101`), a guess is made at random (`:196`); `forced: {seats, version}`. Runs only while someone is kept waiting, i.e. has the table open (`:117`); stands still during a void offer (`:134`); never in solo, Pass & Play, puzzles or AI matches (`:180`) |
| `tests/test_new_rules.py` | 15 | **new.** The nine rules added in 1.7.0 | Scoring of Colorblind, V3, Royal rows, V-Color (`:31-55`). New phases and snapshot marks: Socialism's and Capitalism's turn after the opening flips (`:83`, `:100`); locked cards (`:112`, `:133`); peeks, shown only to whoever made them (`:144`, `:207`); a burn leaves an empty place that counts as face up (`:156`, `:197`) |
| `tests/test_notification_history.py` | 5 | **new.** §6.9 | Newest first, unread until read, 100 kept; drops count from a player's first look (`:17`, `:31`, `:39`). Kept with notifications off, and the `409` wording (`:63`); records for both players (`:87`) |
| `tests/test_odds.py` | 5 | Spectator win-chance estimate | Chances add up; face-down cards never change the estimate (`:25`); a finished game has none (`:46`) |
| `tests/test_offline_table.py` | 9 | **new.** The table the browser plays by itself | Same snapshot and refusals as the server's (`:79`, `:94`). Kept and resumed as it was (`:106`). Pass & Play for everyone on the device (`:149`); rule puzzles that count toward nothing (`:176`). What `/api/offline` lists (`:248`) |
| `tests/test_patch111.py` | 27 | 1.1.1 scoring, many-player turns, queue acceptance, saved results | Engine/scoring: about half. Client-facing: `next_up` follows turn order and waits for opening flips (`:126`). Many-player lobby needs a manual host start (`:211`). Next game waits for every player (`:238`). A slow viewer does not delay others' broadcasts (`:252`). Fixed series play all games and use totals (`:294`); a tie is saved as a draw (`:308`). Queue needs both players to accept, and only then interrupts solo (`:321`); declines keep both waiting, expiry cancels both (`:346`); players in a human lobby cannot queue (`:366`) |
| `tests/test_patch140.py` | 16 | Glicko-2 Ranked, per-game records, smaller fixes | Game rating moves per game, MMR once per series (`:43`). Ranked rematch starts only when both ask (`:67`). A table closed after its series still says it was decided (`:94`). Level totals draw the series (`:110`). Leaving between games loses the series but no game (`:120`). Mutual void keeps finished games, rates nothing (`:132`). `up_in` counts turns until each seat plays (`:208`). Joining by a table's link no longer counts for Spreading the gospel (`:222`). A new display name shows at the solo table at once (`:258`). Watch lists a solo player's streak (`:269`). Host-a-Table Solo is a custom match with no streak (`:284`). Someone playing Golfbot can still be invited (`:292`) |
| `tests/test_player_stats.py` | 20 | Advanced stats aggregation and API | Guests merged into one guest (`:40`). Ranking by game win rate (`:61`). Overall and head-to-head counts (`:79`). Each rule broken into its parts (`:109`). Rule filters (`:131`). Bot identity separate from a human named Golfbot (`:143`). Empty / invalid selections (`:154`). Reading stats does not change a live game (`:268`). API rejects invalid filters (`:284`) |
| `tests/test_practice_save_sets.py` | 3 | Practice save robustness | A failed save never raises into the move (`:49`) |
| `tests/test_practice_signin.py` | 9 | Signing in mid-Practice | A guest's table is adopted on sign-in, then named and resumed (`:28`). The longer guest streak transfers (`:81`). Private and non-practice seats still block sign-in (`:106`). Account switch and logout stay blocked after adoption (`:115`). A verification race cannot adopt a different table (`:122`) |
| `tests/test_progression.py` | 31 | Ratings, streaks, merges, migrations, Ranked splits | Mostly storage. Client-facing: solo record separate from rated games (`:28`); forfeit cost is a prediction without mutation (`:119`, `:360`), the `forfeit_mmr_loss` the leave dialog shows; streak resets and draws (`:129`). **New:** a loss always costs and a win always pays (`:441`); the calendar of splits (`:483`), MMR starting over (`:504`), the recap's contents (`:546`), a place is the board's (`:587`) |
| `tests/test_push.py` | 9 | §6.2-6.3: push notifications (6) and "one move away" rules (3) | Key and subscribe; `422` for a bad subscription; one push per turn while away; none after a redraw (`:66`). One entry per device whatever its sessions (`:88`). No push while the table socket has sent `visible` (`:105`). Ranked push once, throttled (`:118`), only for those who asked and are away; `turn: false` stored (`:130`). The `records` / `invites` / `challenges` defaults (`:145`). `game.near_rules` flags rules one swap from play (`:161`), from any single card (`:177`), and is empty when the host turned score previews off (`:188`) |
| `tests/test_puzzle.py` | 20 | **new.** The Daily Puzzle | One deal a day for everyone, two cards up, a set number of moves; your last card face up ends it, PuzzleBot's does not (`:49`, `:63`, `:81`). Lowest margin first (`:233`). A queue place is kept through it (`:285`). No preview (`403`), no streak, `retry` on the same deal, not on Watch (`:313`). A row's MMR only for those who have played Ranked (`:380`) |
| `tests/test_puzzle_race.py` | 6 | **new.** Puzzle Rush | Gathering → a 5 s countdown → 60 s → over; leaving and joining between (`:16`). 3 / 1 / 0 points, the earlier of two level ahead (`:48`). Out for a week (`:93`). Refusals `The race has not started yet.`, `The race is over.`; emotes from seat 100 up (`:157`). Away 8 s: dropped from the queue (`:228`). A countdown left with one waits again (`:245`) |
| `tests/test_queue_alerts.py` | 2 | **new.** §6.3's queue notifications | Who is told of Quick Play and of Ranked, the throttle per queue, nobody who is queued themselves (`:26`); Puzzle Rush too (`:67`) |
| `tests/test_quick_play.py` | 13 | **new.** Quick Play, and the Rain check flag | A queue of its own, with counts in every answer (`:49`, `:66`); one queue at a time (`:73`). Games one after another, `next_round` by both, no rematch, no void, unrated (`:85`). Leaving costs nothing and closes it for the other (`:117`), as does three minutes away (`:138`). Counts in stats, not in records or streaks (`:148`). A voided Ranked series earns `gtg!` (`:181`) |
| `tests/test_records.py` | 17 | All-time records | Which records exist and how each is computed (highest MMR, comeback, most common and rarest rule, PvP streak, time played, most games today, most modifiers). Player card: MMR, best streak, and only records held (`:95`); each player's own bests (`:81`) |
| `tests/test_rerate_152.py` | 2 | **new.** One-off repair of a Ranked series | None |
| `tests/test_revised_rules.py` | 11 | Revised V10, straights, Poisoned Card, Angel Numbers | Engine. Client-facing: live totals agree with final scores when all cards are known (`:103`); Angel Numbers is a House rule (`:139`); old rule names read as Angel Numbers (`:143`) |
| `tests/test_rule_draft.py` | 15 | **new.** Rule Draft, and the drop notifications | Eight rules each, two at a time, keep one, four times (`:19`); not released (`:46`); nobody turns a card up until both have drafted, each sees the other's picks (`:124`); 60 s for the whole draft, then picks are made (`:170`). Drops announced once (`:202`), to those who asked (`:216`). J-J and Q-Q as two rules (`:253`, `:263`) |
| `tests/test_rule_previews.py` | 9 | `rule_previews` (which cards contribute to each rule) | The indices the rules sheet highlights: only contributors (`:21`); visible slots only (`:55`); earned effects survive broken rows (`:65`); royal pairs stay visible after use (`:77`); interactive rules need a pending decision and the right owner (`:83`); the snapshot is public and viewer-independent (`:95`) |
| `tests/test_rule_puzzles.py` | 46 | **new.** Rule puzzles: the solver, the dealer, marking, levels | Mostly the solver. Client-facing: one move of yours, none of PuzzleBot's (`:76`); a move's words name each card unless face down (`:205`); a flip and a swap unseen that come to the same are one move (`:246`); the best three and your place (`:274`); where a go-fish draw is put is judged too (`:812`), and a play that slips twice is told as one (`:549`). Scores for all time and 7 days (`:562`). Points by difficulty (`:604`), harder every ten levels (`:635`). House rules and the add-ons chosen (`:735`). Dealt, played, marked, next (`:755`); leaving puts it away (`:883`) |
| `tests/test_server.py` | 43 | HTTP / WebSocket authorization, hidden information, multiplayer flow | Preview scores a staged swap without playing it or using hidden cards; only for the deciding player at the current version (`:63`, `:93`). Joining auto-starts a two-player table (`:118`). Exactly two opening flips each (`:134`). **Hidden cards are never serialized, even to their owner** (`:150`). Emotes: broadcast without changing turn or version (`:167`), validation (`:222`), in a waiting room too (`:250`), rapid recast with a fresh timer (`:285`), replace / expire / reset on a new round (`:299`). Stale and malformed moves change nothing (`:376`). Beggars decision belongs to the opponent (`:389`). Four-of-a-kind arrangement (`:423`). Result recorded once; both ready for next (`:436`). WebSocket broadcast, reconnect, non-member rejection (`:483`). Leaving an auto-started table closes it (`:505`). Repeated join / reconnect does not restart the round (`:515`). Invalid settings and cross-origin requests rejected (`:528`). Rules editable only before the first solo flip (`:534`). Spectators watch any game, send emotes, follow the players (`:630`). Pass & Play moves for whoever is up (`:689`). Solo series ties, next round, rematch (`:729`). A guest can start the rematch once the series is over (`:888`) |
| `tests/test_split_recap.py` | 1 | **new.** The finished split's recap | `GET /api/split/recap` is `{recap: null}` before a split has ended; then `number`, `players`, `seen`, `top`, `me`, `next`; `POST …/seen` needs the CSRF token and is per player (`:23`) |
| `tests/test_storage_failures.py` | 2 | Storage failure handling | Leaving a solo table succeeds even when history cannot be saved (`:26`); a finished game still ends at the table (`:36`) |
| `tests/test_subpath.py` | 6 | Serving under a public subpath | Pages and assets stay under the game path (`:26`). The page carries its first-render data (`boot-data`) (`:39`). Session cookie is path-scoped; API responses are not cached (`:64`). Multiplayer and emotes work through prefixed HTTP and WebSocket (`:96`). The subpath does not bypass origin or seat checks (`:109`) |
| `tests/test_table_extras.py` | 5 | Emote counting, saved solo runs, account settings, newer records | Emotes counted per player (`:41`). A table between games stays on the Watch list and keeps its spectators (`:73`). **Settings are saved to a signed-in account only**: `401` for guests; `preferences` is `None` until saved; another device on the account receives them; nested values and oversized payloads → `422` (`:91`) |
| `tests/test_tournament.py` | 18 | Bracket logic (8) and tournament tables on the server (10) | Bracket: seeding, byes, AI fill, single / double elimination, round robin ranking, forfeits. Server: lobby join, AI and start (`:182`); emotes in the lobby and at the end (`:222`); results advance the bracket and crown a champion (`:255`); history separates player tables from Golfbot games (`:301`); host invites an online player (`:315`); leaving forfeits (`:342`); a player meets an AI at a solo table (`:361`); ranked tournaments use House rules and move ratings (`:392`); host can award a stuck match (`:416`); host leaving the lobby closes the tournament (`:429`) |
| `tests/test_tutorial.py` | 14 | **new.** The Tutorial's table | Base rules, best of one, you first, the same deal each time (`:119`, `:20`). The first discard is not shown until the opening flips are in, and then pairs one of your cards (`:142`, `:134`). `POST …/tutorial-hold {hold}` keeps Golfbot waiting (`:155`), `403` elsewhere (`:190`). No emotes from Golfbot, nothing saved, not on Watch (`:199`, `:205`); flags awarded all the same (`:225`) |
| `tests/test_tutorial_lessons.py` | 10 | **new.** The house-rule lessons | `tutorial_offer`, `tutorial_lesson: {index, count, rule, move, setup}`, `tutorial_paused`; `POST …/tutorial-lesson {lesson \| pause \| resume}`; `409` before the game is over, `422` for no such lesson, `403` at another table (`:122`, `:188`, `:212`, `:222`). Beggars' lesson is kept but not taught: it is not a House rule (`:158`) |
| `tests/test_update_batch.py` | 15 | Poisoned Card value, `ofc` emote, move timing, guest profiles | `ofc` is a sendable emote (`:30`). Turn timing: a turn you leave, disconnect during, start away from, or spend with the page in the background is **not** timed (`:60`, `:70`, `:79`), which depends on the client's `hidden` / `visible` socket messages (§6.4). Guests sharing a name each have their own profile (`:145`); rankings show all guests as one (`:161`). The table says who is in each seat (`player_ids`) (`:224`) |

---

## 9. Accessibility affordances in the web client

Counts are raw occurrences in source text (template strings included), from grep over `web/app.js`, `board.js`, `ui.js`, `gamepad.js`, `tournament.js`, `motion.js`, `tabs.js`, `offline.js`, `index.html`.

### 9.1 Counts

| Attribute / feature | Occurrences | Notes |
|---|---|---|
| All `aria-*` attributes, per file | 363 total | app.js 137, board.js 93, tabs.js 79, tournament.js 33, gamepad.js 9, ui.js 8, index.html 4, motion.js and offline.js 0 |
| `aria-label` | 214 | Buttons, cards, tags, dialogs, rows, icons that stand for words (§9.3) |
| `aria-hidden` | 65 | Decorative SVGs, the cursor, badges, ghosts, the home pages in waiting |
| `aria-modal` | 25 | Sheets and modal panels |
| `aria-checked` | 14 | Switch rows, theme radios, avatar radios, rule checkboxes |
| `aria-expanded` | 14 | Rule example eyes, info stickers, emote drawers, Start a Game, profile comparison |
| `aria-pressed` | 13 | Strip tabs (Aces, You, Notifications), emote mute, emote edit, debug suits |
| `aria-live` | 3 | `web/index.html:49`, `web/board.js:700` (the Tutorial's coach), `web/tabs.js:3058` |
| `aria-labelledby` | 3 | Patch sheet, split recap, leave dialog |
| `aria-controls` | 3 | Rule example eye → example |
| `aria-describedby` | 1 | Leave dialog |
| `aria-current` | 2 | The tab bars' tab showing: `page`, else `false` (`web/tabs.js:589`) |
| `aria-disabled` | 1 | A locked theme (`web/app.js:2402`) |
| `aria-valuemin` / `-max` / `-now` | 1 / 2 / 2 | The Rule Puzzle level's bar (`web/board.js:3232`) |
| `role="dialog"` | 35 | Sheets, modals, results, drop-in pills |
| `role="img"` | 21 | Streaks, example hands, the results chart, places, levels, locked emotes and cards, mode icons, labelled text symbols |
| `role="status"` | 17 | Toast, queue pill, waiting notes, emote bubbles, race flashes, the coach |
| `role="group"` | 9 | Emote menus, bracket, race standings |
| `role="switch"` | 2 | `prefRow` (every on/off setting) and the Beggars `save` switch |
| `role="timer"` | 2 | The move clock and the race clock (`web/board.js:642`, `:2181`) |
| `role="progressbar"` | 1 | The Rule Puzzle level's bar |
| `role="radiogroup"` / `"radio"` | 2 / 2 | Theme list, avatar wheel |
| `role="checkbox"` | 2 | Rule rows |
| `role="presentation"` | 2 | Avatar wheel spacers (`web/app.js:2867`) |
| `role="list"` / `"listitem"` | 1 / 1 | The friends panel beside the table (`web/board.js:587-589`) |
| `tabindex` | 4 | All `-1`: under-slots (`web/board.js:839`), a drag ghost (`:1231`), haptic probe and overlay (`web/ui.js:656`, `:716`) |
| `:focus-visible` rules | 2 (+1 `:focus-within`) | `web/style.css:778-784`, `:1341-1344` |
| `prefers-reduced-motion` | 9 CSS blocks; `:root.reduce-motion` beside most of them; `reducedMotion.matches` 62 times in JS | §9.5 |
| `prefers-contrast`, `forced-colors`, `prefers-color-scheme` | 0 | Themes and high-contrast cards are user settings only |
| `.sr-only` / visually-hidden | 0 | No hidden-text utility; names come from `aria-label` |
| `.focus()` calls | 1 | `web/gamepad.js:387` only |
| `lang` | `<html lang="en">` | `web/index.html:2` |

### 9.2 Live regions and announcements

| Region | Markup | Cite |
|---|---|---|
| Whole app | `<main id="app" aria-live="polite">` — every page render inside it is a live update | `web/index.html:49` |
| Toast | `<div id="toast" role="status" class="toast">`; dismiss button `aria-label="Dismiss"` | `web/index.html:56`; `web/app.js:420-422` |
| Queue pill | `role="status" aria-label="${queue}: ${status}"`: the queue is `Ranked`, `Quick Play`, `Rule Draft` or `Puzzle Rush`, the status `Match found!` / `In queue` | `web/app.js:1261-1262` |
| Your own challenge waiting | `role="status"` on the pill | `web/app.js:1489` |
| Waiting room | `role="status"` on `Waiting for players…` | `web/app.js:3502` |
| Emote bubbles | Spectators': `role="status" aria-label="${name or "A spectator"}, watching ${player}: ${emote}"`. Beside a name (a lobby, a race's or a tournament's end): `${name}: ${emote}` | `web/board.js:2409`, `:2420`; `web/app.js:310`; `web/tournament.js:405` |
| The Tutorial's coach | `role="status" aria-live="polite"` on its bubble: each line is read as it comes | `web/board.js:700` |
| A race puzzle marked | `role="status"`: `+3` and `Best move!` / `Top 3 move` / `Missed` | `web/board.js:3172` |
| Profile save status | `aria-live="polite"`: `Saved` | `web/tabs.js:3058`; `web/app.js:5481-5486` |

Turn changes are not announced through a dedicated region; they appear in the score-tag labels and the callout inside `#app`.

### 9.3 How things are named

Cards — every slot is a `<button class="slot">` with an `aria-label` rebuilt on each update (`web/board.js:835-858`):

| Slot | Label |
|---|---|
| Draw pile | `Go-fish pile` |
| Discard pile | `Discard pile, ${cardName}` or `Discard pile, empty` |
| Drawn card | `Drawn card, ${cardName}` or `Drawn card, none` |
| A hand card | `${owner} ${what}, row ${1–2}, column ${1–3}`, then `, locked` if it is. Owner is `Your` or `${name}'s`; row = `floor(index / 3) + 1`, column = `index % 3 + 1`. `what` is the first that holds of: `empty place (a card was burned)`; `face-down card you peeked at, ${cardName}`; the card's name if face up; `face-down card` |
| Under-slots | `aria-hidden="true"`, `tabIndex = -1` |

`cardName(card)`: `${rank word} of ${suit name}`, with `A`/`J`/`Q`/`K` spelled `Ace`/`Jack`/`Queen`/`King` and other ranks as their label.

Other names:

| Element | Label pattern | Cite |
|---|---|---|
| Score tag | `${name}: ${points} points` + optional `, ${chance} chance to win`, ` once this move is confirmed`, `, offline`, `, your turn`, `, their turn`, `, up next` / `, up in ${n} turns`, then `. Open their stats.` / `. Open your stats.` | `web/board.js:1870-1873` |
| Rules bar | `${name}: ` + optional `new score ${n} points. ` + `${count} rule(s) in play, ${±n} points against the cards' face value. Open details.` | `web/board.js:1910-1913` |
| Cycle button | `Show ${name}'s cards. Swipe to browse opponents.`; spectators: `Watch from ${name}'s seat.` | `web/board.js:1940-1943` |
| Confirm button | `Confirm: ${staged.label}` | `web/board.js:3915` |
| Move clock | `${n} seconds left for your move`; standing: `${n} seconds for each move` | pinned by `web/frontend.test.cjs:403` |
| Streak | `Solo streak: ${n}. Best: ${n}. Draws in a row: ${n}.` or `Win streak against Golfbot: ${n}` | `web/board.js:1697` |
| Watch badge | `${n} watching` | `web/board.js:1801` |
| Result title | The `<h2>` carries the full sentence as `aria-label`; the animated letters and sub-line are `aria-hidden` | `web/board.js:2622` |
| Results chart | `<svg role="img" aria-label="${chart name}. ${summary}">`; its button `Show ${next chart, lower-cased}` | `web/board.js:2597-2599` |
| A rule puzzle's moves | The words of each move, though it is drawn with little hands and suits; places `Best move` / `2nd best` / `3rd best` | pinned by `web/frontend.test.cjs:1967` |
| Emote buttons | Faces `Send ${name lower-cased} emote`; sayings `Say ${name}`; a received saying `${who}: ${text}` | `web/board.js:2316`, `:2322`, `:2368` |
| Example hands | `role="img"` with a comma list, hidden cards as `face down` | `web/app.js:4630` |
| Page and tab titles | Set on an arch letter by letter (`aria-hidden`), with the words as the heading's `aria-label` | `web/ui.js:318-338` |
| Tab bars | `Previous tab` / `Next tab` arrows, disabled at the ends | `web/tabs.js:585` |
| Aces rows | `1. Ann, 1040 MMR, series 7–4–1, games 30–21–2`, and how far they moved: `up 2 places`, `new on the board` | pinned by `web/frontend.test.cjs:96`, `:2958` |
| Locked things | `A locked theme: earn the flag ${flag}`; `A locked face: earn the ${flag} flag`; `A locked King of spades: earn the A buck or two flag` | `web/app.js:2402`, `:2445`; `web/tabs.js:2803` |
| Marks and counts | `Something new`; `${n} unread notifications`; `${n} changes since you last looked`; `${n} new card skins` | `web/app.js:2017`; `web/tabs.js:2548`, `:2863` (Aces and Deck, Appendix I) |
| Icon-only buttons | `Settings`, `Table menu`, `Quick emotes`, `Back`, `Refresh`, `Dismiss`, `About this setting`, `Leave the ${queue} queue` | `web/app.js:786`, `:825`, `:832`, `:422`, `:820`, `:1247`; `web/board.js:680-681` |
| Your own name; a friend's | Star symbol with `role="img" aria-label="you"`; two figures with `friend` | `web/ui.js:273-275` |
| Logo | `aria-label="Golf home"`; on the welcome, where it is not a link, `role="img" aria-label="Golf"` | `web/ui.js:793`; `web/tabs.js:1714` |

All sticker icons are `aria-hidden="true"` (`web/ui.js:248`). Emote images use `alt=""` when the button is labelled, and descriptive `alt` when shown as a reaction (`web/board.js:2369`).

### 9.4 Dialogs, sheets, focus, keyboard

| Pattern | Behavior | Cite |
|---|---|---|
| Native `<dialog>` + `showModal()` | Social / invite list, leave prompt, void offer. The browser supplies the focus trap, inert background, and Escape → `cancel`. (Patch notes were one; they are a sheet now) | `web/index.html:57-61`; `web/app.js:1399`, `:3377`, `:4701` |
| `cancel` handling | Void offer: Escape is blocked (`preventDefault`). Leave prompt: Escape, or a click outside the card, keeps playing. Social dialog: Escape on a queue offer hides it, else closes | `web/app.js:4687`, `:3342-3349`, `:1600-1608` |
| Sheets | A `<section class="sheet" role="dialog" aria-modal="true" aria-label="…">` injected into `#sheet`. **Not** a native dialog: no focus is moved in, no focus trap, the page behind is not made inert (only held from scrolling, §4.3). Closed by the Close button, Escape, or a click on the shade | `web/app.js:629-646`, `:760-775`, `:5004`, `:5531` |
| Modal panels (Beggars guess, four of a kind, Pass & Play) | `.modal-shade` + `role="dialog" aria-modal="true"`; same caveats as sheets, and neither Escape nor the shade closes them | `web/board.js:3702`, `:3713`; `web/app.js:3281` |
| Collapsed sections and drawers | The closed half is `inert`: the rules picker, the quick-emote drawers under results and standings; so is the outgoing opponent's hand while the table turns | `web/app.js:3045-3066`, `:184`; `web/board.js:3686`, `:217`; `web/tournament.js:421` |
| Home pages in waiting | `aria-hidden`, and anything in them that takes focus loses it at once | `web/tabs.js:295`, `:1296-1297` |
| Focus rings | Only after a key press (`html.keyboard`), removed by any pointer press: `outline: 0.3rem solid var(--p1); outline-offset: 0.3rem` | §3 |
| Keyboard operability | Everything interactive is a real `<button>`, `<a>`, `<select>`, `<input>` or `<summary>` — reachable by Tab, activated by Enter/Space. Slots handle keyboard activation separately from pointer taps (`event.detail === 0`). Exception: the Tutorial coach's "tap anywhere" steps answer only a click in their layer, with no key for it (`web/board.js:5205-5219`) | `web/app.js:5025-5030` |
| Drag has a tap equivalent | Cards at the table, Your Deck (tap a card, then the one to swap it with) and the emote editor (tap to choose, then tap or ×) can all be worked without dragging | Appendices C2, I |
| Global keys | `Escape` closes an open sheet. With a staged move on the table: `Enter` confirms; `Escape` / `Delete` / `Backspace` undo — never while typing in an input, select or textarea. `Enter` ends the turn when `legal.end_turn`, even with focus on a card. End Turn's button has `title="Enter"` | `web/app.js:5530-5571`; `web/board.js:2185` |
| Controller | A full second input path with its own visible cursor (§5) | |

### 9.5 Reduced motion

Two ways to ask for it, with one meaning: the device's setting, or `Reduce motion` in Settings (`prefs.reduceMotion`, off by default, synced to the account). `reducedMotion.matches` is true for either (`web/motion.js:5-11`); in CSS the class `:root.reduce-motion` repeats what the media query does.

| Where | Effect | Cite |
|---|---|---|
| Card springs | Values jump straight to their targets; `kick` impulses are skipped | `web/motion.js:64`, `:81-84` |
| Ripped-five tear, card flyers | Skipped; the card simply lands | `web/motion.js:234`, `:265` |
| A card burning | No fire: the place is simply empty | `web/board.js:912` |
| Opponent cycling, score roll, flip turn, selection kick | Skipped or replaced by an instant change | `web/board.js:194`, `:208`, `:271`, `:1472`, `:3797`, `:3816` |
| Rule puzzles and races | Points do not fly: the bar stands as it will, and each point is *felt* (§2.3); race countdown and score hops still | `web/board.js:2952`, `:3027`, `:3072`, `:3272` |
| Banners, pills, invite drop-in, record pill, emote slides, avatar wheel, NEW pills, strips' arrows | No animation; wheel and page scrolls use `behavior: "instant"` | `web/app.js:1057`, `:1096`, `:1115`, `:1179`, `:1217`, `:1416`, `:2049`, `:2254`, `:2474`, `:2942`, `:3013`, `:4487`; `web/tabs.js:3336`, `:3346` |
| Sheets that grow as they load; fireworks over the split recap | None | `web/app.js:692`, `:1773` |
| Home pages | A tab opens without sliding or fading in; swipes end at once; Start a Game opens without its cards springing | `web/tabs.js:355`, `:540`, `:650`, `:1057`, `:2233` |
| Welcome, profile | Simply there, not a piece at a time | `web/tabs.js:1747`, `:3694`; `web/style.css:9280-9287` |
| Badges | Change at once (§4.4) | `web/ui.js:603` |
| CSS, pages and table | `.info-hint` transition off; idle drift, pointer bob, selection / target pulses, turn pulses `animation: none`; result letters `animation: none !important`; `.page, .modal, .sheet, .toast, .callout.pop, .summary` get `animation-duration: 0.01s` | `web/style.css:1403-1412`, `:6453-6494` |
| CSS, lists and icons | Record cards and leaderboard rows do not animate in; the rule eye does not pulse; everything in a home tab and its dock still, tab icons keeping only a `0.2s` opacity fade | `web/style.css:6920-6940`, `:8931-8950`, `:9706-9709` |
| CSS, Pool theme | The light on the water is held still | `web/style.css:724-734` |

**Quirk:** three things stop for the device's setting but not for the switch in Settings, as their rule has no `:root.reduce-motion` twin: the move clock's flashing band in its last 15 s (`web/style.css:6463`), a race's low clock and its points flash (`:11922-11927`), and the rule puzzle tooltip's fade (`:3646-3651`).

The controller cursor's 0.16 s glide (§5.8) is not covered by any reduced-motion rule.

Not the same thing: `html.low-fps` (§3) also stills the stickers, on a phone that is saving its battery.

### 9.6 Things the web client does not do

Stated so the port can decide to exceed them:

- No support for the user's text-size setting: all type is in `rem` tied to viewport width (`web/style.css:140-142`).
- No `prefers-contrast`, `forced-colors`, or `prefers-color-scheme` handling. "High contrast cards" is a manual setting and changes suit colors only.
- No visually-hidden text; no skip link; no heading-level audit was done here.
- Sheets and modal panels do not trap or restore focus.
- Haptics and notifications have no accessibility-specific alternatives beyond the visible UI.
- The Tutorial cannot be completed by keyboard or controller alone (§9.4, §5.15).

---

## 10. Porting notes: browser API → iOS equivalent

| Browser API (as used) | Precise web behavior | Natural iOS equivalent |
|---|---|---|
| `localStorage` | The keys of §1.1; synchronous; per origin; survives restarts; every access in `try/catch`; `golf-prefs` rewritten whole on each change | `UserDefaults` (or `@AppStorage`); a file for the offline game |
| `sessionStorage` | One key: the Tutorial's step, for this tab, through a reload | Scene state (`@SceneStorage`), or nothing: a native app is not reloaded |
| Session cookies | Two HttpOnly cookies set by the server; the page never reads them | `HTTPCookieStorage` on the app's `URLSession`; consider Keychain persistence |
| Vibration API | `navigator.vibrate(ms \| [on, off, on…])`; Android only; patterns in §2.2 | `UIImpactFeedbackGenerator` / `UINotificationFeedbackGenerator`, or Core Haptics (`CHHapticEngine`) for timed patterns |
| Native-switch tick (iOS Safari) | One system tick per button tap; all other kinds collapse to one identical tick | `UISelectionFeedbackGenerator` / `sensoryFeedback(.selection, …)` is the closest system tick |
| Gamepad API | Polled every animation frame; standard mapping; `vibrationActuator.playEffect("dual-rumble")` | `GameController` framework (§5.14) |
| Screen Wake Lock | Held while a controller is connected and the page is visible | `UIApplication.shared.isIdleTimerDisabled` |
| Notifications API | `Notification.requestPermission()`; `registration.showNotification(title, { body, tag, renotify, vibrate, icon, data })`; `getNotifications({ tag })` + `close()` | `UNUserNotificationCenter`: `requestAuthorization`, `add(_:)`, `removeDeliveredNotifications(withIdentifiers:)` |
| PushManager | `subscribe({ userVisibleOnly: true, applicationServerKey })` → `{ endpoint, keys }` posted to the server | `registerForRemoteNotifications()` → APNs device token posted to the server (server change required, §6.8) |
| Service Worker, push | Receives `push`, shows the notification, handles `notificationclick` (focus / navigate / open) | No equivalent needed: the system shows remote notifications; taps arrive at `UNUserNotificationCenterDelegate.didReceive`; foreground presentation is decided in `willPresent` |
| Service Worker + Cache API, offline | Opens the page and its files with no connection (§6.1.1) | Not needed: the app's files are in its bundle. What runs the offline game is Appendix J's question |
| Notification `tag` + `renotify` | Same-tag notifications replace each other and alert again | `apns-collapse-id` for remote; a fixed request identifier for local. UNVERIFIED: whether a collapsed APNs update re-alerts — test on device |
| `beforeinstallprompt`, `display-mode: standalone`, `navigator.standalone` | Offering to install the web app, and knowing it is installed | Not applicable natively |
| `matchMedia("(pointer: coarse)")` | Evaluated once at load; "this is a touch device" | Always true on iPhone; on iPad a pointer may also be present (`UIPointerInteraction`, hover) |
| `matchMedia("(prefers-reduced-motion: reduce)")` **or** `prefs.reduceMotion` | Read live at each animation | `@Environment(\.accessibilityReduceMotion)` **or** the app's own setting |
| `matchMedia("(max-width: 699px)")`, `(min-width: 760px)`, `(min-width: 900px) and (min-aspect-ratio: 1/1)` | Layout breakpoints, by the window's size | Size classes / `GeometryReader` |
| Page Visibility (`visibilityState`, `visibilitychange`, `hasFocus`, `focus` / `blur`) | Drives `hidden` / `visible` socket messages, the presence `visible` flag, auto-accept, the toasts, the wake lock, controller polling, reconnect on return | `@Environment(\.scenePhase)` (`.active` vs `.inactive` / `.background`) |
| `navigator.onLine`, `online` / `offline` events | With "the last request never arrived", whether Golf is offline | `NWPathMonitor`, with the same second test |
| `requestAnimationFrame` gaps (`low-fps`) | Stills the stickers on a phone saving its battery | `ProcessInfo.isLowPowerModeEnabled` and its change notification |
| `document.fonts.load` | Holds the logo until the display font is ready, 4000 ms cap; first page waits up to 1500 ms | Bundled fonts are available at launch |
| `navigator.share`, `navigator.clipboard.writeText` | Invite link: the share sheet, `Let's play some golf !` and the address; else copied (`web/app.js:5635-5654`). A table's link is copied (`web/app.js:5403-5410`) | `ShareLink` / `UIActivityViewController`; `UIPasteboard.general.string` |
| `Intl.DateTimeFormat().resolvedOptions().timeZone` | Sent once at boot: `POST /api/clock` `{ zone }`, so a flag earned by the hour goes by the player's own clock (`web/app.js:5753-5757`) | `TimeZone.current.identifier` |
| `Intl.Segmenter` | Names are 12 characters as seen | Swift's `String.count` already counts them so |
| `performance.now()` / `requestAnimationFrame` | Timing for repeats, springs, polling | `CADisplayLink` / `TimelineView(.animation)` |
| `scrollIntoView`, `scrollBy` | Cursor keeps its target visible; right stick scrolls | `ScrollViewReader`, scroll position APIs |

---

## 11. Findings

Verified in source.

| # | Finding | Cite |
|---|---|---|
| F1 | `.nav-float` CSS exists to pin Back on screen while a controller is connected, but no element in `web/*.js` or `web/index.html` carries the class. The rules are dead; Back scrolls with the page | `web/style.css:3846-3864`; grep of `web/` |
| F2 | The first controller input after touch/mouse use only wakes the cursor; it performs no action | `web/gamepad.js:669-674` |
| F3 | `haptics` syncs to the account, and controller rumble is gated by it. On a non-touch device the `Haptics` row is hidden (`hapticsAvailable` false), so a player who turned haptics off on a phone has no rumble on desktop and no switch there to turn it back on | `web/ui.js:443-445`, `:590`, `:636-638`; `web/app.js:1909` |
| F4 | `PAD_RUMBLE.tap` fires from button taps only on a touch device with the Vibration API (Android) and an active controller. On desktop no click listener is installed; on iOS the click path calls `probeTick()` directly, bypassing `haptic()`. Elsewhere it is heard only from the few places that call `haptic("tap")` themselves, and as the fallback for `point`, which has no rumble of its own | `web/ui.js:723-733`, `:754-762`, `:765`; `web/gamepad.js:549-554` |
| F5 | On iOS Safari every haptic kind is the same single system tick; the duration arrays apply to Android only | `web/ui.js:646-649` |
| F6 | With a staged move, any D-pad / stick direction cancels it | `web/gamepad.js:316` |
| F7 | No wrap-around in cursor navigation, and no suspension of controller input while a text field has focus | `web/gamepad.js:319-320`, `:257-258` |
| F8 | The turn push de-duplication key is recorded before the "are they looking" check, so leaving mid-turn never produces a push for that turn | `server.py:2453-2458` |
| F9 | Push subscriptions are stored by session cookie, but carry the player: turns go to a session, the rest to a player's every device | `server.py:3037-3043`, `:2516-2524` |
| F10 | When two controls in a scope carry the same quick-action tag, the first usable one in document order wins | `web/gamepad.js:124-130` |
| F11 | The privacy page omits server-stored account settings, push subscriptions, the notification history and friends, and its guest-grouping sentence may be out of date | §7 |
| F12 | The privacy page wears the saved theme even when its flag is not earned; the game itself would show Original | `web/privacy.html:9-15`; `web/ui.js:437` |
| F13 | Settings names a locked saved theme as the one in use | `web/app.js:1894` |
| F14 | A controller's LB / RB can change your avatar from a home tab where no avatar is on screen | §5.7 |
| F15 | A controller's cursor can walk off the screen onto a home page in waiting, where pressing does nothing | §5.15 |
| F16 | The Tutorial's "tap anywhere" steps cannot be passed by controller or keyboard | §5.15, §9.4 |
| F17 | Three animations ignore the `Reduce motion` switch, though they obey the device's setting | §9.5 |
| F18 | A notification meant for the home screen leaves an open Golf on the page it was on | §6.1 |
| F19 | The `Daily Puzzle streak` record is announced on screen but never pushed or kept in History | §6.3 |
| F20 | `autoAccept` is on by default: a player in the menus is put into a Ranked series they queued for with no second question, and is told of nothing if the other player declines | §1.10 |

---

## 12. Changes since 1.4.0 (`2b39bc0` → `4b87c8f`)

Only what is in this appendix's scope. The patch in brackets is the first one released with the change in it: the first change of patch number at or after the commit (1.6.1, a number the game carried for part of 2026-12-15 with no notes of its own, is counted as 1.7.0).

### Added

Preferences and storage

- `Reduce motion` setting, synced (§1.2, §9.5) — `7d97e0a` [1.5.0]
- `Auto-accept matches` setting, on by default (§1.2, §1.10) — `5583d5d` [1.5.4]; made silent in `4e9c651` [1.6.0]
- `tutorial`: progress kept with the settings, merged as the larger (§1.2, §1.6) — `7b45096` [1.5.4]
- `puzzleIntroHidden` (§1.2) — `a793eea` [1.5.1]; `raceIntroHidden`, `draftIntroHidden` (§1.2) — `79d1087` [1.7.0]
- `puzzleAddons` (§1.2) — `1fb799c` [1.7.0]
- `deck`, Your Deck following the account (§1.8) — `ac63522` [1.7.0]; `golf-deck` on the device before that
- `wellplayed` in the default emote bar (§1.2) — `841b1e5` [1.5.2]
- Theme `Pool`; all themes but Original earned by flags (§1.4) — `5d84b16` [1.5.0]
- Storage keys `golf-deck`, `golf-flags` [1.5.0], `golf-record-holders` (`616e468`) [1.5.1], `golf-puzzle-help-seen` (`a01a306`) [1.5.1] and `golf-rule-puzzle-help-seen` (`a793eea`) [1.5.1], `golf-invited-by` (`841b1e5`) [1.5.2], `golf-aces-seen` (`7f05221`) [1.6.0], `golf-deck-seen` (`4e9c651`) [1.6.0], `golf-welcomed` (`5d2d1a9`) [1.6.0], `golf-offline`, `golf-offline-table` and the cache `golf-offline-v1` (`a7847e2`) [1.6.0], `golf-settings-seen` (`57d3aaa`) [1.7.0]; `sessionStorage` `golf-tutor` (§1.1)
- Marks for new settings and unread notifications: dots, counts, NEW pills (§1.9) — `57d3aaa` [1.7.0]
- Tooltips off keeps a bonus move's prompt (`79d1087`) and, for five seconds, a rule puzzle's (`adad8bf`) (§1.2) [1.7.0]
- A 12-character limit on names, counted as seen (§1.7) — `8e88737` [1.5.1]
- `POST /api/clock` with the time zone at boot (§10) — `96f7b69` [1.5.0]

Haptics

- Kind `point` (§2.2) — `619ddbe` [1.6.0]
- New moments: home and history swipes, Start a Game opening, Flag Complete, the level bar — [1.5.0–1.6.0]; records won or lost (`616e468`); Puzzle Rush (`6248e92`); the Tutorial's refusal (`5d2d1a9`); Beggars' save switch and the draft (`af9c190`); Your Deck; puzzle add-ons (§2.3)

Notifications

- `Records won or lost` (`616e468`; its switch `aa1c616`) [1.5.1]; `Friend invites` (`a01a306`; switch `aa1c616`) [1.5.1]; `New splits & limited-time modes` (`af9c190`) [1.7.0]; `Someone joins Quick Play or an LTM`, with toasts (`79d1087`) [1.7.0]; `A friend challenges you` (challenges `619ddbe` [1.6.0], switch `57d3aaa` [1.7.0]) (§6.3, §6.5)
- Notification History, unread counts, the home screen's chip, `GET /api/notifications`, `POST /api/notifications/read` (§6.6, §6.9) — `57d3aaa` [1.7.0]
- The `On Android` panel and `Add to Home Screen` (§6.6) — `619ddbe` [1.6.0]
- A subscription remembers its player (§6.2) — `a01a306` [1.5.1]
- The service worker's offline role, and its registration for everyone (§6.1) — `a7847e2` [1.6.0]

Elsewhere

- Privacy page: `Playing offline` (§7) — `a7847e2` [1.6.0], reworded for rule puzzles and Pass & Play since
- `friendMark`, `nameMark`, `arcText`, `showBadge`, the stickers' rough edge, pop-ups holding the page still (§4) — `7d97e0a`, `57e7948` [1.5.0], `ac63522` [1.7.0]
- Device checks: Safari's engine, frame rate, connection, other apps' browsers, room for friends beside the table (§3) — `7d97e0a`, `a7847e2`, `1d5ec47`, `331a4c9`
- Controller quick actions for Claim, the split recap, Play (limited-time modes), Dismiss, challenges, puzzle and race results, a closed casual lobby (§5.7)
- Controller B closes a lobby's emote menu (§5.7) — `3a03a3e` [1.5.2]
- Spoken names for burned places, peeked and locked cards, move clock, level bar, locked things (§9.3)
- Tests: 91 new or renamed frontend tests, 20 new Python files; a deploy after every push to `main` that passes (`c016818`) (§8)

### Changed

- Account settings may be 6000 characters, not 2000 (§1.6) — `ac63522` [1.7.0]
- Theme `Focus` is earned, not a debug server's (§1.4) — `5d84b16` [1.5.0]
- `Poker` and `Night Golf`, free at 1.4.0, must be earned; a saved choice of one shows Original until then (§1.4) — `5d84b16` [1.5.0]
- `What a save!` and `Join Ranked!` left the bar until earned (§1.2) — with the flags that hold them
- The emote editor is on the You tab, not in Settings (§1.2) — `7d97e0a` [1.5.0]
- Patch notes pop up as a sheet, and any way of closing it counts as seen (§1.6) — `7d97e0a`–`57e7948` [1.5.0]
- Ranked queue notification: `Someone wants a Ranked match` became `Join a ranked match!` (§6.3) — `8e88737` [1.5.1]
- Turning notifications on with every kind off turns on all seven (§6.5)
- `unsubscribe` takes the device's push address; one entry per device; a device with nothing wanted is dropped at every boot (§6.2, §6.5) — `64aa802` [1.7.0]
- Presence is also polled every 1.5 s while a challenge of yours waits (§6.4) — `619ddbe` [1.6.0]
- The Notifications page has two tabs (§6.6) — `57d3aaa` [1.7.0]
- The tap guard lets a tap through to a control redrawn under the finger, if it does the same thing (§4.2) — `9a4c3aa` [1.7.0]
- Native haptic switches: never on a page's own buttons, always on the fixed dock's (§2.4) — `7d97e0a` [1.5.0]
- The wide table and its action bar go by width alone, so tablets and turned phones have them (§3) — `8a4e759` [1.5.0]
- Privacy, Match history, Notifications and Patch notes are not in the table's menu (§5.12, §8.2 #19) — [1.5.1 or later; Appendix D1]
- Home's tiles carry no controller stickers any more, so RB, LB, X, Y and Select do nothing there but the avatar quirk (§5.7) — `7d97e0a` [1.5.0]
- CI's Windows job runs the launcher's tests only (§8.1) — `ba07da4` [1.5.1]

### Removed

- The guest sign-in tip on the home screen (§1.1) — `7d97e0a` [1.5.0]
- The `Emotes` row in Settings and its sheet (§1.2) — `7d97e0a` [1.5.0]
- The account page; signing in is a button, and the account a sheet (§8.2 #12) — [1.5.0; Appendix D2]
- The `Previously: …` line of old display names — `51fa888` [1.5.1]
- The debug gate on themes is still in the code and gates nothing (§1.4)
- `tests/test_cloudflare.py` and the PC hosting scripts — `ba07da4` [1.5.1]

---

## 13. Open items

### 13.1 UNVERIFIED

1. Nintendo controllers: whether `GCExtendedGamepad.buttonA` is the bottom button or the one printed "A" (§5.14). Check on a Switch Pro Controller before reusing the web's relabeling.
2. Whether `GCControllerElement.sfSymbolsName` returns the `.fill` variants the web draws (§5.14). Compare on a device with the table in §5.12.
3. Which handle is the heavy motor, per controller model (§5.14).
4. Whether an APNs update with the same `apns-collapse-id` alerts again (§10). Test on a device.
5. `Guest results are grouped by display name.` on the privacy page (§7): guests have had profiles of their own per browser since 1.1.x (`server.py:2311`, `:2315-2316`; `tests/test_update_batch.py:145`), though boards show them as one row. Check with the owner before reusing the sentence.
6. The three controller behaviors marked **Quirk** in §5.7 and §5.15 were read from the code, not tried with a controller in a browser. Try: RB on the Play tab; moving right from the last control at a tab's edge; the Tutorial's first step.

### 13.2 Quirks and dead code

Listed as F1, F8, F10 and F12–F19 in §11. Dead: `.nav-float` and the page-width variables with it (F1); `:root.pad-on .split .btn.tile` (§5.1); the `safari-touch` class (§3); the `"debug"` mark on themes (§1.4).

### 13.3 Questions for the owner

1. Phone haptics: match iOS-web behavior (one uniform tick) or the Android patterns in §2.2? "Ported exactly" is ambiguous here because the web differs by platform.
2. APNs requires a server change (§6.8). Who owns it, and should the record stay per install, with the player on it, as on the web?
3. Should the in-foreground turn "buzz notification" (a 4 s self-dismissing local notification, §6.7) be reproduced, given a native app can vibrate directly?
4. Should a tap on a queue, challenge, split or mode notification go to the home screen always, as its `url` intends, or leave an open app where it was, as the web does (F18)?
5. The quirks of the controller on the home screen and in the Tutorial (F14–F16): reproduce, or fix in both?
6. Should `Reduce motion` stop the three animations it misses (F17)?
7. Native wording for what speaks of browsers: `Allow them in your browser's settings.`, the Notifications page's panels, the privacy page's `Cookies` and `Playing offline`.
8. Should the dead `.nav-float` behavior (F1) be treated as intended design or ignored?
