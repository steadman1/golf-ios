# P4: Playing With Other People Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** a player can find, invite, challenge, match with and talk to other people, at tables of 2 to 32, as on the web.

**Architecture:** words and rules (what a pill says, which opponent shows, when a slide commits, how long an emote lives) are value types in `GolfCore`. `PresenceStore` grows its social half; `LobbyStore`, `FriendsStore` and `InviteStore` join it in `GolfAPI`; `AppModel` moves the player between tables. `GolfTable` and `GolfFeatures` draw what those say.

**Tech Stack:** Swift 6, SwiftUI, Swift Testing, FastAPI's test client (captures only).

**Spec:** [`D1`](../../ios-port/D1-screens-home-setup.md) §2.7, 5, 9.4; [`D2`](../../ios-port/D2-screens-lobbies-stats-tournaments.md) §3; [`H`](../../ios-port/H-social-progression.md) §2–4; [`C1`](../../ios-port/C1-table-rendering.md) §3.5, 5.8, 5.9, 9, 10.5, 11, 16.1; [`C2`](../../ios-port/C2-table-interaction.md) §8, 10. Master plan: [`P0`](2026-12-24-p0-remaining-features.md). `app.js`, `board.js`, `tabs.js`, `ui.js` and `server.py` below are GolfBot at `5b0f48f`.

## Global Constraints

- Everything in P0's "Global constraints", "Where things go" and "Names fixed here".
- `GolfCore` and `GolfAPI` tests: `swift test --package-path GolfKit --filter <Suite>` on Windows. Views: the pull request's "Swift tests" and "App build and snapshots" jobs.
- `LiveServerTests` run only against a local debug server at `5b0f48f`, never the public one.
- Errors are toasted with the server's `detail`. No text of the server's is copied into the app.
- Commit messages end with `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`.

## Review Focus

1. **The app is put away while a match or invitation waits.** Nothing is accepted in the background; the first answer after coming back accepts it, or says it expired. (Task 5)
2. **An answered invitation is still in the next presence update.** Its pill does not drop in again. (Task 4)
3. **The opponent on screen leaves a table of three or more.** The table turns to somebody who is still there, and a slide in progress ends. (Task 15)
4. **A name of emoji or combined characters** is broken between whole characters on the cycle button. The web cuts by code point and can split a family emoji. (Task 15)
5. **The phone sleeps on your move.** The clock counts the time asleep and never goes below zero. (Task 14)

## What earlier plans provide

| From | Used here |
|---|---|
| P1 | `AppModel` (`table`, `router`, `session`, `isOpening`, `leaveTable()`), `ResultWords.Main`, `TableLayout`, `tools/ios/serve_golfbot.sh` |
| P2 | `ScoreTag` (Task 8), wide layout (9), `TableView`'s `above:` and `clock:` places, action bar and callout (11), `PointerStateMachine` with `.swipe(from:)` and `canTurnToOpponents` (15), touch recognizer (16), `TableDiff.Hint.isSliding` (5) |
| P3 | `Router.show(_:)`, `.showHome(_:)`, `.back(isSeated:)`, `.link(_:server:)`; `Route.openTables`, `.tableReview(String)`; `AppModel.giveUpSeat()`, `.leaveQuestion`, `.setup`, `.submitSetup()`; `StartGame`, `HomeStore`, `HomeBadges`, `AgoWords.since`, `PreferencesStore`, `CatalogStore`; panels, boxes, badges, fields, dialog card, avatar wheel, rules sheet, results |

Where a task names one of P3's shared views by what it is, use P3's; do not make a second. P3's stand-ins that end here: `Play with Friends` offering only Solo, no Friends box on Play, invite links.

## File map

| File | Holds |
|---|---|
| `GolfCore/Models/People.swift` | Friends, inviter, and the answers to social requests |
| `GolfCore/Logic/MatchWords.swift`, `QueuePillWords.swift`, `ChallengeWords.swift` | Wording |
| `GolfCore/Logic/EmoteCatalog.swift`, `EmoteStage.swift`, `EmoteBarEdit.swift` | Emotes |
| `GolfCore/Logic/ClockFace.swift`, `ShownOpponent.swift`, `SlideRules.swift`, `ArcName.swift` | Clock and tables of many |
| `GolfAPI/Stores/LobbyStore.swift`, `FriendsStore.swift`, `InviteStore.swift` | Open Tables, friends, invite links |
| `GolfAPI/App/AppModel+People.swift` | Moving between tables |
| `GolfTable/Emotes/`, `GolfTable/Many/` | Tray, bubbles, drawer; slide, cycle button, friends panel |
| `GolfFeatures/Friends/`, `Lobby/`, `Queue/` | Screens and pills |

---

### Task 1: Signed-in players without Google, and captured answers

GolfBot has no debug sign-in. It reads the account from the `golf_account` cookie at every `GET /api/session` (server.py:3205), and `Accounts.login` (accounts.py:61) writes that token to the same SQLite file the server opens. So a script makes accounts before the server starts. This was tried on Python 3.14 with a throwaway file: a second `Accounts` on that file knew both players.

**Files:**
- Create: `tools/ios/seed_accounts.py`, `GolfKit/Sources/GolfCore/Models/People.swift`, `GolfKit/Tests/GolfCoreTests/PeopleTests.swift`
- Modify: `tools/ios/capture_snapshots.py`, `Fixtures/answers.json` (its output), `GolfKit/Tests/GolfAPITests/LiveServerTests.swift`, `tools/ios/serve_golfbot.sh`, `GolfKit/Sources/GolfAPI/App/AppConfiguration.swift`, `AppModel.swift`

**Interfaces:**
- Produces:

```swift
public enum FriendStatus: WireEnum { case inGame, puzzle, online, offline; case unknown(String) }
public struct Friend: Decodable, Equatable, Sendable, Identifiable {
    public let id: String, uniqueName: String, displayName: String
    public let avatar: String?, status: FriendStatus, tableID: String?, points: Int?
    public let isPlayingSolo: Bool, lastSeen: Double?, rating: Int?     // a request has no status: .offline
}
public struct FriendsList: Decodable, Equatable, Sendable {
    public let isSignedIn: Bool, friends: [Friend], incoming: [Friend], outgoing: [Friend]
}
public struct Inviter: Decodable, Equatable, Sendable { public let uniqueName: String, displayName: String, avatar: String? }
```

- `seed_accounts.py <GolfBot> <database> <out.json> name…` writes `{"ada": "<token>"}`; each display name is the unique name capitalized.
- `LiveServerTests.Device(name:account:)` reads the token from the file named by `GOLFBOT_ACCOUNTS` and stores it as cookie `golf_account`, path = the base path, before `session.open()`.
- `AppConfiguration.testAccount: String?` from `-golf-account <token>`, compiled only in `DEBUG`; `AppModel.start()` stores the same cookie.

- [ ] **Step 1: Capture.** In `capture_snapshots.py`'s `answers`, sign two players in through the test client with `server.verify_google_token` patched, as `tests/test_friends.py:306` does. Add `friends` (one friend in a game, one online, one offline, one request each way), `friendAsked`, `inviter`, `challengeSent`, `challenged` and `challengeWaiting` (presence of each side). The existing secret scan must still pass.
- [ ] **Step 2: Write the failing tests** `PeopleTests`:

```swift
@Test func aFriendsListIsRead() throws {
    let list: FriendsList = try capturedAnswer("friends")
    #expect(list.isSignedIn && list.incoming.count == 1 && list.outgoing.count == 1)
    #expect(list.friends.map(\.status) == [.inGame, .online, .offline])   // the server's order
    #expect(list.friends[0].tableID != nil && list.friends[0].points != nil)
}
@Test func signedOutIsAnEmptyList() throws
// {"signed_in":false,"friends":[],"incoming":[],"outgoing":[]} → isSignedIn false
@Test func aStatusFromALaterServerDoesNotHideTheFriend() throws    // "napping" → .unknown("napping")
```

- [ ] **Step 3: Run** `swift test --package-path GolfKit --filter PeopleTests`. Expected: does not compile.
- [ ] **Step 4: Implement**, and make `serve_golfbot.sh` seed `ada`, `grace` and `lin` before it starts the server and print the path of the tokens.
- [ ] **Step 5: Run** the suite: PASS. Then with a seeded local server, a new live test `aSeededPlayerIsSignedIn`: `device.session.session?.account?.uniqueName == "ada"`. Expected: PASS.
- [ ] **Step 6: Commit** `test: sign test players in without Google`

---

### Task 2: Open Tables, and joining one

**Files:**
- Create: `GolfCore/Logic/MatchWords.swift`, `GolfAPI/Stores/LobbyStore.swift`, `GolfAPI/App/AppModel+People.swift`, `GolfFeatures/Lobby/OpenTablesView.swift`, `TableReviewView.swift`
- Modify: P3's `RootView` (`.openTables` and `.tableReview(String)` get their views), `SetupDraft` (`offered: [.solo, .two, .many]`), `AppModel.submitSetup()`
- Test: `GolfCoreTests/MatchWordsTests.swift`, `GolfAPITests/LobbyStoreTests.swift`

**Interfaces:**
- Consumes: `Endpoint.tables`, `.table(_:)`, `.join(_:as:)`, `.host(_:as:)`; P3's `AppModel.giveUpSeat()`, which asks first where leaving costs something and answers false when the player stays.
- Produces:

```swift
public enum MatchWords {
    public static func length(bestOf: Int?, seriesMode: SeriesMode) -> String   // app.js:324
    public static func starter(_ first: StartPolicy) -> String                  // D2 §2
    public static func row(_ table: TableInfo) -> String                        // app.js:3461
}
extension TableInfo { public var isOpen: Bool }                                 // waiting and players < capacity
@MainActor @Observable public final class LobbyStore {
    public private(set) var tables: [TableInfo]?     // nil until the first answer
    public private(set) var reviewed: TableInfo?
    public func refresh() async -> Bool
    public func review(_ id: String) async -> Bool
}
extension AppModel {
    public func host(_ settings: TableSettings) async    // giveUpSeat, POST api/lobbies, sit down in the waiting room
    public func join(_ id: String) async             // giveUpSeat, join, sit down
    public func enter(_ table: TableSnapshot) async  // sit down at a table already given
}
```

- [ ] **Step 1: Write the failing tests:**

```swift
@Test(arguments: [
    (nil, .wins, "Play until you leave"), (1, .points, "Single game"),
    (5, .points, "5 games · total pts"), (3, .wins, "Best of 3"),
] as [(Int?, SeriesMode, String)])
func aMatchLengthIsSaid(bestOf: Int?, mode: SeriesMode, words: String) { … }
// row: "Grace · 1/2 players · Best of 3"; playing: "… · Best of 3 · playing"; roundOver ends " · round over"

@Test func aTableThatIsGoneIsExplainedAndTheListAskedForAgain() async throws
// 404 {"detail":"That lobby is no longer available."} on review → told == [that]; "GET api/lobbies" asked again; reviewed nil
@Test func joiningLeavesTheOldTableFirst() async throws
// at a Golfbot table: log ends "POST api/lobbies/OLD/leave", "POST api/lobbies/NEW/join"; route .table
@Test func stayingJoinsNothing() async throws        // the question answered with Keep playing → no join
@Test func hostingForTwoAndForManySendsTheChoices() async throws
// setup .two, best of 5 → body game_type, best_of 5, series_mode; route .table; a 503 is told and the page stays
@Test func twoTapsJoinOnce() async throws            // hold the join, call twice → one request
```

- [ ] **Step 2: Run** `--filter "MatchWordsTests|LobbyStoreTests"`. Expected: does not compile.
- [ ] **Step 3: Implement** the rules and stores. A table the player already sits at is resumed (app.js:3474).
- [ ] **Step 4: Run** the same command. Expected: PASS.
- [ ] **Step 5: Build the views** from D2 §3.1–3.2. Unlike the web, a failed first load shows its message and `Refresh` on the page (P0: every wait has a way out). `Host a Table` opens P3's match setup; its `submitSetup()` calls `host(_:)` for two or more players. `Pass & Play` is P6's. `Host a Tournament` is added by P7. The avatar wheel and name field show only while `golf-name` or `golf-avatar` is unset (app.js:407). Pictures: empty, five rows, full table.
- [ ] **Step 6: Commit** `feat: find an open table and join it`

**Amendments** ([gap ledger](../specs/2026-12-25-web-parity-gaps-design.md)):

- **SV-14** (D2 §3.3): a join that began from a `lobby/{id}` link sends `via: "link"`. Test: `aJoinFromALinkSaysSo`.

---

### Task 3: The waiting room and its link

**Files:**
- Create: `GolfFeatures/Lobby/WaitingRoomView.swift`, `GolfCore/Logic/WaitingRoom.swift`, `GolfAPI/WebLinks.swift`
- Test: `GolfCoreTests/WaitingRoomTests.swift`, `GolfAPITests/WebLinksTests.swift`

**Interfaces:**
- Produces:

```swift
public struct WaitingRoom: Equatable, Sendable {
    public struct Seat: Equatable, Sendable { public let name: String, detail: String, isMe: Bool, isOpen: Bool }
    public enum Start: Equatable, Sendable { case automatic, host(isReady: Bool), waiting }
    public let seats: [Seat], start: Start, canInvite: Bool, hint: String
    public init?(table: TableSnapshot)      // nil once a game is dealt
}
public struct WebLinks: Sendable {          // {base}lobby/{id}, {base}invite/{name}, {base}player/{id}
    public init(environment: APIEnvironment)
    public func table(_ id: String) -> URL
    public func invite(_ uniqueName: String) -> URL
    public func player(_ id: String) -> URL
}
```

- [ ] **Step 1: Write the failing tests**, from a captured `many` table changed to `waiting` with no game:

```swift
#expect(host2.start == .host(isReady: false) && host3.start == .host(isReady: true))   // three to start, server.py:1980
#expect(guest3.start == .waiting && guest3.canInvite == false)
#expect(host3.hint == "The host starts once at least three players have joined.")
#expect(pair.start == .automatic && pair.seats[1].detail == "Player 2 · seat open")
#expect(pair.hint == "The game starts automatically when a friend joins.")
#expect(links.table("T1").absoluteString == "https://golf.test/golf/lobby/T1")
#expect(links.invite("ada_1").absoluteString == "https://golf.test/golf/invite/ada_1")
```

- [ ] **Step 2: Run** `--filter "WaitingRoomTests|WebLinksTests"`. Expected: does not compile.
- [ ] **Step 3: Implement**, then draw D2 §3.4. `Copy` puts the link on the clipboard and toasts `Invite link copied.` Beside it a share button opens the system share sheet with the link. `Start Game` sends `Move.start`. The rules chip opens P3's rules sheet, which stays open through table updates.
- [ ] **Step 4: Run** the tests: PASS. Pictures: host of two, host of five, guest.
- [ ] **Step 5: Commit** `feat: wait for players, and share the table's link`

---

### Task 4: Invitations in `PresenceStore`

**Files:**
- Modify: `GolfAPI/Endpoint.swift`, `GolfAPI/Stores/PresenceStore.swift`, `GolfAPI/App/AppModel+People.swift`
- Test: `GolfAPITests/InvitationTests.swift`

**Interfaces:**
- Produces:

```swift
extension Endpoint where Response == Acknowledgement {
    public static func invite(_ playerID: String, to table: String) -> Self      // POST api/lobbies/{id}/invite
    public static func invite(friend uniqueName: String, to table: String) -> Self // POST api/lobbies/{id}/invite-friend
    public static func declineInvitation(_ id: String, as player: Identity) -> Self
}
extension Endpoint where Response == TableSnapshot {
    public static func acceptInvitation(_ id: String, as player: Identity) -> Self // POST api/invitations/{id}/respond
}
public enum PlayerPlace: Equatable, Sendable { case menus, alone, withOthers }   // alone: Golfbot, a puzzle, watching
public enum SocialCard: Equatable, Sendable { case invitation(Invitation), challenge(Challenge), sent(Challenge) }
// PresenceStore gains:
public var place: PlayerPlace                        // AppModel keeps it up to date
public var card: SocialCard? { get }                 // the one pill that may show, app.js:1379
public private(set) var toldFriends: Set<String>     // this visit's
public func invite(_ player: NearbyPlayer, to table: String) async -> Bool
public func tell(friend uniqueName: String, of table: String) async -> Bool
public func dismiss(_ id: String)
extension AppModel { public func answer(_ invitation: Invitation, accept: Bool) async }
```

- [ ] **Step 1: Write the failing tests**, on the captured `invited` answer:

```swift
@Test func anInvitationShowsAwayFromOthersOnly() async throws
// place .menus and .alone → .invitation; .withOthers → nil
@Test func anAnsweredInvitationDoesNotComeBack() async throws {
    await model.answer(invitation, accept: false)
    await store.poll()                                  // the server still lists it
    #expect(store.card == nil)
}
@Test func aRefusedAcceptanceLeavesTheSeatAlone() async throws
// 404 → told ["That invitation is no longer available."], presence asked again, route unchanged
@Test func stayingKeepsTheInvitation() async throws      // giveUpSeat false → nothing sent, card unchanged
@Test func aFriendIsToldOnce() async throws              // told ["Notification sent."]; toldFriends == ["lin"]
@Test func tournamentInvitationsWaitForP7() async throws // an invitation with no table → card nil
```

- [ ] **Step 2: Run** `--filter InvitationTests`. Expected: does not compile.
- [ ] **Step 3: Implement.** Order in `card`: invitation, challenge, sent. An answered id is dismissed whether or not the request worked.
- [ ] **Step 4: Run** `--filter "InvitationTests|PresenceStoreTests"`. Expected: PASS.
- [ ] **Step 5: Commit** `feat: invite players, and answer an invitation`

---

### Task 5: The queue: what is shown, accepted and told

**Files:**
- Create: `GolfCore/Logic/QueuePillWords.swift`
- Modify: `GolfCore/Models/Queue.swift` (`QueueOffer.terms`, from the wire's `lobby`), `GolfAPI/Stores/PresenceStore.swift`
- Test: `GolfCoreTests/QueuePillWordsTests.swift`, `GolfAPITests/QueueMannersTests.swift`

**Interfaces:**
- Consumes: `MatchWords.length`.
- Produces:

```swift
public struct MatchTerms: Decodable, Equatable, Sendable { public let bestOf: Int?, seriesMode: SeriesMode, houseRules: Bool }
/// One queue as its pill draws it. P6 adds Rule Draft, Rule Bonanza, Fog of War and Puzzle Rush to `all`.
public struct QueueLook: Equatable, Sendable {
    public enum Tint: Sendable { case yellow, orange, blue }     // c-p3, c-s4, c-s5
    public let mode: QueueMode?, name: String, symbol: String, tint: Tint   // no mode: P6's Puzzle Rush, which is not a queue
    public let matchLine: String?                                // nil: the offer's own length
    public static let all: [QueueLook]
    public static func look(for mode: QueueMode) -> QueueLook    // an unknown mode is drawn as Ranked, app.js:876
}
public struct QueuePillWords: Equatable, Sendable {
    public let title: String, detail: String, side: String, main: String?, mainIsEnabled: Bool, label: String
    public init?(_ status: QueueStatus)
}
public struct PresenceChoices: Sendable { public var autoAccepts, tellsRanked, tellsCasual: Bool }
// PresenceStore gains (AppModel makes the choices from `autoAccept`, and `alerts` with `queueAlerts` or `casualAlerts`):
//   init(…, choices: @escaping () -> PresenceChoices)
//   var shownQueue: QueueStatus { get }                         // app.js:1335
```

- [ ] **Step 1: Write the failing tests.** Words (app.js:1242–1272): `.waiting(.ranked)` → title `Ranked`, detail `In queue`, side `Leave`, label `Ranked: In queue`. A Ranked offer → `Match found!`, `vs Grace` and `5 games · total pts · House rules`, side `Decline`, main `Accept`, label `Classic match found`. Quick Play → `Casual games · nothing at stake · House rules`. Accepted → main `Waiting for Grace…`, not enabled. Store:

```swift
@Test func aMatchIsAcceptedUnseenInTheMenus() async throws {
    // captured "offered", choices.autoAccepts true, place .menus
    #expect(store.shownQueue == .waiting(offer.mode, notice: nil))
    #expect(await count("POST api/queue/offers/\(offer.id)/respond") == 1)
    await store.poll()
    #expect(await count("POST api/queue/offers/\(offer.id)/respond") == 1)   // once an offer
}
@Test func anOfferThatCouldNotBeAcceptedIsShown() async throws    // 503 → shownQueue == .offer, nothing told
@Test func anOfferAtATableIsAsked() async throws                  // place .alone → .offer, no request
@Test func anOfferIsDroppedAtATableWithOthers() async throws      // place .withOthers → .off, app.js:1571
@Test func nothingIsAcceptedInTheBackground() async throws        // setActive(false) mid-poll → no respond; setActive(true) → one
@Test func aMatchNeverSeenIsNotMissed() async throws
// auto-accepted, then waiting with a notice → told is empty; an expired notice with .off is told
@Test func someoneJoiningIsTold() async throws
// ranked 0 → 1: "Someone joined the Ranked queue. Tap Ranked to play them."; not on the first update,
// not while queued, not at .withOthers, not with tellsRanked false; quick and draft both grow → Quick Play only
```

- [ ] **Step 2: Run** `--filter "QueuePillWordsTests|QueueMannersTests"`. Expected: does not compile.
- [ ] **Step 3: Implement.** Order after an update: notices, enter a match, auto-accept, drop the offer (app.js:1551–1580). The joined sentence for a casual queue is `Someone joined {name}. Tap {name} to play them.`, in the order Quick Play, Rule Draft, then the rest; P6 supplies Puzzle Rush's own.
- [ ] **Step 4: Run** `--filter "QueuePillWordsTests|QueueMannersTests|PresenceStoreTests"`. Expected: PASS.
- [ ] **Step 5: Commit** `feat: accept a match in the menus, and say who joined`

---

### Task 6: `QueueBanner` and the invitation pill

**Files:**
- Create: `GolfFeatures/Queue/QueueBanner.swift`, `SocialPill.swift`, `GolfCore/Logic/PillPeek.swift`, `GolfTable/Chrome/QueueButton.swift` (P2 leaves it to this task)
- Modify: `RootView`, P3's `StartGame.swift` (`offered` gains `.ranked` and `.quickPlay`) and `StartGameList.swift`, `AppModel+People.swift`, P2's `TableView.swift` (places the queue button)
- Test: `GolfCoreTests/PillPeekTests.swift`, `StartGameTests.swift`, `GolfAPITests/QueueMannersTests.swift`, `GolfDesignSnapshotTests/QueuePillSnapshotTests.swift`

**Interfaces:**
- Consumes: `QueuePillWords`, `QueueLook`, `PresenceStore.shownQueue`, `.card`, `AppModel.answer(_:accept:)`.
- Produces: `QueueBanner(presence:isAtTable:)`, `SocialPill(card:onAnswer:)`, `QueueButton(look: QueueLook, action:)`, and:

```swift
public struct PillPeek: Equatable, Sendable {
    public enum Release: Equatable, Sendable { case back, away(CGVector) }
    public static let lasts = 5.0                                     // seconds, app.js:1094
    public mutating func show(at now: Double)                         // again while down: starts the 5 s over
    public func isShowing(at now: Double) -> Bool
    public static func release(dx: Double, dy: Double) -> Release     // |dx| > 60, or dy < −24
}
extension StartMode { public var queue: QueueMode? { get }             // nil for a mode with no queue
    public func countWords(_ count: Int) -> String? }                  // D1 §5.3's badge labels
extension AppModel {
    public func toggleQueue(_ mode: QueueMode) async                   // joins; leaves when waiting in it; an offer: nothing
    public func joinRankedOnOpen() async                               // once a launch, `autoQueue`, app.js:1292
}
```

- [ ] **Step 1: Write the failing tests:** showing at 4.9 s and not at 5.0; `show` at 3 s keeps it to 8; `release(dx: 61, dy: 0)` goes sideways, `(60, 0)` back, `(0, -25)` up, `(0, 40)` back. The two buttons (D1 §5.3, §5.8):

```swift
// subtitles: Ranked "Play a series, gain MMR!", in its queue "In queue… tap to leave"; Quick Play "Nothing at stake!"
// badges: 1 → "1 player in the Ranked queue", 3 → "3 players waiting for Quick Play", 0 → nil; friends 2 → "2 open tables"
@Test func tappingAgainLeavesBeforeTheServerAnswers() async throws   // leave held → shownQueue .off, count one fewer; 503 → told, presence asked again
@Test func rankedIsJoinedOnOpenOnce() async throws     // autoQueue on, home, no seat, first presence done → one join; a refusal is not told
@Test func rankedIsNotJoinedOnOpenWithASeat() async throws            // nor already waiting, nor on another page, nor with autoQueue off
```

- [ ] **Step 2: Run** `--filter "PillPeekTests|StartGameTests|QueueMannersTests"`. Expected: does not compile.
- [ ] **Step 3: Implement**, then draw D1 §5.4–5.7 and §5.10: one pill for the whole app, over the page, moving between slots by `matchedGeometryEffect`; the invitation pill above it. At a table, while waiting or offered, `QueueButton` stands beside your column (3.2 square, icon 22, in the queue's tint, `Show the Ranked queue`; C1 §1.10): waiting, it peeks the pill; offered, it brings the offer back. A pressed button is disabled until its answer comes. Each pill's words are one VoiceOver element, announced when it appears. Reduce Motion: no movement.
- [ ] **Step 4: Run** the tests: PASS. Pictures: waiting, offer and accepted for Ranked and Quick Play; the queue button at a table; invitation; all in the Original and Focus themes.
- [ ] **Step 5: Commit** `feat: show the queue and invitations over every page`

---

### Task 7: Friends

**Files:**
- Create: `GolfAPI/Stores/FriendsStore.swift`, `GolfFeatures/Friends/FriendsBox.swift`, `FriendsSheet.swift`
- Modify: `GolfAPI/Endpoint.swift` (`remove(_ path:)` with method `DELETE`), P3's Play tab (the box in its place, I §5) and tab bar (request count)
- Test: `GolfCoreTests/PeopleTests.swift`, `GolfAPITests/FriendsStoreTests.swift`

**Interfaces:**
- Consumes: `AgoWords.since`, `HomeStore` (the request count on the Play tab).
- Produces:

```swift
extension Friend { public func statusWords(now: Double) -> String; public var canBeWatched: Bool }
@MainActor @Observable public final class FriendsStore {
    public private(set) var list: FriendsList?
    public private(set) var problem: String?
    public func refresh() async
    /// Every 20 s while something that shows friends is in front.
    public func watch(_ isShowing: Bool)
    public func ask(_ typed: String) async -> Bool
    public func accept(_ uniqueName: String) async
    public func remove(_ uniqueName: String) async
}
```

- [ ] **Step 1: Write the failing tests.** Status words: `In-game`, `Playing Golfbot`, `Solving the puzzle`, `Online`, `Active 5m ago`, `Offline`; an unknown status reads `Offline`. Store:

```swift
@Test(arguments: [
    ("requested", "Friend request sent to @lin."), ("accepted", "You and @lin are now friends!"),
    ("friends", "You're already friends with @lin."),
]) func askingIsAnswered(outcome: String, words: String) async throws
// ask(" @lin ") → body {"unique_name":"lin"}; ask("@") sends nothing
@Test func removingAsksForTheListAgain() async throws    // log: "DELETE api/friends/lin", "GET api/friends"
@Test func theListIsAskedForEvery20Seconds() async throws // ManualClock; stops when watch(false)
@Test func aFailedRefreshKeepsWhatWasThere() async throws // list unchanged, problem set, nothing toasted
```

- [ ] **Step 2: Run** `--filter "PeopleTests|FriendsStoreTests"`. Expected: does not compile.
- [ ] **Step 3: Implement**, then draw H §2.4–2.6: ten rows, then `View {n} more`. Signed out, the box says `Sign in to add friends and see when they're playing.` without its button until P5 Task 15 brings one. A name opens the challenge sheet (Task 9) until P5 Task 8 points it at the profile. The binoculars wait for P6, which owns watching: until then the row shows points and no mark.
- [ ] **Step 4: Run** the tests: PASS. Pictures: signed out, none, twelve friends, sheet with requests both ways.
- [ ] **Step 5: Commit** `feat: add friends and see what they are up to`

**Amendments** ([gap ledger](../specs/2026-12-25-web-parity-gaps-design.md)):

- **SO-2** (H §2.3): an offline friend's avatar is greyed as B §11 item 27 gives. Test: picture `friends-offline`.
- **RC-16** (H §1.3): a missing avatar draws as the tree. Test: `aNilAvatarIsTheTree`.

---

### Task 8: The Invite dialog and players' invite links

**Files:**
- Create: `GolfFeatures/Lobby/InviteDialog.swift`, `GolfFeatures/Friends/InviteWelcomeSheet.swift`, `GolfAPI/Stores/InviteStore.swift`
- Modify: `GolfAPI/App/Router.swift`, `GolfCore/Models/Session.swift` (`csrfToken: String?`, `playerID: String?`; the captures leave both out), `GolfAPI/Endpoint.swift`, `RootView` (`onOpenURL`)
- Test: `GolfAPITests/InviteStoreTests.swift`, `RouterTests.swift`

**Interfaces:**
- Consumes: `NearbyPlayer`, `FriendsStore.list`, `PresenceStore.invite`, `.tell`, `WebLinks`.
- Produces:

```swift
// Router.Link gains `case invite(String)`; P8 adds the universal links that lead there
extension FriendsList { public func away(besides players: [NearbyPlayer]) -> [Friend] }   // app.js:1391
@MainActor @Observable public final class InviteStore {
    public private(set) var welcome: Inviter?
    public var rememberedInviter: String? { get }        // device key golf-invited-by
    public func arrive(from uniqueName: String) async
    public func acceptRemembered() async                 // an account from before has signed in
    public func forget()
    public var shareText: String { get }                 // "Let's play some golf !"
}
```

- [ ] **Step 1: Write the failing tests:** `away` leaves out friends among `players` and those `in_game`. `Router.link(_:server:)` reads `https://golf.test/golf/invite/ada` as `.invite("ada")`, and refuses another host and `…/golf/invite/`. `arrive`:

```swift
@Test func aSignedInPlayerIsFriendsAtOnce() async throws
// POST api/invite/accept {"unique_name":"grace","csrf_token":"…"} → told ["You and @grace are now friends!"], welcome nil
@Test func aGuestIsWelcomedAndTheInviterKept() async throws   // welcome set; storage golf-invited-by == "grace"
@Test func yourOwnLinkDoesNothing() async throws
@Test func aLinkThatIsNobodysSaysSo() async throws            // told ["That invite link isn't anyone's."]
```

- [ ] **Step 2: Run** `--filter "InviteStoreTests|RouterTests"`. Expected: does not compile.
- [ ] **Step 3: Implement**, then draw D1 §5.11 (it closes itself once the table stops waiting) and H §3.3. `Invite a friend` shares with `ShareLink`; without a unique name it toasts `Choose your unique name first.` The welcome's sign-in button is P5's; until then only `Look around first`.
- [ ] **Step 4: Run** the tests: PASS. Pictures: dialog empty, with four players and two friends away; welcome.
- [ ] **Step 5: Commit** `feat: invite who is on, who is away, and who is new`

**Amendments** ([gap ledger](../specs/2026-12-25-web-parity-gaps-design.md)):

- **ST-9** (H §3): `DeviceStorage` can remove a key, and `InviteStore` removes `golf-invited-by` once the remembered inviter has been used (sent with a new unique name, or accepted after signing in) and in `forget()`. Test: `theRememberedInviterIsClearedAfterUse`.

---

### Task 9: Challenges

**Files:**
- Create: `GolfCore/Logic/ChallengeWords.swift`, `GolfFeatures/Friends/ChallengeSheet.swift`
- Modify: `GolfCore/Models/Presence.swift` (its comment lists a `draft` challenge; the server takes only `ranked`, `quick` and `race`, server.py:276), `GolfAPI/Endpoint.swift`, `PresenceStore.swift`, `SocialPill.swift`
- Test: `GolfAPITests/ChallengeTests.swift`

**Interfaces:**
- Produces:

```swift
public enum ChallengeMode: String, Sendable, CaseIterable {
    case quick, ranked, race
    public var name: String { get }; public var line: String { get }     // app.js:1455
    public static func offered(raceIsOpen: Bool) -> [ChallengeMode]
}
public struct ChallengeSent: Decodable, Equatable, Sendable {
    public let online: Bool, notified: Bool, name: String, challenges: Challenges
    public var words: String { get }                                       // app.js:1484
}
extension PresenceStore {
    public func challenge(_ uniqueName: String, to mode: ChallengeMode) async -> Bool
    public func cancelChallenge() async
}
extension AppModel { public func answer(_ challenge: Challenge, accept: Bool) async }
```

- [ ] **Step 1: Write the failing tests:** the three sentences of `words`; `offered(raceIsOpen: false) == [.quick, .ranked]`; an unknown mode in an incoming challenge is drawn as Quick Play (app.js:1498).

```swift
@Test func aChallengeSentIsWaitedForAtTheQuickPace() async throws     // polls at 1500 ms while outgoing is set
@Test func acceptingSitsBothDown() async throws
// {"queue":{"status":"matched","room_id":"T9"}} → POST api/queue/enter → openTable called once
@Test func aFailedAnswerIsNotOfferedAgain() async throws              // 404 told; card nil after the next update
@Test func aDeclineIsToldToTheOneWhoAsked() async throws              // notice told once
```

- [ ] **Step 2: Run** `--filter ChallengeTests`. Expected: does not compile.
- [ ] **Step 3: Implement**, then draw H §4.1 and §4.4. An answer carrying `race` opens nothing until P6: `race` is not offered, and one from the web shows its pill with `Decline` only.
- [ ] **Step 4: Run** the tests: PASS. Pictures: the sheet, a challenge to you, one of yours.
- [ ] **Step 5: Commit** `feat: challenge a friend`

---

### Task 10: Ranked rematches, and a Quick Play table that closed

P1's `ResultWords` already says `Waiting…` and `Accept rematch`; P3's `LeaveQuestion` already warns of the MMR a leaver loses.

**Files:**
- Modify: `GolfCore/Logic/ResultWords.swift`, `GolfAPI/App/AppModel+People.swift`, P3's results view
- Test: `GolfCoreTests/ResultWordsTests.swift`, `GolfAPITests/RequeueTests.swift`

**Interfaces:**
- Produces: `ResultWords.requeue: QueueMode?` (a closed quick table, not watched, not a tournament's), `AppModel.playAgain(in mode: QueueMode) async`.

- [ ] **Step 1: Write the failing tests:** a closed table with `quick` → title `Lobby closed`, `requeue == .quickPlay`; with `rule_draft` → `.ruleDraft`; with `ltm: "fog"` → `.fogOfWar` (board.js:3603); not quick → `Table closed`, nil; a Ranked series finished then closed → nil and a disabled `Rematch`.

```swift
@Test func playingAgainLeavesAndQueues() async throws {
    await model.playAgain(in: .quickPlay)
    #expect(await transport.log.suffix(2) == ["POST api/lobbies/T1/leave", "POST api/queue/join"])
    #expect(model.router.route == .home)
}
@Test func oneVoteForARematchWaits() async throws        // rematch_votes [me] → .waiting; [them] → .play(… .rematch)
```

- [ ] **Step 2: Run** `--filter "ResultWordsTests|RequeueTests"`. Expected: the new tests fail.
- [ ] **Step 3: Implement**, and draw the closed card (`Exit`, `Play again` with the queue's symbol). The score tag's MMR is P2's.
- [ ] **Step 4: Run** the same command. Expected: PASS. Pictures: closed Quick Play; `Accept rematch`.
- [ ] **Step 5: Commit** `feat: go straight back to the queue when a table closes`

---

### Task 11: Emotes: the catalog, the bar and how long one lives

**Files:**
- Create: `GolfCore/Logic/EmoteCatalog.swift`, `EmoteStage.swift`
- Test: `GolfCoreTests/EmoteCatalogTests.swift`, `EmoteStageTests.swift`

**Interfaces:**
- Produces:

```swift
public struct Emote: Hashable, Sendable, Identifiable {
    public enum Kind: Sendable { case face, saying }
    public let id: String, name: String, kind: Kind, isOffered: Bool, needsFlag: Bool
}
public enum EmoteCatalog {
    public static let all: [Emote]                       // app.js:73, in the web's order
    public static func emote(_ id: String) -> Emote?     // freemmr only when `isDebug`
    /// A bar's saved string read: known, once each, unlocked. app.js:131
    public static func bar(_ kind: Emote.Kind, saved: String, unlocked: Set<String>) -> [Emote]
}
public struct EmoteStage: Equatable, Sendable {
    public struct Bubble: Equatable, Sendable { public let emote: Emote, sequence: Double, endsAt: Double, seat: Int?, name: String? }
    public private(set) var bubbles: [EmoteEvent.Sender: Bubble]
    public mutating func take(_ table: TableSnapshot, at now: Double, isMuted: Bool)
    public mutating func say(_ emote: Emote, from seat: Int, at now: Double)   // yours, before the table answers
    public mutating func withdraw(_ emote: Emote, from seat: Int)
    public mutating func mute(keeping viewer: Int)
    public mutating func expire(at now: Double)
}
```

- [ ] **Step 1: Write the failing tests:** the default bars (`ui.js:372`) with nothing unlocked give 5 faces and 7 sayings, and 9 with `save` and `ranked`; `"wow,wow,nope,shocked"` as sayings gives `[wow]`; `woah` is known and not offered. Stage:

```swift
stage.say(luck, from: 0, at: 10)
#expect(stage.bubbles[.seat(0)]?.endsAt == 14)
stage.take(answered, at: 10.3, isMuted: false)                 // the table's word for it, remaining_ms 4000
#expect(stage.bubbles[.seat(0)]?.endsAt == 14)                 // carries on, app.js:241
stage.take(answered, at: 12, isMuted: false)
#expect(stage.bubbles[.seat(0)]?.endsAt == 14)                 // the same sequence never restarts
// muted: another's emote is dropped, your own is not; a new round clears; expire(at: 14) empties
// a waiting room shows exactly what the table lists: a seat that moved up takes its emote along
```

- [ ] **Step 2: Run** `--filter "EmoteCatalogTests|EmoteStageTests"`. Expected: does not compile.
- [ ] **Step 3: Implement.** Times are seconds on a clock that only goes forward.
- [ ] **Step 4: Run** the same command. Expected: PASS.
- [ ] **Step 5: Commit** `feat: know every emote, and how long it stays`

---

### Task 12: Emotes on the table and in the waiting room

**Files:**
- Create: `GolfTable/Emotes/EmoteButton.swift` (P2 leaves it to this task), `EmoteTray.swift`, `EmoteBubble.swift`, `EmoteLayer.swift`
- Modify: `GolfAPI/Stores/TableStore.swift`, P2's `TableView.swift` (places the button and the layer), P3's results, `WaitingRoomView.swift`
- Test: `GolfAPITests/TableStoreTests.swift`, `GolfDesignSnapshotTests/EmoteSnapshotTests.swift`

**Interfaces:**
- Consumes: `EmoteStage`, `EmoteCatalog.bar`, `Golf/Assets.xcassets/Emotes` (the pictures are there).
- Produces: `TableStore.emotes: EmoteStage`, `TableStore.isMuted: Bool` (key `golf-mute-emotes`, `"true"`), `EmoteTray(bar:isMuted:onSend:onMute:)`. `TableStore.init` gains `storage: any DeviceStorage`; `TableStore.emote(_ name: String) async -> Bool` keeps its name.

- [ ] **Step 1: Write the failing tests:** `emote("luck")` shows a bubble while the request is held; refused with 403 `Earn the flag “Good Sport” to use this emote.` it is gone and told; watching or in a waiting room, nothing shows until the answer; muting removes others' bubbles and is kept in storage.
- [ ] **Step 2: Run** `--filter TableStoreTests`. Expected: the new tests fail.
- [ ] **Step 3: Implement**, then draw C1 §9.2–9.5 and §10.5 (the results' drawer), D2 §3.7. `EmoteButton` (`text.bubble.fill` 44, `Quick emotes`) stands under the gear in your column (C1 §1.10) and opens and closes the tray; everyone at a table has it, spectators too (board.js:682). The tray keeps its scroll when reopened within 3 s (board.js:2380). Sending closes it. A bubble is a pure function of `now`, so redrawing never restarts it. Each new bubble is announced to VoiceOver as `{who}: {name}`.
- [ ] **Step 4: Run** the tests: PASS. Pictures: tray, both bubbles, an off-screen player's tooltip, spectators' bubbles at 402 and 1180 wide, results with the drawer open, waiting room.
- [ ] **Step 5: Commit** `feat: send and see emotes`

---

### Task 13: The emote bar editor

**Files:**
- Create: `GolfCore/Logic/EmoteBarEdit.swift`, `GolfFeatures/Friends/EmoteBarEditor.swift`
- Test: `GolfCoreTests/EmoteBarEditTests.swift`

**Interfaces:**
- Produces: `EmoteBarEditor(preferences: PreferencesStore, unlocked: Set<String>)`, placed at the foot of P3's settings until P5 Task 16 moves it to the You tab and supplies `unlocked`; and:

```swift
public struct EmoteBarEdit: Equatable, Sendable {
    public private(set) var faces: [String], sayings: [String], picked: String?
    public mutating func tap(_ id: String)
    public mutating func takeOff(_ id: String)
    public mutating func move(_ id: String, to index: Int?)        // nil: off the bar
    public func leftOff(_ kind: Emote.Kind, unlocked: Set<String>) -> [Emote]   // locked last
    /// Where an emote let go at `point` lands, reading rows in order. D1 §9.4
    public static func index(at point: CGPoint, among frames: [CGRect]) -> Int
}
```

- [ ] **Step 1: Write the failing tests:** tap an emote that is off → added last; tap two on the bar → they swap and nothing is picked; tap the picked one → not picked; a face never moves among sayings; `move("wow", to: 0)`; `index` for a point left of the second frame's middle is 1, past the last is `count`.
- [ ] **Step 2: Run** `--filter EmoteBarEditTests`. Expected: does not compile.
- [ ] **Step 3: Implement**, then draw D1 §9.4. Hold 220 ms to lift. VoiceOver gets `Move earlier`, `Move later` and `Take off your bar` as actions in place of the drag.
- [ ] **Step 4: Run** the tests: PASS. Pictures: the default bar, an emptied bar, locked emotes.
- [ ] **Step 5: Commit** `feat: choose and order your emotes`

---

### Task 14: The move clock

The wire's `MoveClock` stays as it is; the countdown is a type beside it.

**Files:**
- Create: `GolfCore/Logic/ClockFace.swift`, `GolfTable/ClockView.swift`
- Modify: `TableStore.swift` (`clockArrivedAt`), P2's `ScoreTagView.swift` (the warning takes the turn label's place); the standing clock goes into `TableView`'s `clock:`
- Test: `GolfCoreTests/ClockFaceTests.swift`, `GolfAPITests/TableStoreTests.swift`

**Interfaces:**
- Produces:

```swift
public struct ClockFace: Equatable, Sendable {
    public static let low = 15                                     // board.js:1808
    public init?(table: TableSnapshot, arrivedAt: Double, now: Double)
    public func warning(for seat: Int) -> String?                  // "15s left!", in place of the turn label
    public struct Standing: Equatable, Sendable { public let seconds: Int, isResting: Bool, label: String }
    public let standing: Standing?                                 // wide layout, players only
}
```

- [ ] **Step 1: Write the failing tests**, clock `{seats: [0], left: 16.2, paused: false}`, `move_seconds` 90, viewer 0:

```swift
#expect(face(after: 0).warning(for: 0) == nil)                     // 17
#expect(face(after: 1.2).warning(for: 0) == "15s left!")
#expect(face(after: 1.2).warning(for: 1) == nil)
#expect(face(after: 500).warning(for: 0) == "0s left!")            // asleep on your move
#expect(paused(after: 500).standing?.seconds == 17)
#expect(face(after: 1.2).standing?.label == "15 seconds left for your move")
#expect(theirs(after: 1.2).standing?.label == "90 seconds for each move")   // resting, shows 90
```

`TableStoreTests`: `forced` with the snapshot's own version and your seat tells `Out of time: your move was made for you` once, not again for the same version, and not to the other player.
- [ ] **Step 2: Run** `--filter "ClockFaceTests|TableStoreTests"`. Expected: does not compile.
- [ ] **Step 3: Implement** with `ContinuousClock`, which counts while the phone sleeps. The view redraws every 250 ms, only while there is a clock. The warning flashes in 0.5 s steps; Reduce Motion holds it still. VoiceOver is told at 15 and at 5 seconds, not each second.
- [ ] **Step 4: Run** the same command. Expected: PASS. Pictures: 12 s left on a phone; the standing clock on an iPad, running and resting.
- [ ] **Step 5: Commit** `feat: show the move clock`

---

### Task 15: Tables of many: the rules

**Files:**
- Create: `GolfCore/Logic/ShownOpponent.swift`, `SlideRules.swift`, `ArcName.swift`
- Test: `GolfCoreTests/ShownOpponentTests.swift`, `SlideRulesTests.swift`, `ArcNameTests.swift`

**Interfaces:**
- Produces:

```swift
public struct ShownOpponent: Equatable, Sendable {               // board.js:141
    public private(set) var seat: Int
    public init?(table: TableSnapshot)
    public mutating func follow(_ table: TableSnapshot)          // back to the turn when id:round:turns:current changes
    public mutating func show(_ seat: Int)
    public func neighbor(_ direction: Int, in table: TableSnapshot) -> Int
    public static func canCycle(_ table: TableSnapshot) -> Bool
}
public struct SlideRules: Equatable, Sendable {                  // board.js:235, 4584
    public enum Step: Equatable, Sendable { case undecided, vertical, sliding(direction: Int, x: Double) }
    public init(width: Double)
    public mutating func moved(dx: Double, dy: Double, at now: Double) -> Step
    public mutating func lifted(at now: Double) -> Bool          // whether it goes over
    public struct Look: Equatable, Sendable { public let x: Double, opacity: Double, blur: Double }
    public static func look(x: Double, width: Double) -> (outgoing: Look, incoming: Look)
    public static func settleSeconds(from x: Double, to end: Double, width: Double) -> Double
}
public enum ArcName {                                            // board.js:304
    public static let radii = (inner: 40.0, outer: 54.0)
    /// `measure` is the width of a string in the arc's units.
    public static func lines(_ name: String, measure: (String) -> Double) -> (String, String)
}
```

- [ ] **Step 1: Write the failing tests**, on the captured `many` table (`CapturedTable.all(.many)`):
  - your turn shows the seat after you; their turn shows them; `show(3)` lasts until `turns` changes; `neighbor` wraps both ways and never gives you.
  - **the shown player leaves:** `turn_order` without them, same turn → a seat still in `turn_order`.
  - slide, width 400: 6 points → `.undecided`; (5, 8) → `.vertical` for the rest of the press; `dx` −130 held still 200 ms → goes over (past 30 %); −100 held still → does not; five even moves to −40 in 80 ms → does; −190, then back to −130 in five even moves over 80 ms → does not.
  - `look(x: -200, width: 400)`: both opacity 0.75, blur 2; `settleSeconds(from: 0, to: -400, width: 400) == 0.42`.
  - arc, with each character 10 wide (inner fits 94.25, outer 127.23): `Grace` → one line; `Grace Hopper` → `Grace`, `Hopper`; `Bartholomew` → `Bartholo-`, `mew`; `Bartholomew the Magnificent` ends with `…`; ten family emoji are never split inside one.
- [ ] **Step 2: Run** `--filter "ShownOpponentTests|SlideRulesTests|ArcNameTests"`. Expected: does not compile.
- [ ] **Step 3: Implement.** The velocity is `v·0.6 + (Δx/Δt)·0.4`; a last move older than 120 ms has none; over when `flick > 0.35 || (far && flick > −0.2)` (board.js:4655). Break lines by `Character`.
- [ ] **Step 4: Run** the same command. Expected: PASS.
- [ ] **Step 5: Commit** `feat: decide which opponent shows and when a swipe goes over`

---

### Task 16: Tables of many: on screen

**Files:**
- Create: `GolfTable/Many/OpponentPager.swift`, `CycleButton.swift`
- Modify: P2's touch recognizer (a sideways pull on an opponent's card with no moves becomes a swipe, C2 §8.3), callout (tap goes to that player), `TableView.swift`
- Test: `GolfDesignTests/OpponentPagerTests.swift`, `GolfDesignSnapshotTests/ManySnapshotTests.swift`

**Interfaces:**
- Consumes: Task 15, `ArcTextLayout`, `Palette.seat(_:in:)`.
- Produces: `OpponentPager(table:shown:content:)`, `CycleButton(name:seat:action:)`.

- [ ] **Step 1: Write the failing tests:** with Reduce Motion a 25-point swipe changes the opponent with no slide; starting a slide while one settles ends the first at its destination; a tap within 200 ms of a swipe's end does nothing (board.js:4676).
- [ ] **Step 2: Push.** Expected: "Swift tests" fails on the missing types.
- [ ] **Step 3: Implement** C1 §11 and §5.8, C2 §8. The arrows turn once in 620 ms. Trackpads use C2 §8.5's numbers through `UIPanGestureRecognizer` with `allowedScrollTypesMask`. VoiceOver: the button is adjustable and says `Show {name}'s cards. Swipe to browse opponents.`
- [ ] **Step 4: Push.** Expected: both jobs pass. Pictures: 3 and 32 players, mid-slide at 50 %, a two-line name.
- [ ] **Step 5: Commit** `feat: browse the opponents at a table of many`

---

### Task 17: Friends beside a wide table

**Files:**
- Create: `GolfCore/Logic/FriendsPanel.swift`, `GolfTable/Many/FriendsPanelView.swift`
- Test: `GolfCoreTests/FriendsPanelTests.swift`

**Interfaces:**
- Consumes: `FriendsStore.list`, `.watch(_:)`.
- Produces: `FriendsPanel.isShown(size: CGSize, table: TableInfo, list: FriendsList?) -> Bool`, `FriendsPanel.row(_ friend: Friend) -> (dot: Dot?, label: String)` with `Dot { orange, green }`.

- [ ] **Step 1: Write the failing tests:** shown at 1194×834 and 900×900; not at 899×800, 834×1194, in the Tutorial, or with no friends. Labels `Grace, in a game`, `Lin, solving the puzzle`, `Ada, online`, `Ada, offline`; dots orange, orange, green, none.
- [ ] **Step 2: Run** `--filter FriendsPanelTests`. Expected: does not compile.
- [ ] **Step 3: Implement**, then draw C1 §16.1, as tall as the action bar. It asks every 20 s only while shown.
- [ ] **Step 4: Run** the tests: PASS. Picture: iPad landscape with six friends.
- [ ] **Step 5: Commit** `feat: keep friends in sight beside a wide table`

---

### Task 18: Two devices, one server

**Files:**
- Modify: `GolfKit/Tests/GolfAPITests/LiveServerTests.swift`, `GolfUITests/PlayTests.swift`, `docs/ios-port/ROADMAP.md`, `PARITY.md`

- [ ] **Step 1: Add live tests**, two or more `Device`s against a seeded local server:
  - `twoPlayersMeetInRankedAndPlayASeries`: both join, one auto-accepts and one taps, five games to the end, one rematch vote leaves the other `Accept rematch`. Then one leaves in play and the other's `history` has `seriesForfeit`.
  - `fourPlayersPlayOneTable`: the host cannot start with two, can with four; an emote reaches all; one leaves and the rest finish.
  - `anInvitationIsAcceptedFromAGolfbotTable`; `aFriendIsMadeChallengedAndPlayed` (seeded `ada` and `grace`); `aClosedQuickPlayTableGoesBackToTheQueue`.
- [ ] **Step 2: Run** `GOLFBOT_URL=http://127.0.0.1:8000/golf/ GOLFBOT_ACCOUNTS=<file> swift test --package-path GolfKit --filter LiveServerTests`. Expected: PASS.
- [ ] **Step 3: Add one UI test:** host a table, copy its link, invite dialog, back to home. Push. Expected: the "Plays in the simulator" job passes.
- [ ] **Step 4:** Update `ROADMAP.md` and `PARITY.md` with what was run and seen. **Commit** `test: play with other people against a real server`

## Blocked or deferred

- **Links that open the app** (`/lobby/…`, `/invite/…`, `/player/…`): needs the AASA file on the server (DESIGN §13 S5) and an Apple team. The routes and the screens are built here; P8 connects them.
- **A push to a friend who is away on iOS:** needs an Apple push key and the server's S4. Asking (`Notify`) works now and reaches web devices.
- **Feel of the swipe, haptics and frame rate at 32 players:** needs an iPhone.
- **Puzzle Rush challenges, watching a friend, Rule Draft and the two new modes' pills:** P6. **Tournament invitations and rows:** P7. **Signing in on the phone:** P5.

## Questions

1. The web lets a friend be removed with one tap and no confirmation (H §2.1). Planned: the same, as on the web.
2. The app adds a system share button beside `Copy` in the waiting room, which the web does not have. Planned: yes.
