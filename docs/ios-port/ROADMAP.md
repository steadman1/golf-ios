# Golf for iOS: unified porting roadmap

**Reviewed 24 December 2026.** Covers every branch of `steadman1/golf-ios` after a fresh fetch, plus the local-only branches and worktrees on Alex's PC, compared with GolfBot `main` at `5b0f48f`.

**Goal:** the full GolfBot client on iOS, at feature parity with the web app.

This file says where the port stands and what happens next. It does not replace the specs:

| Question | Authority |
|---|---|
| What must the app do, exactly? | The web source, then the appendices `A`–`J` in this folder |
| How is it built? | [`DESIGN.md`](DESIGN.md) (on `main`) |
| What order, which branch, who is blocked? | This file |
| Is a feature finished? | `PARITY.md` (on `agents/ios-port-zero`) |

`DESIGN.md` and the appendices are not on `alex-qwen`; those links work once the branches are consolidated (§5).

---

## 1. Where the port stands

**There is no playable app on any branch.** Two halves of a foundation exist, built separately, and they have never been combined:

- **Spencer's line** has the design system, the Xcode project and a proof that the offline engine runs on iOS. It has no networking and no game.
- **Alex's line** has the start of the networking and game-state layer. It has no app and no UI.

They barely overlap in code, so most of both can be kept. They do disagree on scope and on several behaviours (§4).

| Measure | Count |
|---|---|
| Features in the DESIGN §4 inventory | 47 |
| Complete | 1 (the design foundation) |
| Started | 6 (session, moves, Practice, offline, haptics, accessibility) |
| Not started | 40 |
| Server routes a client can use, covered in Swift | 5 of 86 |
| Move actions covered | 5 of 16 |
| Table snapshot fields decoded | 11 of 61 top-level, 17 of 35 in `game` |

A few of the 86 routes serve only the browser (offline files, web-push key), so the real target is slightly lower.

### Milestones

| Milestone (DESIGN §17) | State | Where | What is left |
|---|---|---|---|
| M0 Foundations | Built; exit not met | `agents/ios-port-zero` | CI has never passed; CPython spike not run on a physical device; 20 of the 24 shared-component sections in B §5 not built or tracked |
| M1 Models and networking | Started | `alex-qwen` | Most models and routes, live socket adapter, `SessionStore`, presence, snapshot capture, contract tests |
| M2 The table, drawn | Not started | – | All |
| M3 The table, played | Logic for 5 basic moves only | `alex-qwen` | Everything else |
| M4 Home and solo play | Not started | – | All |
| M5 Other people | Not started | – | All |
| M6 Ranked, records, accounts | Not started | – | All |
| M7 Watch, puzzles, offline, limited-time modes | Offline engine proven on simulator | `agents/ios-port-zero` | Everything else |
| M8 Tournaments | Not started | – | All |
| M9 Push, links, controllers, iPad input | Not started | – | All |
| M10–M11 Hardening and release | Not started | – | All |

---

## 2. Branches

| Branch | Contents | Verdict |
|---|---|---|
| `origin/main` | Spencer's specs: `DESIGN.md`, 12 appendices, M0 plans | Base for everything |
| `origin/agents/ios-port-zero` | `main` plus all 19 M0 tasks: `GolfKit`, app target, gallery, `PARITY.md`, CI, `PythonSpike` | **Merge first.** Fast-forwards from `main` |
| `alex-qwen` | `Packages/GolfCore` (models, API client, room store, connection, move mapping), Alex's plans, `.pi` config | **Port the package into `GolfKit`** (§5). **Local only: never pushed** |
| `subagent-test` | Alex's docs and `.pi` config; an ancestor of `alex-qwen` | Superseded |
| `orchestrate/9408a4f4`, `/e1e4ff3c` | Uncommitted alternative versions of `Models.swift` | Superseded by `alex-qwen` |
| `orchestrate/e13c2c96` | Alternative models and API client, partly uncommitted | Superseded, except `LoopbackHTTPServer.swift` (uncommitted), a real local HTTP listener worth keeping for contract tests |
| `orchestrate/dcfffd5b` | Nothing unique | Superseded |
| Local `main` | Two commits behind `origin/main` | Fast-forward |

Four versions of the same `Models.swift` exist because the orchestration runs repeated task A1. Use only the `alex-qwen` one.

---

## 3. Fix these first

1. **Alex's work exists on one PC.** `alex-qwen` is 19 commits ahead of anything on GitHub, and the remediation plan is untracked. Push both.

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
| **Fog of War** and **Rule Bonanza** (`limited_modes.py`; unreleased, placeholder date 4 January 2027) | Missing from DESIGN §4. Add to M7. Fog adds `fog`, `held_hidden` and `ltm`, and sends `null` inside per-seat lists such as `scores`. Alex's `[Int]?` fields cannot decode that, so a Fog table would fail entirely |
| Rule Draft released, 23–30 December 2026 | DESIGN O14 is out of date. The approach (server-driven windows) still holds |
| `--smoke` theme tokens | The token parity test will fail when the pin moves, as intended |
| Settings gained an "Offline play" row | Decide whether iOS shows it: the engine is always bundled |
| Puzzle judging changed (`4f8af7c`) | Already in the bundled engine |

House rules are still version 14 with the same nine rules, and every field in Alex's fixtures still exists.

---

## 4. Conflicts and rulings

Git reports one conflict, in `.gitignore`. **That is misleading.** Both packages define a module called `GolfCore`, which one Xcode project cannot link twice, and the plans contradict each other.

Rulings follow the stated goal, parity: where the two differ on behaviour, the web decides.

| Topic | Alex's line | Spencer's line | Ruling |
|---|---|---|---|
| Scope | Guest-only online beta; offline and accounts later | Everything, including offline | **Full scope.** Alex's A–C path becomes the first playable checkpoint (§6) |
| Package | `Packages/GolfCore` | `GolfKit`, six layered modules | **`GolfKit`** |
| Minimum iOS | 17, provisional | 18 | **18** |
| Devices | iPhone portrait | iPhone portrait and iPad | **Both** |
| Table look | System type, simple cards | The web's exact design | **`GolfDesign`** |
| Which tables work | Two seats, exactly the nine House rules | All tables and rules | **Remove the gate.** The server's `legal` already says what is allowed |
| Move rejected with 409 | Never resend | Web: flips and draws are resent if still legal, up to 3 attempts | **Web's rule.** A 409 means the move was not applied, so resending is safe. **Keep Alex's rule for timeouts:** the outcome is unknown, so never resend |
| Lost socket | Retry after 1, 2, 4 s, then stop | Web: every 1.8 s, indefinitely | **Web's rule** |
| Playing while the socket is down | Input blocked | Moves are plain HTTP and keep working | **Web's rule** |
| Same-version update | Merges only `connected` (`f5b2327`) | Web takes the whole snapshot | **Take live frames whole.** Emotes and watcher counts arrive without a version change and would be lost. Keep ignoring late same-version HTTP replies |
| Error text | Server's `detail` is discarded | Shown to the player word for word | **Keep `detail`** |
| Redirects | All refused | Not covered | **Alex's.** It protects the session cookie |
| Tests | XCTest | Swift Testing | **Both run together.** Move Alex's as they are; write new ones in Swift Testing |
| Fixtures | 26 trimmed responses | Full captures planned, not built | **Full captures.** Keep the 26 as regression tests |

The table gate matters most. Given live snapshots from current GolfBot, Alex's code marks a three-player table and a three-player Pass & Play table as needing a refresh, and offers 0 of the Tutorial's 6 legal opening flips. Practice and the Daily Puzzle work.

### Alex's open remediation tasks (R4–R6)

R1–R3 are done. R4–R6 fix real faults, but do them **after** the move into `GolfKit`, with these changes:

| Task | Keep | Change |
|---|---|---|
| R3 (done) | Source-aware delivery | Same-version rule, as above |
| R4 Stale connections | All of it | – |
| R5 Input gating | Refresh on foreground; seat and room checks | 1.8 s retry; do not block moves on the socket; a failed session refresh must not send the player home |
| R6 One submission | All of it | Add the 409 resend cases |

---

## 5. Consolidation

One package, one app, one trunk (`main`), short-lived branches, a pull request for each step.

| Step | Work | Who | Done when |
|---|---|---|---|
| 1 | Push `alex-qwen` and the remediation plan | Alex | On GitHub |
| 2 | Push `tools/ios/` to GolfBot | Spencer | Another machine can regenerate the outputs |
| 3 | Set `WEB_COMMIT` to `4dd1b2b` to unblock CI, then fix whatever CI shows next | Spencer | CI passes. Later steps have never run on GitHub, so expect more failures |
| 4 | Merge `agents/ios-port-zero` into `main` | Spencer | `main` has the app and `GolfKit` |
| 5 | Move `GolfCore` into `GolfKit` on a new branch from `main` | Alex | Alex's 101 tests and Spencer's tests pass in one package |
| 6 | Make the core build on Windows | Alex | `swift test` passes on Windows and macOS |
| 7 | Move the pin to current GolfBot; add Fog of War and Rule Bonanza to DESIGN §4 and the appendices | Spencer | Regeneration check is clean |
| 8 | Retire the old branches and worktrees | Both | After saving `LoopbackHTTPServer.swift` and tagging `alex-qwen` |

Do not merge `alex-qwen` directly: 14 of its 30 commits only change `.pi` tool config, and it would add the second `GolfCore`. Copy the files across in one commit that names the source commit.

### Step 5: where each file goes

| From `Packages/GolfCore` | To `GolfKit` | Work |
|---|---|---|
| `Models.swift` | `GolfCore/Models/` | Extend to all fields; typed `CardRef`; unknown values tolerated |
| `TurnOptions.swift` | `GolfCore/Logic/MoveDeriver.swift` | Remove the House-only gate; add the other actions |
| `RoomStore.swift` | `GolfCore/Logic/`, used by `TableStore` | Same-version rule |
| `Endpoints.swift`, `GolfAPI.swift` | `GolfAPI` | Keep `detail`; add routes by area |
| `RoomConnection.swift` | `GolfAPI/TableConnection.swift` | R4–R6 as amended; **write the live socket and clock adapters, which do not exist yet** |
| Tests and fixtures | `GolfCoreTests`, new `GolfAPITests`, `Fixtures/snapshots/` | Move unchanged |

### Step 6: Windows

`GolfKit` does not build on Windows today because `GolfCore` imports CoreGraphics. The fix is small. In a scratch copy, falling back to `Foundation` and guarding the `CGPath` code (`IconPath`, `RoughEdgeGlyph`, one function in `RoughEdge`) was enough: **all 32 remaining core tests passed on Windows**, including the exact rough-edge comparison. The seven `CGPath` tests stay Mac-only.

`Package.swift` must also leave out the SwiftUI modules on Windows. That part is untested.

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

1. Capture full snapshots from the real server, covering every phase, rule and table type. **Everything later depends on this.**
2. Complete the models, including Fog's `null` values.
3. Live socket and clock adapters, then R4–R6 as amended.
4. Remaining routes, `SessionStore`, presence.
5. Contract tests against a local GolfBot server.

**Exit:** Swift plays a full Practice game against a real server over HTTP and WebSocket.
**Settle here:** whether the WebSocket sends the session cookie and an `Origin` header (A §14.2). If it fails, the connection design changes.

### Checkpoint: first real move on an iPhone

Alex's plan A, using `GolfDesign` and a plain table: start Practice, flip, take a turn, lock and unlock, then join a browser host. Run the CPython spike on the same phone. This tests the two riskiest assumptions before the expensive table work.

### M2–M3: The table

1. Layout and cards, verified against web geometry.
2. Motion, animation and touch input. The logic is pure and can be built on Windows alongside step 1.
3. All 16 move actions, Confirm, bonus swaps and abilities. Alex's plan B supplies good test cases.

**Exit:** a full Practice game that matches the web side by side.

### M4–M9: Features

| Milestone | Scope | Needs first |
|---|---|---|
| M4 Home and solo | **Rest of the B §5 components**, results, rules sheet, five-tab home, settings, Tutorial, Play Solo | M3 |
| M5 Other people | Hosting, joining, presence, friends, challenges, emotes, move clock, large tables. Alex's plan C is the first slice | M4 |
| M6 Ranked, records, accounts | Queues, ratings, history, boards, profiles, flags, sign-in | M5; server S2, S3 |
| M7a Offline | Solo and Pass & Play first, then puzzles | M4; spike passed on device |
| M7b Watch, puzzles, limited-time modes | Includes Fog of War and Rule Bonanza | M5; M6 for the shared queue |
| M8 Tournaments | All formats | M5 |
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
| 1 | Accept full scope over the guest-only beta | Both | Yes; it matches the goal | Step 5 |
| 2 | Accept the rulings in §4 | Both | Yes | Step 5 |
| 3 | iOS 18 minimum | Both | Yes, unless a test phone cannot run it | Step 5 |
| 4 | Seurat font in a public repository | Both | Check the licence, or make the repository private meanwhile | Nothing technical |
| 5 | Which iPhone is the test device, and who signs builds | Spencer | – | The checkpoint |
| 6 | "Offline play" settings row on iOS | Both | Omit it and record the difference | M4 |

The other open questions are O1–O17 in DESIGN §3.2. None blocks M1.

---

## 8. What was checked

| Check | Result |
|---|---|
| Alex's package at `f5b2327`, Windows, Swift 6.4.4 | 101 of 101 tests pass |
| Spencer's `GolfCore` on Windows, scratch copy with the guards above | 32 of 32 pass; 7 Mac-only tests left out |
| Bundled engine against GolfBot history | Matches `4dd1b2b` plus the `4f8af7c` change exactly |
| Live snapshots from GolfBot `5b0f48f` through Alex's models | All decode; three-player, Pass & Play and Tutorial tables are blocked by the gate |
| A Practice snapshot edited to the Fog of War shape (`null` scores) | Fails to decode, as §3 says. No real Fog table was captured |
| Trial merges | Each branch merges cleanly into `main`; together they conflict only in `.gitignore` |

**Not checked:** anything that needs a Mac. Spencer's UI, snapshot, simulator and spike results are taken from `PARITY.md` and have not been reproduced by CI or on this machine. The appendices were sampled, not re-read line by line.
