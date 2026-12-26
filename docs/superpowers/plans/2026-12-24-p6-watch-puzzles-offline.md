# P6: Watching, Puzzles, Sharing a Device, Offline and the Limited-Time Modes Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** every other way to play is in the app: watching, Pass & Play, puzzles, the limited-time modes, and playing with no connection.

**Architecture:** what a screen says and does is decided by value types in `GolfCore` and stores in `GolfAPI`, tested on Windows. `TableStore` stops talking to the server directly and talks to a `TableChannel`: the server, a table being watched, or the offline engine. The offline engine is GolfBot's own `offline_table.py` in an embedded CPython; `GolfEngine` only runs it.

**Tech Stack:** Swift 6, SwiftUI, Swift Testing, CPython 3.15.3 (PEP 730 XCFramework), XcodeGen, FastAPI's test client (captures only).

**Spec:** [`F`](../../ios-port/F-puzzles.md); [`I`](../../ios-port/I-home-tabs.md) §6; [`D1`](../../ios-port/D1-screens-home-setup.md) §13–14; [`G`](../../ios-port/G-tutorial-welcome-ruledraft.md) §9–14; [`J`](../../ios-port/J-offline.md); [`A`](../../ios-port/A-server-contract.md) §A3.5, A8; [`C1`](../../ios-port/C1-table-rendering.md) §15. Master plan: [`P0`](2026-12-24-p0-remaining-features.md). `app.js`, `board.js`, `tabs.js`, `offline.js`, `server.py` and `offline_table.py` below are GolfBot at `5b0f48f`.

## Global Constraints

- Everything in P0's "Global constraints", "Where things go" and "Names fixed here".
- *Windows* means `swift test --package-path GolfKit --filter <Suite>`. *Live* means `LiveServerTests` with `GOLFBOT_URL` naming a local debug server at `5b0f48f`, never the public one. *CI* means the pull request's "Swift tests", "App build and snapshots", "Python spike", "Project file" and "Plays in the simulator" jobs. SwiftUI and `GolfEngine` are checked by *CI* only.
- A limited-time mode is shown only while the server's window for it says so. A window never told, or with `released: false`, shows nothing. The app holds no dates.
- The server's own words are never copied into the app.
- Commit messages end with `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`.

## Review Focus

1. **The turn passes while the last move is still being seen.** The next player's hand never shows before their card is up, and no touch reaches the table until they press `I'm {name}`, whatever arrives meanwhile. (Task 7)
2. **The watched table closes, or the connection drops, just as the spectator leaves.** Following stops for good; nobody is pulled back to a table. (Task 5)
3. **A mode ends while its sheet is open or its queue is joined.** The button goes, the tap says it has ended, and the queue can still be left. (Task 12)
4. **A race's start is told late, or the app was away when time ran out.** The clock never jumps for small lateness, never goes below zero, and the result still comes up. (Task 14)
5. **The app is stopped during an offline game, or updated before it is opened again.** The same game comes back with the same hidden cards, or it is dropped with a sentence; the player is never stuck. (Task 16)

## What earlier plans provide

| From | Used here |
|---|---|
| P1 | `AppModel` (`table`, `router`, `resumeTable()`, `leaveTable()`), `TableLayout`, `TablePrompt`, jobs "Project file" and "Plays in the simulator", `serve_golfbot.sh` |
| P2 | `TableInput`, `TableView`'s `above:`, `TableDiff`, `TableAnimator`, `ScoreTag` (`.movesLeft` done), `CalloutView`, fog drawing, `TableMotion.restsIn(at:)` |
| P3 | `HomeStore.register`, `.isOffline`; `StartGame.rows(isSeated:offered:)`, `StartMode`; `AppModel.giveUpSeat()`; `SetupDraft`, `AvatarWheel`; `ResultsHold`, `ResultLetters`; `RulesSheetContent`, `TableMenu`; `Preferences` keys and strings; `RuleBook`; `AgoWords`; shared views |
| P4 | `QueueLook.all`, `QueueBanner`, `AppModel.toggleQueue(_:)`, `StartMode.countWords(_:)`, `ChallengeMode`, `FriendsStore`, `EmoteStage`, spectators' bubbles |

**Order.** Tasks 1, 2, 3, 4, 7 and 10 need only what is on the branch today. Task 5 comes after P2, which also changes `TableStore`; Tasks 16–18 need only Tasks 5 and 7 and P1. Tasks 6, 8, 9, 11 and 19 need P2 and P3 (friends' binoculars and emotes: P4). Tasks 12–15 also need P4's Tasks 5 and 6, and Task 15 its Task 9. For Fog of War and Rule Bonanza alone, Tasks 3 and 12 are enough.

## File map

| File | Holds |
|---|---|
| `GolfCore/Models/Puzzles.swift`, `Race.swift`, `WatchedGame.swift` | Wire types |
| `GolfCore/Logic/TimedMode.swift`, `ModeClock.swift` | The four limited-time modes |
| `GolfCore/Logic/WatchBoard.swift`, `WatchCard.swift` | The Watch tab |
| `GolfCore/Logic/PassHandOver.swift`, `PassPlaySetup.swift` | Sharing a device |
| `GolfCore/Logic/PuzzleWords.swift`, `PuzzleResult.swift`, `PuzzleLevel.swift` | Puzzles |
| `GolfCore/Logic/DraftBoard.swift`, `RaceClock.swift`, `RaceBoard.swift` | Overlays |
| `GolfAPI/TableChannel.swift`, `ServerChannel.swift`, `WatchingChannel.swift` | What a table talks to |
| `GolfAPI/Stores/WatchStore.swift`, `PuzzleStore.swift`, `ModeStore.swift`, `RaceStore.swift` | Tabs and modes |
| `GolfAPI/Offline/OfflineEngine.swift`, `OfflinePlay.swift`, `EngineChannel.swift`, `GolfAPI/Reachability.swift` | Offline play, less the engine |
| `GolfAPI/App/AppModel+Play.swift` | Going to and from these tables |
| `GolfEngine/OfflineTable.swift` | The engine, behind `OfflineEngine` |
| `GolfPython/` (new target) | The C shim and `Python.xcframework` |
| `GolfTable/Overlays/`, `GolfTable/Puzzles/`, `GolfFeatures/Watch/`, `PassPlay/`, `Puzzles/`, `Modes/` | Views |
| `tools/ios/bundle_engine.py`, `capture_offline.py` | The engine bundle, and transcripts to test against |

### Task 1: Captures, and an engine bundle this repo can build
The committed `engine-bundle.json` (30 modules) was made from an older GolfBot, by a tool that is on no pushed branch. Its format is known: rebuilding it in memory gives the committed bytes. It is `json.dumps({"files", "rules", "version"}, sort_keys=True, separators=(",", ":")) + "\n"`, where `version` is the sha256 of `name\0text\0` for each file in name order, then `RULES.md\0` and the rules. The live source gives 31 modules (`limited_modes.py` is new) and version `3b3b68909ecb52ad40de5dfc8a993e44e5643420ca5ea33341ec8c9f85bbe3e9`.

**Files:**
- Create: `tools/ios/bundle_engine.py`, `tools/ios/capture_offline.py`, `Fixtures/offline/{solo,passplay,puzzle,errors}.json`, `Fixtures/snapshots/{watching,race}.json`
- Modify: `tools/ios/capture_snapshots.py`, `Fixtures/answers.json`, `GolfEngine/Resources/engine-bundle.json`, `.github/workflows/ci.yml`, `GolfKit/Tests/GolfEngineTests/EngineBundleTests.swift`

**Interfaces:**
- `bundle_engine.py <GolfBot> [--check]`: reads `offline_bundle.python_bundle()` from the checkout, moves `RULES.md` from `files` to `rules`, writes LF. `--check` writes nothing and exits 1 when the file differs.
- `capture_offline.py <GolfBot> <out>`: runs `offline_table.py` in desktop Python and writes `{"calls": [{"name", "args", "answer"}]}` for each script, with a fixed seed.
- `answers.json` gains `watching`, `puzzleToday`, `puzzleMarks`, `raceOff`, `raceGathering`, `raceCountdown`, `raceRunning`, `raceOver`.
- [ ] **Step 1: Write the failing check.** In `ci.yml`, "Lint and regeneration" also checks GolfBot out at the commit in `Fixtures/snapshots/SOURCE` and runs `python3 tools/ios/bundle_engine.py ../GolfBot-play --check`. Remove the step that looks for GolfBot's own tool. In `EngineBundleTests`, expect the closure to hold 31 modules and `limited_modes.py`.
- [ ] **Step 2: Write the tool**, then prove it on the old source: `python tools/ios/bundle_engine.py <GolfBot at 4dd1b2b> --check` → exit 0, the committed bytes. Then at `5b0f48f` → exit 1.
- [ ] **Step 3: Rebuild** at `5b0f48f` and run `--check` again → exit 0 and the version above.
- [ ] **Step 4: Capture tables.** `watching`: a spectator at a solo table in play (with `odds`), at its end, at a Rule Draft table mid-draft and at a Daily Puzzle. `race`: with `puzzle_race.window` patched open and a clock stepped by hand, one of `gathering`, `countdown`, `running` before a move, `running` after a best move, `running` after a missed one, and `over` with three racers, one of whom left. The secret scan must still pass.
- [ ] **Step 5: Capture transcripts.** `solo`: `start`, six moves, `bot_wait`/`bot_move` as asked, `saved`, `resume`, `state`. `passplay`: three players to `round_over`, then `next_round`, with `saved` after every call. `puzzle`: two puzzles with a move each. `errors`: a stale version (409), an illegal move, an `act` with no table (404), a `resume` of a save whose `patch` is `0.0.0` (it answers `null`).
- [ ] **Step 6: Run** `CapturedTablesTests` on *Windows*: every new snapshot decodes. **Commit** `test: capture watching, races and offline play, and build the engine bundle here`

### Task 2: Puzzles and races are read
**Files:** Create `GolfCore/Models/Puzzles.swift`, `Race.swift`. Modify `TableSnapshot.swift` (`puzzle: TablePuzzle?`), `Presence.swift` (`race: Race?`), `Endpoint.swift`. Test `GolfCoreTests/PuzzleTests.swift`, `GolfAPITests/EndpointTests.swift`.

**Interfaces:** Produces:
```swift
public enum TablePuzzle: Decodable, Equatable, Sendable { case daily(DailyPuzzle), move(RulePuzzle) }   // by `kind`
public struct DailyPuzzle: Decodable, Equatable, Sendable {
    public let number: Int, day: String, attempts: Int, best: Int?, rank: Int?
    public let theme: PuzzleTheme, board: [MarginRow], last: DailyTry? }
public struct PuzzleTheme: Decodable, Equatable, Sendable { public let name: String, blurb: String?, faceUp: Int, moves: Int, rules: [String], isHouse: Bool }
public struct DailyTry: Decodable, Equatable, Sendable { public let score, bot, margin: Int, isNewBest: Bool }
public struct MarginRow: Decodable, Equatable, Sendable, Identifiable { public let id: String?, name: String, avatar: String, margin: Int, attempts: Int, isMine, isFriend: Bool, rating: Int?, isProvisional: Bool }
public enum Difficulty: WireEnum { case easy, medium, hard, expert, impossible; case unknown(String) }
public struct RulePuzzle: Decodable, Equatable, Sendable { public let count: Int, rule: String, difficulty: Difficulty?, faceUp: Int, house, addons: [String], last: MoveMarks?, race: Race? }
public struct MoveMarks: Decodable, Equatable, Sendable {
    public let isBest, isTopThree: Bool, score: Int, bot: Int?, value: Double, place: Int?, moves: Int
    public let played: [MovePart], top: [RankedMove], marks: PuzzleMarks?, progress: LevelProgress?, racePoints: Int? }
public struct RankedMove: Decodable, Equatable, Sendable { public let place: Int, parts: [MovePart], value: Double, isYours: Bool }
public enum MovePart: Decodable, Equatable, Sendable { case text(String), card(Card, at: CardRef?) }
public struct PuzzleMarks: Decodable, Equatable, Sendable { public struct Tally { public let puzzles: Int, best, topThree: Double? }; public let all, week: Tally }
public struct LevelProgress: Decodable, Equatable, Sendable { public let earned, total, perLevel, levelStep, levelsPerStep: Int }
public struct PuzzleToday: Decodable, Equatable, Sendable { public let number: Int, hand: [Slot], board: [MarginRow], theme: PuzzleTheme, players, moves: Int, day: String, best, rank: Int? }
public struct Race: Decodable, Equatable, Sendable {
    public enum Stage: WireEnum { case off, gathering, countdown, running, over; case unknown(String) }
    public let id: String, stage: Stage, duration: Int, racers: [Racer], startsIn, remaining: Double?, place: Int?, tableID: String? }
public struct Racer: Decodable, Equatable, Sendable { public let seat: Int, name, avatar: String, points, solved, best: Int, hasLeft, isYou: Bool }
```
- Endpoints: `.puzzleToday(limit: Int)`, `.startDaily`, `.puzzleMarks`, `.startRulePuzzle(addons: [String])`, `.race`, `.joinRace(as:)`, `.leaveRace`, `.games` (`GET /api/spectate`), `.watch(_ id:)`, `.followWatched`, `.stopWatching`. `Endpoint.passAndPlay(_:rules:first:)` gains `first: StartPolicy` (it is not sent today; server.py:216–222).
- [ ] **Step 1: Write the failing tests:**
```swift
@Test func aFinishedDailyIsRead() throws {                         // Fixtures/snapshots/daily-puzzle.json, the last
    guard case .daily(let puzzle)? = try captured("daily-puzzle", 7).puzzle else { Issue.record("not the daily"); return }
    #expect(puzzle.number == 31 && puzzle.best == 3 && puzzle.rank == 1 && puzzle.theme.name == "Open Book")
    #expect(puzzle.last == DailyTry(score: 38, bot: 35, margin: 3, isNewBest: true))
}
@Test func aPlayedMoveIsRead() throws {                            // rule-puzzle.json, the last
    guard case .move(let puzzle)? = try captured("rule-puzzle", 2).puzzle, let last = puzzle.last else { Issue.record("no marks"); return }
    #expect(puzzle.difficulty == .easy && puzzle.rule == "all_in_color" && puzzle.addons.count == 6)
    #expect(!last.isBest && !last.isTopThree && last.place == 6 && last.moves == 8 && last.value == -9.4)
    #expect(last.top.map(\.place) == [1, 2, 3] && last.played.first == .text("Swap discard ("))
}
@Test func anOfflinePuzzleHasNoDifficultyOrProgress() throws       // Fixtures/offline/puzzle.json: both nil, not an error
@Test func noRaceIsNoRace() throws                                 // {"status":"off"} in presence → race == nil
@Test func aPuzzleOfALaterKindStillShowsTheTable() throws          // "kind":"trio" → table.puzzle == nil, the table decodes
@Test func passAndPlaySaysWhoStarts() throws                       // body["first"] as? String == "random"
```
- [ ] **Step 2: Run** *Windows* `PuzzleTests`: does not compile. **Implement. Run:** PASS, and `CapturedTablesTests` still passes. **Commit** `feat: read puzzles and races`

### Task 3: When a limited-time mode is out, and what it says
The web takes a race window never told as open (F §14.1). The app takes it as gone, like the other modes, so an old answer cannot offer a mode that is over.

**Files:** Create `GolfCore/Logic/TimedMode.swift`, `ModeClock.swift`. Test `GolfCoreTests/TimedModeTests.swift`.

**Interfaces:**
- Consumes: `ModeWindow { open, opensIn, closesIn, days, released }`, `QueueMode`, `Presence`/`Session` windows.
- Produces:
```swift
public enum TimedMode: String, CaseIterable, Sendable { case ruleBonanza, fogOfWar, ruleDraft, puzzleRush     // tabs.js:1909, the list's order
    public var name: String { get }; public var symbol: String { get }; public var subtitle: String { get }
    public var offer: String? { get }                               // a match's line; nil for Puzzle Rush
    public func lines(ruleCount: Int?) -> [String]                  // the sheet's
    public var queue: QueueMode? { get } }                          // nil for Puzzle Rush, which has its own (Task 14)
public struct ModeClock: Equatable, Sendable {
    public enum Phase: Equatable, Sendable { case gone, locked, open, over }
    public init(_ window: ModeWindow?, toldAt: Double)              // seconds, on the clock `now` is read from
    public func phase(now: Double) -> Phase
    public func pill(now: Double) -> String?                        // tabs.js:1831
    public func unlocksIn(now: Double) -> String }                  // `4 hrs`, the sheet's button
```
- [ ] **Step 1: Write the failing tests:**
```swift
@Test(arguments: [(20_530.0, "05:42:10"), (2_466.2, "41:07"), (59.4, "01:00")])
func aLockedModeCountsDown(left: Double, pill: String) { #expect(clock(opensIn: left, closesIn: left + 604_800).pill(now: 0) == pill) }
@Test(arguments: [(604_800.0, "7 days left"), (90_000, "2 days left"), (86_400, "1 day left"), (30, "1 day left")])
func anOpenModeCountsDays(left: Double, pill: String) { #expect(clock(opensIn: 0, closesIn: left).pill(now: 0) == pill) }
@Test(arguments: [(15_600.0, "4 hrs"), (3_600, "1 hr"), (1_200, "20 mins"), (45, "a minute")])
func theSheetSaysWhenItUnlocks(left: Double, words: String) { #expect(clock(opensIn: left, closesIn: 604_800).unlocksIn(now: 0) == words) }
@Test func timePassingOpensAndEndsIt() { let mode = clock(opensIn: 10, closesIn: 20); #expect([0, 10, 20].map { mode.phase(now: $0) } == [.locked, .open, .over] && mode.pill(now: 20) == nil) }
@Test func aModeNeverToldOrNotReleasedIsGone()                      // nil → .gone; released: false with opensIn 5 → .gone
@Test func bonanzaCountsTheRules() { #expect(TimedMode.ruleBonanza.lines(ruleCount: 15).last?.hasPrefix("All 15 rules are in play from the first card.") == true); #expect(TimedMode.ruleBonanza.lines(ruleCount: nil).last?.hasPrefix("Every rule is in play") == true) }
@Test func namesAndSymbols()                                        // wand.and.stars, questionmark.circle.fill, rectangle.stack.fill, flag.pattern.checkered
```
- [ ] **Step 2: Run** *Windows*: does not compile. **Implement**, with the lines of tabs.js:1909 (Bonanza, Fog), G §9.2 (Draft) and F §14.4 (Rush). **Run:** PASS. **Commit** `feat: know when a limited-time mode is out`

### Task 4: What the Watch tab lists
**Files:** Create `GolfCore/Models/WatchedGame.swift`, `GolfCore/Logic/WatchBoard.swift`, `WatchCard.swift`. Test `GolfCoreTests/WatchTests.swift`.

**Interfaces:** Produces:
```swift
public struct WatchedGame: Decodable, Equatable, Sendable, Identifiable {          // A §A8.1
    public let table: TableInfo, game: Int, scores: [Int]?, wins, points: [Int], isFinished: Bool, champion: Int?
    public let activeAt: Double?, watchers: Int, ratings: [Int?], friends: [Bool], isMine: Bool }
public struct WatchSection: Equatable, Sendable, Identifiable {
    public enum Kind: Sendable { case players, ranked, casual, solo }
    public let kind: Kind, title, line: String, note: String?, games: [WatchedGame] }   // note: when it has none
public enum WatchBoard { public static func sections(_ games: [WatchedGame]?) -> [WatchSection] }   // nil: not answered yet
public struct WatchCard: Equatable, Sendable {
    public struct Player: Equatable, Sendable { public let seat: Int, name, avatar: String, rating: String?, isFriend: Bool, wins: Int?, points: Int? }
    public init(_ game: WatchedGame, now: Double)
    public let label, state, foot, rulesSymbol, spoken: String, isStacked: Bool, players: [Player] }
```
- `Tournaments` belongs to P7; games with `tournament` are left out here so they are not listed twice.
- [ ] **Step 1: Write the failing tests:**
```swift
@Test func gamesAreSorted() {                                       // I §6.1
    let sections = WatchBoard.sections([rated, friendly, solo, mine, inACup])
    #expect(sections.map(\.title) == ["Ranked PvP", "Casual PvP", "Solo Games"])
    #expect(sections.flatMap(\.games).map(\.id) == [rated.id, friendly.id, solo.id])    // the server's order, less yours and the cup's
}
@Test func withNoPlayersTwoSectionsAreOne() { let sections = WatchBoard.sections([solo]); #expect(sections.map(\.title) == ["PvP Games", "Solo Games"] && sections[0].note == "No games between players right now.") }
@Test func beforeTheFirstAnswer() { #expect(WatchBoard.sections(nil).map(\.note) == ["Finding games…"]) }
@Test func theCardSaysWhereTheSeriesIs() { #expect(WatchCard(bestOfFive, now: 100).label == "Game 2 of 5 · Best of" && WatchCard(byPoints, now: 100).label == "Game 2 of 5 · Total pts"); #expect(WatchCard(endless, now: 100).label == "Game 4") }    // I §6.2
@Test func liveForNinetySeconds() { #expect([90, 91].map { WatchCard(movedAtZero, now: $0).state } == ["Live", "1m ago"] && WatchCard(finished, now: 0).state == "Final") }
@Test func theLeaderIsFirst()                                       // wins, then fewer points with the score showing, then seat; by points: points only
@Test func longScoresStack()                                        // endless, two players: a total of 1,000, or six digits in one player's wins and points
@Test func theFootSaysWhoWatchesOrWon()                             // "3 spectating now", "Tap to spectate!", "Ann won!", "A draw!"; spoken "Watch Ann vs Bob"
```
- [ ] **Step 2: Run** *Windows*: does not compile. **Implement. Run:** PASS. **Commit** `feat: decide what the Watch tab lists`

**Amendments** ([gap ledger](../specs/2026-12-25-web-parity-gaps-design.md)):

- **WA-5** (I §13 item 13): Tutorial tables are left off the Watch list. Test: `aTutorialTableIsNotListed`.

### Task 5: A table can talk to something other than the server
**Files:** Create `GolfAPI/TableChannel.swift`, `ServerChannel.swift`, `WatchingChannel.swift`. Modify `Stores/TableStore.swift`, `TableConnection.swift` (`send(_ text:)`), `GolfCore/Models/TableSnapshot.swift`, `GolfAPI/App/AppModel.swift`. Test `GolfAPITests/WatchingChannelTests.swift`, `TableStoreTests.swift`, `TableSnapshotTests.swift`.

**Interfaces:** Produces:
```swift
public enum VoidAnswer: Sendable { case offer, accept, refuse }
public enum TableEvent: Sendable { case state(ConnectionState), snapshot(TableSnapshot), moved(to: TableSnapshot) }
public protocol TableChannel: Sendable {
    nonisolated var events: AsyncStream<TableEvent> { get }
    func setActive(_ isActive: Bool) async
    func close() async
    func play(_ move: VersionedMove, at table: TableSnapshot, refreshed: @Sendable (TableSnapshot) async -> Void) async throws -> TableSnapshot
    func preview(_ move: VersionedMove, at table: TableSnapshot) async throws -> ScorePreview     // what `Endpoint.preview` answers
    func emote(_ name: String, at table: TableSnapshot) async throws -> TableSnapshot
    func leave(_ table: TableSnapshot) async throws
    func void(_ answer: VoidAnswer, at table: TableSnapshot) async throws -> TableSnapshot
    func look(from seat: Int) async }                              // `seat:N`; does nothing at a table of your own
public struct ServerChannel: TableChannel                           // `TableConnection` and `MoveSender`, as `TableStore` uses them now
public actor WatchingChannel: TableChannel                          // follows; never asks `/state`, which refuses a spectator
extension TableSnapshot { public func viewed(from seat: Int) -> TableSnapshot }     // `viewer` = min(seat, players − 1), and from another seat no slot is `peeked`: only that viewer may know
extension TableStore {
    public init(table: TableSnapshot, channel: any TableChannel, session: SessionStore, notify: @escaping (String) -> Void)
    public private(set) var watchSeat: Int { get }
    public func watchNextSeat() async }                             // (seat + 1) % players, app.js:2720
```
- `TableConnection.Event` becomes `TableEvent`. A protocol extension answers `void` with the table unchanged; only `ServerChannel` sends it, as no other table ever offers one.
- `seat:N` is also sent whenever a socket opens (app.js:3544). Following (app.js:3150): on a `closed` snapshot at once, on a dropped socket after 1800 ms. Same table and open → reconnect; same table closed, or any failure → again in 4000 ms; another table → `.moved(to:)`.
- [ ] **Step 1: Write the failing tests:**
```swift
@Test func aWatchedTableIsSeenFromTheChosenSeat() async throws {
    let visit = try await watch(solo)
    await visit.store.watchNextSeat()
    #expect(visit.store.table.viewer == 1 && visit.socket.sent.last == "seat:1")
    visit.socket.deliver(solo.with(version: 9))                     // the server always says viewer 0 (A §A4.1)
    #expect(await settled(visit.store).viewer == 1)
}
@Test func theNextGameIsFollowed() async throws { #expect(try await firstMove(after: closed).id == next.id) }    // closed → POST /api/spectate-follow → another id
@Test func nobodyHasSatDownAgain() async throws                     // 404 → asked again at 4000 ms on ManualClock, not before
@Test func afterLeavingNothingIsFollowed() async throws { let channel = try await watching(closed); await channel.close(); clock.advance(by: .seconds(30)); #expect(await transport.requests.filter { $0.url?.lastPathComponent == "spectate-follow" }.count == 1) }
@Test func aPeekIsNotPassedOn() throws                              // a table where the viewer has peeked, viewed(from: other seat) → no slot is peeked
@Test func aFollowAnswerAfterLeavingIsDropped() async throws        // the answer is held, close(), then answered → no `.moved`
```
- [ ] **Step 2: Run** *Windows* `WatchingChannelTests`: does not compile. **Implement**, moving `TableStore`'s calls without changing what they do. **Run** `TableStoreTests`, `TableConnectionTests` and the new suite: PASS, with no existing expectation edited. **Commit** `refactor: let a table talk to more than the server`

### Task 6: Watching
**Files:** Create `GolfAPI/Stores/WatchStore.swift`, `GolfAPI/App/AppModel+Play.swift`, `GolfFeatures/Watch/WatchTab.swift`, `WatchCardView.swift`, `GolfTable/Overlays/WatchBar.swift`. Modify `GolfCore/Logic/TablePrompt.swift`, P4's friends rows. Test `GolfAPITests/WatchStoreTests.swift`, `GolfCoreTests/OddsWordsTests.swift`, *CI* pictures.

**Interfaces:**
- Consumes: `HomeStore.register(.watch, freshFor: .seconds(4), every: .seconds(5), load:)`; `Friend.canBeWatched`.
- Produces: `WatchStore { games: [WatchedGame]?; load() async throws }`; `AppModel.watch(_ id: String) async`, `stopWatching() async`; `OddsWords.text(_ value: Double?) -> String?`; `WatchStore.merge(_:into:) -> [WatchedGame]`: a refresh keeps the order on screen, puts a new game at its place in the server's list, and drops those gone (I §6.5).
- [ ] **Step 1: Write the failing tests:**
```swift
@Test(arguments: [(0.0, "0%"), (0.4, "<1%"), (42.5, "43%"), (99.6, ">99%"), (100, "100%")])
func oddsAreWholePercents(value: Double, words: String) { #expect(OddsWords.text(value) == words) }          // board.js:1609
@Test func aRefreshMovesNothing() { #expect(WatchStore.merge([c, a, new, b], into: [a, b, c]).map(\.id) == ["a", "new", "b", "c"]) }
@Test func watchingGivesUpYourSeatFirst() async                     // giveUpSeat() false → no POST; true → `/api/spectate/{id}`, router at the table
@Test func aRefusalIsToldAndYouStayWhereYouWere() async             // 409 → its words toasted, router still on Watch
@Test func followingIsTold() async { #expect(await told(after: .moved(to: soloAgain)) == ["Following Ann to their next game"]) }    // app.js:3158: Golfbot is left out
@Test func leavingGoesBackToWatch() async                           // POST /api/spectate-stop, tab .watch, table nil
@Test func theLobbyIsNotAskedToLetASpectatorGo() async              // no /leave in the log
```
- [ ] **Step 2: Run** *Windows*: FAIL. **Implement**, then draw I §6.1–6.5 and D1 §13: sections, cards and their entrance; at the table the seat button turns the table (P4's cycle button at tables of three or more, the name tag at two), odds on each score tag while `Preferences.showOdds` is on, the prompts and disabled controls of a spectator, `Stop watching` in the menu, spectators' emotes. P4's binoculars on a friend call `watch(_:)`, puzzles included.
- [ ] **Step 3: Run** *CI*: pictures of the tab loading, empty, full and stacked; a watched table from each seat with odds; one with odds off. *Live*: `aBotTableIsWatchedToItsEnd` watches a debug bot table and sees `odds` and `round_over`. **Commit** `feat: watch other people's games`

**Amendments** ([gap ledger](../specs/2026-12-25-web-parity-gaps-design.md)):

- **TR-19** (C1 §8.1): a spectator's prompt names the turn's player, which is `game.current` during a guess, not the decision player. Test: `aSpectatorSeesWhoseTurnItIsDuringAGuess`.
- **HM-17** (I §2.3): tapping Watch on the bar while on Watch, which P3 Task 9's `HomeStore.reselect(_:)` passes on, scrolls the tab to its top and fetches it again. Test: `tappingWatchAgainFetchesItAgain`.

### Task 7: Passing the phone, decided
**Files:** Create `GolfCore/Logic/PassHandOver.swift`, `PassPlaySetup.swift`. Test `GolfCoreTests/PassHandOverTests.swift`, `PassPlaySetupTests.swift`.

**Interfaces:** Produces:
```swift
/// Which hand a shared phone shows. web: `holdForPass`, app.js:3229
public struct PassHandOver: Equatable, Sendable {
    public struct Card: Equatable, Sendable { public let seat: Int, title, text, button: String }
    public init()
    public mutating func show(_ table: TableSnapshot) -> TableSnapshot      // the server's table, as it may be seen
    public private(set) var waiting: Int?                                    // the seat to hand to: cover the table, then `beat()` 750 ms later
    public mutating func beat(_ table: TableSnapshot) -> Card?
    public private(set) var card: Card?
    public mutating func isMe()
    public var isCovered: Bool { get } }                                     // no touch reaches the table: waiting, or a card is up
public struct PassPlaySetup: Equatable, Sendable {
    public struct Seat: Equatable, Sendable { public var name: String, avatar: String? }
    public init(name: String?, avatar: String?)
    public var seats: [Seat]
    public mutating func setCount(_ count: Int)                              // 2...8
    public mutating func open(_ seat: Int, avatars: [String])                // gives a seat with none the first nobody has
    public func identities() -> [Identity] }                                 // trimmed; an empty name is `Player {k}`
```
- [ ] **Step 1: Write the failing tests:**
```swift
@Test func theNextHandIsHiddenUntilItsPlayerSaysSo() throws {               // pass-play.json 3 (seat 2 up), then 4 (seat 0 up)
    var pass = PassHandOver()
    _ = pass.show(tables[3]); _ = pass.beat(tables[3]); pass.isMe()
    #expect(pass.show(tables[4]).viewer == 2 && pass.waiting == 0 && pass.isCovered)      // the mover's view is kept
    #expect(pass.show(tables[4]).viewer == 2)                                             // told again: still theirs
    #expect(pass.beat(tables[4])?.title == "Pass to Ada" && pass.show(tables[4]).viewer == 0 && pass.isCovered)
    pass.isMe(); #expect(!pass.isCovered && pass.card == nil)
}
@Test func theFirstHandShowsAtOnceWithItsCardAfterTheBeat() throws { var pass = PassHandOver(); #expect(pass.show(tables[0]).viewer == 2 && pass.waiting == 2); #expect(pass.beat(tables[0]) == .init(seat: 2, title: "Pass to Alan", text: "Flip two of your cards to start.", button: "I'm Alan")) }
@Test func theSamePlayerAgainIsNotAsked()                                    // seat 2 to seat 2 → waiting nil, not covered
@Test func theEndOfTheGameClearsIt()                                         // tables[7] round_over → waiting nil, card nil, viewer as sent
@Test func aTurnThatPassesTwiceInTheBeatHandsToTheLast()                     // seat 0 waiting, then seat 1 arrives → the card is seat 1's
@Test func seatsKeepTheirNames() { var setup = PassPlaySetup(name: "Ada", avatar: "club"); setup.setCount(4); setup.seats[2].name = "Lin"; setup.setCount(3); #expect(setup.seats.map(\.name) == ["Ada", "Player 2", "Lin"]) }
@Test func anEmptyNameIsNumbered()                                           // "  " in seat 1 → identities()[1].username == "Player 2"
```
- [ ] **Step 2: Run** *Windows*: does not compile. **Implement. Run:** PASS. **Commit** `feat: decide whose hand a shared phone shows`

### Task 8: Pass & Play
**Files:** Create `GolfFeatures/PassPlay/PassPlayPage.swift`, `PassPlayerPage.swift`, `GolfTable/Overlays/PassCard.swift`. Modify `AppModel+Play.swift`, `Stores/TableStore.swift` (a local table's snapshots go through `PassHandOver`), P4's `Play with Friends` page (its `Pass & Play` button). Test `GolfAPITests/PassPlayTests.swift`, *CI* pictures and UI test.

**Interfaces:** Consumes Task 7, P3's `SetupDraft`, `AvatarWheel`, rules picker, `giveUpSeat()`. Produces `Route.passAndPlay` drawn; `AppModel.startPassPlay(_ setup: PassPlaySetup, rules: SetupDraft) async`; `TableStore.pass: PassHandOver?`, `isMe()`.

- [ ] **Step 1: Write the failing tests:** `startPassPlay` posts the trimmed names, every avatar, `first: "random"` with House rules whatever the draft says, and the draft's own `first` with custom rules (D1 §14.2); a 409 is told and the setup is kept; at a local table `TableStore.table.viewer` stays the mover's for 750 ms on `ManualClock`, and `send` does nothing while `isCovered`; leaving with a card up, then sitting at a solo table, shows no card.
- [ ] **Step 2: Run** *Windows*: FAIL. **Implement**, then draw D1 §14.1 and §14.3: count, rules and hint; one page a player in the seat's color; the card over a scrim that ignores taps. VoiceOver focus goes to the card, and the table behind it is hidden from it.
- [ ] **Step 3: Run** *CI*: pictures of step 0, player 3 of 3 and the card at setup and in play; a simulator test plays two players to a result with the card between every turn. **Commit** `feat: share one phone`

### Task 9: The puzzles' store, and the Daily Puzzle on Play
**Files:** Create `GolfCore/Logic/PuzzleWords.swift`, `GolfAPI/Stores/PuzzleStore.swift`, `GolfFeatures/Puzzles/DailySection.swift`, `DailyIntroSheet.swift`. Modify `AppModel+Play.swift`, P3's Play tab, `StartGame.offered` (adds `.puzzles`). Test `GolfCoreTests/PuzzleWordsTests.swift`, `GolfAPITests/PuzzleStoreTests.swift`, *CI* pictures.

**Interfaces:** Produces:
```swift
@MainActor @Observable public final class PuzzleStore {
    public private(set) var today: PuzzleToday?
    public func load() async throws                                          // limit max(8, rows shown), F §4.1
    public func loadMore() async }                                           // 8 more, to 50
extension AppModel {
    public func startDaily() async            // the sheet, unless hidden for today; then giveUpSeat, POST /api/puzzle
    public func enterDaily(hidingIntro: Bool) async
    public func retryDaily() async            // Move.retry
    public func nextRulePuzzle() async }      // dealt at this table when it is a rule puzzle's, F §10.4
public enum PuzzleWords {
    public static func daily(_ today: PuzzleToday) -> String                 // the line under the title
    public static func margin(_ value: Int) -> String                        // `+3`, `0`, `-5`
    public static func intro(_ today: PuzzleToday, rules: RuleBook) -> [String]
    public static func prompt(_ text: String, difficulty: Difficulty?) -> String
    public static func hint(rule: String) -> String }
```
- [ ] **Step 1: Write the failing tests:**
```swift
@Test func theLineSaysWhatToBeat() {                                         // F §4.2
    #expect(PuzzleWords.daily(today(best: nil)) == "In 3 moves, get the lowest margin vs PuzzleBot")
    #expect(PuzzleWords.daily(today(best: -5, rank: 2)) == "Your best: -5 · #2 · can you do better?")
    #expect(PuzzleWords.daily(today(best: 0, rank: nil)) == "Your best: 0 · can you do better?")
}
@Test func theHintLeadsWithTheDifficulty() {                                 // F §10.1
    #expect(PuzzleWords.prompt("Your turn", difficulty: .easy) == "Easy • Your turn" && PuzzleWords.prompt("Your turn", difficulty: nil) == "Your turn")
    #expect(PuzzleWords.hint(rule: "All in red/black") == "Hint: only \"All in red/black\" is in play")
}
@Test func theSheetIsShownOncePerDay() async                                 // puzzleIntroHidden == "2026-12-24" → straight in on the 24th, the sheet on the 25th
@Test func aRulePuzzleTableIsLeftBeforeTheDaily() async                      // /leave, then POST /api/puzzle: the server fails at that table otherwise
@Test func theNextPuzzleIsDealtInPlace() async                               // at a rule puzzle: no /leave, same table id, count 2, addons from the preference
@Test func aWatchedPuzzleIsNotYours() async                                  // watching one, nextRulePuzzle() → stop watching, then a table of your own
@Test func pagingStopsAtFifty() async                                        // players 60: limits asked are 8, 16 … 50, then no more
```
- [ ] **Step 2: Run** *Windows*: FAIL. **Implement**, then draw F §4–5 above Friends on Play. Loading reads `Dealing today's puzzle…`.
- [ ] **Step 3: Run** *CI*: pictures of the section with and without a best, with no scores, and the sheet. *Live*: `theDailyIsPlayedAndTriedAgain`. **Commit** `feat: the Daily Puzzle on Play`

### Task 10: A puzzle's result, decided
**Files:** Create `GolfCore/Logic/PuzzleResult.swift`, `PuzzleLevel.swift`. Test `GolfCoreTests/PuzzleResultTests.swift`.

**Interfaces:** Produces:
```swift
public struct PuzzleLevel: Equatable, Sendable { public let level, into, takes: Int
    public init(points: Int, perLevel: Int, levelStep: Int, levelsPerStep: Int)      // board.js:3308
    public var line: String { get } }                                                 // `5 more points to level up!`
public struct PuzzleResult: Equatable, Sendable {
    public enum Mood: Sendable { case win, lose }
    public enum Tile: Equatable, Sendable { case verdict(MoveRow.Sign), earned(Int), percent(Int?, label: String), margin(Int?, label: String, hasTrophy: Bool) }
    public struct MoveRow: Equatable, Sendable {
        public enum Sign: Sendable { case best, near, wrong, place(Int) }
        public let sign: Sign, label: String?, parts: [MovePart], value: String }
    public init?(_ table: TableSnapshot, ruleName: String?)                           // nil until the last try is in
    public let mood: Mood, word, spoken, line, footer: String, tiles: [Tile], moves: [MoveRow], level: PuzzleLevel? }
```
- [ ] **Step 1: Write the failing tests:**
```swift
@Test(arguments: [(0, 1), (9, 1), (10, 2), (90, 10), (99, 10), (100, 11), (112, 12), (220, 21), (360, 31), (700, 51), (1900, 101), (3220, 141)])
func levelsTakeMoreEveryTen(points: Int, level: Int) { #expect(PuzzleLevel(points: points, perLevel: 10, levelStep: 2, levelsPerStep: 10).level == level) }
@Test func theLineCountsDown() { #expect([5, 9].map { rule(points: $0).line } == ["5 more points to level up!", "1 more point to level up!"]) }
@Test func theDaily() throws {                                                       // daily-puzzle.json 7
    let result = try #require(PuzzleResult(daily[7], ruleName: nil))
    #expect(result.word == "New Best!" && result.mood == .win && result.line == "You 38 pts · PuzzleBot 35 pts")
    #expect(result.footer == "Daily Puzzle #31 · Same deal every try")
    #expect(result.tiles == [.margin(3, label: "This try", hasTrophy: false), .margin(3, label: "Best today · #1", hasTrophy: true)])
}
@Test func aWrongMove() throws {                                                     // rule-puzzle.json 2
    let result = try #require(PuzzleResult(rules[2], ruleName: "All in red/black"))
    #expect(result.word == "Incorrect!" && result.footer == "Puzzle 1 · All in red/black")
    #expect(result.tiles == [.earned(0), .percent(0, label: "Best move"), .percent(0, label: "Top 3 move")])
    #expect(result.moves.map(\.value) == ["-29.4 pts", "-20.3 pts", "-14.4 pts", "-9.4 pts"] && result.moves.last?.label == "Your move · #6 of 8")
}
@Test func almost()                                                                  // isTopThree, place 2 → "Almost!", mood .lose, that row "2nd best · Your move" with .near, no fourth row
@Test func offlineShowsTheVerdictAndNoLevel() throws                                 // no progress → .verdict(.wrong) first, level nil
@Test func aRaceHasNoResultBetweenPuzzles() throws                                   // puzzle.race set → nil
```
- [ ] **Step 2: Run** *Windows*: does not compile. **Implement. Run:** PASS. **Commit** `feat: decide what a puzzle's result says`

### Task 11: The puzzle table, its result and its help
**Files:** Create `GolfTable/Puzzles/PuzzleResultView.swift`, `MoveWords.swift`, `LevelBar.swift`, `PuzzleTooltip.swift`, `GolfFeatures/Puzzles/PuzzleHelpSheets.swift`. Modify `TablePrompt.swift`, `RulesSheetContent.swift` (`addons: [RuleRow]`, `house: [RuleRow]`), `TableMenu.swift` (items `.restartPuzzle`, `.skipPuzzle`), P2's prompt bubble. Test `GolfCoreTests/PuzzleTableTests.swift`, *CI* pictures and UI test.

**Interfaces:** Produces `PuzzleTip.isDue(for table: TableSnapshot, seen: PuzzleHelpSeen, hidesTips: Bool) -> Bool`; `PuzzleHelpSeen` over `DeviceStorage` keys `golf-puzzle-help-seen`, `golf-rule-puzzle-help-seen`; `PromptFade.isShown(hidesTips:drawnFor milliseconds:) -> Bool`; `LevelRun.steps(from: LevelProgress, perLevel…) -> [LevelRun.Step]`, the points' landing times for the bar.

- [ ] **Step 1: Write the failing tests:** the menu's title and line are `Daily Puzzle #31` / `Try 1 · Same deal every try` and `Puzzles` / `Puzzle 1 · One move, lowest margin`; `items` are `[.rules, .howToPlay, .restartPuzzle, .leave]` and `[.rules, .howToPlay, .skipPuzzle, .leave]`, and in a race without `.skipPuzzle` (it does nothing on the web, F §14.7); while watching neither. The rules sheet lists six add-ons and nine House rules on your own sheet, none in a race, when watching or on PuzzleBot's; ticking `holdem` writes `puzzleAddons` `"holdem"` and unticking `""`. With tips hidden the prompt shows at 4999 ms and not at 5320 (F §10.2). The tooltip is due until that kind's help is opened or one puzzle of it has finished, not in a race. `LevelRun` of 3 points from 9 lands at 1240, 2190 (190 later, and 760 for the level up) and 2380 ms (F §11.7).
- [ ] **Step 2: Run** *Windows*: FAIL. **Implement**, then draw: the graded prompt as one ringed shape (F §10.1), the two results (F §7, §11), cards in a move's words (F §11.4), the level bar with points flying in, help sheets (F §12), the name-tag blocks (F §6.5, §10.6). `Try again` and `Next puzzle` work while anything flies. With Reduce Motion the bar stands at its end.
- [ ] **Step 3: Run** *CI*: pictures of all five difficulties, both results, `Almost!`, an offline result, the add-ons section and the tooltip; a simulator test plays two Rule Puzzles in a row at one table. *Live*: `aRulePuzzleIsMarkedAndTheNextDealt`. **Commit** `feat: play puzzles`

**Amendments** ([gap ledger](../specs/2026-12-25-web-parity-gaps-design.md)):

- **PZ-7** (F §10, E §2): ticking a puzzle add-on plays `snap`. Test: `anAddOnTicks`.
- **PZ-8** (F §11.7, E §2): each point landing in the level bar plays `point`, and a level going up plays `win`; with Reduce Motion the bar stands at its end and one tick per point earned is played 190 ms apart, starting after 620 ms. Test: `threePointsPlayThreeTicks`, `reducedMotionPlaysTheFlurry`.

### Task 12: The limited-time modes in Start a Game
**Files:** Create `GolfAPI/Stores/ModeStore.swift`, `GolfFeatures/Modes/ModeButton.swift`, `ModeSheet.swift`. Modify `StartGame.swift`, `QueueLook.swift`, `PresenceStore.swift` (tells `ModeStore` of windows). Test `GolfAPITests/ModeStoreTests.swift`, `StartGameTests.swift`, *CI* pictures.

**Interfaces:**
- Consumes: Task 3, `AppModel.toggleQueue(_:)`, `StartMode.countWords(_:)`, `Preferences.Key.bonanzaIntroHidden`, `.fogIntroHidden`, `.draftIntroHidden`, `.raceIntroHidden`.
- Produces:
```swift
@MainActor @Observable public final class ModeStore {
    public enum Tap: Equatable, Sendable { case leaveQueue, sheet(isLocked: Bool), ended(String), join }
    public init(now: @escaping () -> Double)                                 // seconds that go on while the phone sleeps
    public func told(_ windows: [TimedMode: ModeWindow])                     // from a session or presence answer
    public var offered: [TimedMode] { get }                                  // locked or open, in the list's order
    public func pill(for mode: TimedMode) -> String?
    public func tap(_ mode: TimedMode, isQueued: Bool, introHidden: Bool) -> Tap }   // tabs.js:1370
```
- `QueueLook.all` gains Rule Draft, Rule Bonanza and Fog of War, `.blue`, with `TimedMode.offer` as the match line. Puzzle Rush is not a `QueueMode` (it is joined by `/api/race/join`), so it is `QueueLook.puzzleRush`, with no mode.
- [ ] **Step 1: Write the failing tests:**
```swift
@Test func onlyWhatTheServerOffersIsShown() { modes.told([.ruleDraft: open, .puzzleRush: over, .fogOfWar: unreleased]); #expect(modes.offered == [.ruleDraft]) }
@Test func aTapDoesTheFirstThingThatFits() {
    #expect(modes.tap(.ruleDraft, isQueued: true, introHidden: false) == .leaveQueue)
    #expect(modes.tap(.puzzleRush, isQueued: false, introHidden: true) == .sheet(isLocked: true))     // not out yet: always the sheet
    #expect(modes.tap(.ruleDraft, isQueued: false, introHidden: false) == .sheet(isLocked: false) && modes.tap(.ruleDraft, isQueued: false, introHidden: true) == .join)
}
@Test func aModeThatEndsBehindItsSheet() { now += 60; #expect(modes.tap(.ruleDraft, isQueued: false, introHidden: true) == .ended("Rule Draft has ended.") && modes.tap(.ruleDraft, isQueued: true, introHidden: true) == .leaveQueue && modes.offered.isEmpty) }    // the sheet's button taps again
@Test func aModeThatIsOverCountsNobody()                                     // counts.ruleDraft 3 after closing → 0 on the row, on Start a Game and on the Play badge
@Test func aQueuedModeSaysSo()                                               // row subtitle "In queue… tap to leave"
@Test func theFifteenMinutesTheAppSlept()                                    // told at 0, opensIn 600; active again at 900 without an answer → open, not locked
```
- [ ] **Step 2: Run** *Windows*: FAIL. **Implement**, then draw G §9 and F §14.2–14.4: the pill repainted each second, the sheet with `Don't show again` (none while locked) and `Play {name}!`. `StartGame.rows` puts the offered modes after Play Puzzles.
- [ ] **Step 3: Run** *CI*: pictures locked, open and queued, and each sheet. *Live* (a debug server opens every window): `fogOfWarIsJoinedAndMatched` with two devices, and the same for Rule Bonanza. **Commit** `feat: offer the limited-time modes`

### Task 13: Rule Draft
**Files:** Create `GolfCore/Logic/DraftBoard.swift`, `GolfTable/Overlays/DraftOverlay.swift`. Modify `RuleBook.swift` (`royal_jacks`, `royal_queens`, board.js:1090). Test `GolfCoreTests/DraftBoardTests.swift`, `GolfAPITests/TableStoreTests.swift`, *CI* pictures.

**Interfaces:** Produces:
```swift
public struct DraftBoard: Equatable, Sendable {
    public struct Side: Equatable, Sendable { public let seat: Int, title: String, picks: [String], empty: Int }
    public init?(_ table: TableSnapshot)                                     // nil when there is no draft to show
    public let title: String, count: String?, note: String?, pair: [String]?, yours, theirs: Side
    public func seconds(left: Double?) -> (text: String, isLow: Bool)? }     // only while the pick is yours
```
- [ ] **Step 1: Write the failing tests** from `rule-draft.json`:
```swift
@Test func twoRulesToChooseFrom() throws {                                    // 0: Ada's first pair
    let board = try #require(DraftBoard(tables[0]))
    #expect(board.title == "Pick a rule" && board.count == "1 of 4" && board.pair == ["beggars", "v10"])
    #expect(board.yours.title == "Your rules" && board.yours.empty == 4 && board.theirs.title == "Grace's rules")
}
@Test func doneAndWaiting() throws { let board = try #require(DraftBoard(tables[6])); #expect(board.pair == nil && board.title == "Rules drafted" && board.note == "Waiting for Ada to finish drafting…" && board.yours.picks.count == 4) }    // 6: Grace has all four
@Test func gone() throws { #expect(DraftBoard(tables[9]) == nil && DraftBoard(tables[16]) == nil) }          // done; playing
@Test func watching() throws                                                  // watching.json's draft: pair nil, "Ada and Grace are drafting their rules…", "Ada's rules"
@Test func theLastFiveSecondsAreRed() { #expect(board.seconds(left: 5.4)! == ("6s", false) && board.seconds(left: 4.2)! == ("5s", true)) }
@Test func halfAPairOfRoyals()                                                // royal_jacks → "J-J: bonus swap", j.circle.fill; royal_queens → "Q-Q: bonus swap", q.circle.fill
@Test func aRefusedPickIsToldAndNotSentAgain() async throws                   // 409 on draft_pick → one action in the log, the words toasted, the pair back on screen
```
- [ ] **Step 2: Run** *Windows*: FAIL. **Implement**, then draw G §10–14 through `TableView`'s `above:`: the kept rule flies to its place (480 ms), the other sinks, theirs pop in, the layer fades in 320 ms when the draft is done. Tapping anything under it does nothing.
- [ ] **Step 3: Run** *CI*: pictures at the first pair, the third, waiting, watching, and on a 320-point-wide phone at the largest text size. *Live*: `aDraftIsPlayedOut` with two devices to the first flip. **Commit** `feat: draft your rules`

**Amendments** ([gap ledger](../specs/2026-12-25-web-parity-gaps-design.md)):

- **LT-4** (G §13, E §2): a draft pick plays `snap`. Test: `aDraftPickTicks`.

### Task 14: Puzzle Rush, decided
**Files:** Create `GolfCore/Logic/RaceClock.swift`, `RaceBoard.swift`, `GolfAPI/Stores/RaceStore.swift`. Modify `AppModel+Play.swift`, `RoomStore.swift` (tests only: equal versions are accepted). Test `GolfCoreTests/RaceTests.swift`, `GolfAPITests/RaceStoreTests.swift`.

**Interfaces:**
- Consumes: `giveUpSeat()`, `ModeStore`, `PresenceStore`.
- Produces:
```swift
public struct RaceClock: Equatable, Sendable {
    public init()
    public mutating func told(_ race: Race, now: Double)                      // moved only by a new stage or by more than 0.7 s, board.js:3013
    public func seconds(now: Double) -> Int                                   // rounded up, never below 0; `duration` before the start
    public func toStart(now: Double) -> Int?
    public func isLow(now: Double) -> Bool                                    // the last 10 seconds
    public func isDue(now: Double) -> Bool }                                  // ran out: ask the server
public struct RaceBoard: Equatable, Sendable {
    public init(_ race: Race, holding points: Int, before order: [Int])       // your points still flying are not yet counted
    public let racers: [Racer]
    public static func place(_ number: Int) -> String                         // `1st`, `11th`, `22nd`
    public static func flash(_ marks: MoveMarks) -> (points: String, words: String) }
public struct RaceResult: Equatable, Sendable { public init?(_ race: Race); public let title, line, footer: String, isWin: Bool, rows: [Row]
    public struct Row: Equatable, Sendable { public let seat: Int, name, avatar, detail: String, points: Int, isYou: Bool } }
@MainActor @Observable public final class RaceStore {
    public init(client: any APIClient, clock: any Clock<Duration>, notify: @escaping (String) -> Void, onTable: @escaping (String) async -> Void)
    public private(set) var race: Race?
    public func join() async; public func leave() async                       // POST /api/race/join, /leave
    public func timeRanOut(at table: String) async                            // /api/race, then /state, at most every 700 ms
    public func played(_ table: TableSnapshot) async }                        // asks for the next puzzle 650 ms later, never when watching
```
- [ ] **Step 1: Write the failing tests:**
```swift
@Test func smallLatenessDoesNotMoveTheClock() {
    var clock = RaceClock(); clock.told(running(remaining: 60), now: 0); clock.told(running(remaining: 50.6), now: 10)
    #expect(clock.seconds(now: 10) == 50)                                     // 0.6 s off: kept
    clock.told(running(remaining: 48), now: 10); #expect(clock.seconds(now: 10) == 48)
}
@Test func timeNeverRunsBelowNothing() { #expect(started.seconds(now: 400) == 0 && started.isDue(now: 400) && !started.isDue(now: 59)) }
@Test func beforeTheStartItStandsAtTheWholeRace() { #expect(countdown(startsIn: 4.2).seconds(now: 0) == 60 && countdown(startsIn: 4.2).toStart(now: 0) == 5) }
@Test func pointsInTheAirAreNotCounted() { #expect(RaceBoard(race, holding: 3, before: [1, 0]).racers.map(\.points) == [4, 3] && RaceBoard(race, holding: 0, before: []).racers.map(\.points) == [6, 4]) }    // you 6, Ann 4, 3 of yours flying
@Test func theFlash()                                                         // +3 "Best move!", +1 "Top 3 move", +0 "Missed"
@Test(arguments: [(1, "1st"), (2, "2nd"), (3, "3rd"), (4, "4th"), (11, "11th"), (12, "12th"), (13, "13th"), (22, "22nd")]) func places(n: Int, word: String)
@Test func theResult() throws                                                 // answers "raceOver": "1st Place", "Puzzle Rush · 1 minute", " · left" on who left; first with 0 points → isWin false
@Test func waitingAsksEverySecondAndGoesToTheTable() async                    // gathering, gathering, countdown with tableID → 3 requests 1 s apart, table entered, no 4th
@Test func aRaceFoundOnReopeningIsRejoined() async                            // presence.race.tableID set and not over → entered once
@Test func leavingWhileAnAnswerIsOnItsWay() async                             // leave(), then a countdown with a table arrives → nothing entered
@Test func timeUpIsAskedAtMostEvery700Milliseconds() async                    // still "running" each time → at 0, 700, 1400; over → stops
@Test func aSpectatorNeverAsksForTheNextPuzzle() async
```
- [ ] **Step 2: Run** *Windows*: FAIL. **Implement. Run:** PASS. **Commit** `feat: run a Puzzle Rush`

**Amendments** ([gap ledger](../specs/2026-12-25-web-parity-gaps-design.md)):

- **PZ-11** (F §14, E §2): each second of the race countdown plays `tap`; the start plays `win` unless motion is reduced; a puzzle that earns points plays `snap` and one that earns none `tap`; the points landing on your score play `snap` again (E §2.3); taking first place plays `win`. Test: `aRacePlaysItsHaptics`, as a list of kinds over a scripted race.

### Task 15: Puzzle Rush on screen
**Files:** Create `GolfTable/Overlays/RaceOverlay.swift`, `RaceResultView.swift`. Modify P2's `TableView` (hides PuzzleBot's side), `ChallengeWords.swift` (`ChallengeMode.offered(raceIsOpen:)` gets `ModeStore`'s answer), `EmoteStage.swift`. Test `GolfAPITests/RaceStoreTests.swift`, *CI* pictures and UI test.

**Interfaces:** Consumes Task 14, `TimedMode.puzzleRush`, P4's `AppModel.answer(_:accept:)`, whose answer may carry `race`. Produces `RaceOverlay(table:clock:)`; `EmoteStage` keeps `seat(100 + n)` aside until the result (F §14.9).

- [ ] **Step 1: Write the failing tests:** a challenge is offered as a race only while Puzzle Rush is open; an accepted one whose answer carries `race` goes to `raceStore`, not to a lobby; before the start `TableLayout` places every card face down although the snapshot has faces; the table takes no touch until `running`; `EmoteStage` with a sender of seat 101 shows nothing while racing and a bubble on row 1 at the result; `Race again` leaves, then joins without the sheet, and when the mode has ended says `Puzzle Rush has ended.` and goes home.
- [ ] **Step 2: Run** *Windows*: FAIL. **Implement**, then draw F §14.6–14.8: mode bar, clock tag, countdown, standings for 2, 3 and 4–8, the flash that flies into your points, the result with the emote drawer.
- [ ] **Step 3: Run** *CI*: pictures of gathering, countdown, two racing, five racing, the last ten seconds, the flash, first place and third. *Live* (the debug server adds a racing bot): `aRaceIsRunToItsEnd`: join, play first legal moves until `over`, result has two rows. **Commit** `feat: race through puzzles`

### Task 16: Offline play, with the engine left out
**Files:** Create `GolfAPI/Offline/OfflineEngine.swift`, `OfflinePlay.swift`, `EngineChannel.swift`. Test `GolfAPITests/OfflinePlayTests.swift` (`FakeEngine` replays `Fixtures/offline/`).

**Interfaces:** Produces:
```swift
/// `offline_table.py`'s calls, by name, with JSON in and out. web: offline-worker.js
public protocol OfflineEngine: Sendable { func call(_ name: String, _ arguments: [String]) async throws -> String }   // throws only when it cannot start
@MainActor public final class OfflinePlay {
    public init(engine: any OfflineEngine, storage: any DeviceStorage, clock: any Clock<Duration>, notify: @escaping (String) -> Void)
    public enum Saved: Equatable, Sendable { case solo(table: String), passPlay(table: String) }
    public var saved: Saved? { get }                                          // read from `golf-offline-table`; "" is none
    public func playSolo(as player: Identity) async throws -> TableSnapshot   // the saved solo game, or a new one (offline.js)
    public func passPlay(_ setup: PassPlaySetup, rules: Set<String>?, first: StartPolicy) async throws -> TableSnapshot
    public func puzzle(as player: Identity, addons: [String]) async throws -> TableSnapshot
    public func resume(as player: Identity) async throws -> TableSnapshot
    public func channel(for table: TableSnapshot) -> EngineChannel }
public actor EngineChannel: TableChannel
```
- Every answer that carries a table is saved with `saved()`, unless that is `""` (a puzzle), which leaves the earlier save alone. After each call but `preview` and `leave`, `bot_wait` is asked; when it gives seconds, wait, `bot_move`, send the snapshot, and ask again. A `reaction` in the move's answer goes to `bot_react(which)` 900 ms later. A new call restarts the wait (J §4.2). `{"error", "status"}` becomes the `APIError` the server's would be, 409 handled as `MoveSender` does.
- **Differs from the web:** leaving a puzzle keeps a saved Solo or Pass & Play game (see Questions). Leaving that game itself removes it.
- [ ] **Step 1: Write the failing tests:**
```swift
@Test func golfbotAnswersAfterItsPause() async throws {                       // solo.json; BOT_PAUSE 0.45
    let table = try await play.playSolo(as: ada); var events = play.channel(for: table).events.makeAsyncIterator()
    clock.advance(by: .milliseconds(449)); #expect(engine.names.contains("bot_move") == false)
    clock.advance(by: .milliseconds(1)); #expect(try await nextTable(&events).version > table.version)
}
@Test func aStoppedAppComesBackToTheSameGame() async throws {                  // the second OfflinePlay has the same storage
    let table = try await play.playSolo(as: ada); let again = OfflinePlay(engine: engine, storage: storage, clock: clock) { _ in }
    #expect(again.saved == .solo(table: table.id)); _ = try await again.resume(as: ada)
    #expect(engine.last?.name == "resume" && engine.last?.arguments.count == 2)                 // the save, and who
}
@Test func anOldGameIsDroppedWithASentence() async throws                      // errors.json, patch 0.0.0: `resume` answers null → throws "That table is not being played any more.", saved == nil; playSolo deals afresh and says nothing
@Test func aBrokenSaveIsNoSave() async                                         // storage "{" → saved nil, and it is cleared
@Test func soloDoesNotTakeAPassAndPlayGame() async throws                      // saved .passPlay → playSolo calls "start", not "resume"
@Test func aPuzzleKeepsTheSavedGame() async throws                             // solo, puzzle, leave → saved still .solo
@Test func leavingForgetsTheGame() async throws                                // solo, leave → saved nil, "leave" called, no bot_move afterwards however long
@Test func aLateMoveIsRefusedAsOnline() async throws                           // errors.json 409 → refreshed(table) called, then APIError.isConflict
@Test func theEngineThatCannotStart() async                                    // call throws → "Offline play couldn't start on this device. Try again, or open Golf with a connection."
```
- [ ] **Step 2: Run** *Windows*: does not compile. **Implement. Run:** PASS. **Commit** `feat: play offline, less the engine`

### Task 17: Python inside the app
The spike proved the embedding (PARITY.md). This task moves it from its own app into Golf. `project.yml` is edited here; the project itself is made by P1's "Project file" job and its artifact is committed.

**Files:** Create `GolfPython/GolfPython.h`, `GolfPython.c`, `module.modulemap` (from `PythonSpike/SpikeShim.*`). Modify `project.yml`, `Golf.xcodeproj` (the job's artifact), `Golf/GolfApp.swift` (one line hands the function to `AppConfiguration`), `.github/workflows/ci.yml` ("App build and snapshots" runs `tools/ios/fetch_python.sh`, cached).

**Interfaces:**
- Produces, in C: `char *golf_engine_call(const char *home, const char *bundle, const char *name, const char *const *args, int count);` (freed with `golf_engine_free`). It starts the interpreter on first use, takes and gives back the GIL, and answers `{"error": "Offline play couldn't start on this device. Try again, or open Golf with a connection.", "status": 503}` when it cannot.
- `project.yml`: framework target `GolfPython` (`type: syncedFolder`, links and embeds `Vendor/Python/Python.xcframework`, `HEADER_SEARCH_PATHS: $(BUILT_PRODUCTS_DIR)/Python.framework/Headers`, `CLANG_WARN_QUOTED_INCLUDE_IN_FRAMEWORK_HEADER: NO`); `Golf` depends on it and on GolfKit's `GolfEngine`, has `USER_SCRIPT_SANDBOXING: NO` and the spike's stdlib phase, which then removes `test`, `idlelib`, `tkinter`, `turtledemo` and `ensurepip` before the extension modules are signed.
- `GolfKit` never names Python, so `swift test` still builds without it.
- [ ] **Step 1: Write the failing check.** "App build and snapshots" gains a step on the built app: `python/lib/python3.15/test` is absent, `Python.framework` is present, and the standard library is under 60 MB (the spike measured 49.3 MB without `test` and `idlelib`). Expected: FAIL, no `Python.framework`.
- [ ] **Step 2: Implement**, commit and push, then take the project from the "Project file" job as in P1 Task 6 Steps 3–4: `gh run download <run> -n project -D <empty folder>`, check that only the new target, its settings and the phase differ, copy it in. **Commit** `build: put Python in the app`
- [ ] **Step 3: Run** *CI*: "Project file", "App build and snapshots" and "Python spike" pass. Write the app's size with and without Python into PARITY.md.

### Task 18: The engine, run by the app
**Files:** Create `GolfEngine/OfflineTable.swift`. Modify `Golf/GolfApp.swift`, `AppConfiguration.swift` (`engine: (any OfflineEngine)?`). Test `GolfKit/Tests/GolfEngineTests/OfflineTableTests.swift` (macOS, with a stub function), `GolfUITests/OfflineTests.swift` (simulator, the real one).

**Interfaces:** Produces:
```swift
/// Runs the calls one at a time on a thread of its own: Golfbot thinks for up to a second.
public actor OfflineTable: OfflineEngine {
    public typealias Function = @Sendable (_ home: String, _ bundle: String, _ name: String, _ arguments: [String]) -> String
    public init(home: URL, function: @escaping Function)                      // the bundle is GolfEngine's own resource
    public func call(_ name: String, _ arguments: [String]) async throws -> String }
```
- The interpreter is never stopped: CPython does not promise to start twice in one process. Leaving a table calls `leave()`.
- [ ] **Step 1: Write the failing tests:** with a stub that records its thread and sleeps, twenty calls at once run in order, never two at a time, all on one thread that is not the main one; nothing is started before the first call; a stub answering `status` 503 throws the couldn't-start error.
- [ ] **Step 2: The parity test**, in the simulator with the real engine: resume the save inside `Fixtures/offline/passplay.json` (it carries the deck and the random state), replay the recorded moves and compare each answer with the recorded one, leaving out `at`. Golfbot's search stops on time, so a solo game is only checked to reach `round_over`.
- [ ] **Step 3: Run** *CI*: FAIL, then **implement**, then PASS. Record in PARITY.md: first call, one Golfbot move, one puzzle made, memory. **Commit** `feat: run the offline engine`

### Task 19: With no connection
**Files:** Create `GolfAPI/Reachability.swift`, `GolfFeatures/Home/OfflineHome.swift`. Modify `HomeStore.swift`, `StartGame.swift`, `AppModel.swift`, `AppModel+Play.swift`, `PuzzleStore.swift`. Test `GolfAPITests/ReachabilityTests.swift`, `OfflineHomeTests.swift`, `AppModelTests.swift`, *CI* pictures and UI test.

**Interfaces:** Produces `Reachability { isOffline: Bool; func answered(); func failed(_ error: APIError); func system(isSatisfied: Bool) }`, fed by the client and, on Apple systems, by `NWPathMonitor`; `StartGame.offlineRows(isSeated:) -> [StartRow]`; `StartRow.isDimmed`; `AppModel` sends Solo, Pass & Play and Rule Puzzles to `OfflinePlay` when offline, or when their request does not reach the server.

- [ ] **Step 1: Write the failing tests:**
```swift
@Test func oneFailureIsOfflineAndOneAnswerIsBack() { reach.failed(.unreachable(.timedOut)); #expect(reach.isOffline); reach.answered(); #expect(!reach.isOffline) }
@Test func aRefusalIsAnAnswer()                                               // 503 with a body → not offline
@Test func aTableIsDealtHereWhenTheServerCannotBeReached() async              // online by the system, POST /api/solo times out → engine "start", table.isOffline, no error told
@Test func theNextPuzzleOfAnOfflineTableStaysOffline() async                  // back online at an `offline-…` table: "puzzle" on the engine, no request (F §15)
@Test func theOfflineListPutsPassAndPlayFirst() { let rows = StartGame.offlineRows(isSeated: false); #expect(rows.first?.title == "Pass & Play" && rows.filter { !$0.isDimmed }.map(\.mode) == [.friends, .solo, .puzzles]) }    // J §6.3
@Test func aDimmedRowSaysWhy() async                                          // Ranked, Quick Play, and a limited-time mode after its sheet → "You're offline."
@Test func startedOfflineWithASavedGame() async                               // offered as Resume; accepted → resume, at its results when saved there
@Test func startedOfflineWithAnOnlineSeat() async                             // the seat is kept in SessionStore for later, Play shows the offline page, not a table that cannot load
@Test func aSiteTableThatCannotBeLeftIsNoObstacle() async                     // seated online, the connection goes, Puzzles → /leave does not arrive, the puzzle is dealt here; the web stops with an error (J §6.3)
@Test func theWelcomeWaitsForAConnection() async                              // new device, offline → no welcome sheet, D1 §4
@Test func aSlowDealSaysSo() async                                            // engine takes 1.2 s → toast "Setting up the table on this device…" at 1 s; at 0.3 s none
```
- [ ] **Step 2: Run** *Windows*: FAIL. **Implement**, then draw J §6: `You're Offline` over `Play Puzzles, Solo or Pass & Play matches!`, and the Daily's `You're offline. Today's puzzle needs a connection.` Pass & Play's Back goes home. The web's Settings row `Offline play` is left out: the engine is always in the app, so it could only ever say Ready.
- [ ] **Step 3: Run** *CI*: pictures of Home and Start a Game offline; `OfflineTests` starts with `-golf-server http://127.0.0.1:9` (nothing listens there), plays a solo game to its result, stops the app mid-game, reopens it and finds the same cards; plays one puzzle; deals Pass & Play. **Commit** `feat: play with no connection`

### Task 20: Everything played, and written down
**Files:** Modify `GolfUITests/`, `docs/ios-port/ROADMAP.md`, `PARITY.md`.

- [ ] **Step 1:** In "Plays in the simulator", against `serve_golfbot.sh`: watch a bot table and change seat; finish the Daily and try again; two Rule Puzzles; a Rule Draft against a second client; a Puzzle Rush against the debug bot. Each asserts the last screen's words. Expected: PASS.
- [ ] **Step 2:** In PARITY.md list each difference named in this plan: a mode never told is gone; no skip row in a race; no `Offline play` row; a puzzle keeps the saved game; two failures of the web kept as they are (Questions 3).
- [ ] **Step 3:** ROADMAP: M7 done but for the iPhone run. **Commit** `docs: record watching, puzzles and offline play`

## Blocked or deferred

- **Shipping offline play** waits for one run of the engine on an iPhone (Spencer): start time, memory, how long a puzzle takes, and signing of the 68 extension modules. Everything here is built and tested in the simulator first. If it fails, `AppConfiguration.engine` is nil and the offline page keeps P3's `Try again` alone.
- **What the privacy page says about offline play** describes the web's Python (Pyodide): Spencer, on the website, before the app is released.
- **Push notices** that somebody is waiting for a mode: P8 (Apple account and a server deploy).
- **Rule Bonanza and Fog of War in public:** the server says `released: false` (placeholder 4 January 2027). They appear by themselves when Spencer turns them on. On a debug server they are open now.
- **Tournaments on Watch, and Puzzles on Aces:** P7 and P5.

## Questions

1. On the web, playing an offline puzzle and leaving it deletes a saved offline Solo or Pass & Play game. Should the app do the same? *Planned: no, the saved game is kept.*
2. The web's Settings has an `Offline play` row that says whether the engine has been downloaded. In the app it always has. Leave it out? *Planned: yes.*
3. Two small faults on the web: a result put away with `View` stays away for the puzzles after it, and somebody watching a draft reads `Rules drafted` while it is going on. Copy them or fix them? *Planned: copied, and listed in PARITY.md.*
