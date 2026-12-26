# Remaining iOS Features: Master Plan

> **For agentic workers:** this is the index. Each plan it lists is executed on its own with superpowers:subagent-driven-development or superpowers:executing-plans. Read this file before any of them: its constraints and names apply to every task.

**Goal:** everything live in the GolfBot web app is on iOS and behaves as it does on the web.

**Spec:** [`DESIGN.md`](../../ios-port/DESIGN.md) and appendices A–J, written at GolfBot `4b87c8f`; [`ROADMAP.md`](../../ios-port/ROADMAP.md) for what changed since. Where they disagree with the web source at `5b0f48f`, the source wins.

## What is left, and what stops it

Checked on 24 December 2026 against DESIGN §4 (47 features) and the two modes added since. Of the 49, one is finished (the design foundation) and one nearly (the session). Nothing stops the other work but the parts named in the last column.

**Ready** means it can be written, tested and shown working with a Windows PC, GitHub's Mac and a local GolfBot server, today.

| Feature | Plan | Ready? |
|---|---|---|
| Session, resume | done; P1 uses them | Ready |
| Play Solo by tapping: table, results, Home button | **P1** | Ready |
| Table: wide layout, every card mark and design, tags, rolling scores, rule stickers, prompts | P2 | Ready |
| Table: motion, dragging, confirm and undo, score preview | P2 | Ready; the feel needs an iPhone later |
| Table: bonus swaps, Beggars, Fantastic 4, lock, peek, burn, Socialism | P1 (tap), P2 (drag, drawn in full) | Ready |
| Fog of War and Rule Bonanza at the table | P2 | Ready: `ltm_windows` can be opened on a local server |
| Results with graph, rules sheet, table menu, leave prompt | P3 | Ready |
| Five-tab Home, Start a Game, welcome | P3 | Ready |
| Settings, themes, what's new, Notifications page and History | P3 | Ready |
| Match setup, Practice, Play Solo with rules | P3 | Ready |
| Tutorial | P3 | Ready |
| Patch notes, How to Play | P3 | Ready |
| Play with Friends, waiting room, invitations | P4 | Ready |
| Friends, invite links, challenges | P4 | Ready; opening a link in the app waits for universal links |
| Emotes, move clock, tables of up to 32, friends beside the table | P4 | Ready |
| Ranked and its splits, Quick Play | P4 | Ready, with test accounts written into a local server's database (P4 Task 1) |
| Split recap | P5 | Ready |
| Match history, boards, You tab, profiles, compare | P5 | Ready |
| Flags, unlocks, Your Deck | P5 | Ready |
| Google sign-in | P5 | **Blocked:** an iOS client ID from the game's Google project |
| Sign in with Apple, delete account | P5 (app side) | **Blocked:** server parts S2 and S3, and an Apple developer account |
| Unique name, account sheets, preference sync, sign out | P5 | Ready, with the same test accounts |
| Watching, win odds; Pass & Play | P6 | Ready |
| Daily Puzzle, Rule Puzzles, Puzzle Rush, Rule Draft, PuzzleBot | P6 | Ready |
| Fog of War and Rule Bonanza queues, intro sheets, countdowns | P6 | Ready |
| Offline Solo, Puzzles, Pass & Play | P6 | Ready in the simulator; shipping it waits for one run on an iPhone |
| Tournaments, brackets, awards | P7 | Ready |
| Controllers, haptics, keyboard and pointer | P8 | Ready to write; **an iPhone or iPad** is needed to confirm them |
| VoiceOver, Reduce Motion, larger type | every plan, audited in P8 | Ready |
| Push notifications | P8 (app side) | **Blocked:** server part S4 and an Apple push key |
| Universal links | P8 (app side) | **Blocked:** server part S5 and the app's Apple team ID |
| "Update the app" gate | P8 | App side ready; does nothing until server part S6 |
| Debug tools, demo tables, server switcher | P8 | Ready |
| App Store release | – | **Blocked:** developer account, the Seurat font's licence, the privacy page |

## Global constraints

- iOS 18.0, iPhone (portrait) and iPad (every orientation). Swift 6 language mode, complete concurrency checking. No third-party runtime dependency but Google Sign-In.
- The server decides everything about the game. No rule, score, hidden card or legal move is worked out on the device: moves come from `legal`.
- **Nothing fails silently.** Every failed request the player asked for ends in a toast with the server's `detail`, or with `APIError.message`. Every wait has a way out.
- Copy is the web's, word for word, with its punctuation (`…`, `–`, `’`, `·`). Text from the server is shown as received.
- Dates of limited-time modes, rule counts and queue sizes come from the server and are never written into the app.
- Tolerant decoding: an unknown enum value or an extra key never breaks a screen.
- `swift-format` (4 spaces, 100 columns) and SwiftLint clean. SwiftLint refuses force unwraps, casts and `try!`, `Bool?` and `print`.
- No colour literal outside `Theme`, no raw size outside `Unit`. Sizes are written in the web's rem.
- Reduce Motion is honoured, and every control has a VoiceOver label, in the task that builds it.
- New Swift files go in `GolfKit`, never in `Golf/`: the committed Xcode project lists `Golf/`'s files one by one, and only a Mac can regenerate it.
- `ViewModel`-style logic is tested without a view. `GolfCore` and `GolfAPI` must keep building on Windows: no SwiftUI, UIKit, CoreGraphics-only or `os` import there. `CGPoint`, `CGSize` and `CGRect` come from Foundation.
- Commits go to `alex-qwen`. GolfBot's `main` deploys the live site and is never touched.

## Where things go

| Layer | Holds | Tested by |
|---|---|---|
| `GolfCore/Models` | What the server sends | Decoding captured answers |
| `GolfCore/Logic` | Pure decisions: layout, moves, wording, animation plans | `GolfCoreTests`, on Windows and Mac |
| `GolfAPI` | Routes, client, socket, stores (`@MainActor @Observable`), and in `App/` the app model and router | `GolfAPITests` with fakes; `LiveServerTests` against a real server |
| `GolfDesign` | Stickers, controls, sheets, toasts, pages | `GolfDesignTests`, Mac |
| `GolfTable` | The table and all that stands over it | Fixture-driven tests and pictures, Mac |
| `GolfFeatures` | One folder per screen, views only. Does not build on Windows | Store tests; UI tests, Mac |
| `Golf/` | The `@main` shell only | – |

## Names fixed here

Later plans use these and do not rename them. DESIGN §6.1's other names (`TableDiff`, `SpringIntegrator`, `FlightPath`, `PointerStateMachine`, `EffectParser`, `HomePager`, `MoveClock`, `Preferences`, `BracketLayout`, `ChartScale`, `SpatialNavigator`) also stand.

| Name | Module | Made in | What it is |
|---|---|---|---|
| `TableSide` (`.mine`, `.theirs`) | GolfCore | P1 | Which hand on screen; not a seat |
| `TableSpot` (`.card(CardRef)`, `.held`) | GolfCore | P1 | Something that can be tapped; `TableStore.selection` is a list of these |
| `TablePart`, `Placement` | GolfCore | P1 | A thing on the table; its centre, size, rotation and z |
| `TableLayout` | GolfCore | P1 (phone), P2 (wide) | `placement(of: TablePart) -> Placement?`, `spot(at: CGPoint, …) -> TableSpot?` |
| `Destination` | GolfCore | P1 | `spot`, `move`, `label`; from `MoveDeriver.destinations(from:)` (web `movesFrom`) |
| `TableAction` | GolfCore | P1 | The five buttons; `MoveDeriver.move(for:selection:) -> Move?` |
| `TapRules`, `TapOutcome` | GolfCore | P1 | What a tap does (C2 §3.2) |
| `TablePrompt` | GolfCore | P1 | The line that says what to do (C1 §8.1) |
| `ResultWords` | GolfCore | P1 | Every sentence of the results (C1 §10.2) |
| `CardView`, `TableView`, `ResultsView` | GolfTable | P1, finished in P2 and P3 | Views |
| `AppConfiguration` | GolfAPI (`App/`) | P1 | Server address and app version, from Info.plist and launch arguments |
| `AppModel` | GolfAPI (`App/`) | P1 | Launch, resume, failures; owns the stores; `@MainActor @Observable`. No view code, so Windows tests it |
| `Router`, `Route` | GolfAPI (`App/`) | P1 (`.home`, `.table`), P3 (all) | Which page is up |
| `RootView`, `HomeView` | GolfFeatures | P1, replaced inside in P3 | Views |
| `PreferencesStore` | GolfAPI | P3 | Preferences by the web's keys, over `DeviceStorage` |
| `CatalogStore` | GolfAPI | P3 | Rules, avatars, emotes, match options |
| `QueueBanner` | GolfFeatures | P4 | The queue pill; P6 adds the limited-time modes to it |
| `FlagsStore`, `DeckStore` | GolfAPI | P5 | Flags, what they unlock, Your Deck |
| `TableChannel` | GolfAPI | P6 | What `TableStore` talks to: the server, or the offline engine |

## How it is checked without owning a Mac

1. **Windows:** `swift test --package-path GolfKit` runs `GolfCoreTests` and `GolfAPITests`.
2. **Windows, with a server:** `GOLFBOT_URL=http://127.0.0.1:<port>/golf/` also runs `LiveServerTests` against a local GolfBot at `5b0f48f` with debug mode on.
3. **GitHub's Mac, on every push to the pull request:** lint, all package tests, pictures of the screens, the app build, and (from P1) an app in the simulator playing against a GolfBot server on the same machine. Pictures and recordings are kept as artifacts. A new or changed reference picture fails the snapshot job, which leaves it in the artifact `pictures`; it is committed after being compared with the web (P1 Task 6).
4. **An iPhone:** feel, haptics, frame rate, and the offline engine. Needs Spencer or a developer account. No task in these plans waits for it.

## The plans, in order

```text
P1 first playable ─┬─▶ P2 table ───────┬─▶ P4 other people ─┬─▶ P6 watch, puzzles, offline ─┐
                   └─▶ P3 home, solo ──┘                    ├─▶ P7 tournaments ─────────────┼─▶ P8 platform
                                                            └─▶ P5 records, identity ───────┘
```

| Plan | Ends with |
|---|---|
| [P1 First playable](2026-12-24-p1-first-playable.md) | A whole solo game, played by tapping, in the simulator |
| [P2 The table](2026-12-24-p2-table.md) | The table looks and feels as on the web, in every mode |
| [P3 Home and solo](2026-12-24-p3-home-and-solo.md) | Five tabs, settings, themes, match setup, Tutorial |
| [P4 Other people](2026-12-24-p4-other-people.md) | Two devices play each other; queues; friends; emotes |
| [P5 Records and identity](2026-12-24-p5-records-and-identity.md) | History, boards, profiles, flags, accounts |
| [P6 Watch, puzzles, offline](2026-12-24-p6-watch-puzzles-offline.md) | Every other way to play, and play with no connection |
| [P7 Tournaments](2026-12-24-p7-tournaments.md) | A tournament from hosting to awards |
| [P8 Platform](2026-12-24-p8-platform.md) | Controllers, keyboard, haptics, notifications, links, audit |

P2 and P3 can run side by side once P2's Tasks 6, 7 and 15 are in, and so can P5, P6 and P7. Fog of War and Rule Bonanza need P2, then the queue tasks of P4 and P6. If the web releases them early, do those next.

## What is blocked, and who can unblock it

| Needed | For | Who |
|---|---|---|
| An Apple developer account: team ID, push key, Sign in with Apple | Notifications, links, Apple sign-in, TestFlight, the App Store | Spencer has one |
| An iOS client ID in the game's Google project | Google sign-in | Alex |
| Server parts S2–S6 (DESIGN §13), then deployed to the Pi | Apple sign-in, account deletion, push, links, the update gate | P8 Tasks 19–25 write and test them on a GolfBot branch, `ios-server`; only Alex can merge and deploy |
| An iPhone, once | Offline play's go-ahead; how the table feels | Spencer |
| `tools/ios/` pushed to a GolfBot branch, not `main` | Moving the art and icons to a newer web version | Spencer |
| The Seurat font's licence | The App Store, and keeping the file in a public repository | Spencer |

The art is pinned to GolfBot `4dd1b2b` and stays there until `tools/ios/` is pushed; behaviour follows `5b0f48f`, and P6 Task 1 rebuilds the offline engine from it.

Each plan builds the app's side of these up to the missing piece, and hides a button that cannot work yet, so nobody meets a dead end.

## Choices made, unless you say otherwise

Each is explained under "Questions" in its plan.

| Plan | Question | Planned |
|---|---|---|
| P2 | An iPad held upright cuts off the left edge of the action bar, on the web too | The same |
| P2 | Cards a lock, peek or burn can be used on are not marked on a touch screen | The same as the web |
| P3 | Where the app opens after iOS closed it during a game | Home, with `Resume your table`, as the web |
| P3 | The closing note in Settings calls it a "website" | "app" |
| P4 | Removing a friend takes one tap, with no question | The same as the web |
| P4 | A system share button beside `Copy` in the waiting room | Added |
| P5 | TestFlight with Google sign-in alone, before Apple's works | Yes; never in the App Store |
| P5, P8 | What a deleted player's games are kept under | `Deleted player` |
| P6 | Leaving an offline puzzle deletes a saved offline game, on the web | The saved game is kept |
| P6 | The `Offline play` row in Settings | Left out: the engine is always in the app |
| P6 | Two small web faults (hidden puzzle results stay hidden; draft watchers read `Rules drafted` early) | Copied, and listed in `PARITY.md` |
| P7 | The host's Back closes an open lobby for everyone, with no question | Asks once anybody else has joined |
| P8 | Signing in with Apple as a player who has a Google account | A separate account |
| P8 | What is said when iOS blocks notifications | `Notifications are blocked for Golf. Allow them in Settings.` |
