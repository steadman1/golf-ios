# Golf for iOS — Design Document

| | |
|---|---|
| **Status** | v3, 2026-12-19 — re-baselined to patch 1.7.0: every appendix is verified against `4b87c8f` and this file has been brought in line with them (§2.5). The offline decision (D13–D14), the audience and release plan (D15) and where the app's code lives (D16) are final |
| **Written** | 2026-11-23; revised 2026-12-18 and 2026-12-19 |
| **Implementer** | Claude Opus 5.5 (with the repo owner reviewing) |
| **Source of truth** | The GolfBot repository at commit `4b87c8f`, patch **1.7.0** (`patches.py:2`). The appendices were written at `2b39bc0` (1.4.0) and re-verified at `4b87c8f` (§2.5) |
| **Deliverable** | A native SwiftUI app for iPhone and iPad that is the web game, exactly, as a client of the existing server. Its code lives in its own repository, `steadman1/golf-ios` (D16) |

---

## 1. What we are building

GolfBot is an online, heavily customized six-card Golf. A single Python process (FastAPI + Uvicorn, `server.py`) owns every rule, every hidden card and every table; the browser client in `web/` draws the table and sends moves. The game has Practice against an AI ("Golfbot"), a Ranked 1v1 queue with Glicko-2 ratings, hosted tables for 2–32 players, tournaments, spectating with live win odds, pass & play, daily and rule puzzles with levels and a rush mode, a tutorial, quick play, friends and challenges, achievement flags, custom card designs, profiles, Ranked splits, match history, boards and records, stats, optional Google accounts, emotes, five themes and game-controller support. Since 1.4.0 the client also plays Solo, Puzzles and Pass & Play with no connection at all (commit `a7847e2`), by running the server's own Python engine in the browser — see §6.7.

We are porting **the client** to SwiftUI. The server stays the authority, so iOS and web players share tables, queues, leaderboards and accounts. The bar set by the owner is that **every detail of the web version is ported exactly**: every screen, string, color, size, timing, gesture threshold and edge case. "Close enough" is a defect.

The second bar is engineering quality. The web client is ~18,300 lines of hand-tuned imperative DOM code plus ~12,100 lines of CSS (at `4b87c8f`; it was ~14,000 when this document was written). The port must not be a transliteration of that code into Swift. It must be a well-factored iOS codebase — typed models, pure and unit-tested logic, strict concurrency, dependency injection, accessibility — that *produces the same behavior*. Sections 5–12 say how; section 14 states the standards as rules.

### 1.1 Non-goals

- **No second rules implementation.** The rules exist once, in the server's Python. What runs on the device is that same Python — the engine the web itself runs offline (§6.7, J) — never a Swift port of the rules. This reverses the 1.4.0 non-goal; see D13.
- **No redesign.** Do not adopt system navigation bars, system sheets, Liquid Glass materials, SF-style list rows or any other platform look where the web has its own. Platform *behavior* (safe areas, VoiceOver, haptics, edge-swipe back, state restoration) is welcome underneath the web's look; see §12 and the ledger in §2.3.
- **No server rewrite.** The server changes only where a native client cannot work without it (§13).
- **Not ported:** the service worker (its push role becomes APNs, §11.2; its offline role becomes the bundled engine, §6.7), the Notifications page's `Add to Home Screen` and `On Android` panels (a native app replaces the thing they exist for; E §6.6), and the server's deploy and backup tooling.

---

## 2. How to use this document set

### 2.1 Map

| File | What it holds | Read it when |
|---|---|---|
| `DESIGN.md` (this file) | Decisions, architecture, standards, test strategy, milestones | First, in full |
| `A-server-contract.md` | Every endpoint, the WebSocket, the table snapshot schema, timers and the move clock, the queues, the puzzle, Tutorial and Rule Draft tables, friends and challenges, flags and Your Deck, Ranked splits, profiles, notification history, the offline files, and what the server must gain for iOS | Building `GolfAPI` and the models |
| `B-design-system.md` | Units, tokens per theme (five themes), typography, the sticker primitive and its rough edge, shared components, backdrops, global motion and the two reduced-motion switches, icons, the asset inventory | Building `GolfDesign` |
| `C1-table-rendering.md` | Table layout and scaling, cards and custom card designs, state-change animation, score tags and the move clock, rule stickers, emotes, results, graph, puzzle and race tables as drawn, the friends panel beside the table | Building the table view and animator |
| `C2-table-interaction.md` | Move derivation, pointer state machine, taps, drag, confirm step, swipes, abilities (lock, peek, burn, Socialism), the move clock and input, rules sheet, table menu, leave flows | Building table input |
| `D1-screens-home-setup.md` | app.js shared helpers, the emote catalog, bar and editor, presence, the queues' pill (Ranked, Quick Play, limited-time modes), invitations, what's-new, Notifications and its History, Settings, themes sheet, debug tools, match setup, Play Solo, Pass & Play | Building those features |
| `D2-screens-lobbies-stats-tournaments.md` | Play with Friends, live connection protocol, account sheets, the Match history page, board and record contents, stats, the player sheet, patch notes and How to Play, events, routing and boot, tournaments (client) | Building those features |
| `E-controller-prefs-push-tests.md` | Preferences and every stored key, haptics, device detection, game controllers, push (seven kinds) and the notification History, privacy page, the existing tests as a parity checklist, accessibility affordances | Building prefs, controllers, push; planning tests |
| `F-puzzles.md` | Daily Puzzle, Rule Puzzles and their levels, Puzzle Rush, PuzzleBot — server and client | Building puzzles |
| `G-tutorial-welcome-ruledraft.md` | The Tutorial and its coach, the newcomer's welcome, limited-time-mode intro sheets, Rule Draft | Building those features |
| `H-social-progression.md` | Friends, challenges, invite links, Flags, claims and drops, Your Deck, profiles, Ranked splits and recaps, records | Building those features |
| `I-home-tabs.md` | The five-tab home screen: pager, nav bar, tab bar, Play tab and Start a Game, Watch, Aces | Building the home |
| `J-offline.md` | Playing with no connection: what is kept, the on-device engine and its interface, saved games, every offline UI state | Building `GolfEngine` and offline states |

The appendices were extracted from the source with `file:line` citations at `4b87c8f`. They are an index into the source and a checklist, not a replacement for it. Each appendix names its owner of a topic instead of repeating it (`See H §3`), and each ends with two sections: **Changes since 1.4.0** (what was added, changed and removed, with commits) and **Open items** (`UNVERIFIED`, **Quirk**, **Dead**, questions for the owner).

### 2.2 Precedence

When two sources disagree:

1. **For behavior, appearance and copy:** the web source (`web/*.js`, `web/style.css`, `server.py`) wins over an appendix, and an appendix wins over this file. If you find an appendix wrong, fix the appendix (in this document set) as part of the same piece of work that implements the behavior (in golf-ios).
2. **For architecture, process and standards:** this file wins.
3. **Items marked `UNVERIFIED` in an appendix** must be resolved by reading the cited source before you implement them.

Read the cited source for anything you implement. An appendix tells you *what exists and where*; the source tells you *exactly what it does*. Budget time for this — it is the job.

### 2.3 The parity ledger

Create `PARITY.md` in milestone M0, at the root of the app's repository (D16, O16), and keep it current. It has three tables (the third is described in §2.4):

**Checklist** — one row per appendix section (e.g. `C2 §3 Tap & double-tap`), with status `todo / built / verified` and how it was verified (test name, fixture, or side-by-side review). A feature is not done until its rows are `verified`.

**Intentional differences** — every place the iOS app knowingly differs from the web, with the reason. Nothing may differ silently. The list starts with these, which follow from the platform and are taken as agreed when the owner accepts this document:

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

Anything not on this list that you believe must differ: stop, add a row marked **proposed**, and ask the owner.

### 2.4 Quirks, dead code and suspected bugs

The appendices record places where the web behaves in a way that looks accidental. Each appendix gathers its own in its **Open items** section (A27, B §14, C1 §14, C2 §14, D1 §18 and §20, D2 §17, E §11 and §13, F §23, G §17, H §20, I §13, J §11). The rule:

- **What a player can observe is ported as it is**, quirk or not — for example, Pass & Play appears without the page slide when opened from a menu page (D1 §18.1), the rules sheet subtitle reads `1 rules in play` (C2 §14), and "Join Ranked on open" fires only at launch (D1 §18.13). "Exactly" means exactly.
- **Dead code is not ported** — CSS with no element (B §12.2 lists it), unreachable strings, vestigial queue-dialog paths (D1 §18.4–5), and everything an appendix marks **Dead**.
- **Suspected bugs are ported and listed.** Add each to a third `PARITY.md` table, *Suspected web issues*, with the web behavior, what you implemented (the web behavior), and a proposed fix. The owner decides; if a fix is approved it should land on the web too, so the clients stay identical.
- **Proposed exception, pending the owner (O13): plain faults are not reproduced.** Three kinds were found: text that reads `undefined` or `null` (I §13 item 1; C1 §14 item 11), a screen that never leaves its loading line (I §13 items 2–3; D2 §17 item 1), and raw Python error text shown to the player (J §11). Until the owner answers, do what the appendix recommends for each and list it in *Suspected web issues* as a difference.
- **Race-condition guards the web lacks** (a Start button not disabled during its request, D1 §18.12) may be added when the only observable effect is the absence of an error toast.

### 2.5 Re-baseline status (2026-12-19)

The appendices were written at `2b39bc0` (patch 1.4.0). The game is now at `4b87c8f` (patch 1.7.0): 128 commits later, the client more than doubled. The set has been re-baselined: A–E were updated to `4b87c8f`, and F–J were written new for what 1.4.0 did not have.

What was checked, and what it showed:

- `python3 docs/ios-port/tools/reanchor.py check 4b87c8f` on all twelve appendices: every one reports no stale mark and no citation outside its file, and exits 0.
- Every reference from one appendix to a section of another names a section that exists.
- Every appendix ends with "Changes since 1.4.0" and "Open items".
- Each of the 128 commits is either named in at least one appendix's change list or is one of: a merge, a commit that only touches patch notes, tests, backups or deploy scripts, or a change made and undone inside the span (a Quick Play label in Match history, emote wording, an emote's artwork).

What has **not** been done, and is still owed before an appendix is trusted line by line:

- The change lists were checked for coverage by commit, not re-read against each commit's diff by a second reader.
- Items marked `UNVERIFIED` remain in most appendices. Nearly all need a device or a live service (a real iPhone, APNs, a game controller). Resolve each when its milestone reaches it (§2.2 rule 3).
- This file's own `file:line` citations were carried to `4b87c8f` and re-read where the code had changed; where a passage now leans on an appendix, the appendix's citation is the one to follow.

The patch named beside a change in the appendices is, unless an appendix says otherwise, the first patch number set at or after the commit (1.6.1 was carried for part of 2026-12-15 and released as 1.7.0). The tools are in `docs/ios-port/tools/` (`reanchor.py` carries citations between commits; `DISPATCH.md` and `AUDIT-BRIEF.md` are how the passes were run); the 1.4.0 set is archived at `docs/ios-port-baseline-1.4.0.tar.gz`. When the game moves again, run `reanchor.py apply <old> <new>` and re-read what it marks.

---

## 3. Decisions

### 3.1 Made

| # | Decision | Reasoning |
|---|---|---|
| 1 | **Thin native client; the server stays authoritative.** | "Online" is the product: Ranked, tournaments, spectating, leaderboards and accounts all live on the server. Hidden cards never leave it. One rules implementation cannot drift from another. |
| 2 | **SwiftUI, with UIKit only behind small, named seams** (raw touch input for the table, `CADisplayLink`, APNs registration). | SwiftUI is the requirement; these three things need precision SwiftUI does not expose. |
| 3 | **Minimum iOS 18.0. Swift 6 language mode, strict concurrency `complete`.** | iOS 18 gives `@Observable`, `UIGestureRecognizerRepresentable`, shader effects and `CustomAnimation` — everything this design uses — with wide device reach. Tests use Swift Testing. |
| 4 | **Universal app: iPhone (portrait) and iPad (all orientations, resizable).** | The web layout is a function of the viewport's size alone, so no new design is invented: the phone table, scaled up (to 1.5×), below 760 pt of width, and the wide table with its column of action buttons at 760 pt and wider (`style.css:6274`; B §1.1). Through 1.4.0 the wide table also needed a hovering pointer; since 1.5.0 (`8a4e759`) width alone decides, so an iPad of 760 pt or more has it under a finger too. iPad follows the same rule (§11.6). iPhone landscape is excluded for v1 (O5). |
| 5 | **One local Swift package (`GolfKit`) with layered targets; a thin app target.** | Enforces dependency direction at compile time and lets all non-UI logic build and test with `swift test` on macOS, without a simulator. |
| 6 | **The table is SwiftUI views driven by a ported spring engine, not SwiftUI's implicit animations.** | The web's feel comes from one custom integrator with velocity "kicks" (`web/motion.js`). SwiftUI springs cannot take impulses or be compared numerically against the web. A ported integrator can be tested against traces from the real JavaScript. |
| 7 | **All table input goes through one pure state machine fed raw touch events.** | The web handles pointer events on the board as a whole, with its own thresholds (7 px drag start, 30 px / 280 ms tap slop, 400 ms double tap). Composed SwiftUI gestures cannot reproduce those rules; a pure state machine can, and is unit-testable. |
| 8 | **Icons and sticker text are drawn from vector outlines, not `Image(systemName:)` or styled `Text`.** | A sticker is fill + thick contrasting outline + hard shadow, all following one rough, paper-cut edge (B §4.4). That needs the outline path. `web/icons.js` already holds the exact paths. |
| 9 | **Custom chrome everywhere** (pages, sheets, toasts, banners, pickers). | The web draws all of its own chrome; matching it exactly rules out system containers. |
| 10 | **Preferences are stored in the web's shape and keys.** | A signed-in player's settings sync through `/api/account/preferences` and must round-trip between web and iOS. |
| 11 | **No third-party runtime dependencies except Google Sign-In.** | Small surface, no supply-chain risk, nothing here needs more. Dev-only tools (lint, snapshot testing) are allowed. |
| 12 | **Parity is enforced by fixtures generated from the web code itself.** | The JavaScript is run in Node to produce golden files the Swift tests consume (§15.2). The app pins the GolfBot commit its fixtures were made from; when the pin is moved forward, the iOS tests fail until the change is ported. |
| 13 | **Offline play is in scope, on the server's own engine.** The web has played Solo, Puzzles and Pass & Play with no connection since after 1.4.0 (commit `a7847e2`): it runs this repo's Python — `offline_table.py` and its 30-module import closure, ~15,000 lines — under Pyodide 3.14 in the browser. iOS embeds CPython the same way: a Python 3.14 XCFramework (PEP 730; iOS is an officially supported platform) runs the same `offline_table.py`, behind the same call→snapshot protocol (§6.7, J). | The web shipped it, so parity requires it; a Swift rewrite of rules that change weekly cannot hold parity, and decision 1 (one rules implementation) forbids it |
| 14 | **The engine ships inside the app bundle, stamped at build time.** Guideline 2.5.2: apps "may not download, install, or execute code which introduces or changes features or functionality". The web fetches its engine from the server at runtime; iOS cannot, so the bundle (`offline_bundle.py` already produces exactly the file set) is baked into the build. Consequence: on-device rules update with app releases, not with server patches — owner decision O12. | A self-contained bundle is the only review-safe path, and it is exactly what CPython's own iOS packaging does |
| 15 | **Release plan: TestFlight first, then the App Store; everything ships.** The audience is existing GolfBot players (owner, 2026-12-18). A TestFlight beta goes to them after M10; the public submission follows beta feedback. No feature cuts: the whole §4 inventory ships. | Owner decision |
| 16 | **The app's code lives in its own repository, `steadman1/golf-ios`** (owner, 2026-12-19). Every tool that must read the web source or run the server to make fixtures stays in GolfBot. | Owner decision: the port is kept apart from the game. §16 says what that means for the layout and for CI |
| 17 | **This document set lives in golf-ios**, at `docs/ios-port/` (owner, 2026-12-19). Only the generation tools — the ones that must read the web source or run the server — stay in GolfBot, at `tools/ios/`. | Owner decision: the port's specs and its parity ledger live with the app they specify. O16 and §16 reflect this. |

### 3.2 Needed from the owner

None of these block starting. Use the default until told otherwise, and record the default in `PARITY.md`.

| # | Question | Default to proceed with |
|---|---|---|
| O1 | **Font license.** `FOT-Seurat Pro B` is a commercial Fontworks face. Embedding it in an app needs an app-embedding license. | Bundle it (converted to OTF/TTF) in Debug and internal builds; **do not submit to the App Store until the owner confirms the license.** Keep the font behind one `Typography` type so a substitute is a one-line change. |
| O2 | **Sign in with Apple and account linking.** Guideline 4.8 requires an equivalent privacy-preserving login beside Google. A player who used Google on the web and Apple on iOS would get two accounts unless accounts can link. | Build Sign in with Apple (§13 S2). No linking in v1; Google sign-in remains available on iOS so existing players keep their account. |
| O3 | **Hosting.** The public address is a Cloudflare Tunnel to a Raspberry Pi (`README.md:89`). Every push to `main` that passes the tests is deployed to it, and the restart ends the tables in play (A §24.3). App Review and real users need the server up. | Proceed against it; flag before submission. |
| O4 | **Bundle identifier, team, app name, icon.** | `dev.sleptsov.golf`, display name `Golf`, icon from `web/assets/icon.png` (re-export at 1024 px from the Figma source). |
| O5 | **iPhone landscape.** The web scales to any viewport, and since 1.5.0 a phone on its side is wide enough (760 pt) for the wide table, at a rem of about 4.6 pt: far too small to play (B §1.3). | Portrait only on iPhone. |
| O6 | **APNs credentials** (a `.p8` key) and the Google iOS OAuth client. | Build against the sandbox; the keys are configuration (§16.3). |
| O7 | **Backgrounding during Ranked.** A suspended app loses its socket. A Ranked or tournament seat with no socket for 180 s forfeits (`RATED_GRACE`, `server.py:1241`); a queue entry is dropped after 30 s without a presence poll (A §6, A §13.1 row 15). | Parity: the same rules already apply to a backgrounded mobile browser tab. Hold the connection for as long as iOS allows with a background task, reconnect immediately on return, and rely on turn notifications. |
| O8 | **Haptics.** On Android the web plays distinct patterns per event; on iOS Safari every event collapses to one identical system tick, because that is all a web page can do (E §2.4). | Implement the distinct patterns (the designed intent), §11.5. |
| O9 | **Settings footnote.** The web reads `This website has been programmed by Claude Fable 5.2. Front-end design was handmade in Figma by Spencer.` at the foot of Settings and of the table's menu (`app.js:2304`; D1 §18.15). | Keep the sentence with `website` → `app`; owner to supply final wording. |
| O10 | **iPad upright.** Settled by the code: the wide table no longer depends on a pointer (B §1.1), so the old question about trackpads is gone. What is left is a fault it uncovers: on an iPad held upright (820 pt wide) the wide table's action column is cut off by the screen's left edge by about 4.1rem (C1 §1.11; C1 §14 item 6). | Port it as it is and list it under *Suspected web issues* with the fix proposed (fit the column). |
| O11 | **Suspected web issues** collected under §2.4. | Match the web; list them. |
| O12 | **Offline rules drift.** The web's offline engine is fetched from the server, so it is always current; iOS must bundle it (2.5.2), so on-device Solo/Puzzles/Pass & Play lag server rule changes until the next app release. Two questions follow (J §11): should an app update end a saved offline game whenever the patch number changes, as the web's does, and may an app behind the server's patch still play offline on its older rules? | Accept: offline play is solo and puzzle content, online remains the source of truth, and TestFlight lets app updates ship quickly. Serving the engine for execution risks a 2.5.2 rejection. A saved game from another bundle is dropped, as on the web (J §5); an older bundle still plays offline. |
| O13 | **Plain faults in the web client** (§2.4): text reading `undefined`, screens stuck on their loading line, raw Python errors shown to the player. | Do not reproduce them; do what the appendix recommends and list each as a difference. |
| O14 | **Limited-time modes.** Puzzle Rush closes as 2026-12-20 ends, Eastern (F §13, F §23); Rule Draft is in the code but unreleased (`RELEASED = False`), with its week set for 21–28 December 2026 (G §10, G §17). Both will have come and gone before the app ships. | Build both. Each appears only while the server's `race_window` / `draft_window` says it is open, so the app carries them dormant and a later return needs no update. |
| O15 | **Auto-accept and the background.** `Auto-accept matches` is on by default and hides the offer entirely (D1 §5.8). A backgrounded app stops polling: an offer made then is neither shown nor accepted, and after 30 s without a poll the server takes the player out of the queue. There is no push for a match found (D1 §20 item 5). | Parity: the same already holds for a backgrounded browser tab. Raise a push for "match found" with the owner as a server change, outside this port. |
| O16 | **Two repositories** (D16). Which holds the fixture tools, the generated fixtures, this document set and `PARITY.md`, and how the app's CI sees the web source. | Tools that must read the web source or run the server stay in GolfBot (`tools/ios/`). This document set (D17), what the tools generate (fixtures, reference shots, the icon resource, synced assets, the engine bundle) and `PARITY.md` are committed in golf-ios, stamped with the GolfBot commit they were made from. The app's CI checks GolfBot out at that pinned commit to regenerate and compare (§16). |
| O17 | **The appendices' own questions.** Every appendix ends with questions for the owner under "Open items": guests' flags on signing up, a way out of Rule Draft's overlay, whether the Tutorial plays offline, remembering the last tab, the dated `NEW` pills, and others. | The web's behavior, recorded in `PARITY.md`, until the owner answers. None blocks starting. |

---

## 4. Scope: the feature inventory

Everything below ships (D15). The appendix column is where the exact spec lives; the milestone column refers to §17. Features that did not exist at 1.4.0 are marked **new**; each appendix's "Changes since 1.4.0" lists what else moved.

| Area | Feature | Spec | Milestone |
|---|---|---|---|
| Foundation | Units and scaling; five themes (Original, and Poker, Night Golf, Pool and Focus earned by flags); stickers and their rough edge; typography; arched titles; shared components; backdrops; page transitions; sheets; toasts; badges | B | M0 |
| Session | Anonymous session cookie, boot data (rules, avatars, emote versions, match options, queue), resume of a table in progress, a lost session reopened unseen | A §1–2, D2 §12 | M1 |
| Table | Layout that scales to fit without scrolling; phone and wide layouts | C1 §1 | M2 |
| Table | Cards: faces in two layers, backs per theme, high-contrast suits; custom designs and whose design a card wears (**new**); locked, peeked and burned marks (**new**) | C1 §2, B §2.9, H §9 | M2 |
| Table | Score tags with rolling digits, turn labels, rule stickers (nine rules **new**), streak flame, prompts, avatars | C1 §5–8 | M2 |
| Table | State-change animation: flips, draws, swaps, flyers, deal-in, final reveal, the burn (**new**) | C1 §4 | M3 |
| Table | Moves: drag, tap-tap, double-tap, the action column; queued and retried flips | C2 §1–5 | M3 |
| Table | Confirm moves with live score preview | C2 §6 | M3 |
| Table | Bonus swaps, Beggars guess and its saved choice, Fantastic 4 arrange; abilities (**new**): lock, peek, burn, Socialism's swap | C1 §10, C2 §1, C2 §15 | M3 |
| Table | The 90 s move clock (**new**) | A §15, C1 §5.9, C2 §16 | M5 |
| Table | Results: verdict lettering, timeline graph, match progress, next game / rematch, a closed Quick Play table | C1 §10 | M4 |
| Table | Rules sheet with live state, examples, solo rule editing; a player's sheet, which is now their profile | C2 §9, H §5.9 | M4 |
| Table | Table menu, leave prompts, void offers | C2 §10 | M4 |
| Table | Emotes: bar, bubbles, mute, off-screen opponents, spectators' bubbles; emotes earned by flags | C1 §9, D1 §2.7, D1 §3 | M5 |
| Table | Many-player tables (to 32): opponent cycling, slide, arced name, turn tooltip | C1 §11, C2 §8 | M5 |
| Table | Friends panel beside the wide table (**new**) | C1 §16.1, H §2.7 | M5 |
| Home | The five tabs — Flags, You, Play, Watch, Aces (**new**): pager, swipe and tap rules, navigation bar, badges, how fresh each tab's data is kept | I §1–4 | M4 |
| Home | Play tab and Start a Game (**new**): Daily Puzzle section, Tutorial button, Friends box, Match History card, notifications chip | I §5; F §4, G §2, H §2 | M4 |
| Home | The newcomer's welcome (**new**) | G §8 | M4 |
| Menus | Settings (with Reduce motion and Auto-accept matches), theme sheet with locked themes, what's-new sheet, Notifications and its History | D1 §7–9, E §1, E §6.6 | M4 |
| Menus | Match setup: both steps, avatar wheel, rules picker and presets | D1 §11 | M4 |
| Play | Practice (resume, streaks, guest sign-in on exit), Play Solo | D1 §12, A §5 | M3–M4 |
| Play | The Tutorial (**new**): its table, the coach and its 15 steps, the house-rule lessons | G §2–7, A §18 | M4 |
| Play | Play with Friends: host, browse, join by list or link, waiting room and its emotes | D2 §3 | M5 |
| Play | Presence, invitations, the invite dialog with `Notify` | D1 §5 | M5 |
| Play | Friends, invite links, challenges (**new**) | H §2–4, A §19 | M5 |
| Play | Ranked queue: pill, offers, accept/decline, auto-accept, ratings, forfeits; Ranked splits and the split recap (**new**) | D1 §5, A §7, H §10–11, A §21 | M6 |
| Play | Quick Play (**new**): its queue and pill, tables that close when a player is away | D1 §5, A §16 | M6 |
| Play | Watch tab: lists and cards, watching, follow, seat cycle, win odds | I §6, D1 §13, A §8 | M7 |
| Play | Pass & Play | D1 §14 | M7 |
| Play | Daily Puzzle, Rule Puzzles with difficulty and levels, PuzzleBot (**new**) | F §1–12, A §17 | M7 |
| Play | Limited-time modes (**new**; O14): Puzzle Rush, Rule Draft, the sheet before each | F §13–14, G §9–13, A §16–17 | M7 |
| Play | Offline (**new**): Solo, Puzzles and Pass & Play with no connection, the saved game, every offline state | J, §6.7 | M7 |
| Play | Tournaments: host, lobby and its emotes, bracket, standings, awards, history | D2 §13, A §9 | M8 |
| Records | Match history (PvP, Tournaments, Solo) and the match sheet | D2 §6, I §5.2 | M6 |
| Records | Aces: Records, PvP, Solo and Puzzles boards, and what has changed since last look | I §7, D2 §7, H §12 | M6 |
| Records | The You tab, profiles, Compare Players, personal records, the solo streak (**new**) | H §5–6, H §12–13, A §22 | M6 |
| Records | Flags (36), claims and `Flag Complete!`, what flags unlock (emotes, themes, card designs), Your Deck (**new**) | H §7–9, A §20 | M6 |
| Records | Patch notes, How to Play | D2 §10 | M4 |
| Account | Google sign-in, Sign in with Apple, unique name, account sheets, preference sync, sign out, delete account | D2 §5, A §10, §13 | M6 |
| Platform | Push notifications (seven kinds), the notification History, drops | E §6, H §14, A §12, A §23, §13 S4 | M9 |
| Platform | Universal links for table, tournament, player-invite and profile links | D2 §12, H §3, §13 S5 | M9 |
| Platform | Game controllers | E §5 | M9 |
| Platform | Haptics | E §2 | M3 onward |
| Platform | Hardware keyboard and pointer on iPad | C2 §11, D2 §11 | M9 |
| Platform | VoiceOver, Reduce Motion (the device's setting and Settings > Reduce motion), Dynamic Type on reading pages | §12, E §9, B §7.5 | Every milestone; audit in M10 |
| Debug | Card gallery, the table's debug tools, demo tables and tournaments, split recap preview, welcome screen, server switcher | D1 §10, A §25 | Debug builds only |

---

## 5. Architecture

### 5.1 Shape

```
┌──────────────────────────── App target (Golf) ────────────────────────────┐
│ GolfApp · AppDelegate (APNs) · CompositionRoot · deep-link entry          │
└───────────────┬────────────────────────────────────────────────────────────┘
                │ depends on
┌───────────────▼─────────────── GolfKit (local Swift package) ──────────────┐
│                                                                             │
│  GolfFeatures ── Home (five tabs), Setup, Lobby, Queues, Watch, PassPlay,   │
│       │          Tournament, History, Aces, Profile, Friends, Flags, Deck,  │
│       │          Puzzles, Tutorial, RuleDraft, Account, Settings, Router    │
│       ▼                                                                     │
│  GolfTable ──── TableStore, TableView, CardMotionEngine, TableAnimator,     │
│       │         TableInputRecognizer, results, rules sheet, emotes, move    │
│       │         clock, puzzle and race overlays, the coach, the draft       │
│       ▼                                                                     │
│  GolfDesign ─── Theme tokens, Unit, Sticker, StickerText, StickerIcon,      │
│       │         components, SheetHost, ToastHost, backdrops                 │
│       ▼                                                                     │
│  GolfAPI ────── APIClient, endpoints, SessionStore, TableConnection (WS),   │
│       │         PresenceService, PushRegistrar protocol                     │
│       ▼                                                                     │
│  GolfEngine ─── OfflineTable actor over a CPython 3.14 shim (PEP 730) that  │
│       │         runs the repo's own offline_table.py bundle (§6.7); the     │
│       ▼         only target that links libPython; iOS/simulator only        │
│  GolfCore ───── Models (Codable), MoveDeriver, TableDiff, SpringIntegrator, │
│                 PointerStateMachine, TableLayout, RoughEdge, HomePager,     │
│                 formatters, Preferences                                     │
│                 (Foundation + CoreGraphics types only; no SwiftUI, no UIKit)│
└─────────────────────────────────────────────────────────────────────────────┘
```

Arrows point down only. A lower target never imports a higher one. `GolfCore` and `GolfAPI` must compile for macOS so `swift test` runs them anywhere (this machine currently has the Command Line Tools without Xcode — the core is testable today; the app needs Xcode installed). `GolfEngine` is the exception to macOS testability: it links the Python XCFramework, so it builds and tests for iOS and the simulator only. `GolfTable` and `GolfFeatures` use it through a protocol, so every online feature is unaffected by its absence.

### 5.2 Data flow

One direction, always:

```
server ──snapshot──▶ TableConnection ──▶ TableStore.accept ──▶ TableDiff ──▶ TableAnimator ──▶ views
   ▲                                          │
   └────── POST /action ◀── MoveSender ◀── intent ◀── PointerStateMachine ◀── raw touches
```

- **The snapshot is the only truth about the game** — the server's online, the on-device engine's at an offline table (§6.7); both have the same shape. The client never mutates game state locally. It may *present* a pending move (a staged card under Confirm, a card primed to flip) as view state layered over the last snapshot, exactly as the web does (C2 §3, §5, §6), and that layer is discarded when a newer snapshot arrives.
- **Views are functions of state.** No view reads the network. No view owns game logic. A view asks a store to perform an intent.
- **Logic that decides something is pure and lives in `GolfCore`.** Which moves are legal from this card, what animation a snapshot change implies, whether a touch is a tap or a drag, how a date is worded — each is a function from values to values with tests.

### 5.3 State ownership

| State | Owner | Lifetime |
|---|---|---|
| Session (name, avatar, account, csrf, room id, patch) | `SessionStore` (`@Observable`, `@MainActor`) | App |
| Catalogs (rules, avatars, emote versions, match options) | `CatalogStore` | App; refreshed on foreground |
| Preferences | `PreferencesStore` | App; persisted |
| Presence, invitations, the queues, challenges, limited-time windows, unread notifications | `PresenceStore`, fed by `PresenceService` | App while foregrounded |
| Flags earned and claimed, what they unlock, Your Deck | `FlagsStore`, `DeckStore` (cached on the device as the web caches `golf-flags` and `golf-deck`, E §1.1) | App; persisted |
| Whether the site can be reached | `Reachability` (the web's `offlineNow`: the system's word, or the last request's failure — J §2) | App |
| Navigation path, sheet, toasts, banners | `Router`, `SheetPresenter`, `ToastCenter` | App |
| One table: snapshot, selection, staged move, shown opponent, connection state | `TableStore` | While at that table |
| One home tab's data, and how long it counts as fresh (15 s Play, 4 s Watch, 30 s Aces — I §3) | That tab's store | App; kept between visits as the web keeps its pages |
| One page's data (history list, a profile, a tournament) | That page's store | While the page is shown |

Stores are `@Observable final class`es isolated to `@MainActor`. Services (`APIClient`, `TableConnection`, `PresenceService`) are `actor`s or `Sendable` structs behind protocols. Models are `Sendable` value types. There are **no singletons and no global mutable state**; the composition root builds the graph once and passes dependencies by initializer, with `@Environment` used only for app-wide values a deep view needs (theme, unit, preferences, the toast center).

### 5.4 Why not a transliteration

The web keeps a global `state`, patches DOM by key, and reads geometry back out of the DOM (`getBoundingClientRect`, computed styles) to animate. Each of those has a deliberate replacement here:

| Web mechanism | iOS replacement |
|---|---|
| Global `state`, `session`, `prefs` | Injected stores |
| HTML strings + `patch()` by signature | SwiftUI views keyed by stable identity |
| `data-*` attributes + one `navigate()` click handler | Typed intents (`enum`) handled by stores |
| Reading poses from the DOM | `TableLayout`: a pure function from container size to every frame; the animator asks it, never the view tree |
| CSS custom properties written per frame | Per-card `@Observable` motion values read by `visualEffect` |
| CSS classes as state (`is-face`, `incoming`, `selected`) | Enum-typed view state |
| `setTimeout` chains | Structured `Task`s tied to the store's lifetime, cancelled on teardown |

---

## 6. Modules

### 6.1 `GolfCore`

Pure Swift. Imports Foundation (and CoreGraphics types such as `CGPoint`/`CGRect`). Everything is `Sendable`, has no side effects and is covered by unit tests.

**Models** (`Models/`), shaped by Appendix A §4:

- `TableSnapshot` and nested `GameState`, `Card`, `Slot`, `LegalMoves` (with `pick`, the cards an ability may be used on), `RuleEffect`, `EmoteEvent`, `VoidOffer`, `GameResult`, `TimelinePoint`, `TournamentRef`, and the parts added since 1.4.0: the move clock (A §15), `ability` and the locked, peeked and burned marks (C2 §15), `tutorial*` (A §18), `draft` and `rule_draft` (A §16), the puzzle and race blocks (A §17) …
- `CardRef` — a real enum, not a pair:
  ```swift
  public enum CardRef: Hashable, Sendable, Codable {
      case hand(player: Int, index: Int)   // JSON [2, 4]
      case draw                            // JSON ["draw", null]
      case discard                         // JSON ["discard", null]
  }
  ```
- `RuleKey`, `Phase`, `RoomStatus`, `EmoteID`, `AvatarID`, `SeriesMode`, `GameType`, `StartPolicy` as enums **with an `unknown(String)` case** (see tolerant decoding below).
- Lobby, queue (with its `mode`), invitation, presence, tournament, history, stats, leaderboard, records, patch-note and account models; and for what is new: friends and challenges (A §19), flags, claims and Your Deck (A §20), splits and the recap (A §21), profiles (A §22), notifications (A §23), the daily puzzle, rule puzzles and the race (A §17).

Decoding rules:

- **Explicit `CodingKeys` on every type. Do not use `.convertFromSnakeCase`.** It rewrites the keys of `[String: T]` dictionaries too, which would corrupt the rules map (`royal_pairs`, `angel_numbers`, …).
- **Tolerant decoding.** The server ships ahead of the App Store. Unknown JSON keys are ignored. Unknown enum raw values decode to `.unknown(raw)` and the UI degrades in a defined way (an unknown rule shows its server-provided name with a generic icon; an unknown emote is dropped; an unknown phase leaves the table read-only showing the server's `message`). Optional-by-default for fields the server adds later; required only for fields the table cannot draw without.
- Every model has a decoding test against a captured fixture (§15.2).

**Logic** (`Logic/`), each a pure function or small value type:

| Type | Ports | Notes |
|---|---|---|
| `MoveDeriver` | `movesFrom`, `canFlip`, `flipMove`, `actionAllowed` (`board.js:3731-3792, 2103`) | `moves(from: CardRef, in: TableSnapshot) -> [Move]`. Also the source for VoiceOver custom actions and controller targets. Abilities (lock, peek, burn) are one-tap picks from `legal.pick`, never staged; Socialism's swap is a staged swap (C2 §15). |
| `TableDiff` | `syncCards`, `dealIn` (`board.js:1312-1462`) | `plan(from: old, to: new, shown: Seat) -> [TableAnimation]`. Output is data: `.flip(slot, faceUp, delay)`, `.fly(card, from, to, faceFrom, faceTo, delay)`, `.pop(slot, strength)`, `.burn(slot)`, `.dealIn(...)`. The branches, including the burn and the Tutorial's first discard, are C1 §4. |
| `SpringIntegrator` | `CardMotion.step`, `MOTION_SPEC` (`motion.js:16-102`) | Exact port: semi-implicit Euler, mass 1, sub-steps of 4 ms, frame delta clamped to 50 ms, per-property stiffness/damping/epsilon, settle rule `|x−target| ≤ ε and |v| ≤ 8ε`. |
| `FlightPath` | `flyCard` (`motion.js:254-321`) | Duration `min(560, 300 + 0.55·distance)` ms; three transform keyframes at 0 / 0.45 / 1; see §7.4 for easing semantics. A picture design's shadow is turned through the flight so it stays down-right (`--fly`, C1 §2.9). |
| `UnitBezier` | CSS `cubic-bezier()` | Solve x→t by Newton + bisection, as browsers do. Used for every CSS easing. |
| `PointerStateMachine` | `onBoardPointerDown/Move/Up/Cancel`, `secondTap`, `tapSlot`, swipe tracking (`board.js:4193-4471`, `:4478`, `:4543`) | Input: `(phase, point, timestamp, hit)`. Output: effects (`select`, `beginDrag`, `primeFlip`, `commit(move)`, `pick(ref)`, `springBack`, `slide(progress)`…). No UIKit types. The Tutorial's coach is consulted first and may refuse a move (C2 §17.1). |
| `TableLayout` | The table CSS (C1 §1) | `frames(for: CGSize, safeArea:, players:, mode:) -> TableFrames`. The single source of geometry for views, hit-testing and animation. |
| `Unit` | `--u` (`style.css:141, 201, 6282`) | `page = min(1, W/402)`, `table = min(W/402, H/880, 1.5)`, `wideTable = min(W/620, H/860, 1.6)` when `W ≥ 760`; `rem = 10·u`. `W`, `H` are the full screen including safe areas (the web uses `viewport-fit=cover`). Worked examples per device: B §1.3. |
| `EffectParser` | `EFFECT_RULE`, `effectParts`, `effectStickers` (`board.js:83-98, 1542-1568`) | The server describes each active rule effect as text (`active_rule_effects`, `scoring.py:447`); the web matches that text against a regex table to pick the rule, sticker variant and points. Port the table verbatim, with a fixture for every effect string the server can emit, the nine rules added in 1.7.0 among them (C1 §6). |
| `IdleDrift` | `idleStyle` (`ui.js:33-51`) | The same FNV-1a → mulberry32 generator, so a sticker's drift parameters match the web's for the same seed. |
| `RoughEdge` | `GRAIN`, `roughPath` (`ui.js:75-181`); its Python twin `tools/design/roughen.py` | The deterministic noise that cuts every sticker's paper edge into its outline (§8.3; B §4.4). `roughen(path, perPx) -> path`; fixtures are the JavaScript's own output for every icon at the sizes in use. |
| `Formatters` | `dateLabel`, `timeParts`, `signed`, `oddsText`, score digits, records as `12W-7L-1D` (wins, losses, draws since 1.5.1), clock and countdown texts | One function per web helper, same rounding. |
| `Copy` | Prompt, tag, result and toast wording (`promptText`, `promptFor`, `resultTitle`, …) | Functions from state to `LocalizedStringResource` keys; the words live in the String Catalog (§8.9). |
| `Preferences` | `prefs`, migrations, `storePrefs`, `accountPrefs`, `adoptPrefs` (`ui.js:341-473`) | Codable struct with the web's keys; preserves unknown keys (§10). |
| `SpatialNavigator` | Controller cursor movement (`gamepad.js`) | Pure scoring function over candidate frames. |
| `BracketLayout`, `ChartScale`, `ArcTextLayout` | `tournament.js`, `evalChart`/`evalScale`, `layoutCycleName` (`board.js:305`), `arcText` (`ui.js:323`) | Geometry as data. `arcText` arches every page and section title (B §5.2). |
| `HomePager` | The home screen's paging rules (`tabs.js`; I §2) | Pure: drag distance and velocity in, the tab showing and its offsets out. The tab changes at the half-way point of a drag, with a haptic, and can change back; a tap on the bar fades instead of sliding, however far the tab is. |
| `MoveClock`, `Countdowns` | The move clock's last 15 s, a race's clock, limited-time windows (C1 §5.9, F §14, G §9) | Functions from the server's stamps and an injected clock to the text shown. The client only draws the move clock: at 0 the server moves for the player (C2 §16). |

### 6.2 `GolfAPI`

- `APIClient` protocol, with `LiveAPIClient` (URLSession, async/await) and `FakeAPIClient` (scripted responses) — features depend on the protocol.
- Endpoints are typed values: `Endpoint<Response: Decodable & Sendable>` with method, path, query, body. One static factory per route in Appendix A §2, grouped by area (`.session()`, `.lobby.join(id:body:)`, `.queue.respond(...)`). No stringly-typed paths outside this file.
- `APIError`: `.http(status: Int, detail: String)`, `.transport(URLError)`, `.decoding(DecodingError, body: Data)`, `.upgradeRequired`. `detail` is the server's own message, shown to the player verbatim, as the web does (D1 §4 `api()`).
- `SessionStore` owns the `URLSession` configuration and its `HTTPCookieStorage` (§9.1).
- `TableConnection` — an `actor` around `URLSessionWebSocketTask` implementing the protocol in D2 §4 exactly (heartbeat cadence, `hidden`/`visible`, reconnect schedule, close-code handling). It exposes `AsyncStream<TableSnapshot>` and an observable `ConnectionState`. Decoding happens on the actor, off the main thread.
- `PresenceService` — the presence poll (every 5000 ms; every 1500 ms while queued, holding an offer, in a tournament, or while a challenge of yours waits — D1 §5, E §6.4) as a cancellable task that runs only while the scene is active. It carries `visible`, the display name and avatar, which is also how a guest's name and avatar reach a re-created server session.
- `TableChannel` — the protocol `TableStore` talks to. `TableConnection` is its online form; an offline table's form calls `GolfEngine` and has no socket, Golfbot's moves being pushed by the engine (J §3–4). `Reachability` decides which the home screen offers (J §2, §6).
- `PushRegistrar`, `AuthProvider` protocols, implemented in the app target (they need UIKit / SDKs).

### 6.3 `GolfDesign`

The sticker design system (Appendix B), usable in previews with no network:

`Theme` (token struct + the five instances) · `Unit` environment · `Typography` · `Sticker` (shape with fill, outline, hard shadow, rough edge, tilt, idle drift) · `StickerIcon` · `StickerText` · `ArchedTitle` · `StickerButton` and the other controls in B §5 (the labeled box, the selector strip, a player's row, badges, dots and corner pills among them: B §5.21–5.24) · `PageScaffold` (Back sticker + arched title, B §5.2) · `SheetHost` · `ToastHost` · `BannerHost` · `Backdrop` (Pool's moving caustics lie over the whole screen, B §6.8) · asset and font registration.

### 6.4 `GolfTable`

The table as a self-contained feature (§7): `TableStore`, `TableView`, `CardView`, `CardMotionEngine`, `TableAnimator`, `TableInputRecognizer`, `ScoreTag` (with the move clock), `RuleStickerBar`, `EmoteBar`/bubbles, `ResultsView`, `TimelineChart`, `RulesSheet`, `TableMenuSheet`, `VoidOfferView`, guess/arrange modals, and the layers that stand over a table: the Tutorial's coach (G §4–6), Rule Draft's overlay (G §13), the puzzle prompt and results (F §6–7, §10–11), Puzzle Rush's bar, clock and standings (F §14), the friends panel beside a wide table (C1 §16.1).

It can be driven entirely from fixtures: `TableView(store: .preview(fixture: "bonus-swap"))` must render without a server. That is how most of it will be developed and tested.

### 6.5 `GolfFeatures`

One folder per feature in §4, each with its store, views and intents, plus `Router`. Features talk to each other only through the router and shared stores.

### 6.6 App target

`@main` app, `AppDelegate` for APNs token delivery, `CompositionRoot` (builds live dependencies), Google/Apple auth providers, universal-link handling, `Info.plist`, entitlements, asset catalog, `PrivacyInfo.xcprivacy`. Aim for under ~500 lines.

### 6.7 `GolfEngine` — the offline game (D13–D14, J)

The web plays Solo, Puzzles and Pass & Play with no connection by running this repo's own Python in the browser: Pyodide 3.14 imports `offline_table.py` (30 modules, ~15,000 lines — the full import closure of the engine, computed by `offline_bundle.py`), and the page talks to it with `{id, call, args}` in, `{id, result}` out, where a result is a table snapshot exactly as the server's would be. Golfbot's moves are made on-device too, on the server's own pauses and reaction timing. Saved games come back on the next visit; puzzles do not (they are one move long). J owns every observable behaviour; this section owns the iOS shape.

**The bridge.** A Python 3.14 XCFramework (PEP 730 — the officially supported iOS platform; CPython's own iOS build applies the App Store review patch automatically, docs.python.org/3.14/using/ios.html §7.3) embedded with *Embed & Sign*, its standard library installed into the bundle by a build step, as the official "Adding Python to an iOS project" guide describes. On top of it, a thin C-API shim (no PythonKit: the surface is tiny and a shim keeps the dependency list empty, per decision 11) exposing the engine's thirteen entry points — `start`, `pass_play`, `puzzle`, `state`, `act`, `preview`, `emote`, `leave`, `saved`, `resume`, `bot_wait`, `bot_move`, `bot_react` — each taking JSON and returning a JSON string, as `offline_table.py` defines them. Swift wraps them in an `OfflineTable` actor pinned to a dedicated thread (CPython lives off the main thread; the GIL belongs to the interpreter), returning typed results through the same `TableSnapshot` decoding the server's snapshots use.

**The bundle.** A CI step runs `offline_bundle.py`'s `python_bundle()` and writes `engine-bundle.json` (the import closure plus `RULES.md`, versioned by a sha256 of the files) into the app's resources. The engine refuses a save of another schema or patch (`SCHEMA`, the patch stamp) rather than mixing rules; the app does the same with the bundle version. Lazy init: the interpreter starts on first offline play, not at launch.

**Parity.** The engine is plain Python — no Pyodide quirks to chase — so `tests/test_offline_table.py`'s load pattern runs it under desktop CPython 3.14 in web CI, and the same transcripts feed the iOS tests: start a Solo game, play a scripted game to completion through the embedded interpreter, save, relaunch, resume, and assert byte-identical snapshots (§15.2). The web worker's outputs are the third witness when they can be recorded.

**Failure policy.** The engine is the server's own code, exercised in CI on every push; a Python error inside the shim becomes the web's table-error words, never a crash. With no connection and no engine, the app says what the web says (J); there is no fallback, because offline means offline.

**Boundaries.** Online tables never touch `GolfEngine`; the server stays authoritative for everything online (decision 1). Puzzles' rules are F's; the offline table's need of them is cited, not duplicated.

---

## 7. The table

This is the product. It is also the highest technical risk, so it is built first (M2–M3).

### 7.1 Layout

The table never scrolls; it scales to fit (`README.md:41`). On the web the whole interface is sized in `rem`, where `1rem = 10 × --u` and, at a table, `--u = min(100vw/402, 100dvh/880, 1.5px)` (`style.css:201`). The Figma frame is 402 × 874. That one scale factor is the entire fitting mechanism: there is no other resizing and no scroll container (C1 §0.1).

- `TableLayout` computes `u` from the **full screen size, safe areas included**, and returns a frame, rotation and z-index for every element: twelve hand slots, both piles, the held card, tags, avatars, bars, buttons, and on a wide table the friends panel beside it (C1 §16.1). Safe-area insets enter only where the CSS uses them — as padding on the top and bottom tags and on the results panel (B §1.4) — never as a shrunken container.
- The CSS lays the table out with flexbox, and some heights follow from type (a tag's height is its line-height and padding; a long name wraps to a second line and the tag grows — C1 §1.4). `TableLayout` reproduces that arithmetic from the CSS line-heights and takes measured text widths as inputs where wrapping matters. It is validated against the web's real geometry (§15.3); C1 §1.12 gives the measured heights of the rules bar, the score tag and the three rows.
- Views place themselves from `TableFrames`. They do not use stacks and spacers to "arrive at" the layout; the CSS numbers are the spec, and one function owns them.
- Hit-testing, drop-target detection and animation poses use the same `TableFrames`. This removes the web's need to read geometry back from the DOM and makes every pose testable.
- Two layouts exist (C1 §1): the phone layout, and the wide layout (`board` 62 rem wide, a column of action buttons at the table's left, `u = min(W/620, H/860, 1.6)`) selected by the rule in §11.6.
- CSS pixels equal points, so no density conversion is needed: `points = rem × 10 × u`. A few quantities are raw pixels that do **not** scale with `u` — the flyer arc and duration formula, drag thresholds, slide blur, some callout clamps (C1 §0.1) — keep them unscaled.
- Only the viewer's hand and one opponent's hand have slots, whatever the table size; other opponents are reached by cycling (C1 §3.5, C2 §8).

### 7.2 Cards

`CardView` is cheap and dumb: a face, a back (per theme), a separate flat shadow layer and a sheen layer (C1 §2). Since 1.6.0 the face is a stack of layers in the card's own two colors (`--card-1`, `--card-2`; B §2.7): the face image, an optional custom color or picture, the edges of the rank and suit blended as an overlay, the marks themselves, the border laid back over everything as a rim, and two grain layers (B §2.9; C1 §2.2–2.4). The blend modes are part of the look: flatten the edge layer, then overlay it, with the rim and grain above. A card may wear a **custom design** — a picture or a recoloring earned by a flag and chosen in Your Deck (H §9) — and the rule for whose design shows is exact: the owner's in a hand, the viewer's own on the piles (C1 §2.9). The torn 5 of diamonds is now only such a design; the Ripped 5 rule no longer tears the card (C1 §2.5). Locked, peeked and burned cards carry marks of their own (C1 §2.10). Its transform comes from its `CardMotion`:

```swift
@Observable @MainActor final class CardMotion {
    var dx, dy: CGFloat        // points
    var lean, rx, ry: Double   // degrees
    var scale: Double          // 1 at rest
    var lift: Double           // 0…1, drives the shadow
    var face: Double           // 0 = face up, 180 = face down
    var sheen: Double; var sheenX: Double
}
```

applied in one `visualEffect`/`rotation3DEffect` chain so a moving card re-renders nothing but its own transform. The face/back swap happens at 90° exactly as CSS `backface-visibility` does.

### 7.3 The motion engine

`CardMotionEngine` (`@MainActor`) owns a `CardMotion` per slot and a `CADisplayLink` that runs only while something is moving (the web's `wake`/`stepMotions`, `motion.js:69-169`).

- Per frame: `elapsed = min(0.05, now − last)`; `steps = max(1, round(elapsed / 0.004))`; integrate each active spring `steps` times with `dt = elapsed / steps` using `SpringIntegrator`; write values; drop springs that have settled; call `onRest`.
- API mirrors the web so call sites port one-to-one: `to(_:)` (retarget), `jump(_:)` (set without animating), `kick(_:)` (add velocity), `reset()`.
- The spring table, verbatim from `motion.js:16-25`:

  | Property | Rest | Stiffness | Damping | ε |
  |---|---|---|---|---|
  | x, y (px) | 0 | 520 | 34 | 0.15 |
  | lean (deg) | 0 | 190 | 16 | 0.05 |
  | scale | 1 | 420 | 20 | 0.002 |
  | lift | 0 | 300 | 30 | 0.01 |
  | rx, ry (deg) | 0 | 260 | 24 | 0.05 |
  | face (deg) | 0 or 180 | 340 | 31 | 0.4 |

- Request the display's full refresh rate (`CAFrameRateRange(minimum: 80, maximum: 120, preferred: 120)` and `CADisableMinimumFrameDurationOnPhone = YES`). Because the integrator sub-steps at a fixed 4 ms, the motion is the same at 60 and 120 Hz.
- **Reduce Motion** (the device's setting, or Settings > Reduce motion: the web asks one `reducedMotion.matches` for both, `motion.js:7`): every spring snaps to its target and kicks are ignored (`motion.js:64, 81-84`); flights are skipped and the card simply appears at its destination (`motion.js:265-268`).

Do not substitute `withAnimation(.spring(...))`. The integrator is ~40 lines, is the game's feel, and is verified against traces produced by the real `motion.js` (§15.2).

### 7.4 State-change animation

When a snapshot replaces another, `TableDiff` produces a plan and `TableAnimator` plays it: flips (`flipSlot`), pops (`popSlot`), and **flyers** — a temporary card that travels from one pose to another while the real destination card stays hidden until it lands (`flyCard`). The complete catalog of which change produces which animation is C1 §4. Two additions since 1.4.0 need care: a **burned card** burns away as an independent copy with a noise-shaped front, in a hand and on the discard pile (C1 §4.11), and the **results wait for the table to come to rest** — 750 ms, or the last flip, flight or burn plus 350 ms, whichever is later (C1 §4.12, C2 §13.27).

Easing semantics that are easy to get wrong:

- **Web Animations (`element.animate`)**, used for flyers: the `easing` in the timing options applies to the *whole* animation's progress; keyframes are then interpolated *linearly* between offsets. So a flyer's position is `lerp(keyframes, at: bezier(0.3, 0.7, 0.25, 1)(t))`, and its spin uses `bezier(0.45, 0, 0.3, 1)` over the same duration.
- **CSS `@keyframes`**, used elsewhere: `animation-timing-function` applies to *each keyframe interval* separately.
- **CSS `transition`** with `--spring: cubic-bezier(0.34, 1.56, 0.64, 1)` overshoots; `UnitBezier` must allow control-point *y* outside 0…1.

Flyers are driven by the same display link with explicit time and `UnitBezier`, not by `KeyframeAnimator`, so they can be cancelled mid-flight and land correctly (`cancelFlights`).

The animator must preserve these invariants from the web (C1 §4, §12): the table always ends showing the true state even if every animation is cancelled; a redraw that changes nothing must not restart an animation; a card already turning continues from its current angle rather than starting over.

### 7.5 Input

`TableInputRecognizer` is a `UIGestureRecognizerRepresentable` wrapping a custom `UIGestureRecognizer` that forwards raw `touchesBegan/Moved/Ended/Cancelled` (location in the board's coordinate space, `UITouch.timestamp`) to `PointerStateMachine`. The state machine consults `TableLayout` for hit-testing and `MoveDeriver` for legality and emits effects that `TableStore` applies.

Constants, verbatim (`board.js:103-106`): drag starts after **7 px** of travel; a second press within **400 ms** of the previous tap's lift is a double tap; a quick tap may slide up to **30 px** if it ends within **280 ms**. The full state diagram, drag physics (how velocity becomes lean and tilt), hot-target geometry, priming of a flip on the second press, the queued flip, and the automatic re-send after a 409 are in C2 §2–3. Port them exactly; they were tuned by hand.

Three things added since 1.4.0 enter here and nowhere else. **Abilities** (lock, peek, burn) are sent on one tap and skip Confirm even when it is on; the player who holds one is `decision_player`, who may not be the player whose turn it is; a peeked card looks face up to its peeker and is still face down to the game (C2 §15). **The move clock** disables nothing: at 0 the server moves, and a staged move is thrown away, not played (C2 §16). **The Tutorial's coach** sees every move first and may refuse it with a shake (C2 §17.1, G §5).

Every card can be dragged, including ones with no legal move (it springs back). Legal destinations light up with their names while a card is held or selected (C2 §1, §4).

### 7.6 Sending moves and reconciling

`TableStore.send(_:)` posts `/api/lobbies/{id}/action` with the snapshot's `version`. The response and the WebSocket both deliver snapshots; `accept(_:)` applies the web's rule for ignoring stale ones (D2 §4, C2 §5). While a move is in flight the store applies the same input locking as the web. Errors surface as the server's `detail` in a toast; the 409 retry behavior for flips is in C2 §3. `next_round` and `rematch` are accepted whatever version they were sent for (C2 §5.4). At an offline table the same intents go to `GolfEngine` through `TableChannel` (§6.2, §6.7).

**Confirm moves** (`prefs.confirm`, default on): a staged move shows Undo and Confirm at once and asks `POST …/preview` for the score it would produce; the staged layer is view state over the snapshot (C2 §6).

### 7.7 Accessibility on the table

The web names each card and marks the app as a polite live region (E §9). The port does more, because drag is unusable with VoiceOver:

- Each slot is one accessibility element labelled as the web names it (`cardName`, `board.js:541`), with its state ("face down", "selected").
- **Custom actions come from `MoveDeriver`.** A VoiceOver user focused on the drawn card hears the same choices a sighted user sees light up — "Swap with discard", "Discard" — as `accessibilityAction(named:)` entries. No separate logic.
- Opponents' moves and prompts are announced using the server's `last_move` and `message` strings.
- Score tags read as "You, 14 points, your turn".

---

## 8. Design system implementation

Appendix B is the spec. This section is how to build it well.

### 8.1 Units

Inject `Unit` through the environment at two scopes: pages (`u = min(1, W/402)` — menus never scale up, they only shrink below 402 pt, and their content sits in a centered column of at most 48 rem, or 76 rem on scrolling pages; B §1.1–1.3) and the table (`u = min(W/402, H/880, 1.5)`, or the wide-table formula). All metrics are written in the web's own numbers — `.rem(1.6)` — so the code can be checked against the CSS by eye. **No raw point literals for sizes or spacing anywhere outside `Unit`.**

### 8.2 Themes

`Theme` is a struct with one property per CSS custom property, named after it (`fw`, `fw2`, `paper`, `p1`, `p1b`, `p1t`, … `s0…s7`). The five themes are static instances whose values are copied from B §2. `color-mix()` expressions are resolved to concrete colors at theme construction by a `Color.mix(_:_:in:)` helper that interpolates in sRGB as the CSS does. Views read `@Environment(\.theme)`; **no color literal appears outside `Theme`.**

CSS scoping (`.c-fw`, seat classes that re-point `--c`, `--c2`, `--ct`) becomes a small `Palette` value passed down the environment, with modifiers like `.palette(.seat(2))`.

The theme is a preference (`theme`). Since 1.5.0 every theme but Original is **locked until its flag is earned** (`THEMES`, `FLAG_LOCKED`, `flagUnlocked`: `ui.js:375-408`; B §8.1, H §7.3), Focus included: it is no longer a debug server's theme. A locked row in the theme sheet is gray, unnamed and says which flag earns it (B §5.20). A saved theme whose flag is not earned draws as Original while Settings still names it (D1 §18.19). A debug server counts every flag as earned (A §25).

### 8.3 Stickers

The sticker is the app's one visual idea: fill, contrasting outline, hard offset shadow that always falls down-right on screen (counter-rotated on tilted stickers — `shadowVars`, `ui.js:290-296`), a rough, paper-cut edge, a static tilt, and a slow idle drift unique to each sticker.

- **`StickerIcon`** draws from path data. A build script (`tools/ios/gen_icons.py`) converts `web/icons.js` (bounds `b`, path `d`, and layered `l` with cut-outs) into a bundled binary/JSON resource; `IconPath` parses SVG path data into `Path` once and caches it. The path is roughened for its size first (`RoughEdge`; below), unless the web draws that icon flat (`glyph()`). Draw order: shadow, outline (round joins; width 4 design px at size ≥ 40, else 3 — `ui.js:235`), fill, cut layers; the box and margins follow B §4.2's formula. This matches the web regardless of SF Symbols version drift: `icons.js` holds 158 symbols at `4b87c8f` (B §9.4). (The icons were exported from SF Symbols by `tools/design/export_symbols.swift`; drawing them in an Apple-platform app is the intended use.)
- **`StickerText`** gets glyph outlines from Core Text (`CTFontCreatePathForGlyph` via `CTLine` runs) and paints them the same way, per character when the web splits text so each letter drifts on its own (`stickerText`, `ui.js:306-316`). Cache laid-out paths by (string, font, size). Page and section titles are the same letters set on an arch (`arcText`, `ui.js:323-338`; B §5.2).
- **The rough edge.** Through 1.4.0 this was a live SVG displacement filter. It is gone (removed in 1.5.0, `7d97e0a`): the wobble is now cut into the shapes themselves, once, and is finer — the outline wanders by up to 0.5 px with a wave about 1.3 px long (`GRAIN`, `ui.js:75`; B §4.4). Fill, outline and shadow all follow the one ragged path; there is no grain inside flat areas; the pattern is fixed to the shape and two identical stickers are identical. So **no shader**: `RoughEdge` (§6.1) ports `roughPath` exactly and is applied to the path before it is drawn. The two halves differ in one way that matters. An **icon** is roughened for its size in design px (`perPx = 100 / size`), so its grain grows with the unit: at the table's 1.5× it is 1.5 times coarser on screen. **Text** takes the cut made for its size *on screen*: the web ships twelve fonts cut in advance (Seurat and Rounded at 14, 20, 28, 40, 56 and 80 px) and picks the nearest by ratio, the changes coming at 16.7, 23.7, 33.5, 47.3 and 66.9 px (`roughCut`, `ui.js:187-198`). Reproduce that choice: roughen each glyph's outline as `tools/design/roughen.py` does for the nearest of the six sizes (it writes one smooth closed curve through the displaced points, not a polygon), and cache by (glyph, face, cut). The twelve font files are the reference to compare against, and may be bundled instead if a glyph cannot be matched; they are modified copies of both faces, so O1 covers them too. Which text is rough is a fixed list (`ROUGH_TEXT`, `ui.js:186`), and B §4.4 lists where the edge or the shadow is left out.
- **Outline and shadow.** The outline is a centered stroke painted under the fill (`paint-order: stroke fill`): text uses `-webkit-text-stroke: var(--sw, 0.6rem)`, so half of it, 0.3 rem, shows outside the glyph (`style.css:839`; B §4.3 lists every context's width), and an icon's is 4 design px at size ≥ 40, else 3 (`ui.js:235`). The shadow is hard (zero blur), 0.3 rem right and down, in the silhouette of fill plus outline, black at the theme's strength: 25% on Original and Pool, 45% on Poker and Night Golf, 60% on Focus (`--shadow`, `--shadow-alpha`; B §4.5). The web makes an icon's with a `drop-shadow` filter and a letter's with a black copy of the letter behind it (B §4.3); they look the same, so draw one silhouette for both. Letters overlap their neighbours: a later letter's outline and shadow paint over the one before.
- **Idle drift.** Parameters come from `IdleDrift` (same seeded generator, same ranges: x 0.07–0.17 rem, y 0.10–0.23 rem, rotation 1.4–3.6°, period 3–5.8 s, phase from a shared epoch). The motion is a translate-and-rotate between −(x, y, r) and +(x, y, r), `ease-in-out`, alternating forever (`style.css:866-881`); CSS `ease-in-out` is `cubic-bezier(0.42, 0, 0.58, 1)`, so use that curve, not SwiftUI's `.easeInOut` preset. It is independent of the sticker's static tilt. The animation must run in the render server — a `CustomAnimation` or keyframe animation with a time offset — **not** a per-frame `TimelineView` per sticker; a screen can show a hundred stickers. Redrawing a sticker must continue its drift, not restart it. `--idle-scale` turns the whole motion down (arched titles drift at half; B §4.7). Drift stops under Reduce Motion (B §7.5) and in Low Power Mode (B §7.6; §2.3).

Build `Sticker` first, with a preview gallery showing every variant in every theme next to a web screenshot. Everything else is made of it.

### 8.4 Typography

Two families (`style.css:185-189`): Seurat for words, SF Pro Rounded for sticker numerals (scores, "pts", card ranks) and, since 1.5.0, for the arched page and section titles (B §3.2). Use `Font.system(size:weight:design: .rounded)` for the latter (weights bold 700 and heavy 800) — it is the system font on iOS and needs no bundling. Seurat is bundled subject to O1; only one weight of it exists, whatever weight a rule asks for (B §3.1). Reproduce the ellipsis substitution (U+2026 drawn in SF Pro Rounded, `style.css:15-28`) in `StickerText` and in truncation.

Sizes are in rem and follow the unit, as on the web. See §12 for how this coexists with Dynamic Type.

### 8.5 Pages and navigation

The web has one `<main>` whose content is replaced. The first page appears instantly; a later page replaces the old one at once and rises into place (`page-in`: 0.35 s on `--spring`, from 1.2 rem lower, 98.5% and transparent; `style.css:916`; B §7.3). Every page but the home screen has a Back sticker in a top bar and an **arched sticker title** under it (B §5.2); the home screen has the Settings gear, the logo and the queue pill's slot there instead.

- **The home screen is five tabs on one page** (I): Flags, You, Play, Watch, Aces, in that order, with Play in the middle and the default. They are a pager, not routes pushed on a stack: a swipe slides between neighbours and changes tab at the half-way point of the drag, a tap on the bar fades, pages are kept and prefetched, and nothing redraws while anything moves (I §2–3). Build it as its own container driven by `HomePager` (§6.1); do not use `TabView`, whose paging and bar are the system's. Start a Game is a button above the bar that opens the ways to play over a scrim (I §5.3–5.4).
- `Router` holds a typed stack over that: `enum Route { case home(HomeTab), welcome, setup(SetupMode), friends, lobby(id), table(id), tournament(id), history(list), profile(id), patchNotes, notifications, howToPlay, passPlay, … }` — one case per web route and side page (D2 §12.1; `SIDE_PAGES`, `app.js:27`). The 1.4.0 pages Leaderboard, Advanced stats, Account and Spectate are gone: their old addresses open the Aces, You and Watch tabs, and the port needs no such pages.
- A custom container renders the top route with the web's transition. Do not use `NavigationStack`'s bar; the page head is the web's.
- Back does what the web's Back sticker does on each page (D2 §12). Add the interactive left-edge swipe as a platform nicety, mapped to the same action, disabled at a table and on the home screen, where a sideways drag belongs to the pager.
- Each route can be built from a universal link (§11.3) and restored after relaunch. The web does not remember the last tab across launches (I §13); neither does the app unless the owner asks (O17).

### 8.6 Overlays

`index.html` layers, bottom to top: backdrop, app, queue banner, invite banner, the flag and record banner, sheet shade, toast, the social dialog, and on the Pool theme the caustics over all of it but the dialog (`index.html:46-58`; B §1.8 gives every `z-index`). Mirror that as a root `ZStack` with `BannerHost`, `SheetHost`, `ToastHost` and `DialogHost` driven by presenters in the environment. The queue pill's placement, peeking and growing, and its colors for Ranked, Quick Play and the limited-time modes (D1 §5, B §5.18), the sheet's open/close and its floating Close (B §5.15), and the toast's timing and swipe-away (D1 §4) are specified to the millisecond in the appendices; system `.sheet`, `.alert` and `.confirmationDialog` are not used. A pop-up holds the page behind it still, and content that arrives in an open sheet waits for it and glides in (B §5.15, D1 §4.5). On the web a toast raised while the Invite dialog is open is drawn under it; draw it above (D1 §18.14, pending the owner).

**Presses.** A web control only activates when the press began and ended on the same control and travelled no more than 12 px (`ui.js:492-554`; E §4.2), so a finger sliding across buttons never fires them. One refinement since 1.7.0 must be kept: when the control was redrawn under the finger, the tap still counts if the new control does the same thing, and is dropped if it does not — a tap on `Rematch` counts though it became `Accept rematch` in that instant. Build that rule once, in the button style every sticker control shares, along with the `tap` haptic.

### 8.7 Backdrops

Fairway on rough; Night Golf; Poker felt; Focus black; Pool's tiled water (B §6). Import the SVGs as vector PDFs or draw them as `Shape`s so they stay sharp at iPad sizes. The backdrop extends under the status bar and home indicator; the Safari workarounds (B §6.7) are not needed. **Pool** adds sunlight over the whole screen, above every control and never taking a touch: two layers of one seamless 480 px tile, at 480 and 640 pt, opacity 0.19 and 0.13, sliding diagonally in opposite directions over 38 s and 52 s (B §6.8). Their sizes are points, not rem. Pre-render the tile once; under Reduce Motion both layers are shown, held still.

### 8.8 Assets

Card faces, rims, grain and backs, card pictures, emote pictures and the icon are PNGs in `web/assets` (87 files) and `web/emotes` (52 files, 19 of them used; B §10 inventory). Copy them into the asset catalog with a script (`tools/ios/sync_assets.py`) rather than by hand, so a web art change is one command; keep names identical. If Figma sources for 3× art exist, prefer them (ask the owner); otherwise use the web's PNGs as-is. The card faces are generated from vector sources by `tools/design` (B §10.4), so they can be re-made at 3×.

### 8.9 Copy

Every user-visible string is ported verbatim, including punctuation, capitalization and the typographic characters the web uses (`…`, `–`, `’`).

- Client-side strings live in a String Catalog (`Localizable.xcstrings`), English only, keyed by meaning (`table.prompt.choose`), with the web source line in the comment field.
- Server-provided text — error `detail`s, the table `message`, `last_move`, rule names and descriptions (`/api/rules`, read from `RULES.md`), patch notes, record titles — is displayed as received. Never re-word or duplicate it client-side.
- A test (§15.3) compares the catalog against strings extracted from the web source.

---

## 9. Networking and realtime

Appendix A is the contract; D2 §4 is the connection protocol as the web client implements it.

### 9.1 Identity

The server identifies a player by an HttpOnly cookie, `golf_session` (a 43-character URL-safe token, one year), and an account by `golf_account` (30 days) (`server.py:60`, `server.py:3126-3127`, `server.py:3177-3178`, `accounts.py:9-10`; A §1.3, A §1.6). A native client can use these unchanged:

- One `URLSession` built from a configuration with its own persistent `HTTPCookieStorage`; cookies persist across launches, which is what preserves the guest identity, Practice streak and seat.
- `GET /api/session` on launch creates or resumes the session and returns the CSRF token, Google nonce, account, saved preferences, current `room_id` and server `patch`. It is the **only** endpoint that creates a session. Server sessions live in memory: after a server restart or 24 idle hours every other endpoint answers `401` `Open the home page to create a session.` (A §1.3). The client handles that 401 centrally: call `/api/session` again (the cookie keeps the same guest identity), then retry once. Since 1.5.3 the web does exactly this, unseen (D2 §4.9).
- A re-created session has forgotten the guest's name and avatar (`Player`, `club`). Keep both on the device, as the web does in `golf-name` and `golf-avatar` (E §1.1), and always send them — several request models default `username` to `Player`, so omitting it silently renames the player (A §13.2).
- **Send no `Origin` header.** The same-origin middleware rejects a mutating request only when an `Origin` is present and differs from `Host` (`server.py:2250-2254`); the WebSocket applies the same test (`server.py:6017-6020`).
- Open the WebSocket with a `URLRequest` from the same session so the cookie rides on the handshake. Whether `URLSessionWebSocketTask` attaches stored cookies, and whether it adds an `Origin` of its own, are both unverified (A §14.2) — settle them in the first contract test. If the cookie is absent, set the `Cookie` header on the request from the cookie storage; if an `Origin` appears, set it to `https://<host>` so it matches `Host`.
- **Tell the server the time zone** once at launch (`POST /api/clock`): without it two flags can never be earned (H §18; A §20). The web sends it only at start, for the player of that moment, so someone who signs in afterwards has none until the next start (H §20.1 item 7): port as is and list it.
- Cookies are credentials. Exclude the cookie file from backups if the owner wants a restored device to start as a new guest (default: leave included, so a restore keeps the player's identity — the web equivalent is a synced browser profile).

### 9.2 Base URL

Everything lives under a base path (`/golf/` in production — `server.py:6155`). `APIEnvironment` holds the base URL; all paths are relative to it; the WebSocket URL is derived from it (`https`→`wss`). Debug builds default to a configurable local server and offer a switcher (§16.3).

### 9.3 Lifecycle

| Event | Action |
|---|---|
| Launch | `GET /api/session`, catalogs in parallel; route to the table in progress if `room_id` is set (as the web resumes), else home — or the welcome, for a device that has never played (G §8); then, in the web's boot order (D2 §12.4): the time zone and Your Deck sent, flags and records checked, the limited-time windows read from the first presence answer, the what's-new sheet and the split recap, and the auto-join-Ranked preference |
| Scene becomes active | Send `visible` on the table socket; reconnect if closed; restart the presence poll with `visible: true`; refresh the session |
| Scene resigns active / backgrounds | Send `hidden`; begin a background task to keep the socket alive as long as the system allows; stop polling |
| Socket open | Send `hidden` or `visible`, then `ping` every 20 000 ms; a spectator also sends `seat:N`. Every message is answered with a fresh snapshot (A §3.2) |
| Socket drops | Toast `Reconnecting to the table…` if it had opened and the table is in front; retry after a fixed 1800 ms, indefinitely — no backoff, and the web ignores close codes (D2 §4, C2 §5.7). Moves are plain HTTP and keep working meanwhile |
| Own snapshot says `connected[viewer] == false` | The server has dropped this socket from its broadcast set after a slow send (A §3.3): reconnect |
| Handshake refused | A refusal before accept surfaces as a failed upgrade (HTTP 403), not close code 4403 (A §3.1). Matching the web means retrying; see *Suspected web issues* — the proposed improvement is to re-fetch the session and `/state`, and leave the table when the server says the seat is gone |
| HTTP 409 on a move | Web rules: silent retry for a raced flip (C2 §3), otherwise toast the `detail` |
| No network | The web's own words since 1.6.0: `You're offline.` when the device says so, `Can't reach Golf. Check your connection.` when a request fails to reach the site (J §2.3). Keep the last snapshot on screen. The home screen redraws itself for offline play when the connection goes and again when it returns (J §2.2, §6) |
| A table that is gone | `404` on `/state`: go home quietly and do not retry. A table nobody is connected to is deleted after 15 minutes, a left puzzle at once (A §13.2) |
| The viewer's turn was played for them | The move clock ran out (A §15): the snapshot's `forced` says so, and the web toasts it (C2 §16) |

### 9.4 Version skew

The web client is always the server's own version (assets are content-hashed, `server.py:6094-6097`). An installed app is not. Defenses, in order:

1. Tolerant decoding (§6.1).
2. Every request carries `X-Golf-Client: ios/<version> (<build>)`.
3. The server may answer `426 Upgrade Required` (§13 S6); the app then shows a blocking "Update Golf" page with an App Store link.
4. The app records the newest server `patch` it was built against; when `/api/session` reports a newer one, it logs it and continues. New rules and emotes arrive as data and render generically until the app updates. Keys are added without notice — 1.5 to 1.7 added them to the session view, presence, snapshots and history (A §13.2) — and limited-time modes must be driven by the server's `race_window` / `draft_window`, never by dates in the app.

### 9.5 Concurrency rules

- Network types are actors or `Sendable`; stores are `@MainActor`. JSON decoding of snapshots happens off the main actor.
- Every long-lived task (socket loop, heartbeat, presence poll, tournament poll, reconnect timer) is owned by exactly one object and cancelled in its teardown. Use `.task(id:)` for view-scoped work. No `Task.detached`, no unowned timers, no `DispatchQueue.main.asyncAfter`.
- Timers that mirror web constants are named constants citing their source (`static let heartbeat: Duration = …  // web: app.js:NNNN`).
- Time is injected (`Clock`), so reconnect and expiry logic is tested without sleeping.

---

## 10. Preferences and persistence

The web keeps one JSON object in `localStorage["golf-prefs"]` (`ui.js:341-372`, `ui.js:447-452`); signed-in players sync all but the eight device-only keys (`alerts` and the seven kinds' switches: `DEVICE_PREFS`, `ui.js:445`) to `/api/account/preferences` (`ui.js:460-473`, limit 6000 characters since 1.7.0 — `accounts.py:12`). E §1 lists every key, default and migration. New since 1.4.0, all synced: `autoAccept`, `reduceMotion`, `tutorial`, `puzzleIntroHidden`, `raceIntroHidden`, `draftIntroHidden`, `deck`, `puzzleAddons`.

- `Preferences` is a Codable struct with **the web's key names and value encodings** (the emote bars are comma-joined strings, for instance), stored as JSON under one `UserDefaults` key.
- **Preserve keys you do not know.** Decode into the struct plus a `[String: JSONValue]` of leftovers and write both back, so an iOS save never deletes a setting a newer web client added. iOS-only settings, if any are ever needed, go under a separate device-local key and are never synced.
- Port the migrations and `adoptPrefs` rules exactly (only known scalar keys are adopted; `autoQueue` counts only with `autoQueueChosen`).
- The web has many more keys than the four of 1.4.0; E §1.1 is the full table. Identity: `golf-name`, `golf-avatar`. Device-local choices: `golf-mute-emotes`. What has been seen: `golf-played-patch` (with `patchSeen`, decides the what's-new sheet — E §1.6), `golf-settings-seen`, `golf-aces-seen`, `golf-deck-seen`, `golf-record-holders`, `golf-welcomed`, `golf-puzzle-help-seen`, `golf-rule-puzzle-help-seen`. Caches: `golf-flags`, `golf-deck` (`prefs.deck` is the one that counts, E §1.8). Pending: `golf-invited-by`. Offline: `golf-offline-table`, the saved game (the web's `golf-offline` and its file cache have no counterpart: the engine is in the bundle). Per launch only: the Tutorial's place (`golf-tutor`, in `sessionStorage`). Each maps to a typed accessor in `PreferencesStore`, `SessionStore` or the store that owns the feature. Nothing reads `UserDefaults` directly outside those types. Guest streaks are not stored on the client. "Has this device ever played" is the web's one test, `NEW_HERE` (E §1.1), asked once at launch before anything is written.
- Sync rules, exactly (E §1.6): changes push to the account debounced 400 ms; at launch and after sign-in the account's saved settings win if any exist, otherwise the device's are pushed up; failures to save are silent.
- No database. Nothing else persists but the saved offline game, which is the engine's own opaque string (J §5); the server owns history.

---

## 11. Platform integration

### 11.1 Sign-in

- **Google.** Use the Google Sign-In SDK with the iOS OAuth client as `clientID` and the server's existing web client as `serverClientID`, so the ID token's audience is the one `verify_google_token` already checks (`accounts.py:15-26`), and pass the session's `google_nonce` as the request nonce. Post `{credential, csrf_token}` to the existing `POST /api/auth/google`. Confirm both SDK behaviors (audience and custom nonce) against the SDK version you adopt before relying on them; if either fails, the fallback is S1 in §13.
- **Apple.** `ASAuthorizationAppleIDProvider` with a hashed nonce; post the identity token to the new endpoint in §13 S2. Offer both buttons wherever the web offers Google, with equal prominence.
- The rest of the account flow — the unique name (3 to 12 characters), the account sheets on the You tab, preference sync, signing in from the leave dialog when leaving Practice as a guest, sign out — is D2 §5. Two things changed since 1.4.0: a new account's display name starts as its unique name, and choosing the unique name can make a friend of whoever's invite link brought the player (H §3). The list of previous names is gone.
- **Delete account** (new): Settings → Account, with a confirmation that states what is removed; calls §13 S3.

### 11.2 Push

The web sends **seven kinds** of notification through web push, each with its own switch under the main one (E §6.3; `notify_turn`, `notify_queue` and the rest, `server.py:2443-2532`; `drops.py:19-31`): your turn; someone joins Ranked; someone joins Quick Play or a limited-time mode; a friend invites you to their table; a friend challenges you; a record won or lost; a new split or limited-time mode. E §6.3 has every title, body, tag and `url` verbatim (the Ranked one is now `Join a ranked match!`). On iOS: request authorization only when the player turns on **Notifications** (never at launch), register for remote notifications, send the device token to §13 S4, and map the eight preferences (`alerts` and one per kind) as the web does. What must carry over, from E §6.8:

- The server decides whether to send, from what the client tells it: `hidden`/`visible` on the table socket and `visible` in the presence poll. Those signals must track the scene being frontmost, or pushes will be wrongly sent or suppressed.
- Collapse: one notification per `tag` in the tray (`apns-collapse-id` = the web's `tag`); expiry 120 s.
- Tapping a turn or invite notification opens that table (`lobby/{id}`); a record's opens Aces; the others open home. **Quirk** to settle with the owner: with the page already open the web leaves it where it is, whatever the `url` (E §11 F18; E §13.3 item 4).
- In the foreground no banner is shown (`willPresent` returns none): a turn gives the `turn` haptic, a queue join gives the web's toast (E §6.7).
- The switches are device-local and never synced. A refusal or failure turns the main switch off and toasts the reason; turning everything off unsubscribes on the server; the registration is renewed silently at every launch when wanted, and dropped at every launch when not (E §6.5). The web's two error strings name the browser: native wording is the owner's (E §13.3 item 7).
- Registration belongs to the session cookie; since 1.5.1 a subscription also remembers its player, so pushes about friends, records and challenges find every device of an account (E §6.2).
- **Notification History** (E §6.6, A §23): the server keeps each player's newest 100 notifications whether or not push is on — all kinds but your turn and the queue ones. The Notifications page has two views, Preferences and History; the unread count shows on the Play tab's chip, and opening History marks everything read (`POST /api/notifications/read`; D1 §8.5–8.6). It works without APNs and ships with the page.

### 11.3 Links

Invite links are `https://<host>/golf/lobby/<id>` and `/golf/tournament/<id>` (D2 §12), and since 1.5.2 a player's own `/golf/invite/<unique name>`, which makes friends of whoever signs up through it (H §3); a profile is `/golf/player/<id>`. Support them as universal links (Associated Domains + the AASA file, §13 S5) and route them through the same code path as the web's deep-link boot (D2 §12.1 lists every path and what an unknown one does). `via: "link"` on join no longer counts for anything (`server.py:252-253`; A §13.1 row 11); it is harmless to send. **Copy link** / share uses the same https URL so it works for web and iOS recipients alike; present the system share sheet where the web uses `navigator.share`, and copy to the pasteboard where it copies.

### 11.4 Game controllers

Port `gamepad.js` (E §5) onto `GameController`: connection notifications, `GCExtendedGamepad` polling at the web's cadence and dead zones, the cursor that moves among everything pressable (`SpatialNavigator`), trigger-drag for cards, the optional confirm step, and button glyphs (use each element's `sfSymbolsName` so the glyph matches the connected pad, as the web distinguishes pad families). To give the cursor its candidates, pressable views register their frames through a preference key (`.controllerFocusable(id:action:)`); this replaces the web's DOM query. Keep the web's specifics: the first input after touch only wakes the cursor, navigation does not wrap, the cursor stays inside the top-most layer (sheet, dialog, page), rumble follows the `haptics` preference, and the screen stays awake while a controller is connected (E §5, §11). E §5.14 maps each Gamepad API concept to its `GameController` counterpart; whether Nintendo pads need the web's A/B relabelling is a device check (E §13.1). `gamepad.js` itself is almost untouched since 1.4.0; what changed is the pages it walks. E §5.15 says what each new page and mode does under a controller, and three things it cannot do on the web: turn the home tabs with a button, stay off the tabs waiting off-screen, and tap the Tutorial's coach away (E §11 F14–F16; port or fix is the owner's, E §13.3 item 5).

### 11.5 Haptics

`Haptics` is a protocol with one method per web kind (`tap`, `grab`, `snap`, `point`, `drop`, `flip`, `turn`, `win`, `lose`, `tie` — `HAPTIC_PATTERNS`, `ui.js:562-573`; `point`, added in 1.6.0, is a point going into the Rule Puzzle level's bar) plus the two flurries: the deal's (one tick per card, 45 ms apart, after 380 ms) and the level bar's (190 ms apart, after 620 ms, only with motion reduced) (E §2.2). The live implementation plays Core Haptics patterns with the web's rhythm (the arrays are on/off milliseconds) and falls back to `UIImpactFeedbackGenerator`; see O8. Every sticker button plays `tap`. The complete event → kind table is E §2.3, with the moments added since 1.4.0: the home pager's half-way point, Start a Game opening, Flag Complete, records, Puzzle Rush, the Tutorial's refusal, a draft pick. Respect the `haptics` preference, which syncs to the account.

### 11.6 iPad

- **Layout rule.** The web's wide table needs only `min-width: 760px` (`style.css:6274`; B §1.1, §1.5): the hovering pointer it also asked for at 1.4.0 is gone. So: wide table whenever the window is at least 760 pt wide, phone table (scaled up to 1.5×) below that, whatever is plugged in. Re-evaluate live as the window resizes, as a media query would: an iPad in Split View or Stage Manager crosses 760 pt as it is dragged. The worked sizes are B §1.3 — an 11-inch iPad upright (820 pt) is wide and width-bound; an iPad mini upright (744 pt) is the phone table. The spectator-bubble layout switches at 700 pt (C1 §13). See O10 for the column that is cut off upright.
- The wide table's column of action buttons at its left (Flip, Swap, Draw, Discard, End turn — C1 §1.11, §8), with the standing move clock on it (C1 §5.9), and the friends panel beside the table when there is room (C1 §16.1, H §2.7).
- Hardware keyboard shortcuts as key-press handlers (C2 §11, D2 §11), and focus rings only after a key press, cleared by the next touch (`ui.js:476-490`).
- Hover effects where the web has them, only under a pointer (`@media (hover: hover)`).
- Trackpad two-finger sideways scroll turning the table (C2 §8.5), and swiping between the home tabs (I §2.8).
- Menus do not grow on iPad: the page unit caps at 1, and content sits in its centered column (§8.1).

---

## 12. Accessibility

Matching the web's look does not excuse an inaccessible app. Requirements:

- **VoiceOver:** every control has a label (the web's `aria-label`s are the starting copy — E §9), a trait and, where it has state, a value. Sheets and dialogs trap focus and return it on close. The table follows §7.7. Decorative stickers are hidden.
- **Reduce Motion:** exactly the web's reduced-motion behavior (B §7.5 is the complete table; `motion.js`): springs snap, flights are skipped, idle drift stops, page transitions cut, the home tabs only fade. The web now has two switches with one effect — the device's setting and **Settings > Reduce motion** (`prefs.reduceMotion`, synced) — and the app has both: reduced motion is on when either is. Four rules on the web cover only one of the two (B §7.5, a **Quirk**), and a few animations ignore the setting (C1 §14 item 10, G §17); treat both switches alike and list the difference (E §13.3 item 6 asks the owner).
- **Dynamic Type:** the interface is a scaled design, so sizes follow `Unit`, not the text-size setting — on the table this is essential, since it must fit the screen. On reading surfaces (rules, patch notes, stats, history, privacy), additionally scale body text with `@ScaledMetric`, capped where the layout would break. Record this in `PARITY.md` as an approved enhancement.
- **Contrast / color:** the **High contrast cards** preference (four-color suits) is ported. Also honor *Differentiate Without Color* by turning it on by default when the system setting is on and the player has not chosen.
- **Touch targets:** where a web control is smaller than 44 pt, keep its drawn size and enlarge its hit area.
- **Audit:** run Accessibility Inspector and a full VoiceOver pass of one complete game and every menu in M10.

---

## 13. Server work package

The server needs little. Each item is small, additive and must not change behavior for the web client. Implement them in Python with tests in `tests/`, in the style of the existing code. Appendix A §13 has the evidence for each.

| # | Change | Why | Sketch |
|---|---|---|---|
| S1 | *(Only if §11.1's SDK path fails)* Accept a second Google audience | The iOS ID token might carry the iOS client ID | `GOLFBOT_GOOGLE_IOS_CLIENT_ID`; `verify_oauth2_token(..., audience=[web, ios])` |
| S2 | `POST /api/auth/apple` | Sign in with Apple | Verify the identity token against Apple's JWKS (issuer `https://appleid.apple.com`, audience = bundle id, nonce = SHA-256 of the session nonce); accounts gain a provider-qualified subject (migrate `google_sub` → `subject` with a `google:`/`apple:` prefix, keeping existing rows valid). Same response as `/api/auth/google`. |
| S3 | `POST /api/account/delete` (CSRF-protected) | Guideline 5.1.1(v) | Delete the account row, sessions, preferences and display names; decide with the owner how saved match results referencing the account are shown afterward (suggest: anonymize to a guest label). |
| S4 | `POST /api/push/apns`; APNs sender | Native push | Body `{device_token, environment: "sandbox" \| "production"}` plus the seven kind flags `POST /api/push/subscribe` takes (`turn`, `queue`, `casual`, `invites`, `challenges`, `records`, `drops`; A §12.1), stored beside the web-push subscriptions with its player, one entry per device, and removed by the existing `/api/push/unsubscribe`, which since 1.7.0 names the device. `send_push` (`server.py:2414-2432`) branches on subscription type: APNs over HTTP/2 with token auth (`.p8` key, key id, team id from env; topic = bundle id), `title`/`body` → `aps.alert`, `tag` → `apns-collapse-id` and `thread-id`, `url` → a custom key, TTL 120 s → `apns-expiration`. Keep every `notify_*` condition untouched; drop tokens APNs reports as invalid, as 404/410 does today (A §13.1 row 8). The notification History needs no change: it is kept whether or not push is on (A §23). |
| S5 | Serve `/.well-known/apple-app-site-association` at the **domain root** | Universal links | JSON listing `/golf/lobby/*`, `/golf/tournament/*`, `/golf/invite/*` and `/golf/player/*` for the app ID. The tunnel currently routes only `/golf` paths (`README.md:91`), so its ingress needs this path too. |
| S6 | Client gate | Version skew | Read `X-Golf-Client`; if below `GOLFBOT_MIN_IOS` return `426` with a `detail`. Unset means no gate. |
| S7 | *(Optional)* `"debug": bool` in the session view | The server announces debug mode only in HTML (`<html data-debug>`) | Lets a Debug build know the debug endpoints are there (A §13.1 row 13; A §25 lists what else a debug server adds). Without it, probe once and treat `404` as "not a debug server". |
| S8 | *(Optional)* `remaining_ms` on the queue offer, the void offer and a challenge | Their `expires_at` is server epoch time compared with the device clock | Emotes already carry `remaining_ms` (`server.py:1459`). Without it, estimate skew from the HTTP `Date` header (A §13.1 row 12). |
| S9 | *(Optional)* The emote artwork versions from an API endpoint | They are only in the page's boot data (`emoteVersions`) | The app bundles the emote pictures, so this matters only for an emote added after a release (A §13.1 row 18). |
| — | Origin / CORS: no change | — | Native requests carry no `Origin` and pass the same-origin check. Listed so nobody "fixes" it. |

Also update `web/privacy.html` to cover the app and what the page currently omits — server-stored account settings, push registrations and the notification history — and to reword `Playing offline`, which speaks of Pyodide and jsDelivr, neither of which the app uses (E §7; J §11). Show it in-app.

Observed while reading, outside this project's scope but worth the owner's attention: the `Dockerfile` copies a fixed module list that leaves out most of what `server.py` imports at start (A §14.9), and `POST /api/puzzle` answers 500 from a Rule Puzzle or Puzzle Rush table, which the web never does but a client could (F §23; A27.2 quirk 4). Each appendix's Open items has more of the kind.

Do not otherwise modify `server.py`, the engine or the web client as part of this project. If the port reveals a server bug, report it; fix it in a separate change.

---

## 14. Engineering standards

These are requirements. Review every change against them.

**Language and safety**
1. Swift 6 language mode, strict concurrency `complete`, warnings as errors in CI.
2. No force unwraps, force casts, `try!` or implicitly unwrapped optionals outside tests and `#Preview`. No `fatalError` on a path reachable from server data.
3. Value types by default. `final class` only for identity (`@Observable` stores, the motion engine). `Sendable` everywhere it crosses an isolation boundary; no `@unchecked Sendable` without a comment proving it.
4. Model the domain so illegal states do not compile: enums with associated values over flag soup; `CardRef` not `[Any]`; `Seat` not `Int` where it clarifies.

**Architecture**
5. Dependency direction is §5.1. Dependencies arrive by initializer. No singletons, no service locators, no `static var shared`.
6. Views contain layout and binding only. A `body` longer than ~60 lines or a view file longer than ~250 lines is a prompt to extract. No networking, timers or game logic in views.
7. Logic that can be a pure function is a pure function in `GolfCore` with tests. If you are writing an `if` about game state inside a view, move it.
8. Protocols at module boundaries where a fake is needed for tests (`APIClient`, `TableConnecting`, `Clock`, `Haptics`); not elsewhere.
9. One source for every number. Geometry in `TableLayout`/`Unit`, colors in `Theme`, timings as named constants, strings in the catalog. A magic number in a view is a defect.

**Traceability**
10. Anything ported from a specific piece of web code carries a short comment citing it: `// web: board.js:103 (DRAG_START)`. This is what makes the port auditable and maintainable when the web changes. Cite; do not paste JavaScript into comments.
11. Name tokens after their web names (`theme.fw3`, `MotionSpec.lean`) so search works across both codebases.

**SwiftUI**
12. `@Observable` + `@State`/`@Environment`/`@Bindable`. No `ObservableObject`, no Combine in new code.
13. Stable identity for every dynamic view (`id:` from model identity, never array index for cards that move).
14. Keep the per-frame path free of layout: animate with `visualEffect`, transforms and opacity. Profile before and after anything that runs per frame.
15. Every component and every screen has `#Preview`s driven by fixtures: each theme, phone and iPad sizes, the interesting states (empty, loading, error, long names, 32 players, offline).

**Errors, logging, privacy**
16. Errors are typed and handled where they can be acted on. Never swallow one silently; a `catch` either recovers, informs the player in the web's words, or logs.
17. `os.Logger` with a subsystem and per-area categories. No `print`. Never log tokens, cookies or names at a level above `.debug`; mark dynamic values `privacy: .private`.
18. No analytics or third-party SDKs beyond Google Sign-In. Ship a privacy manifest declaring `UserDefaults` use. ATS stays on; the only exception is `localhost` in Debug.

**Process**
19. Small commits that build and pass tests. Each milestone ends on a green CI run and an updated `PARITY.md`.
20. Public API in `GolfCore`/`GolfAPI`/`GolfDesign` has doc comments. Formatting by `swift-format` (config checked in); lint by SwiftLint with the rules above encoded where possible (e.g. forbid `Color(red:` and numeric `.padding(` outside `GolfDesign`).
21. When the spec is ambiguous, read the web source. When the web source is ambiguous, run the web app and observe (`python bootstrap.py`, or `python -m uvicorn server:app --port 8000`). When it is a product question, ask the owner. Do not guess and move on.

---

## 15. Testing and parity verification

### 15.1 Layers

| Layer | Tool | Runs on | Covers |
|---|---|---|---|
| Unit | Swift Testing | macOS, `swift test` | All of `GolfCore`: decoding, `MoveDeriver`, `TableDiff`, `SpringIntegrator`, `PointerStateMachine`, `TableLayout`, formatters, preferences migrations, spatial navigation |
| Contract | Swift Testing + a real local server | macOS | `LiveAPIClient` and `TableConnection` against `uvicorn server:app` started by the test fixture with a temporary database: session, cookies on the socket, host/join, a full scripted Practice game, queue offers in both queues, void offer, tournament creation, a Daily Puzzle and a Rule Puzzle, a friend request and a challenge, flags and a claim |
| Store | Swift Testing + fakes | macOS / simulator | `TableStore` and feature stores with `FakeAPIClient` and a test clock: stale snapshots, reconnects, staged-move cancellation, flip queue and 409 retry |
| Snapshot | Image snapshot tests | iOS simulator | Every component and screen per theme and size class, Reduce Motion on so nothing drifts |
| UI | XCUITest | iOS simulator + local server | Smoke flows: launch → Practice → play a whole game by taps and drags → results → next game; host and join between two simulators; sign-in with a stubbed provider; offline: airplane mode → offline home → a Solo game → resume after relaunch |
| Engine | Swift Testing + the bundled engine | iOS simulator | `OfflineTable`: all thirteen entry points; a full scripted Solo game and a Pass & Play game played through the embedded interpreter; save/resume across an app restart; golden transcripts from §15.2 |
| Performance | XCTest metrics, Instruments | Device | §15.4 |

### 15.2 Golden fixtures from the web

The parity guarantee rests on running the real web code and the real server to produce test data. Build this in M0–M1 (`tools/ios/fixtures/` in GolfBot), check the outputs into `Fixtures/` in golf-ios, and have the app's CI regenerate them from the pinned GolfBot commit and fail on any diff (§16.2) — so moving the pin past a web change that alters behavior breaks the iOS build until it is ported.

- **Snapshots from the server.** A Python script using FastAPI's `TestClient` (as `tests/test_server.py` does) plays scripted games with seeded decks and records every snapshot: each phase, each rule's effect (the nine rules of 1.7.0 among them), bonus swaps, Beggars, Fantastic 4, the abilities (lock, peek, burn, Socialism), a move made by the clock, final reveal, many-player tables, spectator view, pass & play, Ranked with ratings, Quick Play and its closed table, void offers, tournaments, the Tutorial's deal and lessons, a Daily Puzzle, Rule Puzzles at each difficulty, a Puzzle Rush, a Rule Draft (on a debug server). These feed decoding tests, `TableDiff` tests, previews and snapshot tests.
- **Logic from the JavaScript.** A Node script loads the web modules the way `web/frontend.test.cjs` already does and records input→output tables for the functions `GolfCore` ports: `movesFrom` for every source in every recorded snapshot; spring traces (`CardMotion` stepped at fixed dt after `to`/`kick`); `flyCard` timing; `idleStyle` for a list of seeds; `dateLabel`, `timeParts`, score formatting; `promptText`/`promptFor` per snapshot; chart points; arc-name and `arcText` layout; `roughPath` for every icon at the sizes in use; the home pager's decisions; controller navigation choices. The Swift tests assert equality (floating point within 1e-6).
- **The web's own tests.** Each of the 141 cases in `web/frontend.test.cjs` and each client-observable behavior in `tests/*.py` (663 tests in 48 files; both listed in E §8, with F §20, H §17 and J §8 for their areas) has a named Swift counterpart; keep the mapping in `PARITY.md`.
- **The offline engine.** `offline_table.py` runs under plain CPython 3.14 exactly as `tests/test_offline_table.py` already does — no Pyodide involved. The fixture script that records server snapshots also records engine transcripts (`start` → `act` → `bot_move` → … → `saved` → `resume`), and the iOS tests assert the embedded interpreter produces identical snapshots. Because the engine is the server's own code, web CI exercises it on every push; an engine change that alters behaviour breaks the iOS build when the pin moves past it, exactly as decision 12 promises for the rest.

### 15.3 Visual and copy parity

- **Reference screenshots.** A Playwright script drives the web client against the local server at iPhone and iPad viewport sizes (402×874 and at least one small phone and one iPad), with reduced motion, through a list of screens and table states, and saves PNGs to `Reference/` in golf-ios. iOS snapshot tests render the same states. Automated comparison uses a perceptual tolerance (text rasterization differs between WebKit and Core Text); the generated side-by-side sheets are reviewed by a person at each milestone. Geometry is additionally asserted exactly: `TableLayout` frames against `getBoundingClientRect` values exported by the same Playwright run.
- **Copy.** A script extracts string literals from the web UI code paths; a test fails when a string exists on the web but not in the catalog, or differs.
- **Motion.** Numbers are covered by spring traces. Feel is covered by recording the web and the app side by side at 60 fps for the canonical interactions (flip, draw, swap, drag-and-miss, deal-in, final reveal, results) and stepping through frames; do this at M3 and again at M10.

### 15.4 Performance budgets

- Table interaction and animation hold the display's refresh rate (120 Hz on ProMotion, 60 Hz otherwise) on the oldest supported device class, with no hitches over one frame during drag, flip, or a 32-player deal.
- Cold launch to interactive home under 1.5 s on that device (network permitting; show the web's boot line only if slow, as the web does — `style.css:900`).
- Idle screens with drifting stickers use no main-thread time per frame.
- Memory steady over a 30-game Continuous session (no growth from leaked tasks, flyers or motions).

---

## 16. Project setup

### 16.1 Layout

The app has its own repository (D16); the game's repository keeps what must sit beside the web source. The split below is the default of O16.

```
golf-ios/                   the app's repository (steadman1/golf-ios)
  Golf.xcodeproj
  Golf/                     app target sources, Info.plist, entitlements, Assets.xcassets, PrivacyInfo.xcprivacy
  GolfKit/                  Package.swift; Sources/{GolfCore,GolfAPI,GolfEngine,GolfDesign,GolfTable,GolfFeatures}; Tests/…
  Fixtures/                 generated in GolfBot, committed here: snapshots/, logic/, engine/
  Reference/                generated: web screenshots and geometry
  Config/                   Debug.xcconfig, Release.xcconfig, Secrets.example.xcconfig
  WEB_COMMIT                the GolfBot commit the fixtures, assets and engine bundle were made from
  PARITY.md
  docs/ios-port/            this document set and its tools (D17)

GolfBot/                    the game's repository
  tools/ios/
    fixtures/               capture_snapshots.py, capture_logic.mjs, capture_engine.py
    gen_icons.py            web/icons.js → GolfDesign resource
    sync_assets.py          web/assets, web/emotes → asset catalog
    bundle_engine.py        offline_bundle.python_bundle() → engine-bundle.json (§6.7)
    reference_shots.mjs     Playwright
```

Nothing existing moves in either repository. Each tool takes the path of a golf-ios checkout and writes into it; none of them writes into GolfBot. In golf-ios, add `**/xcuserdata`, `DerivedData`, and `Secrets.xcconfig` to `.gitignore`.

### 16.2 CI

GolfBot's own CI is unchanged (`.github/workflows/tests.yml`: Python unit tests on 3.11 and 3.14, `node --check`, `node --test web/frontend.test.cjs`, the launcher's tests on Windows; `deploy.yml` then deploys `main` — E §8.1). The app's CI is a macOS workflow in golf-ios:

1. Check out GolfBot at the commit in `WEB_COMMIT`; regenerate fixtures, icons, assets and the engine bundle from it; `git diff --exit-code` over what is committed.
2. `swift-format lint` and SwiftLint.
3. `swift test` in `GolfKit` (unit + contract; the job starts the Python server from the GolfBot checkout, against a temporary data directory).
4. `xcodebuild test` on an iPhone and an iPad simulator (store, snapshot, engine, UI smoke).

Moving the pin is a deliberate step, and the order is fixed: carry the appendices' citations to the new commit (`docs/ios-port/tools/reanchor.py`), re-read what it marks, regenerate, port what the failing tests show, then change `WEB_COMMIT`. A scheduled job that regenerates against GolfBot's `main` and reports the drift, without failing the build, tells how far behind the app is.

### 16.3 Configuration

- `API_BASE_URL`, Google client IDs and the associated domain come from xcconfig; secrets are never committed (`Secrets.example.xcconfig` documents the keys).
- Debug: local server (`http://localhost:8000/golf/` with an ATS exception for localhost only), a Debug-only server switcher, sandbox APNs.
- Release: `https://sleptsov.dev/golf/`.
- Versioning: marketing version independent of the game's patch number; build number from CI.

---

## 17. Milestones

Each milestone is a vertical slice that ends demonstrably working, with tests green and `PARITY.md` updated. Do them in order; the table comes first because it carries the risk.

**M0 — Foundations.** The workspace in golf-ios, package targets, lint, CI skeleton with the GolfBot commit pinned (§16). `Unit`, `Theme` (all five themes, and the lock on four of them), fonts, `RoughEdge` verified against the JavaScript's output, `Sticker`/`StickerIcon`/`StickerText` with the rough edge and idle drift, arched titles, backdrops (Pool's caustics among them), core controls, `SheetHost`, `ToastHost`. Icon and asset sync scripts. Fixture tooling skeleton. **The CPython spike:** embed a Python 3.14 XCFramework in a bare app target, import the repo's `offline_table.py` bundle, run `start`/`act`/`bot_move`, and measure bundle size, cold-start cost and memory on device and simulator. If the spike fails, D13 is revisited before anything depends on it.
*Exit:* a component gallery app screen matches web reference shots in all themes; `swift test` runs in CI; the spike ran a real offline table on a device and its numbers are recorded.

**M1 — Models and networking.** All Appendix A models with decoding tests on captured snapshots (A §15–25, what 1.5 to 1.7 added, included); `APIClient` with every endpoint in A §2; `SessionStore`; `TableConnection`; server-snapshot fixture capture.
*Exit:* contract tests play a scripted Practice game end to end against a real local server from Swift, over HTTP and WebSocket, with cookies.

**M2 — The table, drawn.** `TableLayout` (phone + wide) verified against web geometry; cards (layered faces, custom designs, the locked, peeked and burned marks), piles, tags, rule stickers, avatars, prompts, streak; `TableStore` showing live snapshots read-only.
*Exit:* connect to a live Practice game being played in a browser and watch it update correctly (this is most of watching a table for free); snapshot tests for every captured table state.

**M3 — The table, played.** `SpringIntegrator` and `CardMotionEngine` verified against JS traces; `TableDiff` + `TableAnimator`; `PointerStateMachine` and the recognizer; drag, tap-tap, double-tap, action bar; confirm with preview; bonus swap, Beggars, Fantastic 4; the abilities (lock, peek, burn, Socialism's swap) and the burn's animation; haptics.
*Exit:* a full Practice game against Golfbot feels indistinguishable from the web in a side-by-side frame comparison; UI test plays a whole game; frame-rate budget met on device.

**M4 — Around the table, and the front door.** Results with verdict lettering and graph, next game / rematch; rules sheet; table menu, leave prompts, void offers. The home screen's shell — five tabs, pager, navigation bar, badges (I §1–4) — with the Play tab and Start a Game; the other four tabs take their contents in M6 and M7. The newcomer's welcome; the Tutorial with its coach and house-rule lessons (G). Settings, theme sheet, what's-new sheet, the Notifications page with its History, match setup with avatar wheel and rules picker, Play Solo and Practice (resume, streak, guest rules), How to Play and patch-notes pages, `Router` and page transitions.
*Exit:* a new install can do everything a guest can do alone on the web: be welcomed, finish the Tutorial and a lesson, play Practice and Play Solo.

**M5 — Other people.** Play with Friends, lobby rules review, waiting room and its emotes, invite link (copy/share), presence poll, invitations and the invite dialog, friends, invite links and challenges (H §2–4), emotes, the move clock, many-player tables with cycling and slide, the friends panel beside a wide table.
*Exit:* iOS and a browser play a 1v1 and a 4-player table together, both directions of invitation and of challenge working; a turn left to the clock is played by the server and shown as the web shows it.

**M6 — Ranked and records.** The queue pill and offers for Ranked and Quick Play, auto-accept, ratings and forfeit warnings, Ranked rematch votes, Ranked splits and the split recap. Google sign-in and Sign in with Apple (S1–S3), unique name, account sheets, preference sync, delete account. Match history and the match sheet; the Aces tab (Records, PvP, Solo, Puzzles boards); the You tab, profiles and Compare Players; Flags, claims and what they unlock; Your Deck; the emote editor.
*Exit:* a Ranked series between iOS and web completes and appears identically in both clients' history and boards; preferences changed on one appear on the other; a flag earned on one is claimed on the other, and what it unlocks opens on both.

**M7 — Watching, puzzles and sharing a device.** The Watch tab and watching (cards, follow, seat cycle, odds, spectator emotes), Pass & Play. Puzzles (F): the Daily Puzzle, Rule Puzzles with difficulty and levels, PuzzleBot. The limited-time modes behind their windows (O14): Puzzle Rush, Rule Draft, the sheet before each. **Offline play (§6.7, J):** the engine bundle in the app, `OfflineTable`, the offline home and every offline state, Solo/Puzzles/Pass & Play with no connection, saved games resumed across relaunch.
*Exit:* a phone in airplane mode plays a whole Solo game and a Pass & Play game, closes the app, and comes back to the same table — with snapshots identical to the same games played online; a Daily Puzzle and a Rule Puzzle score the same on both clients.

**M8 — Tournaments.** Host, lobby, all three formats' brackets and standings, auto-entry to matches, awards, forfeits, history.
*Exit:* an 8-entrant double-elimination tournament with CPU fill plays to completion with one iOS and one web participant.

**M9 — Platform.** APNs for all seven kinds (S4), universal links for tables, tournaments, player invites and profiles (S5), client gate (S6), game controllers, iPad keyboard/pointer/trackpad, state restoration.

**M10 — Hardening.** Full parity audit against every appendix row; accessibility audit; performance on device; privacy manifest and page; App Store metadata. Every `PARITY.md` row `verified` or listed as an approved difference.

**M11 — Release (D15).** TestFlight build to existing players: crash-free beta window, feedback triaged against `PARITY.md`, font licence (O1) and hosting (O3) confirmed, privacy page updated (§13), store listing ready. The public App Store submission follows the beta; everything in §4 ships — no feature cuts.

---

## 18. Risks

| Risk | Mitigation |
|---|---|
| Table feel is "almost" right | Port the integrator and state machine exactly; numeric traces; frame-by-frame comparison; built first |
| SwiftUI cannot hold frame rate with per-frame card transforms | Transform-only updates via per-card observation; measure at M3; the fallback is a `CALayer`-backed card container behind the same `CardMotion` API (views above it unchanged) |
| Sticker edge or text outline differs visibly from the web | Path-based drawing; the rough edge is the web's own deterministic algorithm, ported and checked number for number against the JavaScript's output, and letters against the twelve cut fonts; gallery reviewed in M0 before anything is built on it |
| Seurat cannot be licensed for embedding | Typography isolated behind one type; owner decision O1 before submission |
| The web changes while the port is in progress — 128 commits and a doubled client in the four weeks from 1.4.0 to 1.7.0 | The app pins one GolfBot commit (`WEB_COMMIT`) and moves it deliberately; `reanchor.py` carries the appendices' citations and marks what must be re-read; fixtures regenerate in CI and fail on drift |
| Dated content: limited-time modes, `NEW` pills on fixed dates, a split's calendar | Everything dated is driven by what the server sends (`race_window`, `draft_window`, the split), never by dates in the app (O14; H §20.4) |
| Version skew after release | Tolerant decoding, client header, 426 gate |
| iOS suspends the app mid-match | Background task, turn notifications, fast reconnect and resume on foreground; owner decision O7 |
| Appendix error | Source wins (§2.2); every implemented item is checked against its citation. Each appendix ends with its own open items — resolve them as you reach them |
| `URLSessionWebSocketTask` behaves unexpectedly (cookies, `Origin`, refused handshakes) | Settled by the first contract test in M1, before anything depends on it |
| App Review: login options, account deletion, server availability | S2, S3, O3 |
| App Review rejects the embedded Python interpreter | PEP 730 is the officially supported path and CPython's iOS build already carries the App Store review patch (docs.python.org/3.14/using/ios.html §7.3); the bundle is self-contained (2.5.2); the M0 spike and an early review consultation de-risk it |
| The engine bundle bloats the app or slows launch | Lazy interpreter init; the bundle is exactly the engine's import closure (`offline_bundle.py` computes it, ~15,000 lines of source); the M0 spike measures before anything depends on it |
| On-device rules lag server patches (the bundled engine, O12) | Owner decision O12; frequent TestFlight updates; the engine's schema/patch check refuses stale saves rather than mixing rules |
| Embedded interpreter crashes mid-game | The engine is the server's own code, exercised by `tests/test_offline_table.py` in web CI; the shim converts any Python error into the web's table-error words; no crash path |

---

## 19. Definition of done

A feature is done when:

1. Its behavior matches the web source for every state the appendix lists, including error and empty states, in every theme, on phone and iPad.
2. Its copy is verbatim.
3. Its logic is in `GolfCore` (or a store) with unit tests, including fixture-driven parity tests where the web has equivalent code.
4. It has previews and snapshot tests.
5. It is usable with VoiceOver and correct under Reduce Motion.
6. It meets §14 with lint clean and no new warnings.
7. Its `PARITY.md` rows are `verified`, and any difference is listed and approved.

The project is done when every row in §4 is done, the M10 audits pass, and a person playing the iOS app beside the web app cannot tell them apart except by the frame around them.
