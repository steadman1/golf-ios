# Golf for iOS: what the port is missing, and what closing each gap requires

**Date:** 25 December 2026
**Status:** Approved by Spencer on 25 December 2026. Section 7 is folded into P2 to P8 by the [amendments plan](../plans/2026-12-25-web-parity-amendments.md). Section 8's recommendations are proposals, not decisions; items 1, 3 and 9 of 8.1 were settled by Spencer on 25 December 2026 (1 and 3 follow the web; 9 keeps the plan and is recorded in `PARITY.md`), and the rest remain proposals. SV-4 was withdrawn after review (D1 §17 prescribes the behaviour); section 1's counts still include it.
**Checked against:** branch `alex-qwen` at `62a8b40`; the web app's spec in `docs/ios-port/` (appendices A to J, written at GolfBot `4b87c8f`); plans P1 to P8 in `docs/superpowers/plans/` (written against GolfBot `5b0f48f`); and the web app itself, side by side, on a local debug server (GolfBot `ff9d929`, patch 1.7.0, which is one commit behind `5b0f48f`; the one commit adds the `Offline play` row to Settings).

---

## 1. Summary

The iOS app on `alex-qwen` builds and runs. It has one working path: launch, `Play Solo`, a two-seat table against Golfbot played by tapping, and a results panel. Everything else the web app does is absent, and a good deal of what is there differs from the web.

This document lists 395 requirements the port does not yet meet. Each row says what the web does, where the spec for it is, what iOS does today, and which plan task is meant to close it.

| | Rows |
|---|---|
| Built, but wrong against the web | 55 |
| Built in part | 25 |
| In the app, but not in the web at all (invented) | 5 |
| Not built | about 310 |
| **Of all rows: no plan task covers it** | **56** |

Three findings matter most:

1. **Most of the gap is planned work that has not started.** P1 (first playable) is the only plan that has been built. P2 to P8, 141 tasks, cover roughly 340 of the 395 rows.
2. **The table that exists is wrong in about 80 places**, and these are what you see in the build: the rules bar reads `Rules 9` where the web reads `0 Rules in play (0pts)`; `UP NEXT` shows at a two-seat table; scores are plain text, not stickers; the prompt has no arrow and sits on top of the discard pile; moves are sent the moment you tap Swap, where the web stages them under Confirm; the home page is one button where the web has five tabs, a Daily Puzzle, a Tutorial, Friends and Match History. Sections 6.2 and 6.8 to 6.10 list them with file and line.
3. **56 rows have no plan task.** If P2 to P8 were built exactly as written, these would still be missing or wrong. Section 7 lists them and proposes a home for each. Separately, in 17 places a plan chooses, on purpose, to differ from the web, and in 6 the app does something the web does not; section 8 lists those for a decision.

Of the 94 routes in the server contract, iOS defines 22, and 7 are reachable from a screen.

### What was checked, and how

- **Built and run.** The `Golf` scheme built for the iPhone 18 Pro simulator in 27 s with no errors. I opened Play Solo, flipped two cards and drew, against the local server.
- **Side by side.** The web app at 402 × 874 against the simulator: home, Start a Game, and a solo table.
- **Read.** Seven read-only reviews, one per area, each comparing an appendix with the Swift source and the plans. Their findings are the rows below. After they reported, I checked a sample of their file-and-line claims against the source (section 11.3).
- **Not done.** No tests were run. Nothing was run on a device. The web source at `5b0f48f` was not read (it is in the GolfBot checkout beside this one, which this session did not open beyond asking git how the commits relate): where a plan and an appendix disagree, the row says so and section 8 asks. `gh` is not installed here, so CI's state on GitHub was not checked.

---

## 2. Intent, goals, non-goals

**Intent.** Spencer built the port from `alex-qwen`, saw that much of the web app had not come across properly, and asked for the gaps to be identified and written up as requirements. The purpose, as I read it, is a single checklist that the remaining work can be planned and reviewed against, so that "ported" means the same thing to everyone working on it. Spencer has not said this in so many words; correct it if the purpose is different.

**Goals**

- Every difference between the iOS app and the web app is written down once, with its spec reference and its evidence.
- Every difference is tied to the plan task that closes it, or marked as having none.
- The differences that are choices (a plan departs from the web on purpose, or the app does something the web does not) are separated from the ones that are defects, so they can be decided.

**Non-goals**

- This document does not restate the web's spec. The appendices are 2 MB and exact; rows point into them.
- It does not replace P2 to P8. It amends them.
- It does not fix anything. No Swift was changed.

**Anti-goals** (things that would make the port a failure even if every row were ticked)

- Copy that is close to the web's. The roadmap settled on "the web's behaviour everywhere"; a string that is reworded is a defect unless `PARITY.md` records why.
- Behaviour invented to fill a hole (a toast, a fallback name, a placeholder panel) without being recorded as a difference.
- A row marked done from a simulator screenshot when its spec is about feel (drag, haptics, springs). Those need a device.

---

## 3. Constraints

These come from `docs/ios-port/HANDOFF.md`, `ROADMAP.md` and the master plan (P0). They bind whoever closes these gaps.

- **Order of authority:** the web source at GolfBot `5b0f48f`, then the appendices, then the plans. Where they disagree, the source wins. `5b0f48f` is the target; what was seen on the local server at `ff9d929` is evidence, not authority. The builder needs the GolfBot checkout at `5b0f48f` to hand.
- **Never push to GolfBot's `main`.** That deploys the live site. Server work goes on GolfBot's `ios-server` branch, and only Alex merges and deploys it.
- **Test against a local GolfBot server**, never the public one.
- **No keys, tokens, email addresses or personal details** in commits, pull requests or requests to outside services. Both repositories are public.
- Work lands on `alex-qwen`. Nobody has approved merging its pull request to `main`.
- Swift 6, iOS 18. New Swift goes in `GolfKit`, not `Golf/`.
- Every difference from the web that is kept on purpose is recorded in `PARITY.md`.
- Limited-time modes are shown as the server's windows say, never from dates in the app.

---

## 4. Approaches

Three ways to write this up were considered. Spencer asked for the document directly, so the choice below is mine; say so if another is wanted.

**A. A gap ledger that points at the spec and the plans (chosen).** One row per gap: the requirement in a line, the appendix section, the iOS evidence, the plan task. Short enough to read in a sitting and to keep current; every row can be checked. It depends on the appendices and plans staying where they are.

**B. Amend P2 to P8 in place.** Put each finding into the plan task it belongs to. Nothing new to maintain, and the builder sees the finding where they work. But the picture of what is missing would be spread over eight files and 141 tasks, the 56 unplanned rows would have nowhere to go until someone decided, and it would change plans before Spencer has seen the findings.

**C. A standalone requirements spec.** Restate every requirement in full, independent of the appendices. Self-contained, but it would duplicate 2 MB of spec that is already exact, and the two copies would drift.

A is chosen because the spec and the plans already exist and are good; what was missing was the comparison. B is the natural next step once this is approved (section 11).

---

## 5. How to read the rows

- **ID.** Two letters for the area and a number. IDs are stable; cite them in plans and commits.
- **Requirement.** What the web does. Text in `code style` is the web's exact copy or an exact value.
- **Web spec.** The appendix and section: A (server contract), B (design system), C1 (table, drawn), C2 (table, played), D1 (home and menus), D2 (lobbies, stats, tournaments), E (controller, preferences, push, tests), F (puzzles), G (Tutorial, Rule Draft), H (social and progression), I (home tabs), J (offline). `DESIGN` and `ROADMAP` are the files of those names in `docs/ios-port/`.
- **iOS today.** One of: **Wrong** (built, and differs), **Partial**, **Missing**, **Invented** (in the app, not in the web), **Differs on purpose**. File paths are under `GolfKit/Sources/` unless they start with `Golf/`. Sections where nothing exists leave this column out.
- **Plan.** The task meant to close it: `P3 Task 5` is Task 5 of `2026-12-24-p3-home-and-solo.md`. **None** means no task in P1 to P8 covers it. "Not named" means a task covers the component but does not state this detail, so it is at risk of being dropped.
- `rem` is the app's layout unit, as in the web's CSS.

---

## 6. Requirements

### 6.1 App shell, launch and navigation

| ID | Requirement (what the web does) | Web spec | iOS today | Plan |
|---|---|---|---|---|
| SH-1 | A typed route for every web page, with Back behaving per page; on a side page Back goes to the table when the player is seated | DESIGN §8.5, D1 §4.6 | **Partial.** `Router.swift:4-7` has `.home` and `.table` only | P3 Task 4 |
| SH-2 | Page change plays `page-in`: 0.35 s on `--spring`, from 1.2rem lower, scale 0.985, transparent. The first page is instant. Home plays it with `--glide` on the top bar and page only | D1 §4.4, I §1.6 | **Missing.** `RootView.swift:84-95` swaps routes with no transition | P3 Task 4 |
| SH-3 | Top bar order is [gear][queue slot][logo] on home and [Back][queue slot][logo] elsewhere. Only home has a gear. The logo is the `Golf` wordmark and links to Play | D1 §4.6, I §1.2 | **Wrong.** `PageScaffold.swift:140-159` puts the gear on the right and has no logo or queue slot | P3 Task 5 |
| SH-4 | On a page that does not scroll, the closing button row is pinned to the bottom | D1 §4.4 | **Missing.** `PageScaffold.swift:112-121` has no pinned foot | P3 Task 5 |
| SH-5 | Launch loads the session, avatars, rules and match options, syncs preferences, loads flags and leaderboards, posts `/api/clock`, re-registers for notifications, starts presence and auto-joins a queue if asked | D2 §12.4, D1 §17 | **Partial.** `AppModel.swift:47-60` and `SessionStore.swift:37-50` load `/api/session` and `/api/avatars` only | P3 Tasks 2, 3, 22; P4 Task 6; P5 Task 10; P8 Task 11 |
| SH-6 | Presence is polled every 5 s (1.5 s while queued, in a tournament or with a challenge out), with extra polls on opening home, on invite actions and on a name change | D1 §5.2 | **Wrong.** `PresenceStore` is built and tested but `AppModel.swift:19-44` never creates it, so the running app is never "online" and shows no counts, queue or invitations | P3 Tasks 9, 22; P4 Tasks 4, 6 |
| SH-7 | A lost session is reopened unseen: the client recognises the server's messages starting `Open the home page to create a session.` or `Refresh the page and try again.`, reopens, and resends with the new `csrf_token` | D1 §4.3 | **Wrong.** `APIClient.swift:33-40` reopens only on HTTP 401 | P5 Task 1 |
| SH-8 | The saved theme is applied at launch, falling back when its flag is not earned | D1 §9.3 | **Wrong.** `GolfApp.swift:80` hard-wires `.golfTheme(.golf)` | P3 Task 2 |
| SH-9 | Reduce motion follows the device setting or Settings > Reduce motion | D1 §9.2 | **Partial.** `GolfApp.swift:46,83` reads the device setting and a launch argument; the preference does not exist | P3 Task 2 |
| SH-10 | Overlay layers above the page: sheets, toasts, queue pill, invitation pill, flag and record banner, dialogs | DESIGN §8.6 | **Partial.** `RootView.swift:22-26` layers `SheetHost` and `ToastHost` only | P3 Task 6; P4 Task 6; P5 Tasks 6, 11 |
| SH-11 | Pool theme draws its caustics over the whole app | DESIGN §8.6–8.7 | **Missing.** `Caustics.swift` exists; only the gallery uses it | **None** |
| SH-12 | The status bar's style follows the theme (the web's `theme-color`) | D1 §17 | **Missing** | **None** |
| SH-13 | A swipe from the left edge is Back, except at a table and on home | DESIGN §8.5 | **Missing** | **None** |
| SH-14 | Opening a link (`onOpenURL`, universal links) routes to the table, tournament, invite or profile it names | D1 §17, DESIGN §8.5 | **Missing.** `GolfApp.swift:76-95` has no link entry | P4 Task 8; P8 Task 10 |
| SH-15 | After iOS closes the app, it reopens where the player was | DESIGN §8.5 | **Missing** | P8 Task 14 |
| SH-16 | Leaving a watched table lands on the Watch tab, not Play | D1 §13.4, I §1.5 | **Wrong.** `RootView.swift:89-91` always goes to Home | P6 Task 6 |
| SH-17 | A name is cut at 12 grapheme clusters | D1 §4.1 | **Missing.** `SessionStore.swift:55-63` | P3 Task 6 |
| SH-18 | Launch failure shows the error, then `Refresh to reconnect to your server.` | D2 §12.4 | **Differs on purpose.** `RootView.swift:67-79` shows a `Try again` button (P3's global constraints) | Record in `PARITY.md` |

Correct today: the `Shuffling the table…` line after 800 ms (`RootView.swift:58-66`); toasts and sheets (4200 ms, swipe away, 450 ms rise).

### 6.2 Home, its five tabs, and Start a Game

The web's home is a five-tab pager with a fixed dock and a Start a Game button above it. iOS has one page with an arched `Golf` title and one button.

**Built, and wrong**

| ID | Requirement (what the web does) | Web spec | iOS today | Plan |
|---|---|---|---|---|
| HM-1 | Home has no arched title. `Golf` is the wordmark at the right of the top bar | D1 §4.6, I §1.2 | **Wrong.** `HomeView.swift:17` draws an arched `Golf` | P3 Tasks 5, 9 |
| HM-2 | Home always shows the Settings gear (5.9 × 6.5rem, label `Settings`), with a red dot when something is new | D1 §4.6, §8.6 | **Wrong.** `HomeView.swift:17` sets `showsSettings: false` | P3 Tasks 9, 12, 13 |
| HM-3 | Play Solo is a row inside Start a Game's opened list: red (`c-p2`), `dumbbell.fill` 30 on the left and mirrored on the right, no second line | I §5.4 | **Wrong.** `HomeView.swift:31-39`: a top-level button, `person.fill` 24, one icon, context palette. It also sits left of centre in the simulator | P3 Task 11 |
| HM-4 | When seated, `Resume your table` / `Pick up where you left off` is the first row and every other row stays. Play Solo while seated toasts the server's 409: `Leave your current table before creating or joining another.` | I §5.4, D1 §12, §18.11 | **Wrong.** `HomeView.swift:19-40` replaces Play Solo with Resume. Copy and `play.fill` match; the mirrored right icon and `c-fw` class do not | P3 Task 11 |
| HM-5 | Play Solo has no loading state: home stays as it is until the table arrives | D1 §12 | **Wrong.** `HomeView.swift:25,35` dims the button while the request runs | **None** |
| HM-6 | Play Solo's request body is exactly `{practice: true, best_of: null, username, avatar, house_rules: true}` | D1 §12 | **Wrong.** `Endpoint.swift:106-111,136-152` also sends `name`, `series_mode`, `game_type`, `first: "alternate"`, `rules: {}`, `score_preview`, `show_odds` | **None** (P3 Task 14 edits the endpoint without naming this) |
| HM-7 | Entering a table writes `golf-played-patch` | D1 §7.1 | **Missing.** `AppModel.swift:123-147` | P3 Tasks 7, 16 |
| HM-8 | Leaving a table asks first (the leave prompt), with the guest-in-Practice variant `Sign in to keep your streak` | D1 §11.6, §12 | **Missing.** `AppModel.swift:107-121` leaves at once | P3 Task 16; P5 Task 15 |
| HM-9 | Nothing is said when a table has gone | — | **Invented.** `AppModel.swift:153` toasts `This table is no longer open.` P1 kept it on purpose | Decide (8.2) |

**Missing** (nothing below exists on iOS)

| ID | Requirement | Web spec | Plan |
|---|---|---|---|
| HM-10 | Five tabs: Flags, You, Play (default), Watch, Aces, each with its symbol and colour. Launch opens Play; old paths map to tabs; Aces and You remember their view for the session | I §1.1, §1.5 | P3 Tasks 4, 9; P8 Tasks 10, 14 |
| HM-11 | The top bar scrolls with the page; the dock is fixed; bottom padding is `11rem + --home-bar` (Play: `20rem`). Section titles at 2.6rem; boxed sections carry their label on the top edge | I §1.2–1.4 | P3 Tasks 5, 9 |
| HM-12 | Swipe paging: decided after 8 px; the tab changes at half-way with a `snap` haptic; 30 % or 0.25 px/ms turns the page; critically damped settle; 56 px of give at the ends; one page per gesture | I §2.1 | P3 Tasks 8, 9 |
| HM-13 | While swiping, the incoming page arrives at its top, the top bar glides 520 ms, and scroll is restored on drag-back | I §2.1 | **None** |
| HM-14 | Swipe is refused while Start a Game, a sheet or a dialog is open, and on the avatar wheel, a text field or a wide table | I §2.2 | P3 Task 9 |
| HM-15 | Tapping a tab moves the bar first, then fades the page in 0.26 s once its data is ready (2500 ms at most). It never slides | I §2.3–2.4 | P3 Task 9 |
| HM-16 | Tapping the current tab: Flags and Play scroll to top; Aces cycles its view | I §2.3 | P3 Task 9; P5 Task 4 |
| HM-17 | Tapping the current tab: Watch scrolls to top and refetches; You toggles Profile and Your Deck | I §2.3 | **None** |
| HM-18 | A tapped page plays `row-in` and `card-pop` entrances for each list (Match History, Friends, Aces rows, record and flag cards) | I §2.5 | P6 Task 6 covers Watch cards only; the rest **None** |
| HM-19 | Nothing redraws while anything is moving, and idle drift pauses during pager and bar motion | I §2.6 | **None** |
| HM-20 | In Low Power Mode, idle drift and entrances stop (the web's low-frame-rate rule; `PARITY.md` lists the iOS form as proposed) | I §2.7, B §7.6 | **None** |
| HM-21 | Mouse and trackpad paging | I §2.8 | P8 Task 9 |
| HM-22 | Tab data is kept fresh: Play 15 s, Watch 4 s with a 5 s tick, Aces 30 s. Errors are toasted only for the tab in front | I §3.1–3.2 | P3 Task 9; loaders in P4–P6 |
| HM-23 | Navigation bar: a green card off the bottom edge; unequal item widths; the current icon ×1.2 with its name; icons lean 6° per step; an arrow pair; 640 ms flow. Labelled `Golf`, with `Previous tab` / `Next tab` | I §4.1–4.4, §4.6 | P3 Tasks 8, 9 |
| HM-24 | Above 560 px the bar is 2.8rem wider each side than the strip | I §4.1 | **None** |
| HM-25 | Bar badges: Play right (queued), Play left (friend requests), You (new card designs), Watch, Aces. Badges pop in 420 ms, bump 380 ms, shrink out 260 ms; none under reduced motion | I §4.5, D1 §5.3 | P3 Tasks 5, 9; P4 Task 7; P5 Tasks 6, 13 |
| HM-26 | Play tab, in order: patch chip, notifications chip, Daily Puzzle, Tutorial button, Friends box, Match History card, credit line | I §5.1 | P3 Task 10; P6 Task 9; P4 Task 7; P3 Task 22 |
| HM-27 | Match History card: `Loading…`, `Finish a game and it shows up here.`, `Loading more…`; 3 rows, then 6 more near the foot. A row opens the match sheet, which has `All match history` | I §5.2 | P3 Task 10; P5 Task 3 |
| HM-28 | Credit line `Designed by Spencer↗ & Alex↗` with external links; hidden offline | D1 §6.3 | P3 Task 10 |
| HM-29 | Start a Game, closed: yellow, between two `figure.golf`; the queue line beneath; `play.fill` and a count on its corner; rises 420 ms on arriving at Play | I §5.3 | P3 Task 11 |
| HM-30 | The page is blurred 0.8rem behind Start a Game and the bar | I §5.3 | **None** (P3 lists only its frame rate, under "Blocked") |
| HM-31 | Start a Game, open: the button reads `Close`; a 35 % ink scrim; rows spring up bottom-first 45 ms apart with a `snap` haptic; closes on the scrim, a tab change or navigation; stays open across queue joins | I §5.4 | P3 Task 11 |
| HM-32 | On a short screen the open list scrolls on its own between the safe-area top and the button | I §5.4 | **None** |
| HM-33 | Rows: `Resume your table`, `Play with Friends` (`or Pass & Play`), `Play Ranked`, `Quick Play`, `Play Solo`, `Play Puzzles`, `Rule Bonanza`, `Fog of War`, `Rule Draft`, `Puzzle Rush`, `Debug Table`. Limited-time rows carry `{n} days left`, or a lock with a countdown that ticks each second | I §5.4, ROADMAP §3 | P3 Task 11; P4 Task 6; P6 Tasks 3, 9–12; P8 Task 16 |
| HM-34 | Live counts and lines on the rows: `Play a series, gain MMR!`, `Nothing at stake!`, `In queue… tap to leave`, `Match found!`; badges labelled `{n} players in the Ranked queue`, `{n} open tables`, `{n} games to watch` | D1 §5.3 | P4 Task 6; P3 Tasks 9, 11 |
| HM-35 | Opening home stops watching, clears emotes, closes the socket, polls presence, then raises the patch sheet, the split recap 400 ms later and the flag sheet at 500 ms | D1 §6.1 | P3 Tasks 9, 22; P5 Tasks 11, 14 |
| HM-36 | The newcomer's welcome: shown once to a new device that is online, not signed in and not seated. Arched `Welcome to` over the wordmark; `A custom version of the classic card game, designed by Spencer and Alex.`; `Skip` and `Learn to Play!`. Letters pop in 55 ms apart, the wordmark drops in at 850–1210 ms, the line at 1700 ms, then an endless float. Leaving writes `golf-welcomed` and plays a 380 ms exit | G §8 | P3 Tasks 2, 22 |
| HM-37 | Offline, Play becomes `You're Offline` with `Play Puzzles, Solo or Pass & Play matches!`; `Pass & Play` replaces Play with Friends; rows that need the site are dimmed, still tappable, and toast | I §3.3, §5.5 | P3 Task 10 (stand-in); P6 Task 19 |

P3 plans a stand-in panel for Flags, Watch and Aces reading `This part of Golf is on the website for now.` That is not web copy. It must be gone before parity is claimed (HM-10).

### 6.3 Presence, queues and invitations

Models and store methods exist (`Presence.swift`, `Queue.swift`, `PresenceStore.swift`); no screen calls them, and the store is not running (SH-6). `PresenceStore.swift:110-134` also lacks most of what the web does after each poll.

| ID | Requirement | Web spec | Plan |
|---|---|---|---|
| PQ-1 | After each poll: queue-grew toasts, `notifications_unread`, mode windows, following a tournament or race, quiet auto-accept, dropping an offer at a table with other people, invitations | D1 §5.2 | P4 Tasks 4, 5; P3 Task 13; P6 Tasks 3, 12, 14; P7 Task 7 |
| PQ-2 | Queue pill, searching: `{Ranked\|Quick Play\|Rule Draft\|Puzzle Rush}` over `In queue`, with `Leave` (`Leave the {name} queue`) | D1 §5.4 | P4 Task 6; P6 Task 12 |
| PQ-3 | Queue pill, offer: `Match found!`, `vs {opponent}`, the match line (`5 games · total pts · House rules` / `Casual games · nothing at stake · House rules`), `Decline`, and a hanging `Accept`. No countdown. Once accepted, Accept is disabled and reads `Waiting for {opponent}…` | D1 §5.4 | P4 Tasks 5, 6 |
| PQ-4 | Pill placement: centred on the page's queue slot; an open offer is centred on screen and kept 8 px in; pinned at the top when scrolled; top-centre at a table | D1 §5.5 | P4 Task 6; P3 Task 5 |
| PQ-5 | Pill motion: appear 400 ms, glide between pages 450 ms, grow 420 ms then Accept slides out, hide 180 ms | D1 §5.6 | P4 Task 6 |
| PQ-6 | At a table: a 3.2rem `Show the {name} queue` button; the pill drops in for 5000 ms; swiped away at \|dx\| > 60 or dy < −24 | D1 §5.7 | P4 Task 6 |
| PQ-7 | Join, leave, accept, decline, enter. Entry toasts `Classic match · 5 games, lowest total score.` and the Quick Play and Rule Draft lines. Leaving is optimistic: the pill goes and the count drops before the server answers; on failure, poll and toast. Every server error is toasted | D1 §5.3, §5.8 | P4 Tasks 5, 6 |
| PQ-8 | Auto-accept (`autoAccept`, on by default): in the menus the match is accepted and never shown; never in the background; shown as an ordinary offer if accepting fails; always asked at a table | D1 §5.8 | P4 Task 5 |
| PQ-9 | Join Ranked on open (`autoQueue`): once per launch, after the first poll, on home, unseated and not queued; errors are silent | D1 §5.8 | P4 Task 6 |
| PQ-10 | Play again after a Quick Play opponent leaves: leave, go Home, join that queue | D1 §5.8 | P4 Task 10 |
| PQ-11 | Queue-grew toasts: `Someone joined the Ranked queue. Tap Ranked to play them.` and the casual variants, gated by Notifications and the kind's switch | D1 §5.9 | P4 Task 5; P6 Task 14 |
| PQ-12 | Invitation pill: `Table invite!` / `Tournament invite!`, `{host} · {name}`, the match line, `Decline`, `Accept`; drops in 420 ms; shown only when unseated or playing Golfbot. Accepting asks to leave first if seated; a 404 toasts `That invitation is no longer available.` | D1 §5.10 | P4 Tasks 4, 6; P7 Task 13; P3 Task 16 |
| PQ-13 | `Invite a player` dialog: hint `Players online right now who aren't at a table with someone or in a tournament.`; rows with `Invite` / `Invited`; empty text `No one else is online right now. Share the invite link instead.`; the shade does not close it. Friends who are away: `Your friends`, `Not on Golf right now: they get a notification on their phone to join you.`, `Notify` / `Notified`, toast `Notification sent.` | D1 §5.11 | P4 Task 8 |

### 6.4 Settings, themes, what's new, and the Notifications page

Nothing in this section exists on iOS. iOS stores two keys today, `golf-name` and `golf-avatar` (`SessionStore.swift:89-92`); there is no preferences type.

| ID | Requirement | Web spec | Plan |
|---|---|---|---|
| ST-1 | Settings sheet titled `Settings`: rows `Resume your table`, `How to play`, `Match history`, `Notifications`, `Patch notes`, `Privacy`; section `Preferences`; a closing note (the web says "website"; P3 plans "app") | D1 §9.1 | P3 Task 12 |
| ST-2 | `Void game & end series early` row, only with a rated table's state in hand | D1 §9.1 | P3 Task 19 |
| ST-3 | Preference rows with an `On`/`Off` pill: `Theme`, `High contrast cards`, `Join Ranked on open`, `Auto-accept matches`, `Confirm moves`, `Show tooltips` (inverted), `Show win chances`, `Reduce motion`, `Haptics` | D1 §9.2 | P3 Task 12 |
| ST-4 | With a controller connected: a `Controller` help block, and `Controller: trigger drag` (`Hold` / `Toggle`) | D1 §9.1–9.2 | P8 Tasks 6, 7 |
| ST-5 | Preferences are one JSON object under `golf-prefs`; a signed-in player's are sent 400 ms after a change to `POST /api/account/preferences`; the account's copy wins at launch; unknown keys are kept on write | D1 §9.2, DESIGN §10 | P3 Tasks 1, 2 |
| ST-6 | The keys, with the web's defaults: `theme` `"golf"`, `contrastCards` false, `autoQueue` false, `autoQueueChosen` absent, `autoAccept` true, `confirm` true, `hideTips` false, `showOdds` true, `reduceMotion` false, `haptics` true, `padDrag` `"hold"`, `tutorial` 0, `puzzleIntroHidden` `""`, `raceIntroHidden` false, `draftIntroHidden` false, `deck` `""`, `puzzleAddons` `""`, `emoteFaces` `"unamused,shocked,laughing,cackling,nervous"`, `emoteWords` `"luck,thanks,oops,wow,save,ofc,tempo,ranked,wellplayed"`, `patchSeen` `""`. Device-only: `alerts` false; `turnAlerts`, `queueAlerts`, `casualAlerts`, `inviteAlerts`, `challengeAlerts`, `recordAlerts`, `dropAlerts` true. P3 adds `bonanzaIntroHidden` and `fogIntroHidden` for the two newer modes | D1 §9.2, DESIGN §10 | P3 Task 1 |
| ST-7 | Three migrations on load: the old `emoteWords` string, `autoQueue` without `autoQueueChosen`, and the old `alerts` | D1 §9.2 | P3 Task 1 |
| ST-8 | Other device keys: `golf-mute-emotes`, `golf-played-patch`, `golf-settings-seen`, `golf-welcomed`, `golf-flags`, `golf-aces-seen`, `golf-deck-seen`, `golf-deck`, `golf-record-holders`, `golf-invited-by`, `golf-puzzle-help-seen`, `golf-rule-puzzle-help-seen`, `golf-offline-table`, `golf-tutor` | D1, H, F, J | P3 Tasks 2, 7, 13, 20, 22; P4 Tasks 8, 12; P5 Tasks 6, 10, 12; P6 Tasks 11, 16 |
| ST-9 | `DeviceStorage` can remove a key (`golf-invited-by` is cleared after use) | H §3 | **Partial.** `SessionStore.swift:6-9` has `string` and `set` only. P4 Task 8 does not name it |
| ST-10 | Theme sheet titled `Theme`: five rows, each in its own palette (six swatches and a name pill); a locked row reads `Earn "{flag}"` with a lock; picking re-themes at once and the sheet stays open | D1 §9.3 | P3 Tasks 6, 12 |
| ST-11 | Patch chip `Updated to {1.7}: see what's new`, purple, opens Patch notes; never on a first visit | D1 §7.2 | P3 Tasks 7, 10 |
| ST-12 | New-patch sheet: green, pill `New update`, title `Patch {1.7.0}`, the notes, `Start golfing!`; from `GET /api/patch-notes`; a silent retry next time if it fails. Closing it by any route marks the patch seen | D1 §7.3, §4.5 | P3 Task 7 |
| ST-13 | Patch notes drawn as: intro, `Rule revisions`, `Rule additions`, sections, `Play and interface`, with `• ` notes. Seen logic: `golf-played-patch`, the `"earlier"` rule, and `prefs.patchSeen` for other devices | D1 §7.1, §7.4 | P3 Tasks 3, 7 |
| ST-14 | Notifications page: arched `Notifications`; strip `Preferences` / `History`; opens on History if anything is unread; the switch slides 420 ms | D1 §8.5 | P3 Task 13 |
| ST-15 | Eight switches: `Notifications`, `Your turn`, `Someone joins Ranked`, `Someone joins Quick Play or an LTM`, `Friend invites`, `A friend challenges you`, `Records won or lost`, `New splits & limited-time modes`. The kinds are dimmed while the main switch is off. Turning the main switch on with every kind off turns all on; toast `Notifications are on.`; on failure the main switch goes off and the error is toasted | D1 §8.2–8.3 | P3 Tasks 1, 13; P8 Tasks 11, 12 |
| ST-16 | History: rows of kind icon, title, body and `{n}m ago`; `Loading…`; empty text `Nothing yet. Records you win or lose, friends' invites and challenges, and new splits and modes show up here.`; when off, `Notifications are off, so these weren't sent to your device. They're all kept here.`; marked read when shown | D1 §8.5 | P3 Task 13 |
| ST-17 | Dots and counts: a red dot on the gear; a count or dot on Settings > Notifications and on the strip; a Play chip `{n} new notification(s)` that opens History | D1 §8.6 | P3 Tasks 10, 13 |
| ST-18 | An orange `NEW` pill on newly added setting rows for 5000 ms, once per device (`golf-settings-seen`) | D1 §8.6 | P3 Task 13 |
| ST-19 | A turn that starts while the app is in front gives the `turn` haptic (the web raises a local notification only to make the phone buzz) | D1 §8.4, `PARITY.md` §2 | P2 Task 17 (the haptic); P8 Task 12 drops the notification on purpose |
| ST-20 | Form controls shared by these pages: labelled field, picker field, info field with a fold-out hint (`About this setting`), empty note, `Refresh` sticker | D1 §4.7 | P3 Tasks 5, 6 |

### 6.5 Match setup, Play Solo with rules, Pass & Play

Nothing in this section exists on iOS except the Play Solo request (HM-6).

| ID | Requirement | Web spec | Plan |
|---|---|---|---|
| MS-1 | Once `golf-name` and `golf-avatar` both exist, the name field and avatar wheel are skipped on every setup screen | D1 §4.1 | P3 Task 15 |
| MS-2 | Step 1, `Host a Table`: `Your Display Name` (if no profile), `Table Name`, `Players` (`Solo` / `1v1` / `3–32`), `Match Style`, `Length`, the style hint, `Score Preview`, `Spectator Odds`; closing button `Continue` | D1 §11.3 | P3 Tasks 14, 15 (Solo); P4 Task 2 |
| MS-3 | Step 2: the avatar wheel (if no profile) and the rules picker; `Let’s Play!`; Back returns to step 1 | D1 §11.5 | P3 Task 15 |
| MS-4 | Avatar wheel: caption `Select Your Avatar`; 11 avatars on an arc (pitch 8.8rem, centre scale 1.35); a `snap` haptic per avatar; selected 90 ms after scrolling stops | D1 §11.7 | P3 Tasks 14, 15 |
| MS-5 | Rules picker: box `Rules in Play`, header `{n} rule(s) in play`, presets `Random` / `House` / `Vanilla`, groups `In-Play` / `Popular` / `Others`, `NEW` tags, `Who goes first` with its lock hints, a 0.45 s expand with cascade | D1 §11.8 | P3 Tasks 14, 15 |
| MS-6 | Submit: leave any existing table first; `POST /api/lobbies`, `/api/solo` with `practice: false`, or `/api/tournaments`; the button is disabled meanwhile; errors toasted | D1 §11.6 | P3 Tasks 14–16; P4 Task 2; P7 Task 9 |
| MS-7 | Request details: the draft's `first` defaults to `"random"`; rules are sent as `{key: bool}` for every rule in the catalog; `/api/solo` can carry `practice: false` with a chosen match and rules | D1 §11.1, §11.6, §14.2 | **Wrong today.** `Endpoint.swift:86` defaults to `.alternate`; `:174-176` sends enabled keys only; `:106-111` cannot send `practice: false`. P3 Task 14 |
| MS-8 | Draft fields persist for the launch, and Pass & Play inherits the last rules chosen | D1 §18.8 | **None** by name (P3 Task 14) |
| MS-9 | Match words used across lobbies and cards: `Play until you leave`, `Single game`, `{n} games · total pts`, `Best of {n}`; the `House rules` pill; the rules chip and one-line summary | D1 §2.9 | P4 Task 2; P3 Task 3 |
| MS-10 | A resumed Practice run that an update reset toasts `Your saved game was reset for this update. Your solo streak is preserved.` | D1 §12 | **Built** (`TableStore.swift:58`); P3 Task 16 tests it |
| PP-1 | Pass & Play, first screen: arched `Pass & Play`; `Players` (`2 players` … `8 players`); the rules picker; `Choose players`; hint `Take turns on this device: the table shows whoever is up. These games aren't saved and don't count toward stats, streaks or MMR.` | D1 §14.1 | P6 Tasks 7, 8 |
| PP-2 | One screen per player: `Player {k} of {n}` in the seat's colour, the avatar wheel, `Display Name`; `Next player` / `Start` | D1 §14.1 | P6 Tasks 7, 8 |
| PP-3 | Start leaves any existing table, then `POST /api/pass-play` (with `first`; `Endpoint.swift:155-172` omits it). Offline it toasts `Setting up the table on this device…` | D1 §14.2 | P6 Tasks 8, 19 |
| PP-4 | Hand-off card: a 750 ms invisible cover, then `Pass to {name}`, `Flip two of your cards to start.` / `It's your turn.`, and `I'm {name}`. Only the button dismisses it | D1 §14.3 | P6 Tasks 7, 8 |
| PP-5 | Reached from Play with Friends > `Pass & Play`, and from Start a Game while offline | D1 §14 | P4 Task 2; P6 Tasks 8, 19 |

### 6.6 Watching

Nothing in this section exists on iOS.

| ID | Requirement | Web spec | Plan |
|---|---|---|---|
| WA-1 | Watch tab sections: `Tournaments`, `Ranked PvP`, `Casual PvP`, `Solo Games`, or a merged `PvP Games`; empty notes; `Finding games…` | I §6.1 | P6 Tasks 4, 6 |
| WA-2 | Game card: `Game 2 of 5 · Best of`; `Live` / `{n}m ago` / `Final`; players in seat colours with MMR; foot `{n} spectating now` / `Tap to spectate!`; a rules icon. A finished card stays 60 s reading `{name} won!` | I §6.2 | P6 Tasks 4, 6 |
| WA-3 | Tournament card: format and size; name; `{n} friends entered` / `{n} matches in play`; `Tap to follow!` | I §6.3 | P7 Tasks 2, 13 |
| WA-4 | The list never reorders. Every 5 s it refreshes in place with score pop, slide, finish hop, and in and out animations | I §6.4–6.5 | P6 Task 6 |
| WA-5 | Tutorial tables are not listed (the appendix marks the web's rows "do not port") | I §13 item 13 | **None** by name (P6 Task 4) |
| WA-6 | Enter with `POST /api/spectate/{id}`; errors `You're playing at this table.` and `That game has ended.`; no seat is recorded, so there is no Resume | D1 §13.2 | P6 Tasks 5, 6 |
| WA-7 | The seat cycle turns the table to the next seat and sends `seat:{n}` | D1 §13.3 | P6 Tasks 5, 6 |
| WA-8 | When the table closes or the socket drops, follow the players: `POST /api/spectate-follow`, retried every 4000 ms, with toast `Following {names} to their next game` | D1 §13.4 | P6 Tasks 5, 6 |
| WA-9 | `Stop watching` in the menu calls `POST /api/spectate-stop` and goes to the Watch tab | D1 §13.4 | P6 Task 6 |
| WA-10 | Win chances are shown to spectators when `showOdds` is on | D1 §9.2 | P6 Task 6 |

### 6.7 Debug tools (Debug builds against a debug server only)

Nothing in this section exists on iOS. All of it is P8 Task 16 unless noted.

| ID | Requirement | Web spec |
|---|---|---|
| DB-1 | `Debug Table` / `You and seven bots` in Start a Game, via `POST /api/debug/bot-table` | D1 §10 |
| DB-2 | Settings rows `Preview the split recap` and `Show the welcome screen` | D1 §10 |
| DB-3 | Table-menu entries `End game: flip all cards`, `God mode: flip any card`, `Change a card's suit and value`, `Burn a card`, `Lock or unlock a card`, `Demo flag notification` | D1 §10 |
| DB-4 | A debug bar at top centre with the tool's name, a hint and `Done`; card presses go to the tool. The plan does not name the bar | D1 §10 |
| DB-5 | Card picker `Change this card`: four suits, thirteen ranks. The plan does not name the picker | D1 §10 |
| DB-6 | The `Free MMR!` emote on debug servers (P4 Task 11) | D1 §10 |

### 6.8 The table as drawn

The phone table's bones are right: geometry, column positions, slot sizes, hand tilts, pile rotations, the held card's offset, pile labels (`go-fish pile (N)`, `discards`), seat colours, drawing under the status bar with the top tags padded by the inset, and the peek, lock and burned marks all match C1. All 24 prompt lines and the action labels are the web's words. What follows is everything else.

**Built, and wrong or partial**

| ID | Requirement (what the web does) | Web spec | iOS today | Plan |
|---|---|---|---|---|
| TR-1 | The rules bar reads `{n} Rules in` / `play ({±n}pts)` from the player's own `modifier_counts` and the difference from face value | C1 §5.6 | **Wrong.** `TagViews.swift:32,57-62` reads `Rules` over the number of rules enabled at the table. In the simulator both bars say `Rules 9` | P2 Tasks 8, 11 |
| TR-2 | Turn labels: `Your turn`; `Their turn` never during the opening flips; `Up next` / `Up in N` only with three or more seats; `N left` in a Daily Puzzle | C1 §5.2 | **Wrong.** `TagViews.swift:178-187` keys on `decisionPlayer` and `nextUp` alone. In the simulator a two-seat table shows `UP NEXT` under Golfbot, and `THEIR TURN` during the opening flips | P2 Task 8 |
| TR-3 | The score shown is `scores` once the game is over, otherwise `effect_totals` | C1 §5.1 | **Wrong.** `TagViews.swift:86-90` always uses `effectTotals` | P2 Task 8 |
| TR-4 | Each score digit is a sticker: 4.8rem (3.6rem at three characters), ±2° tilt, 0.8rem paper edge, idle drift. `pts` is a 2rem sticker. Name-to-score gap 1rem | C1 §1.4 | **Wrong.** `TagViews.swift:116-137`: plain text at 4.0 / 3.2rem, no edge, tilt or drift; `pts` 1.6rem; gap 0.4rem | P2 Task 11 |
| TR-5 | The name is 1.6rem, clamps to two lines, breaks `Puzzle`/`Bot`, and the tag grows 2.24rem for a second line. Text is never shrunk to fit | C1 §1.4, §1.12 | **Wrong.** `TagViews.swift:117-122`: 1.5rem with `minimumScaleFactor(0.75)`; tag and column heights are fixed (`TableLayout.swift:82,88`). The same shrinking is on scores, ranks and the prompt | P2 Task 11 (the growth is not named) |
| TR-6 | The turn label is 800 weight 1.2rem, 0.03em tracking, `#fff`; `Up next` is black multiplied at 45 %; it fades and springs in and out | C1 §1.4 | **Wrong.** `TagViews.swift:144-150`: 1.1rem in `theme.paper` (dark text on dark themes), no `Up next` look, no animation | P2 Task 11 |
| TR-7 | On dark themes, side-action labels are `--on-bg` and score stickers are filled `--c2` with a `--c` stroke | C1 §0.2 | **Wrong.** `ActionButtons.swift:59` always uses `palette.ct`; `TagViews.swift:130` always the seat's `c` | P2 Task 11 |
| TR-8 | Card ink is `#333333` / `#f47979` on Original and Pool, `#70726c` / `#9c504c` on Poker and Focus, `#a2aca0` / `#d46c64` on Night Golf | C1 §2.4 | **Wrong.** `CardView.swift:108` uses `theme.black` / `theme.red`: `#000` on Original | P2 Task 10 |
| TR-9 | A face is the art, a blended edge layer, the marks, a rim, and two grain layers. The face box is 0.1rem larger than its slot on every side | C1 §1.7, §2.2–2.3 | **Partial.** `CardView.swift:107-145` draws the art and one text layer at slot size. The edge, rim and grain assets are in the catalog, unused | P2 Task 10 |
| TR-10 | Marks: padding 1.31 / 0.82rem, corner gap 1rem, rank tracking −0.06rem. The suit is a rough-edged sticker (15.5) without its shadow. The 6/9 bar is a roughened 7.6 × 1.8 mark that pushes the suit down 0.28rem | C1 §2.2–2.3 | **Wrong.** `CardView.swift:142-171`: 1.1 / 0.7rem, gap 0.35rem, a smooth suit path, the bar a plain rounded rectangle | P2 Task 10 |
| TR-11 | The lock sticker stays upright and fixed to the slot whatever the card's tilt | C1 §2.10 | **Wrong.** `CardView.swift:52-60` draws it inside the rotated card, so it lies sideways on the discard pile | P2 Task 10 |
| TR-12 | A move label is centred on its slot and never rotates with the card. 1.3rem, padding 0.3 / 0.9rem, radius 1.4rem, `#fff`, a hard 0.2rem shadow, scaling in over 0.25 s | C1 §2.7, C2 §4.3 | **Wrong.** `CardView.swift:205-215` puts it inside the rotated card (near 90° on the piles), at 1.2rem, 0.25 / 0.7rem, `theme.paper`, no shadow or animation | P2 Task 10 (the rotation is not named) |
| TR-13 | A selected card rests at scale 1.07, lift 0.8, 0.6rem higher, with a dashed outline inset −0.5rem that marches over 1.6 s. A target's outline is inset −0.6rem and pulses over 1.6 s | C1 §2.7, C2 §4.2–4.3 | **Wrong.** `CardView.swift:178-203`: insets −0.4 and −0.5rem, static, no pose | P2 Tasks 6, 10, 12 |
| TR-14 | An empty discard pile draws nothing | C1 §1.8, §2.7 | **Wrong.** `PileViews.swift:143-150` draws the burned-place outline | P2 Tasks 2, 10 |
| TR-15 | The gear's centre is 3.25rem below the top of the player's column | C1 §1.10 | **Wrong.** `TagViews.swift:160-175` clamps it to 3.5rem | **None** |
| TR-16 | The prompt is `#fff`, on one line, with a hard 0.25rem shadow and a 0.8rem arrow pointing up or down at `--tip-x` | C1 §8.2 | **Wrong.** `PromptView.swift:17-27`: `theme.paper`, shrinks to fit, no shadow, no arrow | P2 Tasks 9, 11 |
| TR-17 | Where the prompt stands: the opening hint 10 px above the player's first slot; an opponent's-turn prompt in the turn slot under their avatar; otherwise midway between the piles' bottom and the top of the player's panel | C1 §8.2 | **Wrong.** `TableLayout.swift:418-445` uses the gap midpoints and the top of the hand, about 0.5rem low. In the simulator the pill overlaps the discard pile and the hand | P2 Task 9 |
| TR-18 | A prompt on the opponent's side takes the shown opponent's colour when the decision is the viewer's | C1 §8.2 | **Wrong.** `TableView.swift:322` always uses the decision player's colour, so `Waiting for opening flips…` can appear in the viewer's own | P2 Task 11 (the rule is not named) |
| TR-19 | A spectator's prompt names `turnPlayer()`, which is `g.current` during a guess | C1 §8.1 | **Wrong.** `TablePrompt.swift:56` always uses `decisionPlayer` | **None** |
| TR-20 | Side actions: a 3.5rem icon box, 0.3rem gap, a 0.4 s pop on appearing, scale 0.9 when pressed | C1 §1.9 | **Partial.** `ActionButtons.swift:43-63`: 0.4rem gap, no box, no pop or press state | P2 Task 11 |
| TR-21 | Without a game the table draws nothing | C1 §12.3 | **Invented.** `TableView.swift:339-363` shows the table's name or `Golf` over `Waiting for players…` | Decide and record |
| TR-22 | The card back has no fill behind it; dash patterns come from the web | C1 §2 | **Invented.** `CardView.swift:100-103` fills `theme.fw`; dashes at `:89,184,199` are hand-picked | P2 Task 10 |
| TR-23 | Names always come from the server | — | **Invented.** Fallbacks `Player N` / `Player` and a `–` score (`TagViews.swift:85,90`, `TablePrompt.swift:45`, `CardNames.swift:44`, `ResultWords.swift:65`) | Decide and record |

**Missing**

| ID | Requirement | Web spec | Plan |
|---|---|---|---|
| TR-30 | Wide layout at 760 px and over: `u = min(W/620, H/860, 1.6)`, a 62rem board, and an action bar left of the table with all five buttons (disabled ones at 35 %). `Unit.wideTable` exists; the table never uses it | C1 §0.1, §1.11, C2 §1.6 | P2 Tasks 9, 11 |
| TR-31 | An avatar sticker (54, tilted −6° for the viewer and 174° for the opponent) peeks from behind each score tag | C1 §1.5 | P2 Tasks 9, 11 |
| TR-32 | The opponent's column holds a 3rem turn slot and a side row (streak, cycle) | C1 §1.6 | P2 Tasks 9, 11; P4 Task 16 |
| TR-33 | Solo tables show a streak flame (40) over the count, lit by heat, bumping when it rises | C1 §7 | P2 Tasks 8, 11 |
| TR-34 | Up to three rule stickers (36; tilts −13°, −4°, 16°; 0.6rem overlap) on the right of the rules bar. Rule icons, variants, 14 effect patterns, grouped stickers, and the active / one-move-away states | C1 §5.6, §6 | P2 Tasks 7, 11; P3 Task 19 |
| TR-35 | Changed digits roll: 380 ms, 60 ms per place | C1 §5.3 | P2 Tasks 8, 11 |
| TR-36 | Both of the viewer's tags pulse on their turn (0.9 s, to 93 % `--c`) | C1 §1.4 | P2 Task 11 (not named) |
| TR-37 | On the score tag: ` (rating)` after the name at rated tables; an offline marker `⌁`; a watcher badge (eye and count) | C1 §1.4, §5.1, §5.5 | P2 Tasks 8, 11 |
| TR-38 | The rules bar and the score tag are buttons (rules sheet; the player's stats), dimming to `brightness(0.96)` when pressed, spoken as `Name: N rules in play, +N points against the cards' face value. Open details.` and `Name: N points … . Open your stats.` | C1 §1.4, §5.7 | P2 Tasks 8, 11; P3 Task 19 |
| TR-39 | Pile cards have a resting shadow (`--rest 0.8`, `--base 0.3rem`); hand cards have none | C1 §1.8, §2.6 | P2 Task 12 |
| TR-40 | Focus theme shows one rank and suit, centred, upright, ×1.6 | C1 §2.3 | P2 Task 10 |
| TR-41 | High-contrast cards make diamonds orange and clubs blue | C1 §2.4 | P2 Task 10; P3 Task 12 |
| TR-42 | Card designs: picture and puzzle designs, worn by rule (a hand wears its owner's, the held card the current player's, the discard the viewer's own). `skins` is decoded and never drawn. The `ripped-5d` design tears open over 0.75 s on a face-up flip | C1 §2.5, §2.9 | P2 Tasks 2, 10; P5 Task 12 |
| TR-43 | One transform stack per card (translate, tilt and lean, scale, 60rem perspective, flip at 90°) and a sheen of opacity `min(0.24, tilt/80)` | C1 §2.6 | P2 Tasks 6, 12 |
| TR-44 | The motion engine: eight springs per slot on a 4 ms sub-stepped integrator; a table scene keyed per slot so that only changes animate | C1 §3.2–3.3, §4.1–4.2 | P2 Tasks 2, 3 |
| TR-45 | Flips (lift, scale 1.1, kick, 170 ms settle); flights of `min(560, 300 + 0.55·px)` ms on an arc with a 0.8 landing pop; pops at 1 / 0.8 / 0.7 / 0.45 / 0.3 | C1 §4.4–4.6 | P2 Tasks 4, 6, 12 |
| TR-46 | What a new state animates: pile rules A–D and hand rules H1–H5; the deal of 12 flights 45 ms apart; how long the table is busy | C1 §4.7–4.8, §4.12 | P2 Tasks 5, 6, 12 |
| TR-47 | A burned card burns away over 1250 ms; a burned place's dashes fade in over 0.4 s; a discard burn is shown from `last_burn` | C1 §4.11, §2.10, C2 §15.4 | P2 Task 13 |
| TR-48 | A peeked card turns over with the ordinary flip, then rests at 0.72 with an eye (the resting look is built) | C2 §15.3 | P2 Tasks 5, 6 |
| TR-49 | A remount animates nothing unless in the opening flips; unrelated redraws never restart an animation | C1 §12.1, §12.4 | P2 Tasks 5, 12 |
| TR-50 | Pool's two caustics layers drift over the whole table | C1 §0.2, §1.13 | **None** |
| TR-51 | With `Show tooltips` off, the viewer's prompts become `Final turn` or nothing, and move labels and the drag note hide. During a bonus swap, trade, Socialism, peek, lock or burn they show whatever the setting | C1 §8.1, C2 §4.3–4.4 | Labels: P2 Task 10. The prompt rule: **None** |
| TR-52 | The prompt pops (0.4 s) on new text and glides (0.45 s) to a new place | C1 §8.2 | P2 Task 11 |
| TR-53 | Fog of War: smoke over six places, no number on the opponent's tag, a card back for their held card, still smoke under Reduce Motion, clearing at the reveal. Read `game.fog`, never the phase | ROADMAP §3 | P2 Task 18 |
| TR-54 | Puzzle tables: `N left` on both tags; a Rule Puzzle's hint line and difficulty ring; the first-puzzle tooltip by the gear; Puzzle Rush's bar, clock and standings in place of the opponent | C1 §15 | P2 Task 8; P6 Tasks 9, 11, 14, 15 |
| TR-55 | Tinted card designs on debug servers | C1 §2.9 | **None** (P2 Task 2 leaves them out on purpose) |

### 6.9 The table as played

The P1 table is played by tapping only. The six behaviours settled in ROADMAP §4 are built: flips and draws retried up to three times, `Can't reach Golf. Check your connection.`, the socket retried every 1.8 s, moves sent while it is down, equal-version updates taken whole, and the server's refusal shown. Two of them differ in detail from the web (TP-6, TP-13).

**Built, and wrong or partial**

| ID | Requirement (what the web does) | Web spec | iOS today | Plan |
|---|---|---|---|---|
| TP-1 | With `Confirm moves` on (the default), Swap, Discard, tap-then-tap and Socialism's swap are staged and wait for Confirm | C2 §1.7, §3.2, §15.2 | **Wrong.** `TableStore.swift:162-197` sends each at once | P2 Task 14 |
| TP-2 | A double-tap is a second press down within 400 ms of the first tap's lift. A card with no other move flips on that second press down | C2 §3.1, §3.3 | **Wrong.** `TapRules.swift:35,83-88` measures lift to lift and sends on the second lift | P2 Task 15 |
| TP-3 | A second tap counts as a double-tap only if the card can flip; otherwise it is an ordinary tap and is remembered again | C2 §3.1 | **Wrong.** `TapRules.swift:84-91` uses up the pair either way | P2 Task 15 |
| TP-4 | A refused play leaves the selection cleared | C2 §3.2, §5.2 | **Wrong.** `TableStore.swift:179-181` restores it (P1 chose this; see 8.1) | **None** |
| TP-5 | A quick second tap after peeking at your own card flips it (a web quirk) | C2 §3.2 | **Wrong.** `TableStore.swift:164` forgets the tap after a pick | **None** |
| TP-6 | The 409 retry applies to flips and draws sent as flips. The Draw button and drag-to-draw are not retried | C2 §5.4 | **Wrong.** `MoveDeriver.swift:109-114` and `MoveSender.swift:35` retry every draw | **None** |
| TP-7 | A move is resent only if the player is still at that table | C2 §5.2 | **Wrong.** `MoveSender.swift:33-39` resends without checking | **None** |
| TP-8 | The pinned card is selected again on every draw of `revealed` and `drawn_revealed` | C2 §3.4, §4.1 | **Partial.** `TableStore.swift:131-135` pins only after the player's own flip answers, so nothing is pinned after a resume or after an ability | **None** |
| TP-9 | A bonus swap offers every card in `table_refs`, locked cards and burned places included. The server refuses on Confirm: `A locked card, or an empty place, can't be swapped.` | C2 §1.3, §15.5 | **Wrong, on purpose.** `Destinations.swift:36` and `MoveDeriver.swift:57-73` filter them out | P2 Task 21 only records it |
| TP-10 | Every button ticks `tap` and needs a clean tap: the same control, at most 12 px of travel | C2 §12, §13.23 | **Partial.** Action, rank and save-switch buttons are plain `Button`s, not `StickerButton` (`ActionButtons.swift:45-63`, `ChoiceDialog.swift:76,103`) | Haptic: P2 Task 17. The clean-tap rule: **None** |
| TP-11 | A tap out of turn, or outside `legal.pick`, nudges the card (a 0.3 pop) | C2 §3.2 | **Partial.** `TableStore.swift:156` sets `nudged`; no view reads it | P2 Tasks 6, 15 |
| TP-12 | A queued flip waits visibly primed; a replaced one is laid back | C2 §3.3 | **Partial.** The queue exists (`TableStore.swift:114-116`); nothing is shown | P2 Task 15 |
| TP-13 | A dropped socket is retried every 1800 ms, and a background task holds it for as long as iOS allows | C2 §5.7, DESIGN §9.3 | **Partial.** `TableConnection.swift:199` does not retry while inactive; there is no background task | **None** |
| TP-14 | A refused handshake is retried; a table that has gone sends the player home quietly | C2 §5.7, DESIGN §9.3 | **Wrong.** `TableConnection.swift:194-196` goes home with the invented toast (HM-9) | **None** |
| TP-15 | While a void offer is pending, the table says so (RS-22) | C2 §10.4 | **Wrong.** `TableStore.swift:113,172,190` stops all input and nothing says why | P3 Task 19 |
| TP-16 | With a card drawn, VoiceOver's pile element means the drawn card | C2 §2.2 | **Wrong.** `PileViews.swift:65,77-87`: labelled `Go-fish pile` with the pile's actions, but activating it plays the held card | **None** |
| TP-17 | VoiceOver actions behave as the sighted path: staged under Confirm, with focus moving to `Confirm: …`. The score tag reads "You, 14 points, your turn" | DESIGN §7.7 | **Partial.** `HandViews.swift:72-95` sends at once; `TagViews.swift:154` reads `{name}, {score} points` | P2 Task 19 |

**Missing**

| ID | Requirement | Web spec | Plan |
|---|---|---|---|
| TP-20 | One pointer machine for the whole table: down, move, up, cancel. A press squishes the card to 0.95. A lost lift is cancelled by the next press; a second finger is ignored | C2 §2, §2.2, §13.1–3 | P2 Tasks 15, 16 |
| TP-21 | A drag starts at 7 px: scale 1.14, lift 1, kick 2.4, haptic `grab`, selection cleared. Any card that is not empty lifts (an opponent's, out of turn, a spectator's, a locked one) and springs back | C2 §2.3 | P2 Tasks 15, 16 |
| TP-22 | The card chases the finger on springs of 520 / 34; it leans `clamp(v × 0.02, ±20°)` and stands upright 70 ms after the finger stops | C2 §2.3 | P2 Tasks 3, 15, 16 |
| TP-23 | A target is hot when the finger is in its box or the card's centre is within 0.62 × its longer side; the nearest wins; kick 1.2 and haptic `snap`. A hot target has a solid `--p3` ring, a `rgb(255 203 32 / 0.3)` fill, ×1.06, and its label ×1.15 | C2 §2.4, §4.3 | P2 Tasks 10, 15 |
| TP-24 | A drag note sits 6 px above the card in the viewer's colour: the move's label, or `release to draw`. The go-fish pile dragged more than 44 px and released draws, and is never staged | C2 §2.5–2.6 | P2 Tasks 15, 16 |
| TP-25 | A drag that ends on no target with under 30 px of travel in under 280 ms is still a tap | C2 §2.6 | P2 Task 15 |
| TP-26 | A drop with Confirm off: haptic `drop`; the card holds at its drop pose (1.04) and is the flight's origin; it springs back on refusal. A drop while the table is busy springs back with no toast | C2 §2.6, §5.3 | P2 Tasks 5, 15, 16 |
| TP-27 | The moves a drag may make are fixed when it begins; a stale drop is sent with the current version and the refusal toasted | C2 §13.7–8 | P2 Task 15 plans to ask again at the drop, **which contradicts the web**. Settled 25 December 2026: the plan now follows the web. |
| TP-28 | Mouse hover tilts a card up to ±10° and scales it 1.06 (if it can act) or 1.02 | C2 §2.8 | P2 Task 16 |
| TP-29 | Priming a flip: face to 140°, lift 1, scale 1.1, kick 2.2; 92° while the request is out; back to 180° on refusal. Under Beggars the flipped card waits tipped at 140° while the opponent guesses | C2 §3.3, §13.16 | P2 Tasks 6, 15 |
| TP-30 | Select, deselect and the pinned card pop at 0.45; other taps while a card is pinned pop at 0.3 | C2 §3.2 | P2 Tasks 6, 15 |
| TP-31 | Staging a move: every mover travels to where the move leaves it, turned to that place, at 1.04 with lift 0.8; haptic `snap`. The plan covers discard, both kinds of swap, and a burned place | C2 §6.3–6.4 | P2 Tasks 14, 16, 17 |
| TP-32 | Undo (`delete.left.fill` 30, left of the go-fish pile) and Confirm (`checkmark.circle.fill` 30, right of the discards, spoken `Confirm: {label}`) pop in over 0.16 s. The side buttons hide while a move is staged. Confirm gives haptic `drop`; movers are released on refusal | C2 §1.6, §6.5 | P2 Tasks 11, 14, 16, 17 |
| TP-33 | Score preview: `POST …/preview` unless `score_preview` is false; kept only if the move is still staged and the version unchanged; errors swallowed. The score tag shows the previewed total and the rules bar `New score: {total}pts` / `{count} Rule{s} ({±delta}pts)`, new stickers first. The endpoint is defined and never called. A staged Socialism swap gets a 422 and shows no new score | C2 §6.6 | P2 Tasks 8, 11, 14 |
| TP-34 | A staged move is called off by: any press on the table except Confirm or a rules tag, a higher version, a status other than `playing`, staging another, turning the preference off, results, and the move clock running out. An equal version does not call it off, and nor does opening a rules sheet | C2 §6.7, §13.26, §16 | P2 Tasks 14, 15, 16 |
| TP-35 | Any failure returns the card to where it was | C2 §5.4 | P2 Tasks 14–16 |
| TP-36 | When results come up, staged, carried and held-under-finger cards are all set down | C2 §13.10 | **None** by name (nearest: P2 Task 15) |
| TP-37 | Haptics, by name: `flip` at the gesture; `grab` on lift; `snap` on a hot target and on staging; `drop` on a drop and on Confirm; `turn` (`[18, 70, 18]`) once per turn that comes to the player, and again after an opponent's ability; a deal flurry of 12 ticks, 7 ms each, 45 ms apart, after 380 ms; `win` / `lose` / `tie` once at the results; a plain `tap` on a card. None with the `Haptics` preference off. `Haptics.swift` has only `tap()` and `selection()`, and nothing on the table calls it | C2 §12 | P2 Tasks 12, 15, 17; P3 Tasks 1, 18 |
| TP-38 | Six Beggars toasts, such as `Beggars: {name} guessed {a rank} for {whose}. It was {a rank}.` | C2 §15.8, C1 §4.9 | P2 Task 17 |
| TP-39 | `X-Golf-Client` on every request; a 426 shows a blocking "Update Golf" page | DESIGN §9.4 | P8 Tasks 13, 19 |
| TP-40 | VoiceOver: opponents' moves and prompts announced from `last_move` and `message`; a fixed reading order of prompt, own hand, piles, their hand, tags, buttons | DESIGN §7.7 | P2 Task 19 |
| TP-41 | Hardware keyboard: Escape, Delete and Backspace undo a staged move; Enter confirms, or ends the turn when that is legal; card slots are focusable, Space or Enter is a tap, two within 400 ms flip; focus rings appear only after a key press | C2 §11 | P8 Task 8 |
| TP-42 | Controller: A taps, LB flips, RB swaps, X discards, Y draws, LT shows the next opponent; a card is carried with the trigger (well 0.5 × the longer side, release at ×1.3, lean ±18°) | C2 §7 | P8 Tasks 1–5, 7 |
| TP-43 | Rule Draft: an overlay over the table; tapping a rule sends `draft_pick` at once. Today taps are dead under a draft and there is nothing to pick from | C2 §17.2 | P6 Task 13 |
| TP-44 | The Tutorial's one-move steps refuse other moves with haptic `lose` and a 360 ms shake of the coach | C2 §17.1 | P3 Tasks 20, 21 |
| TP-45 | Pass & Play and watching at the table: the hand-over hold; a spectator views from the watched seat, sends `seat:{n}` on opening, and follows the players when the table closes | C2 §5.5, §5.7, C1 §3.4 | P6 Tasks 5–8 |

### 6.10 Results, choice dialogs, the rules sheet and the table menu

**Built, and wrong or partial**

| ID | Requirement (what the web does) | Web spec | iOS today | Plan |
|---|---|---|---|---|
| RS-1 | Results wait 750 ms and until flips, flights and burns are at rest, plus 350 ms. They fade out over 0.22 s when the next game is dealt | C1 §10.1, C2 §13.27 | **Partial.** `TableView.swift:77-85`: a fixed 750 ms; they vanish | P3 Tasks 17, 18 |
| RS-2 | The result word is 5rem sticker letters with a sag per letter and a win, lose or draw animation. `You Lose` is filled `--sad` (`#8b80c4`) | C1 §10.4 | **Wrong.** `ResultsView.swift:84-92,217`: one `StickerText` at 4.8rem, still, in `theme.p4` although `theme.sad` exists | P3 Tasks 17, 18 (the colour is not named) |
| RS-3 | The small line is paper text inside a 0.225rem rounded `--black` outline, 0.9rem lower under a loss | C1 §10.4 | **Wrong.** `ResultsView.swift:93-96`: plain text | P3 Task 18 |
| RS-4 | The panel is `100vw − 2.4rem` wide up to 50rem, pads by the safe areas, scrolls, and springs in over 0.5 s. The scrim blurs 3 px and fades in over 0.4 s | C1 §10.3 | **Wrong.** `ResultsView.swift:33,122-123`: 44rem at most, no entrance, no scroll, a flat scrim | P3 Task 18 |
| RS-5 | Tiles in an auto-fit grid (9.6rem minimum, 0.6rem gap); points as 3.6rem sticker digits with `pts` at 1.5rem; the series line 700 weight 1.4rem at full opacity | C1 §10.5 | **Wrong.** `ResultsView.swift:126-157`: a row with a 0.8rem gap, plain 3.4 / 1.4rem text, the series line 1.3rem at 0.85 | P3 Task 18 |
| RS-6 | Players who did not win show their avatar (16); between games a ready tick or hourglass; a star by the viewer's name | C1 §10.5 | **Missing.** `ResultsView.swift:132-151` shows a trophy only | P3 Task 18 |
| RS-7 | The main button answers at once and waits up to 8000 ms for a move in flight; once pressed it holds in and breathes. `Accept` / `rematch` is a two-line 1.7rem label spoken `Accept rematch` | C1 §10.5, C2 §17.4 | **Wrong.** `ResultsView.swift:175-200` disables the button while sending, so the tap is lost | P3 Task 18; P4 Task 10 |
| RS-8 | A tap beside the panel sets it aside. The set-aside `Results` button is small (4.8rem, 1.6rem type), centred 57 % down | C1 §10.3, C2 §17.4 | **Wrong.** `TableView.swift:95-122`: only `View` sets it aside; the button is full size at 50 % | P3 Task 18 |
| RS-9 | A closed panel's `Back to menu` carries a tilted `house.fill` 28, and the panel has a hard shadow | C1 §10.3 | **Partial.** `ResultsView.swift:51-78`: neither | P3 Task 18 |
| RS-10 | With no main button (a tournament) the row is `Return` and `View`, 5rem apart | C1 §10.5 | **Wrong.** `ResultsView.swift:164-212`: `Quit` and `View`, 1rem apart | P7 Task 7 |
| RS-11 | Beggars and Fantastic 4 dialogs: the shade blurs 3 px and fades 0.2 s; the card pops 0.4 s with a hard shadow; labelled `Beggars rank guess` / `Arrange four of a kind`. Rank stickers are 3.8rem (5.6rem minimum height) with idle drift and a press scale. Fantastic 4's choices are 4.8rem high, radius 1.6rem, 2rem type, and `Keep layout` is a small button | C1 §10.8 | **Wrong.** `ChoiceDialog.swift:28-54,85-94,170-184`: a flat scrim, no animation, shadow or label; ranks at 3.4 / 5.0rem, still; all four Fantastic 4 buttons full size | **None** |
| RS-12 | The save switch is a `c-p4` button at 1.5rem with a `snap` haptic, announced as a switch. Its value outlives the dialog and the table: left on, it is still on at the next game's first guess | C1 §10.8, C2 §1.8 | **Wrong.** `ChoiceDialog.swift:12,103-142`: a custom box at 1.4rem, no haptic, no switch trait; the value dies with the dialog | Haptic: P2 Task 17. The rest: **None** |
| RS-13 | The table menu's header is the table's name over a line such as `Game 1 · Play until you leave`. Rows: `Rules & scores`, `How to play`, `Copy invite link` (toast `Invite link copied.`), `Void game & end series early`, `Leave table`; then the `Preferences` rows | C2 §10.1–10.2 | **Wrong.** `TableView.swift:129-166`: titled `Table menu`, with the name or an invented `Solo table`, and `Leave table` only | P3 Tasks 12, 19 |
| RS-14 | Leaving asks first. A guest in Practice is asked `Sign in to keep your streak`; a rated or tournament table gets `Leave table?` with the MMR wording | C2 §10.3 | **Wrong.** `AppModel.swift:107-121` leaves unasked, so a guest's streak goes without a word. P3 Task 16 plans stand-in copy (`You are playing as a guest, so your streak will be lost.`) until P5 Task 15. Settled 25 December 2026: the plan now follows the web. | P3 Task 16; P5 Task 15 |
| RS-15 | An unreadable update from a newer server | — | **Invented.** `TableView.swift:365-393` shows `This table needs a newer version of Golf.` with `Leave table`. The designed answer is TP-39 | P8 Task 13 |

**Missing**

| ID | Requirement | Web spec | Plan |
|---|---|---|---|
| RS-20 | Points graph on the results: three views, end tags, a scrub read-out; it narrows to fit short screens. Win, lose and tie haptics once per result | C1 §10.3, §10.6–10.7 | P3 Tasks 17, 18 |
| RS-21 | A closed Quick Play or Rule Draft table shows `Exit` and `Play again`; a tournament shows `Back to the bracket`. An emote tab and drawer sit under the panel, with reactions above the tiles | C1 §10.3, §10.5 | P4 Tasks 10, 12; P7 Task 7 |
| RS-22 | Void offer dialog `Void game & end series early?`: a 30 s countdown rewritten every second; `Decline` / `Accept` for the other player only; Escape ignored. Only the store calls exist | C2 §10.4 | P3 Task 19 |
| RS-23 | Rules sheet: opens from either rules bar, the menu, a player's button inside the sheet, or the stats sheet's rules chip. Rebuilt in place on every update, with scroll remembered per table and player. A toggled card glides 520 ms and the others 380 ms | C2 §9.1–9.2 | P3 Task 19 (scroll memory is not named) |
| RS-24 | Rules sheet contents: `{n} rules in play` (with ` · House rules`); a tally of `Face-up cards`, effect rows, `Active score` / `Final score`; buttons for the other players; cards ordered active, near, rest; a `Match` tally; `Turn order · {n} decks`; a footer of the last move or `Face-down cards are not counted until the game ends.` | C2 §9.3 | P3 Tasks 3, 19 (the last three blocks are not in its tests) |
| RS-25 | A rule card: icon 30, `active` / `one move away` pills, variant chips, a `View` eye with examples (`Your current cards` first), its open state kept per player and rule. Effect strings split into a name and an amount, each with a sticker | C2 §9.4–9.5 | P2 Task 7; P3 Tasks 3, 19 (open-state memory is not named) |
| RS-26 | Solo, before the first flip: a checkbox per rule sends `set_rule`; hint `You can change rules until you flip your first card.`; groups `In-Play` / `Not In-Play`. `Move.setRule` exists with no screen | C2 §9.6 | P3 Task 19 |
| RS-27 | Either score tag opens that player's profile sheet, with the series block | C2 §9.7 | P3 Task 19; P5 Task 9 |
| RS-28 | Rules-sheet extras: `Puzzle rules` with add-on checkboxes at a rule puzzle; Rule Draft's half-rule cards `J-J: bonus swap` / `Q-Q: bonus swap` | C2 §9.3 | P6 Tasks 11, 13 |
| RS-29 | Menu extras: puzzle rows (`How puzzles work`, `Skip to another puzzle`, `Restart the puzzle`); the spectator list with `Stop watching` | C2 §10.1 | P6 Tasks 6, 11 |
| RS-30 | The lobby's rules sheet: titled with the table's name, `{n} rule(s) in play` plus ` · House rules`, a card per rule, or `Base scoring only — no optional rules.` | D1 §2.9 | P4 Task 3 |

### 6.11 Many players, emotes and the move clock

Nothing in this section exists on iOS beyond a stateless rule for which opponent to show (`TableView.swift:395-403`) and the store's `emote` call.

| ID | Requirement | Web spec | Plan |
|---|---|---|---|
| MT-1 | Tables of up to 32: the opponent shown resets when the turn changes, and a manual choice holds until then. Today a target on an opponent who is not shown cannot be reached at a table of three or more | C1 §3.5, C2 §8.1, §13.14 | P4 Tasks 15, 16 |
| MT-2 | Swiping the opponent's side: starts at 7 px, locks to an axis, follows 1:1; commits on a flick over 0.35 px/ms or past 30 % of the width; settles in 170 + 250 × fraction ms. With reduced motion, more than 24 px switches with no slide. A click within 200 ms of a swipe's end is swallowed. A sideways pull on an opponent's card with no moves is a swipe | C2 §8.2–8.3 | P4 Tasks 15, 16 |
| MT-3 | The side slides with a ghost (opacity and a 4 px blur crossing over). A cycle button in the next player's colour, with their name on two arcs and arrows that spin 360° in 620 ms; a `{name}'s turn` callout that jumps to that player. Trackpad: starts at 6 px, commits at 35 %, one turn per scroll | C1 §5.8, §11, C2 §8.4–8.5 | P4 Tasks 15, 16 |
| MT-4 | Selection survives changing opponent, so two opponents' cards can be bonus-swapped | C2 §4.1 | P4 Tasks 15, 16 |
| MT-5 | Emote button (`text.bubble.fill` 44) under the gear; a tray with a strip of faces, a mute bell and two rows of sayings; the player's own bubble appears at once for 4000 ms; mute persists in `golf-mute-emotes`; the tray's scroll is kept 3000 ms | C1 §1.10, §9.5, C2 §10.5, D1 §3 | P4 Tasks 11, 12 |
| MT-6 | Bubbles beside avatars for 4 s; tooltips for players off screen; spectators' bubbles at the screen's edges; bubbles in lobbies | C1 §9.1–9.4 | P4 Tasks 11, 12 |
| MT-7 | The emote bar's editor: boxes `Emote Bar` and `Unequipped Emotes`; note `Tap to add or swap, hold and drag to reorder.`; a 220 ms hold to drag; locked emotes blurred. It moves to the You tab | D1 §9.4 | P4 Task 13; P5 Task 16 |
| MT-8 | The 90 s move clock: the client counts `clock.left` down every 250 ms; from 15 s the name tag flashes `{n}s left!`; the wide layout has a standing clock; a forced move toasts `Out of time: your move was made for you`, once, to that player | C1 §5.9, C2 §16 | P4 Task 14 |
| MT-9 | A friends panel to the right of a wide table (900 px and over, landscape) | C1 §16.1 | P4 Task 17 |
| MT-10 | A queue badge at the top of the player's column while queued | C1 §1.10 | P4 Task 6 |

### 6.12 The design system

Tokens, the five themes, typography, the sticker and its rough edge, icons, backdrops, idle drift and the toast are built and verified. The built screens use them properly: no system fonts, colour literals, raw sizes or native controls were found in `GolfFeatures` or `GolfTable`. The gaps are shared components that do not exist yet, so screens hand-roll them.

Of the 24 shared-component sections in B §5, four have a Swift type, and three of the four that `PARITY.md` calls verified are incomplete.

| ID | Requirement | Web spec | iOS today | Plan |
|---|---|---|---|---|
| DS-1 | Buttons in every size and state: small (4.8rem), menu row (5.6rem, left-aligned), start (6.4rem), panel action; hover lift; armed (`Sure?`); pending (breathing); dimmed; offline / locked at 0.5; a disabled close button at opacity 0.6 | B §5.3 | **Partial.** `StickerButton` has the full size, sub line, badge, close and icon forms. A disabled close button uses the ordinary 0.35 / 0.65 look | Sizes: P3 Task 6. Hover: P8 Task 9. Pending, dimmed, offline / locked, close at 0.6, a shared armed style: **None** |
| DS-2 | Page head: logo, queue slot, a red dot on the gear, an extra slot (`.page-extra`) | B §5.2 | **Partial** (see SH-3) | P3 Tasks 5, 13; P4 Task 6. `.page-extra`: **None** |
| DS-3 | Sheets take a colour per sheet, a two-line title (`.sheet-sub`), section headings, a form with no Close, and the profile layout | B §5.15 | **Partial.** `SheetHost.swift:76-78,93,211-221` is always the context palette with a title only. P5 Task 11 needs a purple sheet with no Close and P3 Task 19 seat-coloured sheets | **None** (no task changes `SheetHost`) |
| DS-4 | Every scrim blurs what is behind it by 3 px | B §5.15, §11 | **Missing** at all four: `SheetHost.swift:109-120`, `TableView.swift:368`, `ChoiceDialog.swift:29-30`, `ResultsView.swift:33-39`. `PARITY.md` defers it to a milestone that no longer owns it | **None** |
| DS-5 | Modal: 37rem card, a hard 0.4rem shadow, a 0.4 s pop, a corner close. Dialog cards for leave, invite, sign-in and void | B §5.15–5.16 | **Missing.** Hand-rolled three times (results, choice dialog, the newer-version overlay) | P3 Task 6 (no task names reworking `ChoiceDialog.swift`) |
| DS-6 | Fields, picker fields, the info sticker with its unfolding hint, chips, panels, pills and value bubbles, toggles and check rows, list rows and tables, the expanding box, notes and loading lines, links, the labelled box, a player's row, the selector strip, badges and corner pills, theme rows | B §5.4–5.12, §5.14, §5.20–5.24 | **Missing**, every one | P3 Tasks 5, 6 |
| DS-7 | Scrollbars are a pill thumb in `--scroll-thumb` | B §5.13 | **Wrong.** Indicators are hidden (`PageScaffold.swift:128`, `SheetHost`). P3 Task 5 says "Scrollbars are the system's"; neither choice is in `PARITY.md` | Decide and record |
| DS-8 | Banners over every page: queue pill, invitation, record pills. B §5.18 also describes a flag pill that H says the web removed | B §5.18 | **Missing** | P4 Task 6; P5 Task 6; P6 Tasks 12–15. The flag pill: settle which appendix is right |
| DS-9 | Focus rings and the controller's cursor | B §5.19 | **Missing** | P8 Tasks 4, 7, 8 |
| DS-10 | 47 named animations. Built: sheet rise, toast in and out, idle drift, caustics. Not built: page-in, pop, scrim fade, row staggers, badges, the pill set, march and the pulses, results letters, hint and collapse | B §7.1 | **Partial** | P2 Tasks 11, 12; P3 Tasks 4–6, 11, 15, 18; P4 Task 6. Row staggers on history, boards and open tables, and pending-breathe: **None** by name |
| DS-11 | Reduce motion is the device's setting or the Settings switch, as one flag that every motion reads | B §7.5 | **Partial.** Device setting only; `StickerPress` does not read it | P3 Tasks 1, 2, 12 |
| DS-12 | Haptics as named kinds (tap, grab, snap, drop, flip, turn, win, lose, tie, point, the deal flurry), gated by the `haptics` preference | B §11.1 | **Partial.** `Haptics.swift` has `tap()` and `selection()`; no gate | P2 Task 17; P3 Task 2 |
| DS-13 | `…` is always SF Rounded Bold in Seurat text | B §3.1, §11 | **Partial.** Only inside `StickerText`; plain text such as `RootView.swift:62-64` draws Seurat's own | **None** |
| DS-14 | The launch line is 1.6rem in `--on-bg2` and fades in over 0.25 s | B §5.12 | **Wrong.** `RootView.swift:62-64`: 1.8rem in `theme.onBg`, no fade | P3 Task 5 (details not named) |
| DS-15 | The toast's close mark ticks `tap` and follows the 12 px press rule | B §5.17 | **Partial.** `ToastHost.swift:271-282` uses a private style | **None** |
| DS-16 | Sheet notes balance their lines | B §11 | **Missing** | **None** |
| DS-17 | Safe-area insets are counted once | B §1.4 | **Suspect, not confirmed.** `PageScaffold.swift:119-120`, `SheetHost.swift:201-204` and `ToastHost.swift:41-47` add the inset inside a reader that already sits within the safe area, and `SheetHost.swift:131` takes 86 % of the safe-area height rather than the screen's. This was read from the code; no reference picture of a page, sheet or toast exists to check it against | **None** |
| DS-18 | A phone on its side gets the wide layout (an owner question in B §14.3; DESIGN O5 says portrait only) | B §13, §14.3 | **Differs.** `Info.plist:58-61` is portrait only on iPhone | Record in `PARITY.md` |
| DS-19 | Accessibility: four-colour suits default from Differentiate Without Color; Dynamic Type on reading pages (the hook `scalesWithDynamicType` exists and is never used); Reduce Transparency removes blurs; 44 pt hit areas | DESIGN §12 | **Missing** | P2 Task 10; P8 Task 17 |

### 6.13 Play with Friends and the waiting room

Routes exist for listing, hosting, joining and reading a table (`Endpoint.tables`, `.host`, `.join`, `.table`); nothing calls them. No screen exists.

| ID | Requirement | Web spec | Plan |
|---|---|---|---|
| LB-1 | `Open Tables` with `Refresh`: tournament rows, then table rows; empty text `No open tables yet.` / `Host one and invite a friend!`; pinned buttons `Host a Table`, `Host a Tournament`, `Pass & Play`. No polling | D2 §3.1 | P4 Task 2; P6 Task 8; P7 Task 9 |
| LB-2 | Table row: host's avatar, name, `{host} · {p}/{c} players · {length}` plus the status when not open (`playing`, `round over`, `finished`, `waiting`); blue when open, green otherwise | D2 §3.1 | P4 Task 2 |
| LB-3 | Review and join: pills `Hosted by {name}`, length, `{p}/{c} players`, the rules chip; the wheel and name only without a profile; `This table is full or already playing.` with `Join Table` disabled; an unknown table toasts `That lobby is no longer available.` | D2 §3.2 | P4 Task 2 |
| LB-4 | Joining saves the name, asks before leaving another table, and toasts every refusal, such as `This lobby is full or already playing.` and `Your Classic match is starting. Please wait a moment.` A 1v1 joiner lands on the dealt table; a larger table's joiner in the waiting room | D2 §3.3 | P4 Task 2 |
| LB-5 | Waiting room, shown whenever a seated table has no game: pills; `Invite Link` with `Copy` (toast `Invite link copied.`); a row per seat (`Host` / `Player {n}` · `connected` / `seat open` / `offline`); hint `The host starts once at least three players have joined.` or `The game starts automatically when a friend joins.`; Back leaves. The host has `Invite a Player` and, at a larger table, `Start Game` (disabled under three players). Today the table view assumes a game (TR-21) | D2 §3.4 | P4 Task 3 (adds a system share button the web lacks) |
| LB-6 | Guards before giving up a seat: joining, accepting, hosting, re-queueing and Back in the waiting room ask first where leaving costs something. An answer that arrives after the server has moved the player elsewhere is dropped | D2 §3.6 | P3 Task 16; P4 Tasks 2, 4; P7 Task 6 |
| LB-7 | Emotes in a waiting room: a chat button on the player's own row; the bubble beside the sender's name for 4000 ms | D2 §3.7 | P4 Tasks 11, 12 |
| LB-8 | The absence rules are shown where they bite: 180 s without a connection forfeits a Ranked or tournament match and closes a Quick Play or Rule Draft table; the move clock runs while the app is suspended | D2 §4.2 | P4 Task 14; P7 Task 7; P8 Task 14 |
| LB-9 | After a game ends at the player's table, flags are fetched 700 ms later and the boards 900 ms later, silently | D2 §4.5 | P5 Tasks 4, 10 |
| LB-10 | Any home tab opened while seated closes the socket and keeps the seat | D2 §11.1 | P3 Task 4 |

### 6.14 Accounts

Nothing in this section exists on iOS. `Session` does not read `csrf_token`, `player_id`, `google_client_id`, `google_nonce`, `account.id` or `preferences`.

| ID | Requirement | Web spec | Plan | Blocked by |
|---|---|---|---|---|
| AC-1 | The account button's three states: `Sign in` / `Keep your stats and add friends`; `Choose your unique name` / `Your games are kept under it`; `@{unique_name}` / `Your account` | D2 §5.1 | P5 Tasks 15, 16 | Google client ID |
| AC-2 | Google sign-in: the ID token (audience the server's client ID, nonce from the session) posted with the CSRF token; the device's name and avatar kept unless the account has a saved name; toast `Signed in as @{unique_name}`; a new account goes to the unique-name sheet. Every refusal toasted, such as `Leave your current table before signing in.` | D2 §5.2 | P5 Task 15 | Google client ID. Unverified: that the iOS SDK can carry the server's nonce and audience (D2 §17 item 14) |
| AC-3 | Signing in from a guest's Play Solo moves the game and streak to the account, finishes the interrupted leave, and toasts `Your solo game and streak are saved.` | D2 §5.2 | P3 Task 16; P5 Task 15 | Google client ID |
| AC-4 | Unique-name sheet: `Choose your unique name`; hint `3–12 letters, numbers or underscores (no emoji). Names are lowercase and unique.`; `Save unique name`; five error lines | D2 §5.4 | P5 Task 15 | A signed-in account |
| AC-5 | Account sheet with `Sign out` (red, no confirmation); seated, it toasts `Leave your current table before changing sign-in.` | D2 §5.4 | P5 Task 15 | A signed-in account |
| AC-6 | Profile form on You: the wheel; `Your Display Name` (12 at most); saved 700 ms after typing stops, on Return, and when the wheel settles; `Saved` for 1.8 s | D2 §5.3 | P5 Task 16 | — |
| AC-7 | Sign in with Apple, and Delete account (iOS only; App Review 4.8 and 5.1.1(v)) | DESIGN §11.1, §13 | P5 Task 17; P8 Tasks 21, 22 | Server parts S2, S3; an Apple developer account |
| AC-8 | The time zone is sent again after signing in, or the night and morning flags cannot count for that account | H §7.2, §18.10 | Launch: P3 Task 22. After sign-in: **None** | — |

### 6.15 Records: history, boards, stats, profiles

Nothing in this section exists on iOS.

| ID | Requirement | Web spec | Plan |
|---|---|---|---|
| RC-1 | Match history: three lists (`PvP History`, `Tournament History`, `Solo History`) with a bar `PvP` / `Tournaments` / `Solo`; intro lines; `Loading match history…`; three empty texts; 12 at a time with `Loading older matches…` within 400 px of the end; an error replaces the list with `Try again` | D2 §6.1–6.2 | P5 Task 3 |
| RC-2 | Match card: pills for date, `Vs Golfbot`, length, status (`Voided`, `Completed`, `In progress`, `Abandoned`, `Interrupted by server restart`) and patch; `Overall winner:` or `No overall winner`; a table of games with `Total` and `Wins`. A player chip opens that profile. A Solo match can hold hundreds of games without the list stalling | D2 §6.3, §6.5 | P5 Tasks 3, 8 |
| RC-3 | Dates in words: `{n} second(s) ago` up to 24 hours, then a date | D2 §6.4 | P5 Task 2 |
| RC-4 | Finished tournaments sit above the matches, with the title `Tournament Matches` when both exist | D2 §6.2, §13.2 | P7 Task 13 (the title is not named) |
| RC-5 | Aces: strip `Records` / `PvP` / `Solo` / `Puzzles`, from one `GET /api/leaderboards`. Board rows: the leader yellow with a trophy, the viewer blue; PvP `Series {W}W–{L}L–{D}D` with MMR; Solo with best streak and a `now:` flame; Puzzles `{n} puzzle(s)` / `Best move {p}%`. Three empty texts | D2 §7.1–7.4, I §7 | P5 Tasks 2, 4 |
| RC-6 | `+{n}`, `−{n}` or `NEW` on a row that moved since the last look (`golf-aces-seen`) | D2 §7.4 | P5 Task 6 |
| RC-7 | Records: 22 cards in two columns, each with a holder line, the viewer's own best beneath (`You hold this record`, `Ties the record`, or the card's own words), special cases for cards 4, 5, 6, 9, 13, 14, 17 and 18, and a `NEW` pill for a new holder | D2 §7.5, H §12.3 | P5 Tasks 5, 6 |
| RC-8 | The boards are fetched at launch, so a record that changed hands while away is announced | D2 §12.4, H §12.5 | **None** as a stated step |
| RC-9 | The split line `Split {n} · ends in {d} days` / `ends tonight`; the split recap sheet, 400 ms after home opens | H §10–11 | P5 Tasks 4, 14 |
| RC-10 | Stats: `Show my stats` / `Hide stats`; a table from `MMR (series rating)` to `Best / worst game`; a `Rule Activations · {n} games` card | D2 §8 | P5 Tasks 7, 16 |
| RC-11 | Player card sheet (yellow, `Player`): `MMR`, `Best PvP win streak`, `Time played`, `Records held`, `Head to head with you`, `Every game` | D2 §9 | P5 Task 9 |
| RC-12 | Profile page from `GET /api/profile`: head (avatar, name, MMR with `?` while settling, `@name` · presence), friend button in four states, `Challenge`, number rows, `Compare Players` (17 rows), `Their Records`, `Their Flags`. Golfbot and PuzzleBot have their own rows | H §5.1–5.8 | P5 Task 8 |
| RC-13 | Profile sheet at the table, in the seat's colour: head, the series card, numbers, comparison and stats behind `Show` / `Hide`, records, flags. The viewer's own adds `Flags In Progress` | H §5.9 | P5 Tasks 9, 10 |
| RC-14 | You tab: strip `Profile` / `Your Deck`; the wheel, name, account button, emote editor, numbers, `Personal Records`, `Your Stats` | D2 §5.1, H §6 | P5 Task 16 |
| RC-15 | Patch notes page (`Latest update` / `Previous update`) and How to Play (`The goal`, `Your turn`, `Card points`, `Play tutorial` / `Replay tutorial`, `House rules`, `Optional rules`) | D2 §10 | P3 Tasks 7, 22 |
| RC-16 | Name marks: a star before the viewer's own name, `figure.2` before a friend's. A missing avatar draws as the tree | H §1 | P3 Task 5; P4 Task 7 (the tree is not stated) |

### 6.16 Friends, invite links and challenges

`Challenge` and `Invitation` models exist; `PresenceStore` already toasts a challenge's notice. No screen exists. All of it needs a signed-in account (test accounts are seeded by P4 Task 1).

| ID | Requirement | Web spec | Plan |
|---|---|---|---|
| SO-1 | Friends box on Play: `Loading friends…`; signed out `Sign in to add friends and see when they're playing.`; `No friends yet. Add someone by their @name.`; rows, `View {n} more` past ten, `Add a friend` or `Friend requests ({n})`. Refreshed every 20 s while Play is in front | H §2.4 | P4 Task 7; P5 Task 15 |
| SO-2 | Friend row: avatar; name with MMR; red sticker digits while playing, else `In-game`, `Playing Golfbot`, `Solving the puzzle`, `Online`, `Active {ago}`, `Offline`; binoculars when watchable; offline avatars greyed | H §2.3–2.4 | P4 Task 7; P6 Task 6 (the greying is not named) |
| SO-3 | Friends sheet: `Add by @name`, `Send friend request`, `Invite a friend`; sections `Asking to be your friend`, `Waiting on them`, `Your friends`. Remove, decline and cancel are one action with no confirmation. Five toasts and five errors. Limit 200 | H §2.1–2.5 | P4 Task 7 |
| SO-4 | `Invite a friend` opens the system share sheet with `Let's play some golf !` and `…/invite/{unique_name}` | H §3.2 | P4 Tasks 3, 8 |
| SO-5 | Opening an invite link: friends at once for a signed-in player; otherwise the inviter is remembered and the sheet `You're invited!` opens, with `Sign in to play together` or `Choose your unique name`, and `Look around first` | H §3.1–3.3 | P4 Task 8; P5 Task 15; P8 Task 10 |
| SO-6 | Challenge sheet, from a friend's profile: `Quick Play`, `Ranked`, `Puzzle Rush` (while open). One out at a time, for 300 s. Notices toasted once | H §4.1–4.3 | P4 Task 9; P6 Task 15 |
| SO-7 | Challenge pill: `Challenge!`, `{from} · {mode}`, `Decline`, `Accept`; or `Challenge sent`, `Waiting for {to}`, `Cancel`. One pill at a time, in the order invitation, challenge received, challenge sent | H §4.4 | P4 Tasks 4, 6, 9 |
| SO-8 | Accepting seats both players at once; four refusals toasted | H §4.5 | P4 Task 9 |

### 6.17 Tournaments

Nothing in this section exists on iOS beyond `TournamentPresence` and `TournamentRef`.

| ID | Requirement | Web spec | Plan |
|---|---|---|---|
| TN-1 | Host a Tournament: name (48 at most), `Format` (`Single elimination`, `Double elimination`, `Round robin`), `Match Style`, `Length` 1/3/5/9, `Seeding`, `Empty Places`, `Ranked`, with hints. A Ranked tournament skips the rules picker: `A Ranked tournament is played on House rules.` | D2 §13.1 | P7 Task 9 |
| TN-2 | The tournament page refetches 2000 ms after each answer while open or live, redraws only on change, and keeps the bracket's scroll. `Sure?` buttons arm on the first tap and disarm after 4000 ms | D2 §13.3 | P7 Tasks 2, 6 |
| TN-3 | Lobby: `Invite Link`, entrant rows with MMR, the host's `Remove {name}`, a count hint, and actions by viewer (`Start Tournament`, `Leave`, `Join Tournament`). The web's host Back closes the tournament unasked; P7 plans to ask once anyone has joined | D2 §13.4 | P7 Tasks 6, 10 |
| TN-4 | Eight action refusals and two leaving toasts (`Tournament closed.`, `You left the tournament.`) | D2 §13.5 | P7 Tasks 1, 6, 12 |
| TN-5 | Taken to your match: a new `room_id` enters that table once, with toast `{tournament} · {match label}`. Results offer `Return` or `Back to the bracket` | D2 §13.6 | P7 Task 7 |
| TN-6 | Dashboard: progress line, the winner banner (`Wins the Tournament!`), the viewer's status, and `Host tools` to award a stuck match | D2 §13.7 | P7 Task 12 |
| TN-7 | Match card with an edge label by state (`Live · game {n}`, `Forfeit`, `Awarded`, `Bye`, `Starting Soon`, `Still Seeding`); a live card plays the viewer's match or watches another | D2 §13.8 | P7 Tasks 2, 11; P6 Task 6 |
| TN-8 | Entrant colours dealt by a seeded shuffle of the tournament's id, the same on every device | D2 §13.8 | P7 Task 3 |
| TN-9 | Bracket: a sideways scroller snapping to rounds; winners over losers for double elimination; a column per round for round robin; arrows from each winner to their next row; change animations; a round bar when wider than the screen | D2 §13.8 | P7 Tasks 4, 5, 11 |
| TN-10 | Standings: `Seed`, `Rank`, `Player`, `W-L-D`, `Status` | D2 §13.9 | P7 Tasks 3, 12 |
| TN-11 | Tournament emotes in the lobby and once finished; none while live | D2 §13.11 | P7 Tasks 8, 10, 12 |
| TN-12 | Tournament invitations, Watch cards, and rows in history | D2 §13.2 | P7 Task 13 |

### 6.18 Server contract

Appendix A lists 94 routes (the roadmap says 86). iOS defines 22, of which 7 are reachable from a screen today. 62 are missing, all but 2 with a plan task; 10 belong to the browser or to operations.

| ID | Requirement | Web spec | iOS today | Plan |
|---|---|---|---|---|
| SV-1 | The 60 missing routes with a plan: sign-in and account (4), catalogs and records (7), invitations (3), watching (4), tournaments (11), push (1), puzzles and Puzzle Rush (7), the Tutorial (3), friends, challenges and invite links (9), flags, deck, clock, recap, profile and notifications (9), debug (2) | A §5–§23 | **Missing** | P3 Tasks 2, 3, 10, 13, 20; P4 Tasks 4, 7–9; P5 Tasks 3, 4, 7–12, 14, 15; P6 Task 2; P7 Task 1; P8 Tasks 11, 16 |
| SV-2 | `Endpoint` can send DELETE (removing a friend) and query strings | A §19 | **Missing.** GET and POST helpers only | P4 Task 7 |
| SV-3 | `GET /api/practice` (the saved game's details). The other missing route with no plan, `GET /api/account/display-names`, is dead on the web and needs none | A §5.12, §10.4 | **Missing** | **None** |
| SV-4 | Presence reports the app's real visibility | A §7 | **Wrong.** `PresenceStore.swift:114` always sends `visible: true`; polling simply stops in the background | **None**. Withdrawn after review: D1 §5.2 and §17 prescribe this. Recorded in PARITY.md. |
| SV-5 | The session is refreshed when the app comes to the front | DESIGN §9.3 | **Missing.** `AppModel.swift:63-74` only retries a failed launch | **None** |
| SV-6 | A reopened session is adopted by `SessionStore`, so a table that went with the old one is known at once | A §10 | **Partial.** `APIClient.swift:33-40` | P5 Task 1 |
| SV-7 | The socket upgrade carries no `Origin`, which the server refuses (4403). A marks this unverified | A §3, D2 §17 item 13 | Holds by omission; no test | **None** |
| SV-8 | Countdowns from `expires_at` allow for clock skew | A §7 | **Missing** | **None** |
| SV-9 | Fields decoded but unread: `RatingChange.rd`, `Emote.expires_at`, `Emote.slot`, `Avatar.shared`, `QueueOffer.lobby`, `LastGuess.saved` | A §4 | Unread | P4 Task 5 and P2 cover the last two; the rest **None** |
| SV-10 | The full game result (timeline, activations, move counts, streak, emotes, forfeit and more) for history and the results graph | A §4.8 | **Partial.** `TableExtras.swift` reads seven fields | P5 Task 3 (keys not named one by one) |
| SV-11 | Server work that does not exist: S2 Sign in with Apple, S3 account deletion, S4 push to Apple devices, S5 the app-site-association file, S6 the version gate, and the privacy page's text | DESIGN §13 | Not written | P8 Tasks 19–25, on GolfBot branch `ios-server`; only Alex merges and deploys |
| SV-12 | Optional server parts: S1 a second Google audience (if the SDK cannot use the server's), S7 `debug` in the session, S8 `remaining_ms` on offers, S9 emote versions | DESIGN §13 | Not written | **None** |
| SV-13 | Universal links for tab addresses (`/flags`, `/you`, `/aces`, `/watch`, the old addresses) | D2 §12.1, §14 | **Missing** | **None.** P8 Task 20's file lists `lobby`, `tournament`, `invite` and `player` only |
| SV-14 | A table join opened from a link sends `via: "link"` (the server ignores it) | D2 §3.3 | **Missing** | **None** (P7 Task 1 sends it for tournaments) |

### 6.19 Flags, unlocks, Your Deck, and record news

Nothing in this section exists on iOS except the theme lock's logic (`ThemeLock.swift`), which the app does not apply.

| ID | Requirement | Web spec | Plan |
|---|---|---|---|
| FL-1 | 36 flags in a fixed order, one secret (`???` until earned). `GET /api/flags` at launch, when Flags or You is drawn, and 700 ms after a game; kept on the device (`golf-flags`) so unlocks are right at the first frame and offline | H §7.1, §7.3 | P5 Task 10 |
| FL-2 | Locked until their flag is earned: 22 emotes, the Poker, Pool, Focus and Night Golf themes, and every card design. A locked saved theme draws as Original; a locked emote is left off the bar | H §7.3 | P3 Task 12; P4 Tasks 11, 13; P5 Task 11 |
| FL-3 | Flags tab: `Your Flags`, `Complete flags to unlock new items... and bragging rights!`, cards in two columns, unearned first. A card shows an hourglass with `{n}%` or a seal, `NEW` for 7 days, the reward and its kind, how to earn it, `{n}% of players`, and the reward's art blurred under a lock | H §7.4–7.5 | P5 Task 10 |
| FL-4 | `Flag Complete!` sheet: purple, no Close, the earned cards, `Claim`, the `win` haptic; 500 ms after home opens, never at a table. Claiming closes at once; a failure is silent and the sheet returns | H §8 | P5 Task 11 (needs DS-3) |
| FL-5 | Card designs: `Ripped` 5♦, Goose queens, Raccoon jacks, Buck kings, `Golf Club` A♣, and a personal `Puzzle` card | H §9.1 | P2 Tasks 2, 10; P5 Task 12 |
| FL-6 | Your Deck: `Tap a card, then the card to swap it with, or hold and drag it there`; per suit the 13 cards as worn and a box `Collected {Suit}`. Swap by tap (a `Swap` pill, 520 ms) or by a 220 ms hold and drag | H §9.2–9.3 | P5 Tasks 12, 13 |
| FL-7 | New designs: a count on the You tab and on `Your Deck`; the card wears `NEW` until touched. The deck is stored on the device and in the synced `deck` preference, and told to the server at launch, after sign-in, on each swap, and at a table whose `skins` disagree | H §9.4–9.5 | P5 Tasks 12, 16 |
| FL-8 | A record changing hands: a pill drops in with `Record broken!` … `The record is yours!` (gold, `win`) or `Record lost` … `Taken by {name}` (red, `lose`), with `Dismiss`; queued; it can appear at a table | H §12.5 | P5 Task 6 |
| FL-9 | Up to 23 personal record cards on You, profiles and table sheets; `All time record!` with a trophy; `Your best` under each on someone else's | H §12.4 | P5 Task 5 |
| FL-10 | The solo streak: a win adds one, a loss ends it, one draw puts it on notice and a second ends it. A guest's leaves with them unless they sign in | H §13 | P2 Tasks 8, 11; P5 Tasks 4, 8, 15 |

### 6.20 Puzzles and Puzzle Rush

Nothing in this section exists on iOS. `TableSnapshot.puzzle` and `Presence.race` are decoded as raw JSON; two captures exist (`daily-puzzle.json`, `rule-puzzle.json`).

| ID | Requirement | Web spec | Plan |
|---|---|---|---|
| PZ-1 | Ways in: `Solve Daily`, `Play Puzzles`, `Puzzle Rush`, a friend's challenge, watching, the `/puzzle` link, `Next puzzle`, and the menu's `Restart the puzzle` / `Skip to another puzzle`. Seated elsewhere: `Leave your current table before starting the puzzle.` | F §2 | P3 Task 11; P6 Tasks 9, 11, 14; P8 Task 10 |
| PZ-2 | Daily section on Play: `Daily Puzzle #{n}`; `Your best: {margin} · #{rank} · can you do better?` or `In {moves} moves, get the lowest margin vs PuzzleBot`; `Solve Daily` (`No score yet!` before a first try); `Dealing today's puzzle…`. A `Best Margins` box, 8 at a time up to 50, empty `No scores yet.` / `Be the first!` | F §4 | P6 Task 9 |
| PZ-3 | Daily intro sheet: `Today's puzzle`, its lines, `Rules in play:`, switch `Don't show again today`, `Play puzzle` | F §5 | P6 Task 9; P3 Task 1 |
| PZ-4 | Daily table: no score preview (the server's 403 is swallowed), tags read `{n} left`, leaving never asks. Menu `Daily Puzzle #{n}` / `Try {n} · Same deal every try`. Its block in the score-tag sheet | F §6 | P2 Tasks 8, 14; P3 Task 19; P6 Task 11 |
| PZ-5 | Daily result: `New Best!` or `Not a Best`; `You {score} pts · PuzzleBot {bot} pts`; `Today's best margins` / `lower is better`; tiles `This try`, `Best today · #{rank}`; `Quit`, `Try again`, `View` | F §7 | P6 Tasks 10, 11 |
| PZ-6 | Rule Puzzle: nine House rules and six add-ons; five difficulties with their points; the prompt `{Difficulty} • {prompt}` with `Hint: only "{rule name}" is in play`; with tooltips off the prompt shows 5 s and fades over 320 ms. `Could not make a puzzle just now. Try again.` | F §8–10 | P6 Tasks 2, 10, 11 |
| PZ-7 | `Puzzle rules` sheet with `Add-ons` checkboxes over padlocked `House rules` (pref `puzzleAddons`) | F §10 | P6 Task 11 (the `snap` haptic is in no task) |
| PZ-8 | Rule Puzzle result: `Correct!`, `Almost!` or `Incorrect!`; the moves card; tiles `Earned`, `Best move`, `Top 3 move`; the level bar `{n} more points to level up!` / `Level up!`, with each point flying in | F §11 | P6 Tasks 10, 11 (haptics `point` and `win`, and the reduced-motion flurry of ticks, are in no task) |
| PZ-9 | Help sheets `How to play the daily puzzle` and `How puzzles work`; the tooltip `New to puzzles? Tap here to read how to play` until read or one puzzle finishes | F §12 | P6 Task 11 |
| PZ-10 | Puzzle Rush button: `1 min to race others in puzzles` or `In queue… tap to leave`; its sheet with `Play Puzzle Rush!` or `Unlocks in …`; the pill from `race_window`, never from dates in the app | F §13 | P6 Tasks 3, 12, 14 |
| PZ-11 | Racing: `GET /api/race` polled every second (and at zero, since the server has no timer); `Waiting for another player…`; the countdown `Race starts in`; a clock tag `Time left`, red for the last 10 s; standings for 2, 3 and 4–8 racers; flashes `+3 Best move!`, `+1 Top 3 move`, `+0 Missed` with the next puzzle 650 ms later | F §14 | P6 Tasks 14, 15 (the countdown, start, points and first-place haptics are in no task) |
| PZ-12 | Race result: `{place} Place`, `{points} pts · {n} puzzles`, a row per racer, `Quit`, `Race again`, `View`, the emote drawer. Four refusals | F §14.8 | P6 Tasks 14, 15 |
| PZ-13 | PuzzleBot: avatar `puzzlebot`, its own profile rows and emotes. The `Puzzle Levels` board, the `Puzzle Level` profile row, the `Daily Puzzle streak` record | F §1, §16 | P5 Tasks 4, 5, 8; P6 Task 2 |

### 6.21 The Tutorial

The snapshot's tutorial fields are decoded and a capture exists (`tutorial.json`). Nothing is drawn. The Tutorial is the first thing a new player meets on the web's home, and it is absent from iOS's.

| ID | Requirement | Web spec | Plan |
|---|---|---|---|
| TU-1 | The button on Play: `Tutorial` with `Learn the basics in a few turns` or `{n}% Completed`; gone at 100 %. Also from How to Play. `POST /api/tutorial` and its three refusals | G §2 | P3 Tasks 7, 10, 20, 22 |
| TU-2 | The Tutorial table: named `Tutorial`, a fixed deal, Golfbot scripted in 1.1 s steps and held with `tutorial-hold` | G §3 | P3 Task 20 |
| TU-3 | The coach: a shade of black at 0.6 with holes around the targets (10 px larger, radius 14 px), a dotted line, a green bubble placed by the appendix's algorithm, a 220 ms fade. Foot lines `Tap anywhere to continue`, `Tap anywhere to play on`, `Golfbot is thinking…` | G §4 | P3 Tasks 20, 21 |
| TU-4 | Four kinds of step (tap, do, wait, choice); a 350 ms guard before a tap-anywhere step accepts a tap; straying hides the coach; a must-do step refuses other moves (TP-44). With Confirm on, ` Then tap Confirm.` is appended | G §5 | P3 Tasks 20, 21 |
| TU-5 | The 15 steps' exact words, from `Welcome to Golf!` to `That's the game`, and the card-value row in step 2. Progress in `prefs.tutorial` (7 to 100) and the place under `golf-tutor` | G §5–6 | P3 Tasks 1, 20, 21, 23 |
| TU-6 | The house-rule offer `Learn the house rules?` (`Quit` / `Learn 'em!`); nine lessons labelled `House Rule {i} of {n}`, with `Leave the house rules for now` and `Tap anywhere for the next rule` | G §7 | P3 Tasks 20, 21 |
| TU-7 | Four lessons the web has words for and does not teach (`holdem`, `tricky_straights`, `beggars`, `four_kind`) | G §7.6 | **None** for their words; P3 Task 20 plans a fallback only. They are dormant on the web, so this is a note, not a gap |

### 6.22 Limited-time modes: Rule Draft, Rule Bonanza, Fog of War

The queue modes, the windows (`draft_window`, `ltm_windows`), the fog-aware move rules, the sitting-down toasts and four captures exist. No button, sheet, pill or drawing does. On the local server all four limited-time rows showed in Start a Game with `{n} days left`.

| ID | Requirement | Web spec | Plan |
|---|---|---|---|
| LT-1 | Each mode's button in Start a Game with its line and countdown pill (LT rows of HM, §6.2), shown only as the server's window says | G §10, ROADMAP §3 | P3 Task 11; P6 Tasks 3, 12 |
| LT-2 | Each mode's sheet: `A limited-time mode`, its lines, `Don't show again`, `Play {mode}!` or a disabled `Unlocks in …`; toast `{mode} has ended.` after the week | G §9, ROADMAP §3 | P6 Task 12; P3 Task 1 |
| LT-3 | Each mode's queue pill and offer line, such as `Match found!` / `vs {name}` / `Casual games · rules drafted` | G §11 | P4 Tasks 5, 6; P6 Task 12 |
| LT-4 | Rule Draft: an overlay with `{opponent}'s rules`, `Pick a rule` `{i} of 4`, two cards with `or`, `Your rules`, then `Rules drafted`; `Waiting for {opponent} to finish drafting…`; 60 s a pick; a `snap` on a pick | G §12–13 | P6 Task 13 (the `snap` is in no task); P4 Task 14 |
| LT-5 | A closed limited-time table: `Lobby closed`, `Your opponent left. Play again against someone else, or exit to the menu.`, `Exit`, `Play again` (re-queues the same mode) | G §11 | P4 Task 10 |
| LT-6 | Fog of War at the table (TR-53), and by ear: `{name}'s hidden card, row 1, column 2`; `{name}: score hidden by the fog. Open their stats.` Today a fogged place is a plain card back | ROADMAP §3 | P2 Tasks 8, 18, 19 |
| LT-7 | Results and the timeline show only once the fog has lifted; the match line reads `Fog of War · 1 game played` | ROADMAP §3 | P3 Tasks 17, 18 |
| LT-8 | The two modes' names in Match History and on profiles | ROADMAP §3 (M6) | **None** |
| LT-9 | Push wording when either mode opens or someone queues | ROADMAP §3 (M9) | **None.** The transport is planned; no plan or appendix gives the words |

### 6.23 Offline play

The game's Python engine is bundled (30 modules, built at the older pin and missing `limited_modes.py`) and a spike (`PythonSpike`) runs it in the simulator. Nothing in the app uses it, and nothing knows whether the device is online.

| ID | Requirement | Web spec | Plan | Blocked by |
|---|---|---|---|---|
| OF-1 | Offline means the system says so or the last request never arrived. Nothing is announced when it changes | J §2 | P3 Task 9; P6 Task 19 | — |
| OF-2 | Dealt on the device: Play Solo, Pass & Play and Rule Puzzles only, with the toast `Setting up the table on this device…`. No streak, nothing recorded, puzzles with no difficulty, points or level bar | J §2, §4, F §15 | P6 Tasks 16–19 | An iPhone run |
| OF-3 | The engine's interface (load, start, pass_play, puzzle, resume, state, act, preview, emote, leave, and Golfbot's moves) behind one protocol, checked by replaying `Fixtures/offline/passplay.json` | J §3 | P6 Tasks 16, 18 | An iPhone run |
| OF-4 | Python embedded for a device: under 60 MB (the simulator build is 254 MB, 162 MB of it Python's own tests), 68 extension modules signed | J §9 | P6 Task 17 | An iPhone run: start time, memory and signing are unmeasured |
| OF-5 | The engine bundle rebuilt at `5b0f48f` (31 modules) | J §1 | P6 Task 1 | `tools/ios/` is not pushed |
| OF-6 | One saved offline table (`golf-offline-table`), dropped when the patch changes | J §5 | P6 Task 16 | — |
| OF-7 | Play tab offline: `You're Offline` / `Play Puzzles, Solo or Pass & Play matches!`. Start a Game offline: Resume first, then Pass & Play; rows that need the server dimmed, saying why. Each other page's offline line | J §6 | P3 Tasks 9, 13; P5 Tasks 4, 10, 16; P6 Tasks 4, 19 | — |
| OF-8 | An `Offline play` row in Settings | J §1 | Left out by P3 Task 12 | An owner decision (ROADMAP §7 item 2) |

### 6.24 Controllers, keyboard, push, links and release

Nothing in this section exists on iOS.

| ID | Requirement | Web spec | Plan | Blocked by |
|---|---|---|---|---|
| PL-1 | Controller: toast `Controller connected.`; the screen stays awake; stick thresholds and repeat timing; a cursor that scores the next target and glides 0.16 s; the button map (TP-42); quick-action glyph tags per Xbox, PlayStation and Nintendo; trigger-drag as `Hold` or `Toggle`; rumble per haptic kind; the help list | E §5 | P8 Tasks 1–7 | A controller and a device in hand |
| PL-2 | Hardware keyboard (TP-41) and focus rings that show only after a key press | E §3, §9.4 | P8 Task 8 | — |
| PL-3 | Pointer and trackpad: hover (TP-28), the opponent swipe by trackpad (MT-3) | C2 §2.8, §8.5 | P8 Task 9 | — |
| PL-4 | Push, seven kinds, each with its own switch and wording: your turn; someone joins Ranked; someone joins Quick Play or a limited-time mode; a friend's invite; a challenge; records won or lost; new splits and modes. Registered through a new `POST /api/push/apns` | E §6.2–6.3 | P8 Tasks 11, 12, 23, 24 | Server part S4; a push key and team ID; a signed build |
| PL-5 | Turning `Notifications` on asks permission; refused, the row says `Notifications are blocked for Golf. Allow them in Settings.` with `Open Settings` (native wording for the web's "browser's settings") | E §6.5 | P8 Tasks 11, 12 | S4 |
| PL-6 | Tapping a notification opens the table, Aces or home by its address | E §6.8 | P8 Tasks 10, 12 | S4 |
| PL-7 | Links: `golfbot://` and https links for `lobby/{id}`, `tournament/{id}`, `player/{id}`, `invite/{name}`, `puzzle`; a link that arrives before launch waits for it. Link errors toasted (`That lobby is no longer available.`, `That tournament is no longer available.`, `That invite link isn't anyone's.`) | D2 §12.1 | P3 Task 4; P8 Task 10 | S5 and a team ID for https links |
| PL-8 | The version header on every request, and the `Update Golf` page on a 426 (TP-39) | DESIGN §9.4 | P8 Tasks 13, 19 | S6 |
| PL-9 | Returning to where the player was; a background task that holds the socket | DESIGN §9.3 | P8 Task 14 | — |
| PL-10 | The privacy manifest, and the privacy page's text rewritten for the app (push, offline, sign-in) | E §7 | P8 Tasks 15, 25 | Wording from Spencer |
| PL-11 | The web's tests as a checklist: 141 front-end and 663 server tests, each matched by an app test or a reason | E §8 | P8 Task 27 | — |
| PL-12 | In Low Power Mode stickers hold still and rows and cards arrive with the page | E §3, B §7.6, H §16 | **None.** The drift half is built; the rule is still "Proposed" in `PARITY.md` | — |
| PL-13 | The foreground "your turn" buzz notification | E §6.7 | Left out on purpose (P8 Task 12; in `PARITY.md`) | — |
| PL-14 | Signing, TestFlight and the App Store listing | DESIGN §17 | P8 Tasks 17, 18, 26 | An Apple developer account |

---

## 7. Gaps no plan covers

Done: each row below now has an Amendments bullet in a plan task (the one named, or the one that owns the code) or a row in PARITY.md. The amendments plan's last section lists where they differ.

Built exactly as written, P2 to P8 would leave these rows open: the 56 marked **None** in section 6, and four more (PZ-7, PZ-8, PZ-11, LT-4) whose screens are planned but whose haptics are in no task. Each needs a task, a step added to an existing task, or a recorded decision not to do it. The "Proposed home" column is my suggestion, not something anyone has agreed.

### 7.1 Defects in code that exists today

| Rows | What | Proposed home |
|---|---|---|
| TP-5, TP-6, TP-7, TP-8 (and TP-4, if 8.1 item 17 goes the web's way) | Tap and retry rules that differ from the web: the peek double-tap, which draws are retried, resending after leaving, re-pinning, selection after a refusal | A new task at the start of P2, before Task 14 builds on them |
| TP-13, TP-14, SV-5 | Socket retry while inactive, the refused handshake being retried, the session refresh on returning to the front. (TP-14's toast is a separate decision, 8.2) | P8 Task 14, or a new task beside it |
| TP-16 | VoiceOver's pile element labelled one thing and doing another | P2 Task 19 |
| TR-15, TR-19 | The gear's position; the spectator prompt's player | P2 Task 9 and P6 Task 6 |
| RS-11, RS-12 | The Beggars and Fantastic 4 dialogs' look, and the save switch that should outlive the dialog | A new task in P2 or P3, once P3 Task 6's modal exists |
| HM-5, HM-6 | Play Solo's loading state and request body | P3 Task 11 and Task 14 |
| SV-4 | Presence always says `visible: true` | P3 Task 9, when presence is first wired. Withdrawn after review: D1 §5.2 and §17 prescribe this. Recorded in PARITY.md. |
| DS-13, DS-15, DS-17 | The ellipsis in plain text, the toast's close mark, the safe-area insets (unconfirmed) | P3 Task 5. DS-17 first needs reference pictures of a page, a sheet and a toast |

### 7.2 Things the web does that no task builds

| Rows | What | Proposed home |
|---|---|---|
| SH-11, TR-50 | Pool's caustics over the live app and the table | P3 Task 2, where the theme is first applied |
| SH-12, SH-13 | Status bar style by theme; edge-swipe Back | P3 Task 4 |
| DS-3 | Sheet colour, two-line title, headings and the no-Close form. P3 Task 19 and P5 Task 11 depend on these | P3 Task 6. This one blocks later tasks |
| DS-4 | The 3 px blur under every scrim | P3 Task 6 |
| DS-1 (part), DS-2 (part), DS-10 (part), DS-16 | Button states: pending (and its breathing animation), dimmed, offline / locked, armed; the page head's extra slot; row staggers on history, boards and open tables; balanced sheet notes | P3 Tasks 5, 6; the staggers with each list's own task |
| TR-51 | The tooltips-off prompt rule | P2 Task 11 |
| TP-10 | The clean-tap rule on action, rank and switch buttons | P2 Task 11 |
| TP-36 | Setting cards down when results come up | P2 Task 15 |
| HM-13, HM-17, HM-18, HM-19, HM-24, HM-30, HM-32 | Home pager and bar details: arrival at top, re-tapping a tab, list entrances, no redraw while moving, the wide bar, the blur behind Start a Game, the short-screen list | P3 Tasks 8 to 11 |
| HM-20, PL-12 | Low Power Mode: entrances stop | P3 Task 5, and promote the rule in `PARITY.md` |
| MS-8, WA-5 | Draft fields kept for the launch; Tutorial tables left off Watch | P3 Task 14; P6 Task 4 |
| AC-8, RC-8 | Time zone resent after sign-in; boards fetched at launch | P5 Task 15; P3 Task 22 |
| LT-8, LT-9 | Fog of War and Rule Bonanza in history and on profiles; their push wording | P5 Task 3; P8 Task 24, once the server's words are known |
| PZ-7, PZ-8, PZ-11, LT-4 | Haptics for puzzles, races and the draft. P6 does not mention haptics at all | One step added to each of P6 Tasks 11, 13, 14, 15 |
| SV-3 | `GET /api/practice` | P3 Task 3, if anything uses it; otherwise record as unused |
| SV-7 | A test that the socket upgrade carries no `Origin` | P8 Task 27 |
| SV-8 | Clock skew in countdowns | P4 Task 5 |
| SV-13, SV-14 | Universal links for tab addresses; `via: "link"` on a table join | P8 Task 20; P4 Task 2 |

### 7.3 Probably not worth building; record and close

| Rows | What | Why |
|---|---|---|
| TR-55 | Tinted debug card designs | Debug-only; P2 already leaves them out on purpose |
| TU-7 | Words for four lessons the web does not teach | Dormant on the web |
| SV-9 (part), SV-12 | Unread fields; optional server parts S7 to S9 | Nothing uses them |
| — | Window titles, the in-app-browser sign-in refusals, the web's Home Screen install panels, the card gallery page | No native counterpart, or dead on the web |

---

## 8. Decisions needed

### 8.1 Where a plan departs from the web

The roadmap settled on the web's behaviour everywhere. Each of these is a plan choosing otherwise. Each should be reversed, or kept and recorded in `PARITY.md`. The recommendations are mine and none was decided when I wrote them. Three would undo work a plan is built on, so they need an answer before P2 or P5 starts: items 1 (P2 Task 15's drag machine), 3 and 9. Those three were settled on 25 December 2026; see their rows.

| # | Row | The web | The plan | My recommendation |
|---|---|---|---|---|
| 1 | TP-27 | The moves a drag may make are fixed when the drag begins | P2 Task 15 asks again at the drop | Follow the web: it is the settled rule, and the server refuses a stale move anyway. **Decided 25 December 2026: follow the web.** |
| 2 | TP-9 | A bonus swap offers locked cards and burned places; the server refuses | P1 filters them out; P2 Task 21 records it | Keep the filter and record it: the web's behaviour here is a dead end for the player |
| 3 | RS-14 | A guest leaving Practice is offered sign-in | P3 Task 16 ships invented copy until P5 | Ship the web's own leave prompt without the sign-in button until P5. **Decided 25 December 2026: follow the web.** |
| 4 | SH-18 | A failed launch says `Refresh to reconnect to your server.` | A `Try again` button | Keep: "refresh" means nothing in an app |
| 5 | ST (6.4) | Settings' note says "website" | "app" | Keep |
| 6 | HM-27, ST-16, RC-15 | After a failure, Play's Match History box stays on `Loading…`, and Notifications History and Patch notes show an error with no way to retry | P3 Tasks 7, 10, 13 add `Try again` | Keep |
| 7 | LB-5 | The waiting room has `Copy` only | P4 Task 3 adds a system share button | Keep |
| 8 | TN-3 | The host's Back closes a tournament unasked | P7 asks `Sure?` once anyone has joined | Keep |
| 9 | FL-4 | `Claim` also claims flags the client does not know | P5 Task 11 claims known flags only | Follow the web, or a newer server's flags can never be cleared. **Decided 25 December 2026: keep the plan; recorded in `PARITY.md`.** |
| 10 | OF-2 | `Setting up the table on this device…` always shows | P6 shows it only if the deal takes a second or more | Keep |
| 11 | OF-6 | Starting a puzzle can delete the saved offline game | P6 keeps the save | Keep: the web's is a fault |
| 12 | PZ-1 | In a race, the table menu's `Skip to another puzzle` does nothing | P6 Task 11 leaves the row out in a race | Keep |
| 13 | PL-13 | A local notification makes the phone buzz on your turn | Left out; the haptic does the job | Keep (already in `PARITY.md`) |
| 14 | DS-7 | A styled pill scrollbar | P3 says the system's; today's code hides them | The system's indicators, shown, and recorded: a custom scrollbar fights the platform for little gain. Either way, stop hiding them |
| 15 | DS-18 | A phone on its side gets the wide layout | Portrait only on iPhone | Keep for now (DESIGN O5); record it |
| 16 | OF-8 | Settings has an `Offline play` row (added in `5b0f48f` itself) | Left out: the engine is always in the app | Keep (ROADMAP §7 item 2 recommends this) |
| 17 | TP-4 | A refused play leaves the selection cleared | P1 restores the selection | Keep and record: the player loses nothing by it. If the web's way is wanted, fix it with TP-5 to TP-8 |

### 8.2 Things in the app that the web does not have

| Row | What | Recommendation |
|---|---|---|
| HM-9, TP-14 | Toast `This table is no longer open.` | Two settled rules pull apart here: DESIGN §9.3 says a table that has gone sends the player home quietly, and the master plan says nothing fails silently. Keep the toast and record it, since being sent home with no word is worse |
| TR-22 | A fill behind the card back, and hand-picked dash patterns | Remove with P2 Task 10, which redraws the card |
| TR-21 | The `Waiting for players…` panel | Replace with the waiting room (LB-5) in P4; until then, keep and record |
| TR-23 | Fallback names `Player N` and a `–` score | Keep as a guard against bad data; record |
| RS-15 | The `This table needs a newer version of Golf.` overlay | Keep until P8 Task 13 replaces it with the Update page |
| RS-13 | `Solo table` as the table's name in the menu (the row is marked Wrong in 6.10; this part of it is invented) | Remove with P3 Task 19 |

### 8.3 Places the spec disagrees with itself

- **The flag pill (DS-8).** Appendix B §5.18 specifies it; appendix H says the web removed it. Check the source at `5b0f48f`.
- **Appendices at `4b87c8f`, plans at `5b0f48f`.** Rule Bonanza and Fog of War are in the plans and the roadmap, not the appendices. Their rows here cite `ROADMAP §3`, which is thinner than an appendix. Every string for those two modes must be taken from the source at `5b0f48f`; LT-8 and LT-9 have no words written down anywhere yet.
- **Route count.** The roadmap says 86 routes; appendix A lists 94.
- **Owner questions already written down** and still open: F §23, G §17, H §20.4, J §11, E §13.3, and O1 to O17 in DESIGN §3.2. This document does not repeat them. The ones that change what gets built: whether offline puzzles earn anything; whether a guest's flags follow them into an account; whether iOS plays one haptic tick, as the web does on an iPhone, or the full patterns (DESIGN §11.5 chose the patterns).

---

## 9. What is blocked, and on whom

| Blocked | Rows | Needs | Who |
|---|---|---|---|
| Google sign-in | AC-1 to AC-3, SO-1 (button), SO-5 | A Google client ID for iOS; a check that the SDK can carry the server's nonce and audience (else server part S1) | Alex |
| Sign in with Apple, Delete account | AC-7 | Server parts S2 and S3 merged and deployed; an Apple developer account | Alex (server); Spencer (account) |
| Push | PL-4 to PL-6, LT-9 | Server part S4; a push key and team ID; a signed build | Alex (server); Spencer (key) |
| Universal links | PL-7, SV-13 | Server part S5; a team ID | Alex; Spencer |
| The Update page | PL-8, TP-39 | Server part S6 | Alex |
| Offline play | OF-2 to OF-5 | One run of the embedded engine on an iPhone (start time, memory, signing); `tools/ios/` pushed | Spencer |
| Feel: drag, springs, haptics, the deck carry, controller | TP-20 to TP-37, FL-6, PL-1 | An iPhone in hand; a controller | Spencer |
| App Store release | PL-14 | The Seurat font's licence settled (ROADMAP §7 item 1); the privacy page's wording | Spencer |

Everything else can be built and checked in the simulator against a local server today. That includes the signed-in screens (AC-4 to AC-6, friends, challenges, profiles), which use seeded test accounts (P4 Task 1) and a debug sign-in, and the limited-time modes, whose windows were open on the local debug server used here.

---

## 10. Documents that are out of date

Found while checking; each misleads the next reader.

- **`HANDOFF.md`** says no task in P1 to P8 has been begun. P1's tasks landed on `alex-qwen` on 25 December, with a final-review fix (`47fff2c`). The commits since are CI and snapshot-test repairs.
- **`PARITY.md`** marks B §5.2 (page head), §5.3 (buttons), §5.15 (sheets), §7.3 (page transition) and §7.5 (reduced motion) as verified. Each is incomplete (DS-1 to DS-3, SH-2, DS-11). It defers the scrim blur to a milestone that no longer owns it (DS-4), and still lists the Low Power rule as "Proposed" (PL-12).
- **`ROADMAP.md`** counts 86 routes; appendix A has 94.
- **The bundled engine** (`GolfEngine/Resources/engine-bundle.json`) was built at `4b87c8f`: 30 modules, without `limited_modes.py` (OF-5).

---

## 11. What is left to the builder

### 11.1 Once this is approved

The work this document asks for is small: amend the plans and the ledger so that building P2 to P8 closes every row. It does not ask for a new plan of all 395 rows, and it does not ask for the 340 planned rows to be audited again against their tasks. The plan written from it should cover steps 1 to 3; step 4 is the existing plans, carried out. This scope is my call.

1. Settle section 8 with Spencer (and Alex where the server is involved). Write each kept difference into `PARITY.md`.
2. Fold section 7 into the plans, editing P2 to P8 in place: a new task or a step for each row, at the proposed home or a better one. Add the "not named" details to their tasks so they are not dropped. If someone is part-way through a plan on `alex-qwen`, agree the edits with them first.
3. Correct the stale documents in section 10.
4. Then build in the plans' order, P2 first. Two things from section 7 should move earlier than their plan: the tap and retry defects (TP-4 to TP-8), because P2's Confirm work builds on that code; and the sheet's missing forms (DS-3), because P3 Task 19 and P5 Task 11 need them.

The builder decides how each row is implemented. The plans already fix type names and signatures; where a plan's Swift does not compile or the web source disagrees, the plans say to correct the plan.

### 11.2 When a row is done

- The behaviour matches its appendix section, or the source at `5b0f48f` where they differ.
- Copy matches the web's character for character.
- It has a test: a unit test for a rule, a reference picture for a look. A row about feel is also tried on a device, or stays open until it can be.
- Any remaining difference is in `PARITY.md` with its reason.
- The commit or the plan's checkbox cites the row's ID.

### 11.3 How far to trust this document

- The rows came from seven reviews that read the appendices, the plans and the Swift source. I then checked 25 of their claims against the source myself; the result is recorded below.
- Rows marked "Suspect, not confirmed" (DS-17) were read from code and not seen on screen.
- "Missing" rows were established by searching the source for the feature's types, strings and routes. A feature built under an unexpected name could have been missed; none was found in the sample.
- Plan references name the task most likely to close the row. A task covering a component does not guarantee it states every detail in the row; where a review saw that it did not, the row says "not named".

**The sample.** 25 claims checked, 25 held: the rules bar's text (`TagViews.swift:57-62`), the turn-label logic (`:178-187`), the score's source (`:86-90`), card ink (`CardView.swift:108`), the empty discard's outline (`PileViews.swift:143-150`), the prompt's look (`PromptView.swift:17-27`), the lose colour (`ResultsView.swift:217`), the save switch's state (`ChoiceDialog.swift:12`), sending at once and restoring the selection (`TableStore.swift:176-197`), the double-tap memory (`TapRules.swift:83-91`), the retry loop (`MoveSender.swift:28-40`), the bonus-swap filter (`Destinations.swift:33-38`), `visible: true` (`PresenceStore.swift:114`), leaving unasked (`AppModel.swift:107-121`), the invented toast (`:153`), no retry while inactive (`TableConnection.swift:192-200`), the scrim without blur (`SheetHost.swift:109-120`), the home page (`HomeView.swift:17-39`), the launch line (`RootView.swift:58-66`), the two haptic kinds (`Haptics.swift:24-34`), the hard-wired theme (`Golf/GolfApp.swift:80`), portrait only (`Golf/Info.plist:58-61`); and by search, that nothing in the app creates a `PresenceStore`, calls the preview route, or draws `Caustics` outside the gallery.
