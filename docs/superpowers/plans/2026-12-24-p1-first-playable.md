# P1: First Playable Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** open the app, tap Play Solo, play a whole game against Golfbot by tapping, see the result, and play again or quit.

**Architecture:** what a tap means, where a card lies and what the table says are pure functions in `GolfCore`, tested on Windows against captured server answers. An `AppModel` in `GolfAPI` owns the stores and decides which page is up. The views in `GolfTable` and `GolfFeatures` only draw those and pass taps on. GitHub's Mac then plays a real game in the simulator.

**Tech Stack:** Swift 6, SwiftUI, Swift Testing, XCUITest, XcodeGen, GolfBot (Python) as the test server.

**Spec:** [`DESIGN.md`](../../ios-port/DESIGN.md) §5–§9, §11; [`C1`](../../ios-port/C1-table-rendering.md) §1, §2, §8, §10; [`C2`](../../ios-port/C2-table-interaction.md) §1, §3, §5, §10. Read [the master plan](2026-12-24-p0-remaining-features.md) first: its constraints and names apply here.

## Global Constraints

The master plan's, and:

- Every move sent was in the snapshot's `legal`. `GolfCore` adds no rule of its own.
- All sizes in this plan are rem. One rem is `10 · u` points, `u = Unit.table(width:height:)` at the table and `Unit.page(width:)` elsewhere.
- Not in P1, and owned by P2: Confirm/Undo, dragging, motion, the wide layout, score previews, rule stickers, rules sheet, emotes, the leave prompt (a guest's streak is lost without a warning until then), opponent cycling, card rims, grain and custom faces. Owned by P3: Home's tabs, themes and preferences.
- Until P2, an iPad shows the phone layout centred.

## Review Focus

1. **A decision the app has no screen for.** The House rules bring bonus swaps, Socialism, Beggars guesses and Fantastic 4 into an ordinary solo game. The player must always have a tap that moves the game on. Task 2.
2. **A tap while a move is on its way.** It selects, and never sends a second move or loses the first. Task 3.
3. **No connection at launch, or while opening a table.** The player reads why and has a button to try again; the app never sits on an endless wait. Task 5.
4. **The table is gone when the player comes back** (the server restarted, or closed it). They go home, are told, and are not offered that table again. Task 5.
5. **A small phone or long names.** On 375 × 667 no card is cut off and no control lies on another. Tasks 1 and 7.

---

### Task 1: Where everything lies

**Files:**
- Create: `GolfKit/Sources/GolfCore/Logic/TableLayout.swift`
- Test: `GolfKit/Tests/GolfCoreTests/TableLayoutTests.swift`

**Interfaces:**
- Consumes: `Unit.table(width:height:)`, `CardRef`.
- Produces:

```swift
public enum TableSide: Hashable, Sendable { case mine, theirs }

public enum TablePart: Hashable, Sendable {
    case slot(TableSide, Int)            // 0...5
    case under, draw, held, discard      // the piles
    case hand(TableSide), rules(TableSide), score(TableSide), sideColumn(TableSide)
    case drawLabel, discardLabel
    case leftActions, rightActions       // columns of buttons, by their centre
    case prompt(TableSide)               // .mine: between the piles and your hand
}

/// In points, from the screen's top left. `rotation` is clockwise degrees.
public struct Placement: Equatable, Sendable {
    public let center: CGPoint
    public let size: CGSize
    public let rotation: Double
    public let z: Double
}

public struct SafeInsets: Equatable, Sendable { public init(top: Double, bottom: Double) }

public struct TableLayout: Equatable, Sendable {
    public let unit: Double
    public init(size: CGSize, insets: SafeInsets, drawCount: Int)
    public func placement(of part: TablePart) -> Placement?
    /// The card under a point, topmost first. `.draw` also covers the held card.
    public func spot(at point: CGPoint, viewer: Int, opponent: Int, isHolding: Bool) -> TableSpot?
}
```

`TableSpot` comes from Task 2; do that type first if the tasks run in parallel.

Numbers (C1 §1.2–§1.9), all from the board's left edge, the board being 40.2 wide and centred:

| Thing | Value |
|---|---|
| Their hand column, side column | x 0.8…28.866; 29.666…39.4 |
| My side column, hand column | x 0.8…10.534; 11.334…39.4 |
| Slot | 8.822 × 12.3, steps 9.622 across and 13.1 down, index = row · 3 + column |
| Tilts, slots 0…5 | mine −0.6, 0.6, −0.4, −0.8, −0.4, 0.5; theirs −0.4, 0.6, −0.4, −0.8, −0.4, 0.5 |
| Rules bar height | 6.88 + 0.8, plus the top inset (theirs) or the home bar (mine) |
| Score tag height | 10.71 + 2.6, plus the same |
| Home bar | max(0, bottom inset − 2 rem) |
| Gap between bar and hand | 0.8 |
| Top block height | 33.88 + top inset |
| Piles block height | 10.95 (label 1.2, gap 0.8, area 8.95) |
| Bottom block height | 34.93 + home bar; my hand stands on the rules bar at its foot |
| Free height | screen − the three blocks, half above the piles and half below, never negative |
| Pile areas, 12.39 × 8.95 | go-fish from x 6.31; discards from 20.30, 20.79 or 21.31 for a one-, two- or three-digit count |
| Pile rotations | under 97, draw 84, held 88, discard 90.6; held centre is (−0.389, −0.45) from the go-fish centre |
| Button columns, centre x | 2.66; the discard area's right edge + 3.2 |

- [ ] **Step 1: Write the failing tests** `TableLayoutTests`

```swift
private let phone = TableLayout(
    size: CGSize(width: 402, height: 874), insets: SafeInsets(top: 0, bottom: 0), drawCount: 40)

@Test func myFirstCardLiesWhereTheWebPutsIt() throws {
    // u = min(402/402, 874/880) = 0.99318; board 40.2 rem = 399.26 pt, so it starts at 1.37 pt.
    let slot = try #require(phone.placement(of: .slot(.mine, 0)))
    #expect(abs(slot.center.x - (1.37 + 15.745 * 9.9318)) < 0.1)
    #expect(slot.rotation == -0.6)
    #expect(abs(slot.size.width - 8.822 * 9.9318) < 0.01)
}
@Test func theFreeHeightIsSharedAboveAndBelowThePiles() throws   // both gaps equal within 0.1 pt
@Test func theHomeBarOnlyCountsPastTwoRem() throws               // bottom inset 34 pt vs 19 pt
@Test func theDiscardsStepLeftAsTheCountLosesADigit() throws     // drawCount 100, 99, 9
@Test(arguments: [(375.0, 667.0), (402, 874), (440, 956), (820, 1180)])
func nothingOverlapsOrLeavesTheScreen(width: Double, height: Double) throws
// every slot, pile and tag inside the screen; no slot's rectangle meets another block's
@Test func aPointFindsTheTopmostCard() throws
// held over draw while holding; draw otherwise; nil between two cards; viewer 1 gives .hand(player: 1, …)
```

- [ ] **Step 2: Run** `swift test --package-path GolfKit --filter TableLayoutTests`. Expected: does not compile, `cannot find 'TableLayout' in scope`.
- [ ] **Step 3: Implement** the types above. `spot(at:)` rotates the point about each card's centre by minus its rotation and tests the unrotated rectangle.
- [ ] **Step 4: Run** the same command. Expected: PASS.
- [ ] **Step 5: Commit** `feat: work out where everything on the phone table lies`

---

### Task 2: What can be played from here

**Files:**
- Create: `GolfKit/Sources/GolfCore/Logic/Destinations.swift`, `GolfKit/Sources/GolfCore/Logic/TableAction.swift`
- Test: `GolfKit/Tests/GolfCoreTests/DestinationTests.swift`, `GolfKit/Tests/GolfCoreTests/TableActionTests.swift`

**Interfaces:**
- Consumes: `MoveDeriver`, `Move`, `CardRef`, `GameState`, `CapturedTable.all(_:)`, `reference(_:)`.
- Produces:

```swift
/// Something on the table that can be tapped. The drawn card is not a `CardRef`: no move names it.
public enum TableSpot: Hashable, Sendable { case card(CardRef), held }

public struct Destination: Equatable, Sendable {
    public let spot: TableSpot
    public let label: String   // "bonus swap", "trade", "swap with go-fish", "swap with discard", "discard", "swap"
    public let move: Move
}

public enum TableAction: String, CaseIterable, Sendable {
    case flip, swap, draw, discard, endTurn
    public var label: String   // "Flip", "Swap", "Draw", "Discard", "End Turn"
    public var symbol: String  // C1 §8.3
}

/// A choice made in a dialog instead of on the cards.
public enum TableChoice: Equatable, Sendable {
    case guess(row: Int, column: Int)       // from 1
    case arrange(pairs: [[Int]])            // the pairs of columns allowed, from 0
}

extension MoveDeriver {
    /// web: `movesFrom`, board.js:3731
    public func destinations(from spot: TableSpot) -> [Destination]
    /// web: `canFlip` and `flipMove`: turning a card over, or drawing.
    public func flip(at spot: TableSpot) -> Move?
    /// web: `actionAllowed` and `barAction`, board.js:2103, 4159
    public func move(for action: TableAction, selection: [TableSpot]) -> Move?
    public var choice: TableChoice?
    /// web: `myTurn`, board.js:1636
    public var isMyTurn: Bool
    /// The card just turned over, the only one that can still move. web: `pinnedCard`, board.js:3858
    public var pinned: TableSpot?
}
```

- [ ] **Step 1: Write the failing tests.** `DestinationTests` holds every vector of C2 §1.3's block, one test per phase, asserting spots, labels and moves in order. For example:

```swift
@Test func theDrawnCardGoesToTheDiscardsOrIntoMyHand() throws {
    let found = MoveDeriver(table: try reference("drawn")).destinations(from: .held)
    #expect(found.map(\.label) == ["discard"] + Array(repeating: "swap", count: 6))
    #expect(found.first == Destination(spot: .card(.discard), label: "discard", move: .discard))
    #expect(found.dropFirst().map(\.move) == (0..<6).map { .swap(index: $0) })
}
```

`TableActionTests`: one row per action from C2 §1.6–1.7; `flip` with the go-fish pile picked draws; `swap` with two picked uses their destination; `isMyTurn` is false for a spectator, at a void offer, and when `decision_player` is another seat; `pinned` is the flipped card in `revealed`; `choice` for `guess_target` 4 is `.guess(row: 2, column: 2)`.

And the one that covers Review Focus 1:

```swift
/// Whatever the server allows, the player can do by tapping.
@Test(arguments: CapturedTable.kinds) func everyLegalMoveCanBeReached(kind: String) throws
// For each captured table with `acceptsMoves`: gather flip(at:) and destinations(from:) of every spot,
// move(for:selection:) of every action with nothing and with each spot picked, legal.pick, and choice.
// Expect: each flip, swap index, draw, discard, end turn, pick, both sides of `trade`, arrange pair and
// keep layout named in `legal` is among them; and if `legal` names anything, the set is not empty.
```

- [ ] **Step 2: Run** `swift test --package-path GolfKit --filter "DestinationTests|TableActionTests"`. Expected: does not compile.
- [ ] **Step 3: Implement** in the order of C2 §1.3: gate, bonus, trade, normal play. Leave out a destination whose move `allows` refuses (a locked card in a bonus swap), which the web offers and the server then rejects.
- [ ] **Step 4: Run** the same command. Expected: PASS.
- [ ] **Step 5: Commit** `feat: say what can be played from each card, as the web does`

---

### Task 3: What a tap does

**Files:**
- Create: `GolfKit/Sources/GolfCore/Logic/TapRules.swift`
- Modify: `GolfKit/Sources/GolfAPI/Stores/TableStore.swift` (`selection`, new methods)
- Test: `GolfKit/Tests/GolfCoreTests/TapRulesTests.swift`, `GolfKit/Tests/GolfAPITests/TableStoreTests.swift`

**Interfaces:**
- Consumes: Task 2.
- Produces:

```swift
public enum TapOutcome: Equatable, Sendable {
    case nothing            // no game to tap at
    case nudge              // the card gives a little, and nothing changes
    case select([TableSpot])
    case play(Move)         // P2 stages these when Confirm moves is on
    case flip(Move)         // never staged
    case pick(Move)         // never staged
}

public struct TapRules: Sendable {
    public init(table: TableSnapshot)
    /// web: `tapSlot`, board.js:4422
    public func tap(_ spot: TableSpot, selection: [TableSpot], isSecond: Bool, isBusy: Bool) -> TapOutcome
}

/// Remembers the last tap. Two on one card within 400 ms are a double tap.
public struct TapMemory: Sendable {
    public init()
    public mutating func isSecond(_ spot: TableSpot, at time: Duration) -> Bool
    public mutating func forget()
}

// TableStore
public var selection: [TableSpot]
/// `nil` when nothing was sent.
@discardableResult public func tap(_ spot: TableSpot, at time: Duration) -> Task<Bool, Never>?
@discardableResult public func press(_ action: TableAction) -> Task<Bool, Never>?
```

- [ ] **Step 1: Write the failing tests.** `TapRulesTests`, one per step of C2 §3.2:

```swift
@Test func twoQuickTapsTurnACardOver() throws        // choose, my face-down 3, isSecond → .flip(.flip(index: 3))
@Test func twoQuickTapsOnThePileDraw() throws        // choose → .flip(.draw)
@Test func onAnotherPlayersTurnACardOnlyGives() throws   // .nudge
@Test func anAbilityIsUsedAtOnce() throws            // a captured lock/burn/peek: spot in legal.pick → .pick; another → .nudge
@Test func theCardJustTurnedOverStaysPicked() throws // revealed: tap discard → .play(.swap(index: 2)); any other → .select([pinned])
@Test func aSecondCardReceivesTheFirst() throws      // drawn: .held picked, tap my 4 → .play(.swap(index: 4))
@Test func eitherCardMayComeFirst() throws           // choose: discard then 4, and 4 then discard, are the same move
@Test func tappingAgainPutsItBack() throws           // .select([])
@Test func whileAMoveIsOnItsWayATapOnlySelects() throws  // isBusy → .select, never .play or .pick
@Test func nothingHappensWithoutAGame() throws       // no game, void offer, round over → .nothing
```

In `TableStoreTests`: a tap that plays sends one request with the right body and empties `selection`; a double tap flips; a flip while another move is on its way is kept and sent after it (the existing `keptFlip` path); after a flip `selection` is `[.card(.hand(player: viewer, index:))]`; `press(.draw)` draws; `press(.swap)` with nothing picked returns `nil`. Change the existing `selection` assertions to `TableSpot`.

- [ ] **Step 2: Run** `swift test --package-path GolfKit --filter "TapRulesTests|TableStoreTests"`. Expected: does not compile.
- [ ] **Step 3: Implement.** The tap is remembered before the turn is looked at (C2 §3.2 step 3). `tap` applies `.select` at once and wraps `.play`, `.flip` and `.pick` in `Task { await send(move) }`. A refused tap keeps the player's selection; `.nudge` raises `nudged: TableSpot?` for the view.
- [ ] **Step 4: Run** the whole suite, `swift test --package-path GolfKit`. Expected: PASS.
- [ ] **Step 5: Commit** `feat: turn taps into moves by the web's rules`

---

### Task 4: What the table says

**Files:**
- Create: `GolfKit/Sources/GolfCore/Logic/TablePrompt.swift`, `ResultWords.swift`, `CardNames.swift` (same folder)
- Test: `GolfKit/Tests/GolfCoreTests/TablePromptTests.swift`, `ResultWordsTests.swift`, `CardNamesTests.swift`

**Interfaces:**
- Produces:

```swift
public struct TablePrompt: Equatable, Sendable {
    public let text: String
    public let side: TableSide
    public init?(table: TableSnapshot)          // C1 §8.1, rows 1–24 in order
}

public struct ResultWords: Equatable, Sendable {
    public enum Mood: Sendable { case win, lose, draw }
    public enum Main: Equatable, Sendable {     // C1 §10.5, "Main button"
        case play(label: String, symbol: String, move: Move)
        case waiting(label: String, symbol: String)
        case none
    }
    public struct Tile: Equatable, Sendable, Identifiable {
        public let id: Int                      // the seat
        public let name: String, points: String, series: String?
        public let isWinner: Bool, isMe: Bool
    }
    public let mood: Mood
    public let title, big, small, match: String // C1 §10.2
    public let tiles: [Tile]                    // lowest score first, then by seat
    public let main: Main
    public let closedMessage: String?           // a closed table shows the server's words instead
    public init?(table: TableSnapshot)          // nil while a game is on
}

public enum CardNames {
    public static func name(of card: Card) -> String                       // "Ace of spades"
    public static func label(for spot: TableSpot, in table: TableSnapshot) -> String  // C1 §2.8
}
```

- [ ] **Step 1: Write the failing tests.** `TablePromptTests` is one table-driven test with a row for each of the 24 rows of C1 §8.1, built with `reference(_:changing:)`, asserting text and side exactly, among them `Double-tap two cards to flip`, `Double-tap one more card to flip`, `Final turn · Swap it, draw, or end turn`, and `Tap a face-down card to peek (2 left)`. `ResultWordsTests`: each row of the two sentence tables, each row of the main button table, `Play until you leave · 1 game played`, `Best of 5 · 2–4 games left`, a closed table, and a drawn game. `CardNamesTests`: each row of C1 §2.8, among them `Your face-down card, row 1, column 1`, `Golfbot's 7 of hearts, row 2, column 3, locked`, `Discard pile, empty`. Two sweeps over every captured table: a playable table in play always has a prompt; a table between games always has results.
- [ ] **Step 2: Run** `swift test --package-path GolfKit --filter "TablePromptTests|ResultWordsTests|CardNamesTests"`. Expected: does not compile.
- [ ] **Step 3: Implement** with the web's strings, copied from the tables named above.
- [ ] **Step 4: Run** the same command. Expected: PASS.
- [ ] **Step 5: Commit** `feat: give the table and the results the web's words`

---

### Task 5: The app's own state

**Files:**
- Create: `GolfKit/Sources/GolfAPI/App/AppConfiguration.swift`, `Router.swift`, `AppModel.swift`, `DefaultsStorage.swift` (same folder)
- Test: `GolfKit/Tests/GolfAPITests/AppConfigurationTests.swift`, `AppModelTests.swift`

**Interfaces:**
- Consumes: `SessionStore`, `TableStore`, `TableConnection`, `Endpoint.practice(as:)`, `Endpoint.state(_:)`.
- Produces:

```swift
public struct AppConfiguration: Sendable {
    public let environment: APIEnvironment
    /// `-api-base-url <address>` beats Info.plist's `GolfAPIBaseURL`.
    public init(info: [String: Any], arguments: [String]) throws   // APIError.invalidAddress
}

/// `UserDefaults` as ``DeviceStorage``.
@MainActor public final class DefaultsStorage: DeviceStorage { public init(_ defaults: UserDefaults = .standard) }

public enum Route: Hashable, Sendable { case home, table }
@MainActor @Observable public final class Router {
    public private(set) var route: Route = .home
    public func show(_ route: Route)
}

@MainActor @Observable public final class AppModel {
    public enum Launch: Equatable, Sendable { case connecting, failed(String), ready }
    public private(set) var launch: Launch
    public private(set) var table: TableStore?
    /// A table is being opened. Home's buttons wait.
    public private(set) var isOpening: Bool
    public let router: Router
    public let session: SessionStore
    public init(
        environment: APIEnvironment, client: any APIClient, sockets: any TableSocketFactory,
        storage: any DeviceStorage, clock: any Clock<Duration> = ContinuousClock(),
        notify: @escaping (String) -> Void)
    public func start() async              // the first time, and from Try again
    public func setActive(_ active: Bool) async
    public func playSolo() async
    public func resumeTable() async
    /// Gives up the seat and goes home. Stays when the server cannot be told.
    public func leaveTable() async
}
```

- [ ] **Step 1: Write the failing tests** `AppModelTests`, on `FakeTransport` and `FakeSockets`:

```swift
@Test func aLaunchOpensTheSession() async throws          // .connecting → .ready
@Test func aFailedLaunchSaysWhyAndCanBeTriedAgain() async throws
// unreachable → .failed("Can't reach Golf. Check your connection."), then start() → .ready
@Test func playSoloSitsThePlayerDown() async throws       // POST api/solo once; route .table; session.tableID set
@Test func twoTapsOpenOneTable() async throws             // hold the answer, call twice → one request
@Test func aRefusedTableIsExplained() async throws        // 409 detail toasted word for word; still home; isOpening false
@Test func resumingATableThatIsGoneGoesHome() async throws // 404 → toast, session.tableID nil, route .home
@Test func resumingWithoutAConnectionKeepsTheSeat() async throws // toast, tableID stays
@Test func losingTheSeatGoesHome() async throws           // socket says seat lost → route .home, table nil, told
@Test func leavingGoesHome() async throws                 // POST …/leave; route .home
@Test func leavingWhileOfflineStaysAtTheTable() async throws // toast; route .table
@Test func comingBackAsksAgainOnlyAfterAFailedLaunch() async throws
@Test func aTableTheAppCannotReadSaysSo() async throws    // .updateRequired keeps the page up with a way to leave
```

`AppConfigurationTests`: Info.plist's address, the argument's, neither, and one with no host.

- [ ] **Step 2: Run** `swift test --package-path GolfKit --filter "AppModelTests|AppConfigurationTests"`. Expected: does not compile.
- [ ] **Step 3: Implement.** `setActive` goes to the table on screen, and starts the launch again if it had failed. A seat is given up on the device only when the server answers 403 or 404, whose `detail` is shown. When the socket finds the seat gone there is no `detail`, and the player is told `This table is no longer open.` (the web says nothing there).
- [ ] **Step 4: Run** the whole suite. Expected: PASS. Then start GolfBot at `5b0f48f` on this machine and add to `LiveServerTests`: `AppModel` starts, plays solo to the results by taking the first reachable move each turn, plays again, and leaves. Run it with `GOLFBOT_URL` set. Expected: PASS.
- [ ] **Step 5: Commit** `feat: launch, sit down, resume and leave`

---

### Task 6: A place for UI tests, and a project file made on GitHub's Mac

**Files:**
- Modify: `project.yml`, `.github/workflows/ci.yml`, `Golf/Info.plist`, `Golf.xcodeproj` (generated)
- Create: `GolfUITests/PlayTests.swift`

**Interfaces:**
- Produces: target and scheme entry `GolfUITests` (`bundle.ui-testing`, `sources: [{path: GolfUITests, type: syncedFolder}]`, so later test files need no new project); Info.plist key `GolfAPIBaseURL` = `$(API_BASE_URL)`; CI job **Project file**; CI job **Plays in the simulator** (filled in by Task 9).

- [ ] **Step 1:** Make `GolfDesignSnapshotTests` a `syncedFolder` too, linked to `GolfTable` and `GolfFeatures` as well, so later pictures and their tests need no new project. Its `exclude:` is misspelt (XcodeGen's key is `excludes`), so today every reference picture is listed in the project as a resource; the new project must name none. Then add the target, and `GolfUITests: [test]` to the Golf scheme's build list but not to its `test` targets, so the snapshot job does not run it. Give it a scheme of its own, `GolfUITests`. `PlayTests` holds one test: the app launches with `-gallery` and shows the gallery.
- [ ] **Step 2:** Add the job **Project file**: `brew install xcodegen`, `xcodegen generate`, upload `Golf.xcodeproj` as the artifact `project`, then `git diff --exit-code -- Golf.xcodeproj`.
- [ ] **Step 3:** Commit, push, and watch the job. Expected: it fails on the diff and leaves the artifact.
- [ ] **Step 4:** `gh run download <run> -n project -D <empty folder>`, look at the diff (only the new target, scheme and key), copy it in, commit and push. Expected: **Project file** passes.
- [ ] **Step 5:** After the app is built in **App build and snapshots**, check the address in the product: `plutil -extract GolfAPIBaseURL raw Golf.app/Info.plist` is `http://localhost:8000/golf/`. Expected: PASS.
- [ ] **Step 6: Record pictures on GitHub's Mac.** `xcodebuild` hands a setting to the tests in the simulator only when its name starts with `TEST_RUNNER_`, so the step's `SNAPSHOT_TESTING_RECORD: never` becomes `TEST_RUNNER_SNAPSHOT_TESTING_RECORD: never`. Add a step that runs only when the tests failed: the same tests with `failed`, then `__Snapshots__` uploaded as the artifact `pictures`. The job stays red. Every later plan records its reference pictures this way: push, download `pictures`, look at each beside the web, commit those that are right. Check it once by deleting one gallery picture on a throwaway commit: the job fails and the artifact holds that picture again.
- [ ] **Step 7: Commit** `ci: make the project file and the pictures on the Mac, and give UI tests a target`

---

### Task 7: The cards and the table

**Files:**
- Create in `GolfKit/Sources/GolfTable/`: `CardView.swift`, `TableView.swift`, `HandViews.swift`, `PileViews.swift`, `TagViews.swift`, `PromptView.swift`, `ActionButtons.swift`, `ChoiceDialog.swift`
- Delete: `GolfKit/Sources/GolfTable/GolfTableScaffold.swift`
- Create: `GolfKit/Sources/GolfCore/Logic/CardArt.swift`
- Test: `GolfKit/Tests/GolfCoreTests/CardArtTests.swift`, `GolfKit/Tests/GolfTableTests/TableRenderTests.swift` (new test target in `Package.swift`, Mac only)

**Interfaces:**
- Consumes: Tasks 1–4; `Palette.seat(_:in:)`, `StickerText`, `StickerIcon`, `StickerButton`, `Backdrop(theme:)`.
- Produces:

```swift
public enum CardArt {                                    // GolfCore, asset names only
    public static func back(theme: String) -> String     // C1 §2.4
    public static func face(of suit: Suit, theme: String) -> String
}
public struct CardView: View { public init(face: Card?, isSelected: Bool, isTarget: Bool) }
public struct TableView: View { public init(store: TableStore, onLeave: @escaping () -> Void) }
```

Identifiers, used by Task 9: `card.mine.0`…`5`, `card.theirs.0`…`5`, `pile.draw`, `pile.discard`, `held`, `action.flip`, `action.swap`, `action.draw`, `action.discard`, `action.endTurn`, `choice.rank.1`…`13`, `choice.save`, `choice.columns.0-1`, `choice.keepLayout`, `prompt`, `table.leave`.

Decisions:
- Art is in the app's catalogue: `Image(name, bundle: .main)`. The rank and suit are drawn over the face as C1 §2.3 places them. A face-down card is the back; a peeked one shows its small mark (C1 §2.10); a burned place is an empty outline; a locked one carries its lock; a fogged one is the back.
- A selected card and its destinations are ringed as C2 §4.2–4.3 say, without the motion.
- A card is a `Button`-less view with `.onTapGesture`, `.accessibilityAddTraits(.isButton)` and `.isSelected`, labelled by `CardNames`. VoiceOver's named actions on a card are `Flip` and each destination's label, so a double tap is never needed.
- The time given to `store.tap` is the uptime at the tap.
- Side buttons show only when `move(for:selection:)` is not `nil` and nothing is on its way.
- Each side's rules bar says `Rules` over the count, and each score tag the name, score and turn label (C1 §1.4, §5.1–5.2). They take no taps until P2.
- The gear (`Table menu`) opens the table menu sheet with its header, its line, and `Leave table` only. P3 adds the other rows.
- `ChoiceDialog` is C1 §10.8 with C2 §1.8's words. It has no way out but a choice, as on the web. The save switch goes back to off only once a guess is accepted.
- `.updateRequired` covers the table with `This table needs a newer version of Golf.` and `Leave table`. Not a web string: the web cannot be out of date.

- [ ] **Step 1: Write the failing tests.** `CardArtTests`: every theme and suit of C1 §2.4, and every name exists as an image set in `Golf/Assets.xcassets/Cards` (read from the repository root, so Windows checks it). `TableRenderTests`: `ImageRenderer` gives a picture for every captured table of every kind at 375 × 667 and 402 × 874, without a crash and not blank.
- [ ] **Step 2: Run** `swift test --package-path GolfKit --filter CardArtTests`. Expected: does not compile.
- [ ] **Step 3: Implement** `CardArt`, then the views. Each view takes plain values, not the store, except `TableView`.
- [ ] **Step 4: Run** the suite here, push, and read the **Swift tests** job. Expected: PASS on both.
- [ ] **Step 5: Commit** `feat: draw the table and play it by tapping`

---

### Task 8: Results, Home and the app

**Files:**
- Create: `GolfKit/Sources/GolfTable/ResultsView.swift`; `GolfKit/Sources/GolfFeatures/App/RootView.swift`, `GolfKit/Sources/GolfFeatures/Home/HomeView.swift`
- Delete: `GolfKit/Sources/GolfFeatures/GolfFeaturesScaffold.swift`
- Modify: `Golf/GolfApp.swift`

**Interfaces:**
- Consumes: `AppModel`, `ResultWords`, `TableView`, `ToastCenter`, `SheetPresenter`, `ToastHost`, `SheetHost`.
- Produces: `RootView(model: AppModel)`, `HomeView(model: AppModel)`, `ResultsView(words: ResultWords, isBusy: Bool, onMain: () -> Void, onQuit: () -> Void, onView: () -> Void)`. Identifiers: `home.playSolo`, `home.resume`, `launch.retry`, `results.next`, `results.quit`, `results.view`, `results.show`.

Decisions:
- `RootView` shows, by `model.launch`: the backdrop (with `Shuffling the table…` after 800 ms), the failure's words with a `Try again` button, or the route. The hosts for sheets and toasts lie over all of it, as in the gallery.
- `HomeView` is a `PageScaffold` titled `Golf`, no Back, no gear, with `Resume your table` / `Pick up where you left off` (`play.fill`) when `session.tableID` is set, and `Play Solo` otherwise. P3 replaces its inside.
- Results come 750 ms after the game ends, at once when the table was opened already finished. `View` sets them aside and `Results` brings them back. Tiles, words and buttons are C1 §10.2–10.5; no graph, emotes or letter motion yet.
- `Quit` leaves the table. The main button sends `ResultWords.main`'s move.
- `scenePhase` drives `model.setActive`: `.active` is in front, `.background` is not, `.inactive` changes nothing.
- `GolfApp` builds `AppConfiguration` from `Bundle.main` and the launch arguments. An unusable address shows its message in place of the app. `-gallery` and the other `-gallery-*` arguments still open the gallery, and the snapshot tests keep using it.
- One `URLSessionTransport` with `URLSessionConfiguration.default` serves requests and sockets, so its cookies survive a relaunch.

- [ ] **Step 1: Write the failing test** in `GolfUITests/PlayTests.swift`: with `-api-base-url http://localhost:1/`, the app shows `Can't reach Golf. Check your connection.` and `launch.retry`.
- [ ] **Step 2: Push and read the job.** Expected: FAIL, the element is not found.
- [ ] **Step 3: Implement** the three views and the shell.
- [ ] **Step 4: Push and read the jobs.** Expected: PASS, and the ten gallery pictures still match.
- [ ] **Step 5: Commit** `feat: open on Home, play solo, see who won`

---

### Task 9: A whole game in the simulator

**Files:**
- Modify: `GolfUITests/PlayTests.swift`, `.github/workflows/ci.yml` (job **Plays in the simulator**)
- Create: `GolfUITests/Player.swift`, `tools/ios/serve_golfbot.sh`

**Interfaces:**
- Consumes: every identifier above; `Fixtures/snapshots/SOURCE`, which names the GolfBot commit the captures came from and so the one to play against.
- Produces: `serve_golfbot.sh <folder>`: clones GolfBot at that commit, makes a virtual environment, installs its requirements, starts it on port 8000 with a throwaway database, and waits for `/golf/health`.

`Player` reads the screen as a person would and does one thing:

| It sees | It taps |
|---|---|
| `choice.rank.1` | `choice.rank.7` |
| `choice.keepLayout` | that |
| a prompt with `flip` | the first card of mine labelled `face-down`, twice |
| `held` | `held`, then my first face-down card, else `action.discard` |
| `action.draw` | that |
| any other prompt of mine | each pair of my cards and theirs, until the prompt changes |
| nothing of mine | waits for the prompt to change, 20 s at most |

- [ ] **Step 1: Write the failing tests**

```swift
func testAWholePracticeGame()   // Play Solo → results within 60 moves → screenshots at the deal, mid-game, results
                                // → Play Again deals a new game → Leave table → Home offers Play Solo
func testATableIsStillThereAfterARelaunch()   // two flips, terminate, launch, Resume your table, both cards still up
```

- [ ] **Step 2:** Add the job: `serve_golfbot.sh`, `xcodebuild test -scheme GolfUITests` on an available iPhone with `-resultBundlePath`, then upload the pictures and the server's log whether or not it passed. It runs beside the others.
- [ ] **Step 3: Push and read it.** Fix what it finds with superpowers:systematic-debugging, each fix with a test in the lowest layer that can show it.
- [ ] **Step 4:** Download the pictures and compare them with the web at the same size: card positions, colours, words, nothing cut off. Have `TableRenderTests` write its 375 × 667 pictures to the artifact too, and look at those for Review Focus 5.
- [ ] **Step 5:** Update `ROADMAP.md` and `PARITY.md` with what now works and what was seen, and how Spencer runs it: open `Golf.xcodeproj`, choose an iPhone, and add the launch argument `-api-base-url https://sleptsov.dev/golf/`, or build Release.
- [ ] **Step 6: Commit** `test: play a whole practice game in the simulator`
