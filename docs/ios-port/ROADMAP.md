# Golf for iOS: unified porting roadmap

**Updated 24 December 2026.** Covers `steadman1/golf-ios`, compared with GolfBot `main` at `5b0f48f`.

**Goal:** a full iOS app with complete feature parity. Everything live in the web app is on iOS. (Decided by Alex, 24 December 2026.)

This file says where the port stands and what happens next. It does not replace the specs:

| Question | Authority |
|---|---|
| What must the app do, exactly? | The web source, then the appendices `A`–`J` in this folder |
| How is it built? | [`DESIGN.md`](DESIGN.md) |
| What order, which branch, who is blocked? | This file |
| Is a feature finished? | [`PARITY.md`](../../PARITY.md) |

---

## 1. Where the port stands

**There is no playable app yet**, but both halves of the foundation are now in one package, `GolfKit`, on `alex-qwen`:

- **Design system, Xcode project and offline-engine proof**, from Spencer's branch.
- **Models, moves and networking**, rebuilt from Alex's package. Swift now plays whole games of Practice, Fog of War and Rule Bonanza against a real GolfBot server, over HTTP and WebSocket. This has run on Windows only.

| Measure | 24 Dec, morning | Now |
|---|---|---|
| Features in the inventory (DESIGN §4, plus Fog of War and Rule Bonanza) | 47 | 49 |
| Features complete | 1 (design foundation) | 1. No screen has been built since |
| Server routes covered in Swift, of 86 | 5 | 22, including the table socket |
| Move actions | 5 of 16 | 16 of 16 |
| Table snapshot fields read, top level | 11 of 61 | 64 of 64 |
| Table snapshot fields read, `game` | 17 of 35 | 37 of 37 |

The field totals grew because the new captures cover more kinds of table. The `puzzle` block is kept but not typed until M7. A few of the 86 routes serve only the browser, so the real target is slightly lower.

### Milestones

| Milestone (DESIGN §17) | State | Where | What is left |
|---|---|---|---|
| M0 Foundations | Built; exit not met | `alex-qwen`, `agents/ios-port-zero` | CI has never passed; CPython spike not run on a physical device; 20 of the 24 shared-component sections in B §5 not built or tracked |
| M1 Models and networking | Done on Windows | `alex-qwen` | A run on Apple platforms. Other routes come with the milestones that use them |
| M2 The table, drawn | Not started | – | All |
| M3 The table, played | Move logic done, no UI | `alex-qwen` | Everything else |
| M4 Home and solo play | Not started | – | All |
| M5 Other people | Not started | – | All |
| M6 Ranked, records, accounts | Not started | – | All |
| M7 Watch, puzzles, offline, limited-time modes | Offline engine proven on simulator; Fog of War and Rule Bonanza play through the client | `alex-qwen` | Everything else, including all screens |
| M8 Tournaments | Not started | – | All |
| M9 Push, links, controllers, iPad input | Not started | – | All |
| M10–M11 Hardening and release | Not started | – | All |

---

## 2. Branches

| Branch | Contents | Next |
|---|---|---|
| `main` | Spencer's specs and M0 plans | Receives `alex-qwen` by pull request |
| `agents/ios-port-zero` (Spencer) | All 19 M0 tasks | Kept. Already merged into `alex-qwen` |
| `alex-qwen` (Alex) | Everything above, plus the combined `GolfKit` and Alex's plans | The integration branch until it reaches `main` |

`subagent-test`, the `orchestrate/*` branches and their worktrees were removed on 24 December. Their work was superseded.

---

## 3. Fix these first

1. **Nothing here has run on a Mac since the merge.** The combined package needs one build and test run on Apple platforms, plus SwiftLint, before it goes to `main`. CI would do it, but is blocked by item 2.

2. **The pinned game version does not exist on GitHub.** `WEB_COMMIT` is `4b87c8f`, which is in no GolfBot branch. The only CI run failed at that checkout, before any test ran.
   - It is recoverable. The bundled engine is exactly `4dd1b2b` plus the change later pushed as `4f8af7c`, line for line, so it looks like a local commit that was rebased before pushing.
   - It also means both lines target effectively the same game version: Alex's pin is `4dd1b2b`.

3. **The generator tools are not on GitHub.** `tools/ios/` (icons, assets, fixtures, engine bundle) is in no GolfBot branch. Until Spencer pushes it, nobody else can regenerate or move the pin, and CI skips the parity check with only a notice.

4. **The CPython spike has not run on a real iPhone.** Offline play depends on it (D13). The simulator build is 254 MB, of which 162 MB is Python's own test suite and can be removed.

5. **The commercial Seurat font is in a public repository.** `SeuratProB-Regular.otf` is committed and `golf-ios` is public. DESIGN O1 only restricts App Store submission; public redistribution is a separate licence question. GolfBot is public too.

### The game has moved

GolfBot `main` is 17 commits past `4dd1b2b`. For the port:

| Change | Effect |
|---|---|
| **Fog of War** and **Rule Bonanza** | New features for iOS, specified below |
| Rule Draft released, 23–30 December 2026 | DESIGN O14 is out of date. The approach (server-driven windows) still holds |
| `--smoke` theme tokens | Fog of War needs them. The token parity test will fail when the pin moves, as intended |
| Settings gained an "Offline play" row | See §7 |
| Puzzle judging changed (`4f8af7c`) | Already in the bundled engine |

House rules are still version 14 with the same nine rules.

### Fog of War and Rule Bonanza

Both are finished on the server but not yet released: `RELEASED` is false, with a placeholder week starting 4 January 2027. Source: `limited_modes.py` and GolfBot's `docs/superpowers/specs/2026-12-22-rule-bonanza-fog-of-war-design.md`. They extend DESIGN §4.

**Shared by both.** Two players, casual and unrated, with a running total; each has its own queue. There are no challenges, tournaments, large tables, Pass & Play or offline play. The server sends the dates (`ltm_windows`) and queue sizes (`ltm_queue_sizes`), so the app must never hard-code them.

| | Rule Bonanza | Fog of War |
|---|---|---|
| Rules | Every rule in the game at once (22 today; count what the server sends) | House rules |
| Twist | None beyond the rules | The opponent's cards, scores, abilities and move details stay hidden until the game ends |
| Symbol | `wand.and.stars` | `questionmark.circle.fill` |
| Button line | "Every rule, all at once" | "Their cards stay hidden" |

| Work | Milestone | State |
|---|---|---|
| Models, hidden (`null`) values, queues, windows, moves | M1 | **Done.** Whole games of both played against a real server |
| Table drawing: smoke over six places, no number on the opponent's tag, a card back for their held card, still smoke under Reduce Motion | M2 | To do |
| Table play: every ability at once; choosing fogged cards for bonus swaps; no score preview for a swap with the opponent's card (the server refuses it); smoke clearing at the reveal | M3 | To do |
| Results and the timeline once the fog lifts | M4 | To do |
| Start a Game button with countdown, intro sheet with "Don't show again", queue pill, offer line, toast, "has ended" notice | M7b | To do |
| History and profile labels | M6 | To do |
| Release and "someone joined" notifications | M9 | To do |

The fog lifts at the scoring reveal, which can come while the game is still in play. Read `game.fog`; do not work it out from the phase.

Rule Bonanza needs nothing new on the table, but it is the hardest test of M3: every rule and ability has to work together. If the modes go live before M7b, bring the M7b row forward; it depends only on the shared queue screens.

---

## 4. Where the two codebases disagreed

These were never clashes between GolfBot features. Alex and Spencer each wrote a plan, and some code, for the same parts of the app, and gave different answers to the same question. One app can only do one of them.

Alex settled it on 24 December: **the app behaves as the web does, and nothing fails silently.**

### Behaviour

| Question | Alex's code | Spencer's plan (the web's behaviour) | Now |
|---|---|---|---|
| Which tables can you play at? | Two seats, exactly the nine House rules | All of them | **All.** The server says which moves are legal |
| Another player acted just before your move arrived | Give up | Try a flip or draw again if still legal, up to 3 attempts. Otherwise show the reason | **As the web** |
| The connection fails while a move is being sent | Give up | Show "Can't reach Golf. Check your connection." and do not resend | **As the web** |
| The live connection drops | Retry after 1, 2 and 4 seconds, then stop | Retry every 1.8 seconds | **As the web** |
| Can you move while it is down? | No | Yes; moves travel separately | **As the web** |
| An update arrives with the same version number | Take only who is connected | Take all of it | **As the web** |
| The server refuses a move | Reason discarded | Reason shown to the player | **As the web** |
| The server redirects a request | Refused | Not covered | **Alex's.** It protects the player's session |

### Project setup

| Question | Alex's plan | Spencer's plan | Now |
|---|---|---|---|
| Scope | Guest-only beta first | Everything | **Everything** |
| Package | `Packages/GolfCore` | `GolfKit` | **`GolfKit`.** Both had a module named `GolfCore`, and an app cannot include two |
| Devices | iPhone | iPhone and iPad | **Both** |
| Look | Plain system style | The web's design | **The web's design** |
| Test framework | XCTest | Swift Testing | **Swift Testing** for Alex's converted tests and new ones |
| Oldest iOS supported | 17, provisional | 18 | **18** |

Alex's remediation tasks R4–R6 (stale connections, input gating, one submission) are covered by the new `TableConnection` and `MoveSender`, with the web's rules. The parts that belong to screens, such as staying on the table when a refresh fails, move to M3.

---

## 5. Consolidation

One package, one app, one trunk (`main`), short-lived branches, a pull request for each step.

| Step | Work | Who | State |
|---|---|---|---|
| 1 | Push `alex-qwen` and the remediation plan | Alex | **Done** |
| 2 | Combine both lines in `GolfKit` | Alex | **Done** on `alex-qwen`: Spencer's branch merged, Alex's package moved in |
| 3 | Make the core build and test on Windows | Alex | **Done.** The SwiftUI modules and `CGPath` code are left out there |
| 4 | Retire old branches and worktrees | Alex | **Done** |
| 5 | Push `tools/ios/` (the generators) to GolfBot | Spencer | Open. Until then nobody else can regenerate the assets |
| 6 | Point `WEB_COMMIT` at a commit that exists, then fix whatever CI shows next | Spencer | Open. Later CI steps have never run on GitHub, so expect more failures |
| 7 | Build and test the combined package on a Mac | Spencer | Open |
| 8 | Merge `alex-qwen` into `main` by pull request | Both | After 6 and 7 |
| 9 | Move the pin to current GolfBot; bring DESIGN and the appendices up to date | Spencer | After 5 |

---

## 6. Order of work

```text
Consolidate ─▶ M1 ─▶ M2 ─▶ M3 ─▶ M4 ─▶ M5 ─▶ M6 ─▶ M8 ─▶ M10 ─▶ M11
                 │     ▲                       ▲      ▲
                 └─────┴── pure logic          │      ├── M7, M9
                           (Windows)           │      │
                 GolfBot server work ──────────┴──────┘
```

DESIGN's milestones stand, with four changes: a device checkpoint before the full table is polished, missing components given an owner, server work started early, and M7 split so offline does not wait for puzzles.

### M1: Models and networking

| # | Work | State |
|---|---|---|
| 1 | Full snapshots from the real server: 15 kinds of table, every phase (`tools/ios/capture_snapshots.py`) | **Done** |
| 2 | Models, including Fog's hidden values | **Done**, except puzzles (M7) |
| 3 | Live socket, reconnecting, sending moves safely | **Done** |
| 4 | Contract tests against a local GolfBot server (`LiveServerTests`) | **Done**; run by hand, not in CI |
| 5 | `SessionStore`, `PresenceStore`, `TableStore` ([plan](../superpowers/plans/2026-12-24-session-presence-table-stores.md)) | **Done** |
| 6 | Remaining routes, added with the milestone that uses them | Open |

**Exit:** Swift plays a full Practice game against a real server over HTTP and WebSocket. Met on Windows; repeat on a Mac.
**Settled on Windows:** the socket is accepted with the session cookie, which the app writes itself (A §14.2). Apple's networking code is different, so confirm it at the checkpoint.

### Checkpoint: first real move on an iPhone

Alex's plan A, using `GolfDesign` and a plain table: start Practice, flip, take a turn, lock and unlock, then join a browser host. Run the CPython spike on the same phone. This tests the two riskiest assumptions before the expensive table work.

### M2–M3: The table

1. Layout and cards, verified against web geometry.
2. Motion, animation and touch input. The logic is pure and can be built on Windows alongside step 1.
3. Controls for all 16 move actions, Confirm, bonus swaps and abilities. Alex's plan B supplies good test cases.

**Exit:** a full Practice game that matches the web side by side.

### M4–M9: Features

| Milestone | Scope | Needs first |
|---|---|---|
| M4 Home and solo | **Rest of the B §5 components**, results, rules sheet, five-tab home, settings, Tutorial, Play Solo | M3 |
| M5 Other people | Hosting, joining, presence, friends, challenges, emotes, move clock, large tables. Alex's plan C is the first slice | M4 |
| M6 Ranked, records, accounts | Queue screens, with automatic accepting, "someone joined" messages and hiding an offer at a live table; following a session the server had to reopen after a restart; ratings, history, boards, profiles, flags, sign-in | M5; server S2, S3 |
| M7a Offline | Solo and Pass & Play first, then puzzles | M4; spike passed on device |
| M7b Watch, puzzles, limited-time modes | Includes Fog of War and Rule Bonanza | M5; M6 for the shared queue |
| M8 Tournaments | All formats, and following a match that is ready to its table | M5 |
| M9 Platform | Push, links, controllers, iPad input | M6; server S4–S6 |

M7a, M7b and M8 can run in parallel.

### M10–M11: Hardening and release

Full `PARITY.md` audit, accessibility, performance, then TestFlight and the App Store.

### Who can work in parallel

| Track | Machine | Work |
|---|---|---|
| Core | Windows or Mac | Models, API, connection, move logic, animation planning, touch state machine, layout maths, preferences |
| UI | Mac | SwiftUI, snapshots, simulator and device checks |
| Server | Either | S2 Apple sign-in, S3 account deletion, S4 push, S5 links, S6 version check (DESIGN §13). **Start during M4** |

---

## 7. Decisions needed

| # | Decision | Who | Recommendation | Blocks |
|---|---|---|---|---|
| 1 | Whether the Seurat font may be in a public repository | Spencer, who added it | Ask Spencer where the font came from. If its licence does not allow it, take the file out of the repository and add it at build time | App Store release |
| 2 | "Offline play" settings row on iOS | Both | Omit it and record the difference: the engine is always bundled | M4 |

Settled on 24 December: full scope; the web's behaviour everywhere (§4); iOS 18; the repository stays public; first tests on Spencer's device, signed with Spencer's Apple Developer account.

The other open questions are O1–O17 in DESIGN §3.2. None blocks M1.

---

## 8. What was checked

All on Windows, Swift 6.4.4.

| Check | Result |
|---|---|
| `GolfCoreTests`, including every captured snapshot | 85 of 85 pass |
| `GolfAPITests` without a server | 84 of 84 pass; the 5 live tests are skipped |
| `LiveServerTests` against GolfBot `5b0f48f` in debug mode | 5 of 5 pass, driven through the three stores |
| `swift-format` on the changed Swift files | Clean |
| Bundled engine against GolfBot history | Matches `4dd1b2b` plus the `4f8af7c` change exactly |

The live tests found one fault: outside Apple's platforms, Foundation ignores GolfBot's lower-case `set-cookie` header and loses the session. The client now works around it there.

**Not checked:** anything that needs a Mac. That includes building the merged package and app for iOS, SwiftLint, the `CGPath` tests and Spencer's UI, snapshot, simulator and spike results, which are taken from `PARITY.md`. The appendices were sampled, not re-read line by line.
