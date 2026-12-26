# PARITY.md — the parity ledger

The parity ledger for the iOS port (DESIGN §2.3; owner decisions D16/O16 —
it lives at the root of the app's repository and is kept current: every
milestone ends on an updated `PARITY.md`, §14.19). Fixtures, reference shots
and the engine bundle are generated from GolfBot at the commit pinned in
`WEB_COMMIT` (currently `4dd1b2b15bb8ab00a4258a640cb234998fb423c0`, patch
1.7.0). Until 24 December 2026 it was `4b87c8f`, a local commit that never
reached GitHub; the outputs below were made from that one. It is `4dd1b2b` plus
the puzzle change later pushed as `4f8af7c`. A feature is not done until its checklist rows are `verified`.

## Engine bundle pin (M0 CPython spike)

`GolfKit/Sources/GolfEngine/Resources/engine-bundle.json` is the offline
engine bundle (DESIGN §6.7): `offline_table.py`'s exact import closure (30
modules, ~15,000 lines) plus `RULES.md`, stamped at `WEB_COMMIT`
(`4b87c8f3a74876b534863e534a609a321012e80f`, patch 1.7.0) by GolfBot's
`tools/ios/bundle_engine.py` and versioned by a sha256 of the file set
(`08386509c46637bb…` at the time of writing). The app bakes it into the
bundle instead of fetching it (D14, guideline 2.5.2) and refuses a save of
another bundle version; CI regenerates it from the pinned checkout and fails
on any diff (§16.2 step 1). `GolfEngineTests/EngineBundleTests.swift` pins
the shape and the stamp; the `GolfEngine` target proper lands with M7, and
the spike's measured numbers with M0 Tasks 3–4.

The bundle is at `4b87c8f` (30 modules, without `limited_modes.py`); P6 Task 1 rebuilds it at `5b0f48f` (gap ledger OF-5).

## 1. Checklist

One row per appendix section in M0 scope (DESIGN §2.3: status `todo / built /
verified`, and how it was verified — test name, fixture, or side-by-side
review). The M0 rows are moved as the foundation tasks land; Task 15 verifies
the gallery against web reference shots in all five themes.

| Area (appendix section) | Status | How verified (test / fixture / side-by-side review) |
|---|---|---|
| `B §1` Units & scaling | verified | `UnitTests.swift` (the `--u` rule, `Unit.page`/`Unit.table` worked tables, style.css:141/201 citations); the gallery renders at 402×874 and 820×1180 with the page unit `min(1, W/402)` — identical rem scale on both sizes, side-by-side in `Reference/gallery-<theme>-<phone\|ipad>.png` vs the simulator shots (`/tmp/m0-t15-review/compare-*.png`, Task 15 review) |
| `B §2` Design tokens | verified | `testThemeExposesExactlyTheCssTokenNames` + `testLiteralTokenValuesMatchStyleCss` (ThemeTests.swift) against `Fixtures/logic/tokens.json` (capture_tokens.mjs); all five themes side-by-side in the Task 15 gallery review |
| `B §3` Typography | verified | `TypographyTests.swift` (the Seurat face, its single weight, the rounded design traits, the ellipsis glyph source); the gallery's text-sticker row (whole, split, rounded, ellipsis, space) side-by-side on all five themes — the ellipsis divergence is listed under *Suspected web issues* |
| `B §4` Sticker primitive | verified | `RoughEdgeTests.swift` (paths bit-exact against `Fixtures/logic/rough-paths.json` for every icon × size), `IconPathTests.swift`, `StickerTests.swift` + the sticker render tests (paint order, cut-outs, shadow, tilt); the gallery's icon-sizes / holes / glyphs / tilt / text rows side-by-side on all five themes |
| `B §5.2` Page head | built | `PageScaffoldTests.swift` (title/subtitle exposure, the bar's Back/gear); Task 13's page-scaffold side-by-side review; the gallery's arched-title family (tab/section/seat/long/subtitle) side-by-side on all five themes. Incomplete against B: see gap ledger SH-3, DS-2. |
| `B §5.3` Buttons | built | `StickerButtonTests.swift` + `PressRuleTests.swift` (the press rule against ui.js:497-555); Task 13's controls side-by-side review; the gallery's button row (plain/tilted/sub+badge/disabled/close-btn/icon-btn). Incomplete against B: see gap ledger DS-1. |
| `B §5.15` Scrim, modal, sheet | built | `SheetToastTests.swift` + `SheetToastRenderTests.swift` (chrome, the entering freeze, the wide centered card, `--ct` body text); the Task 15 sheet pairs on all five themes (`compare-<theme>-phone-sheet.png`) — the scrim's missing blur is an M0 deferral listed under *Intentional differences*. Incomplete against B: see gap ledger DS-3, DS-4, DS-5. |
| `B §5.17` Toast | verified | `ToastCenterTests.swift` + `ToastCenterTests`' replacement/timer/drag cases + `SheetToastRenderTests.swift` (pill bounds, the corner ✕); the Task 15 toast pairs on all five themes (`compare-<theme>-phone-toast.png`) |
| `B §6` Backdrops | verified | `BackdropTests.swift` (B §6.1's worked table to 0.1 pt, §6.8's pool formula, Focus's empty image, the 759/760 page-color rule, every theme's render); the backdrop behind the gallery side-by-side on all five themes × both sizes, Pool's caustics web included |
| `B §7.3–7.6` Motion & reduced motion | built | `IdleDriftTests.swift` (parameters against `Fixtures/logic/idle-drift.json`, the pose still under Reduce Motion, continuity across redraws); every Task 15 shot — web and iOS alike — captured with Reduce Motion on, so every sheet is a settled pose; the low-power rule stays the *proposed* row in §2. Incomplete against B: see gap ledger SH-2, DS-11, PL-12. |
| `B §8` Theming mechanics | verified | `ThemeTests.swift` + `ThemeLockTests.swift` (the five themes, the lock, the earned-flag rule); the five-theme side-by-side gallery review, every theme's tokens visible on its stickers, titles and sheet |
| `B §9` Icons | verified | `IconResourceTests.swift` (icons.json's 158 symbols against `web/icons.js`), the CI regeneration gate on `GolfKit/Sources/GolfDesign/Resources/icons.json` (gen_icons.py), `RoughEdgeTests.swift`'s per-size rough paths; the gallery's icon rows side-by-side |
| `B §10` Asset inventory | verified | the CI regeneration gate on `Golf/Assets.xcassets` (sync_assets.py), the catalog's actool compile in every xcodebuild run, `BackdropTests.swift`'s per-theme image sets; the backdrops side-by-side on all five themes |

### M1 and limited-time modes

Checked on Windows only, against GolfBot `5b0f48f`, which is newer than the pin above.

| Area (appendix section) | Status | How verified (test / fixture / side-by-side review) |
|---|---|---|
| `A` Table snapshot models | built | `CapturedTablesTests.swift` over `Fixtures/snapshots/` (15 kinds of table, every phase). `puzzle` is not typed until M7 |
| `A` Moves and resending | built | `MoveDeriverTests.swift`, `RoomStoreTests.swift`, `APIClientTests.swift` |
| `A` Table socket and session cookie | built | `TableConnectionTests.swift`; `LiveServerTests.swift` against a local debug server |
| `D1 §5`, `E §6.4` Session, presence and queues | built | `SessionStoreTests.swift`, `PresenceStoreTests.swift`, `PresenceTests.swift` over `Fixtures/answers.json`; `LiveServerTests.swift`. No screens |
| `D2 §4`, `C2 §5` The table's store | built | `TableStoreTests.swift`; `LiveServerTests.swift` |
| `P1` First playable (Play Solo by tapping, table, results, Home) | built | `TableLayoutTests.swift`, `DestinationTests.swift`, `TableActionTests.swift`, `TapRulesTests.swift`, `TablePromptTests.swift`, `ResultWordsTests.swift`, `CardNamesTests.swift`, `CardArtTests.swift`, `AppConfigurationTests.swift`, `AppModelTests.swift`, `TableRenderTests.swift`, `LiveServerTests.swift`, and `GolfUITests/PlayTests.swift` in the iOS Simulator |
| Rule Bonanza (`limited_modes.py`) | todo | Models, queue and moves built; whole games played in `LiveServerTests.swift`. No screens |
| Fog of War (`limited_modes.py`) | todo | As Rule Bonanza |

## 2. Intentional differences

Every place the iOS app knowingly differs from the web, with the reason.
Nothing may differ silently (DESIGN §2.3). The platform table below is copied
verbatim from DESIGN §2.3 — its rows are taken as agreed when the owner
accepted the document; anything not on this list that must differ is a row
marked **proposed**, pending the owner.

| Web behavior | iOS behavior | Why |
|---|---|---|
| Service worker, web push, the `Add to Home Screen` and `On Android` panels on the Notifications page (E §6.6) | APNs; the panels are omitted | Native replaces what they enable |
| Google Identity Services button | Native Google Sign-In, plus Sign in with Apple | Platform SDK; App Review guideline 4.8 |
| URL routes and browser history | A typed router; the same paths as universal links | No address bar |
| Hover tooltips ("?" help, card hover lift) | Pointer hover on iPad; tap on iPhone, where the web already supports tap | No hover on touch |
| Keyboard shortcuts | Same bindings on a hardware keyboard | Parity where a keyboard exists |
| Trackpad sideways scroll turns the table | Same on iPad with a trackpad | Parity where a trackpad exists |
| `navigator.vibrate` patterns and the hidden-switch tick trick | Core Haptics equivalents of the named patterns | Real haptics exist |
| Web Gamepad API | `GameController` framework | Platform API |
| Safari-specific backdrop/toolbar hacks, `theme-color` | Backdrop drawn edge to edge under the status bar | Not needed natively |
| Debug tools on a debug server (D1 §10) | The same, compiled only into Debug builds and shown only against a debug server | Never ship debug UI |
| `document.title` changes | None | No title bar |
| No account deletion in the web UI | Account deletion in Settings | App Review guideline 5.1.1(v) |
| A turn that starts while the page is in front fires a self-dismissing 4-second local notification so the phone buzzes (E §6.7) | The `turn` haptic only | The notification exists because a web page cannot vibrate an iPhone |
| The offline engine and the page's files are fetched from the site, kept by version and run under Pyodide (J §1) | The engine ships inside the app and runs on embedded CPython; nothing is fetched to be run (D13–D14) | App Review guideline 2.5.2 |
| Sign-in is refused, with a reason, inside another app's browser (D2 §5.2) | Not applicable | The app is never an in-app browser |
| The page measures its frame rate and, when a phone is saving its battery, stops sticker drift and row pop-ins (`low-fps`, B §7.6) | **Proposed:** the same two effects while `ProcessInfo.isLowPowerModeEnabled` is true | The measurement exists because a page cannot ask; the observable rule is B §7.6's |
| The page waits for web fonts before drawing | Nothing to wait for | Fonts are bundled |
| Screen wake lock while a controller is connected (E §10) | `isIdleTimerDisabled` under the same condition | Platform API |
| Web derives idle-drift `nth` from per-render occurrence counts (ui.js:26-31) | iOS passes `nth` explicitly at duplicate call sites — same seeded generator and parameter function | SwiftUI has no render pass; explicit `nth` keeps duplicate stickers decorrelated across redraws (M0 Task 6) |
| The sheet's shade blurs what is behind it (`backdrop-filter: var(--scrim-blur)`, style.css:5519-5524) | No blur yet. Owned by P3 Task 6 (gap ledger DS-4). | M0 deferral, recorded at Task 14 and reviewed at Task 15 (`compare-<theme>-phone-sheet.png`: the dim matches, the blur does not yet) |
| The page top bar's right slot carries the logo (`logoHtml`, app.js:787/796) | The Settings gear stands in until P3 Tasks 5 and 9 (gap ledger SH-3) | M4 scope; recorded at Task 13's ruling, visible in any `-gallery-page` shot |
| A background tab keeps polling presence with `visible: false` | Polls only while the scene is active, sending `visible: true`, and stops in the background | As designed (D1 §5.2, §17; DESIGN.md §9.3). Gap ledger SV-4, withdrawn. |
| A bonus swap offers locked cards and burned places; the server refuses with `A locked card, or an empty place, can't be swapped.` (C2 §1.3, §15.5) | They are not offered (TP-9) | **Proposed** (ledger 8.1 item 2): the web's offer is a dead end for the player |
| A failed launch says `Refresh to reconnect to your server.` (D2 §12.4) | A `Try again` button (SH-18) | **Proposed** (ledger 8.1 item 4): "refresh" means nothing in an app |
| Settings' note says "website" (D1 §9) | "app" | **Proposed** (ledger 8.1 item 5): the app is not a website |
| After a failure, Play's Match History box stays on `Loading…`; Notifications History and Patch notes show an error with no retry (D1, D2 §10.1, E §6.9) | Each shows the error with `Try again` (HM-27, ST-16, RC-15) | **Proposed** (ledger 8.1 item 6): every wait has a way out (master plan) |
| The waiting room offers `Copy` only (D2 §3.4) | `Copy` and the system share sheet (LB-5) | **Proposed** (ledger 8.1 item 7): the system share sheet is the native way to send a link |
| The host's Back closes a tournament unasked (D2 §13.4) | `Sure?` once anyone else has joined (TN-3) | **Proposed** (ledger 8.1 item 8): closing it affects the people who have joined |
| `Setting up the table on this device…` always shows (J §2) | Shown only when the deal takes 1 s or more (OF-2) | **Proposed** (ledger 8.1 item 10): a fast deal needs no notice |
| Starting a puzzle can delete the saved offline game (J §11) | The save is kept (OF-6) | **Proposed** (ledger 8.1 item 11): the web's is a fault |
| In a race the table menu's `Skip to another puzzle` does nothing (F §23) | The row is left out in a race (PZ-1) | **Proposed** (ledger 8.1 item 12): a row that does nothing is left out |
| A styled pill scrollbar in `--scroll-thumb` (B §5.13) | The system's scroll indicators, shown (DS-7) | **Proposed** (ledger 8.1 item 14): the system's indicators are the native ones |
| A phone on its side gets the wide table (B §13) | iPhone is portrait only (DS-18) | **Proposed** (ledger 8.1 item 15): owner default O5 |
| Settings has an `Offline play` row (J §1, added at `5b0f48f`) | No row: the engine ships in the app (OF-8) | **Proposed** (ledger 8.1 item 16): ROADMAP §7 item 2 |
| A refused play leaves the selection cleared (C2 §3.2, §5.2) | The selection is restored (TP-4) | **Proposed** (ledger 8.1 item 17): the player loses nothing by it |
| `Claim` sends every unclaimed flag name the server listed, known to the page or not (H §8) | `Claim` sends only the flags this version knows; an unknown flag is not due and is never claimed (FL-4; P5 Task 11) | Decided by Spencer, 25 December 2026 (ledger 8.1 item 9). A flag this version does not know stays unclaimed on the server until a version that knows it. |
| Nothing is said when a table has gone (DESIGN §9.3) | Toast `This table is no longer open.` (HM-9, TP-14) | **Proposed** (ledger 8.2): the master plan's "nothing fails silently" outranks going home with no word |
| Names and scores always come from the server | Fallbacks `Player N`, `Player` and `–` when a name or score is missing (TR-23) | **Proposed** (ledger 8.2): a guard against bad data |
| Without a game the table draws nothing (C1 §12.3) | A `Waiting for players…` panel until P4 Task 3's waiting room replaces it (TR-21) | **Proposed** (ledger 8.2): the table is never left blank |
| An unreadable update is not handled | An overlay `This table needs a newer version of Golf.` with `Leave table`, until P8 Task 13's Update page replaces it (RS-15) | **Proposed** (ledger 8.2): the player is never left on a table the app cannot read |

### Not ported, on purpose (gap ledger 7.2, 7.3)

- Tinted debug card designs (TR-55): debug-only styling the app does not need.
- The words of the four lessons the web does not teach (TU-7): dormant on the web at 1.7.0 (G §7.6); P3 Task 20 keeps a fallback.
- The unread fields `RatingChange.rd`, `Emote.expires_at`, `Emote.slot`, `Avatar.shared` (SV-9): no screen reads them.
- Optional server parts S7 to S9, and S1 unless the Google SDK needs it (SV-12): optional, not needed by any screen.
- `GET /api/practice` (SV-3): no screen reads it.
- A finished Tutorial's row on the Watch list (WA-5): the web lists it for its last 60 s; I §13 item 13 says do not port. P6 Task 4 leaves out rows with `tutorial` true.

### Owner defaults in force (DESIGN §3.2)

None of these block starting; each default is in force until the owner says
otherwise, and is recorded here as §3.2 requires.

| # | Question | Default in force |
|---|---|---|
| O1 | **Font license.** `FOT-Seurat Pro B` is a commercial Fontworks face; embedding it needs an app-embedding license. | Bundle it (converted to OTF/TTF) in Debug and internal builds; **do not submit to the App Store until the owner confirms the license.** Keep the font behind one `Typography` type so a substitute is a one-line change. |
| O2 | **Sign in with Apple and account linking.** Guideline 4.8 requires an equivalent privacy-preserving login beside Google. | Build Sign in with Apple (§13 S2). No linking in v1; Google sign-in remains available on iOS so existing players keep their account. |
| O3 | **Hosting.** The public address is a Cloudflare Tunnel to a Raspberry Pi; deploys end the tables in play (A §24.3). | Proceed against it; flag before submission. |
| O4 | **Bundle identifier, team, app name, icon.** | `dev.sleptsov.golf`, display name `Golf`, icon from `web/assets/icon.png` (re-export at 1024 px from the Figma source). |
| O5 | **iPhone landscape.** A phone on its side is wide enough for the wide table but far too small to play (B §1.3). | Portrait only on iPhone. |
| O6 | **APNs credentials** (a `.p8` key) **and the Google iOS OAuth client.** | Build against the sandbox; the keys are configuration (§16.3). |
| O7 | **Backgrounding during Ranked.** A suspended app loses its socket; a seat with no socket for 180 s forfeits, a queue entry drops after 30 s (A §6, A §13.1). | Parity: the same rules already apply to a backgrounded mobile browser tab. Hold the connection for as long as iOS allows with a background task, reconnect immediately on return, and rely on turn notifications. |
| O8 | **Haptics.** On Android the web plays distinct patterns per event; iOS Safari collapses every event to one system tick. | Implement the distinct patterns (the designed intent), §11.5. |
| O9 | **Settings footnote.** The web reads "This website has been programmed by Claude Fable 5.2. Front-end design was handmade in Figma by Spencer." (`app.js:2304`; D1 §18.15). | Keep the sentence with `website` → `app`; owner to supply final wording. |
| O10 | **iPad upright.** On an iPad held upright (820 pt wide) the wide table's action column is cut off by the screen's left edge by about 4.1rem (C1 §1.11; C1 §14 item 6). | Port it as it is and list it under *Suspected web issues* with the fix proposed (fit the column). |
| O11 | **Suspected web issues** collected under §2.4. | Match the web; list them. |
| O12 | **Offline rules drift.** The web's offline engine is fetched from the server, so it is always current; iOS must bundle it (2.5.2), so on-device play lags server rule changes until the next app release. | Accept: offline play is solo and puzzle content, online remains the source of truth, and TestFlight lets app updates ship quickly. Serving the engine for execution risks a 2.5.2 rejection. A saved game from another bundle is dropped, as on the web (J §5); an older bundle still plays offline. |
| O13 | **Plain faults in the web client** (§2.4): text reading `undefined`, screens stuck on their loading line, raw Python errors shown to the player. | Do not reproduce them; do what the appendix recommends and list each as a difference. |
| O14 | **Limited-time modes.** Puzzle Rush closes as 2026-12-20 ends Eastern (F §13); Rule Draft is in the code but unreleased, week set for 21–28 December 2026 (G §10). Both will have come and gone before the app ships. | Build both. Each appears only while the server's `race_window` / `draft_window` says it is open, so the app carries them dormant and a later return needs no update. |
| O15 | **Auto-accept and the background.** Auto-accept hides the offer entirely (D1 §5.8); a backgrounded app stops polling, and after 30 s the server takes the player out of the queue; there is no push for a match found (D1 §20 item 5). | Parity: the same already holds for a backgrounded browser tab. Raise a push for "match found" with the owner as a server change, outside this port. |
| O16 | **Two repositories** (D16). Which holds the fixture tools, the generated fixtures, this document set and `PARITY.md`, and how the app's CI sees the web source. | Tools that must read the web source or run the server stay in GolfBot (`tools/ios/`). This document set (D17), what the tools generate (fixtures, reference shots, the icon resource, synced assets, the engine bundle) and `PARITY.md` are committed in golf-ios, stamped with the GolfBot commit they were made from. The app's CI checks GolfBot out at that pinned commit to regenerate and compare (§16). |
| O17 | **The appendices' own questions.** Guests' flags on signing up, a way out of Rule Draft's overlay, whether the Tutorial plays offline, remembering the last tab, the dated `NEW` pills, and others. | The web's behavior, recorded in `PARITY.md`, until the owner answers. None blocks starting. |

## 3. Suspected web issues

The rules this table follows, quoted from DESIGN §2.4:

> The appendices record places where the web behaves in a way that looks
> accidental. Each appendix gathers its own in its **Open items** section
> (A27, B §14, C1 §14, C2 §14, D1 §18 and §20, D2 §17, E §11 and §13, F §23,
> G §17, H §20, I §13, J §11). The rule:
>
> - **What a player can observe is ported as it is**, quirk or not — for
>   example, Pass & Play appears without the page slide when opened from a
>   menu page (D1 §18.1), the rules sheet subtitle reads `1 rules in play`
>   (C2 §14), and "Join Ranked on open" fires only at launch (D1 §18.13).
>   "Exactly" means exactly.
> - **Dead code is not ported** — CSS with no element (B §12.2 lists it),
>   unreachable strings, vestigial queue-dialog paths (D1 §18.4–5), and
>   everything an appendix marks **Dead**.
> - **Suspected bugs are ported and listed.** Add each to a third `PARITY.md`
>   table, *Suspected web issues*, with the web behavior, what you
>   implemented (the web behavior), and a proposed fix. The owner decides; if
>   a fix is approved it should land on the web too, so the clients stay
>   identical.
> - **Proposed exception, pending the owner (O13): plain faults are not
>   reproduced.** Three kinds were found: text that reads `undefined` or
>   `null` (I §13 item 1; C1 §14 item 11), a screen that never leaves its
>   loading line (I §13 items 2–3; D2 §17 item 1), and raw Python error text
>   shown to the player (J §11). Until the owner answers, do what the
>   appendix recommends for each and list it in *Suspected web issues* as a
>   difference.
> - **Race-condition guards the web lacks** (a Start button not disabled
>   during its request, D1 §18.12) may be added when the only observable
>   effect is the absence of an error toast.

| Web behavior | What iOS implemented (the web behavior) | Proposed fix |
|---|---|---|
| Sticker text drawn from a rough cut renders U+2026 at mid-height: the baseline fix is a second `@font-face` for `"FOT-Seurat Pro"` with `unicode-range: U+2026` (style.css:15-28), but every sticker text piece is marked onto a rough family — `"Golf Rough Seurat 14…80"` — which has no such override, so the rough face's own mid-height ellipsis wins (observed at Task 15: `Reference/gallery-<theme>-*.png` vs the simulator shots, the `Hi…` sample) | U+2026 drawn from SF Pro Rounded Bold wherever Seurat would draw it — the base face's own fix, applied to the rough path too (Typography/StickerText, Tasks 8/10; the web's comment at style.css:15-18 states the baseline as the intent) | Declare the `unicode-range: U+2026` override face for each rough family as well (or have roughen.py bake the baseline ellipsis into the rough cuts), so rough sticker text matches plain sticker text |
| `openSheet` unfreezes a rising sheet's stickers 290 ms early: its 500 ms `entering` removal (app.js:641-644) fires even when `fillSheet`'s motion re-added `entering` later (put at 450 ms, motion to 790 ms), so late content can rise over drifting stickers | iOS freezes until the latest motion ends — the union of the rise window and the late-content window (Task 14's ruling) | Remove the class only when the rise animation itself ends (`animationend`, or the same timeout the motion uses), so a re-added `entering` is never cut short |

*The table opens at M0 Task 1 and fills as the port reaches each appendix's
Open items (§2.4); Task 15's gallery review added the two rows above.*

## 4. M0 CPython spike (D13)

The M0 CPython spike (DESIGN §17-M0, §18; plan
`docs/superpowers/plans/2026-12-19-m0-cpython-spike.md`): a bare `PythonSpike`
app target embeds the official PEP 730 Python iOS XCFramework, imports
GolfBot's own `offline_table` bundle through a thin C shim (no PythonKit —
D11's empty dependency list), and runs `start`/`act`/`bot_move`/`state`. The
transcript (`PythonSpikeTests/TranscriptTests.swift`) mirrors
`tests/test_offline_table.py`'s load pattern — the web CI's witness — and
passes on the simulator (`xcodebuild test -scheme PythonSpike` → TEST
SUCCEEDED). This section records the go/no-go numbers (the plan's Task 4)
that M7's budget decisions rest on (§18: "the M0 spike measures before
anything depends on it").

### The pins

- **Engine bundle** — `engine-bundle.json` is generated from `WEB_COMMIT`
  `4b87c8f3a74876b534863e534a609a321012e80f` (patch `1.7.0`) by GolfBot's
  `tools/ios/bundle_engine.py`: `offline_table.py`'s exact import closure (30
  modules, ~15,000 lines) plus `RULES.md`, versioned by the sha256 of the file
  set (`08386509c46637bb…`). The app bakes it in rather than fetching it to
  run (D14, guideline 2.5.2); CI regenerates it from the pinned checkout and
  fails on any diff (§16.2 step 1).
- **Python** — the official PEP 730 iOS XCFramework, **3.15.3**, fetched (never
  committed — `Vendor/` is gitignored) and sha256-pinned by
  `tools/ios/fetch_python.sh`:
  `0b397be1701f9a82169a0105fb726ec094b42cf0c8e8e53a0a23eb459481278e`.
  **Why 3.15.3 and not 3.14**: python.org publishes no iOS XCFramework for any
  3.14.x — the official PEP 730 iOS builds start at 3.15.0b1 (the
  downloads/ios page and the 3.14.x FTP directories carry zero iOS entries).
  The web's Pyodide is 3.14, but the engine is plain Python that GolfBot's CI
  exercises on 3.11 and 3.14, so 3.15.3 (the newest stable official build) is
  forward-compatible territory the spike's own transcript witnesses; DESIGN
  §17-M0's revisit rule still applies if the spike fails.

### The numbers

Measured on the **iPhone 18 Pro simulator** (Xcode 27.3), Release
configuration. **No physical iOS device is connected** (`xcrun devicectl list
devices` lists simulated devices only), so every physical-device row is
`PENDING — device needed`: the M0 exit criterion is a device run, and this plan
cannot fake it (the plan's Task 3 Step 3). Methods are recorded beside every
number. The harness is `simctl` plus the app's own `-measure` mode
(`PythonSpike/SpikeMeasurement.swift`), which times the cold start and samples
`phys_footprint` and writes them to a file the harness reads back; bundle size
is the sum of `stat -f%z` over the built `.app`.

| Metric | Simulator (iPhone 18 Pro, Release) | Physical device |
|---|---|---|
| **Bundle size** | | |
| Total built `.app` | 254.5 MB (266,879,296 bytes) | PENDING — device needed |
| — Python.framework (interpreter dylib) | 12.1 MB (12,681,568 bytes) | PENDING — device needed |
| — stdlib extension frameworks (68 modules — the lib-dynload `.so`s converted to signed frameworks) | 19.4 MB (20,324,187 bytes) | PENDING — device needed |
| — installed stdlib (`python/lib/python3.15`) | 218.9 MB (229,534,490 bytes) — of which `test/` 162.4 MB, `idlelib` 7.1 MB, runtime 49.3 MB | PENDING — device needed |
| — `engine-bundle.json` alone | 829.7 KB (849,585 bytes) | PENDING — device needed |
| — app binary + code signature + Info.plist | 3.3 MB (binary 489 KB; the `_CodeSignature` manifest 2.85 MB — it hashes the bundle's ~9,000 files) | PENDING — device needed |
| Delta over a bare app | ≈ 254 MB, by subtraction (total − app binary − signature − Info.plist): the Python runtime payload (251.2 MB — framework + extensions + stdlib + bundle) plus the ~2.85 MB code-signature manifest the stdlib's file count forces; a bare app of this shape carries well under 1 MB | PENDING — device needed |
| **Cold start** (lazy init, §6.7 — three runs; the simulator warms across them, so a range) | | |
| launch → first frame | 406–562 ms (median ~479) — host wall clock around `simctl launch` to the app's first `onAppear`; includes simctl spawn and the dyld load of the 12.1 MB Python.framework (the app binary links it directly, `otool -L`). The app-code share (C constructor → first frame) is 162–272 ms; the interpreter is NOT initialized here | PENDING — device needed |
| `spike_init` (`Py_InitializeFromConfig` + bundle extract + `import offline_table`) | 192–277 ms (median ~232) — timed in-app, called directly so it stands apart from the first engine call | PENDING — device needed |
| first `start` engine call | 5–15 ms | PENDING — device needed |
| first Swift snapshot decode | ~1–1.5 ms | PENDING — device needed |
| warm `bot_move` (Golfbot's bounded search, capped at 1 s) | 22–496 ms, median ~307 (n=43) | PENDING — device needed |
| warm `act` (the player's move — no search) | 0.24–2.98 ms, median ~2.3 (n=36) | PENDING — device needed |
| **Memory** (`phys_footprint` via `task_vm_info` — what iOS charges against the app's memory limit) | | |
| at launch, before `spike_init` | ~20.5 MB | PENDING — device needed |
| after `spike_init` (bundle loaded + `offline_table` imported) | ~39 MB (+18.5 MB over launch) | PENDING — device needed |
| after the Task 3 transcript (steady) | ~39–43 MB | PENDING — device needed |
| peak | ~39–43 MB — sampled at stage boundaries; the workload's memory grows with the game, so steady sits at the peak. A continuous peak (Instruments' Allocations) is the device-run refinement | PENDING — device needed |

### What the numbers say (observations for M7 — not a verdict on D13)

- **Lazy init works as designed (§6.7).** The ~232 ms interpreter init is *not*
  in the launch → first-frame path: launch pays for the app and the dyld load
  of the Python framework, and the interpreter starts on the first engine call.
  The launch → first-frame number is the bare spike app's, on the simulator;
  the §15.4 budget (< 1.5 s cold launch to interactive home on the oldest
  supported class) is a device question, pending the device run.
- **The bundle is dominated by non-runtime stdlib.** The installed stdlib's
  `test/` suite is 162.4 MB of its 218.9 MB — CPython's regression tests, not
  needed to run the engine. A shipping build must strip `test/`, `idlelib` and
  the bytecode caches; the engine's actual import closure is ~30 modules, far
  less than the 49.3 MB "runtime" stdlib the build phase installs. The Python
  runtime itself (framework + extensions + engine bundle) is ~32 MB. This is
  the bundle-size lever M7's budget decision rests on.
- **The app binary links Python.framework directly** (`otool -L`:
  `@rpath/Python.framework/Python`, `_PyConfig_*` bound at launch), so the
  framework is dyld-loaded at launch even though the interpreter is lazy.
  Keeping launch wholly untouched would mean `dlopen`-ing it on first use — an
  M7 shape question, recorded here.

### Verdict

**D13 simulator-verified; physical device run PENDING — device needed.**

The PEP 730 build runs on this Xcode/simulator combination: the bundle imports
with nothing missing, the transcript plays a real Solo game to its end through
the embedded interpreter (start → scripted `act` moves → `bot_move` → `state`,
the draw pile shrinking, Golfbot answering, the version moving on), and the §6.7
failure policy holds — a malformed `act` answers the engine's 422 error JSON and
a stale version the server's own 409 words, never a crash. The size/launch/
memory numbers above are the simulator's. The M0 exit criterion — the spike ran
a real offline table **on a device** and its numbers recorded — is not yet met,
because no device is connected; DESIGN.md is left untouched (the spike did not
fail, it is unfinished on the device side). When a device is paired, re-run the
transcript and the `-measure` harness on it and fill the device column.
