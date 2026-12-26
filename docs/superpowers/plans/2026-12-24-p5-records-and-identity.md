# P5: Records, Profiles, Flags and Accounts Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** a player can look back on every game, see the boards, records and other players, earn flags and wear what they unlock, and keep all of it under an account.

**Architecture:** what a card, row or table says is worked out in `GolfCore` from the server's answer, so words, order and sums are tested on Windows. One store in `GolfAPI` per answer from the server (`HistoryStore`, `BoardsStore`, `ProfileStore`, `FlagsStore`, `DeckStore`, `RecapStore`, `AccountStore`). Signing in goes through a protocol, so everything after the Google or Apple sheet runs without either.

**Tech Stack:** Swift 6, SwiftUI, Swift Testing, FastAPI's test client (captures only).

**Spec:** [`H`](../../ios-port/H-social-progression.md) §5–13, 15–18; [`D2`](../../ios-port/D2-screens-lobbies-stats-tournaments.md) §5–9; [`I`](../../ios-port/I-home-tabs.md) §5.2, 7, 8; [`A`](../../ios-port/A-server-contract.md) (accounts, history, stats, flags, recap, profile). Master plan: [`P0`](2026-12-24-p0-remaining-features.md). `app.js`, `tabs.js`, `ui.js`, `server.py` and `accounts.py` below are GolfBot at `5b0f48f`.

## Global Constraints

- Everything in P0's "Global constraints", "Where things go" and "Names fixed here".
- `GolfCore` and `GolfAPI` tests: `swift test --package-path GolfKit --filter <Suite>` on Windows, seen to fail before the code and to pass after. Views: the pull request's "Swift tests" and "App build and snapshots" jobs.
- The server decides who has earned, won or holds anything. The app never works out a flag, a rating or a record.
- Copy that is not quoted here is taken word for word from the section named beside it.
- Commit messages end with `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`.

## Review Focus

1. **The table changes while Google's sheet is open** (a match starts, or Practice ends). The sign-in counts, and the seat the player now has is kept. (Task 15)
2. **A design or theme picked on another device is not unlocked here.** It is drawn as Classic or Original, and the choice is neither lost nor overwritten. (Tasks 11, 12)
3. **An answer for one player arrives after another profile was opened.** It is dropped. (Task 8)
4. **A new phone has never looked at the boards.** Nothing is marked `NEW` and no `Record lost` pill appears. (Task 6)
5. **A swap in Your Deck is made with no connection.** It stays on the phone and is sent the next time the deck is told to the server. (Task 12)

## What earlier plans provide

| From | Used here |
|---|---|
| P1, P2 | `CardNames.name(of:)`; `CardDesign` and `TableScene.init(…designs:)` (P2 Task 2), `CardView` (10), `TableView`'s `onOpenStats` (11), `HapticKind` (15), `SpringIntegrator` (3) |
| P3 | `PreferencesStore` (`sync(with:)`, `earnedThemes`), `HomeStore.register`, `Router.show(_:)`, `.showHome(_:)`, `.link(_:server:)`, `Route.profile(String)`, `.history`, `MatchSummary`, `AgoWords`, `LeaveQuestion`, `Endpoint.clock(zone:)`, `SelectorStrip`, `ModalPresenter`, `ThemeChoice`, `YouStandIn`, the avatar wheel; `query:` on `Endpoint.fetch` |
| P4 | `MatchWords.length`, `FriendsStore`, `InviteStore` (`rememberedInviter`, `acceptRemembered()`, `forget()`), `ChallengeSheet`, `EmoteBarEditor`, `Session.csrfToken`, `.playerID`, `seed_accounts.py`, `Device(name:account:)` |

P3's stand-ins that end here: the Flags and Aces tabs, the You tab, `Match history` in Settings, a guest leaving Practice, and profile links.

## File map

| File | Holds |
|---|---|
| `GolfCore/Models/MatchDetail.swift`, `Boards.swift`, `PlayerStats.swift`, `Profile.swift`, `FlagState.swift`, `SplitRecap.swift` | What the server sends |
| `GolfCore/Logic/StatWords.swift`, `CardColumns.swift` | Numbers in words; two columns of cards |
| `GolfCore/Logic/MatchSheetWords.swift`, `BoardRow.swift`, `RecordCard.swift`, `AcesSeen.swift`, `RecordNews.swift`, `StatsTable.swift` | History, boards, records, stats |
| `GolfCore/Logic/ProfileWords.swift`, `CompareTable.swift`, `SeriesTally.swift` | Profiles |
| `GolfCore/Logic/FlagCatalog.swift`, `DeckPick.swift`, `RecapWords.swift`, `Fireworks.swift`, `UniqueName.swift` | Flags, deck, recap, accounts |
| `GolfAPI/Stores/` | The seven stores above |
| `GolfFeatures/History/`, `Aces/`, `Profiles/`, `Flags/`, `Deck/`, `Recap/`, `Account/`, `You/` | Screens |

---

### Task 1: Captured answers, and a session the server has lost

**Files:** Modify `tools/ios/capture_snapshots.py`, `Fixtures/answers.json` (its output), `GolfCore/Models/Session.swift`, `GolfAPI/Endpoint.swift`, `GolfAPI/Stores/SessionStore.swift`. Test `GolfCoreTests/SessionTests.swift`, `GolfAPITests/SessionStoreTests.swift`.

**Interfaces:** Produces

```swift
// Session gains, all optional because the captures leave them out:
public let googleClientID: String?, googleNonce: String?
// Account gains: public let id: String
extension SessionStore {
    /// Sends what `request` makes of the session's token. If the server has lost the session,
    /// opens it again and sends once more with the new token. app.js:499, 541
    public func send<Response>(_ request: (_ token: String) -> Endpoint<Response>) async throws -> Response
    /// Takes in an answer that is a whole session, keeping this device's name and avatar.
    public func adopt(_ session: Session)
}
```

- [ ] **Capture.** In `answers`, with the two signed-in players of P4 Task 1, play one Ranked series and one Solo match to the end through the test client, then keep `signedIn`, `history`, `boards`, `boardsEmpty`, `stats`, `statsNone`, `profile`, `profileGolfbot`, `playerCard`, `flags`, `recap` (`?preview=1`), `recapNone`. Only the recap request runs with `GOLFBOT_DEBUG` set: a debug server hands out every flag. Account ids, tokens and times differ from run to run: replace each with a fixed one before writing, so a second run gives the same file.
- [ ] **Write the failing tests**

```swift
@Test func aLostSessionIsOpenedAgainOnce() async throws {
    // POST api/account/name → 403 "Refresh the page and try again.", then 200; GET api/session → csrf_token "new"
    #expect(await transport.log == ["POST api/account/name", "GET api/session", "POST api/account/name"])
    #expect(await transport.bodies.last?["csrf_token"] == "new")
}
@Test func aSecondRefusalIsTold() async throws        // 403 twice → throws with that detail; three requests, not more
@Test func anotherRefusalIsNotRetried() async throws  // 422 "That unique name is already taken." → one request
@Test func adoptingKeepsThisDevicesNameAndAvatar() async throws // answer has username "Player" → player unchanged, account taken
```

- [ ] **Run** `--filter SessionStoreTests`: does not compile. **Implement**, and move P4's `InviteStore` onto `send`. **Run**: pass.
- [ ] **Commit** `feat: open a lost session again, and capture a player's records`

### Task 2: Numbers and dates in words

**Files:** Create `GolfCore/Logic/StatWords.swift`, `CardColumns.swift`. Test `GolfCoreTests/StatWordsTests.swift`, `CardColumnsTests.swift`.

**Interfaces:** Produces

```swift
public struct StatWords: Sendable {
    public init(locale: Locale = .current, timeZone: TimeZone = .current)
    public func number(_ value: Double?) -> String; public func percent(_ value: Double?) -> String
    public func seconds(_ value: Double?) -> String; public func count(_ n: Int, _ one: String, _ other: String) -> String
    public func record(_ wins: Int?, _ losses: Int?, _ draws: Int?) -> String      // hyphens, app.js:4528
    public func tally(_ wins: Int, _ losses: Int, _ draws: Int) -> String          // en dashes, app.js:1734
    public func hours(_ seconds: Double?) -> (value: String, unit: String)         // timeParts, app.js:4847
    public func ordinal(_ n: Int) -> String                                        // app.js:1719
    public func date(_ at: Double, now: Double, isLong: Bool = false) -> String    // dateLabel, ui.js:8
}
public enum CardColumns { public static func sides(heights: [Double], gap: Double) -> [Int] }   // 0 left, 1 right
```

- [ ] **Write the failing tests**, `en_US`, UTC

```swift
#expect(words.number(nil) == "—" && words.number(1024) == "1,024" && words.number(3.666) == "3.67")
#expect(words.percent(0.6667) == "66.7%" && words.percent(0.5) == "50%")
#expect(words.seconds(8.4) == "8.4 s" && words.seconds(72) == "1 min 12 s")
#expect(words.record(12, 7, nil) == "12W-7L-0D" && words.tally(12, 7, 1) == "12W–7L–1D")
#expect(words.hours(nil) == ("0", "hrs") && words.hours(3600) == ("1", "hr") && words.hours(45000) == ("12.5", "hrs") && words.hours(60) == ("1", "min"))
#expect([1, 2, 3, 4, 11, 12, 13, 21, 111].map(words.ordinal) == ["1st", "2nd", "3rd", "4th", "11th", "12th", "13th", "21st", "111th"])
#expect(ago(0) == "1 second ago" && ago(59) == "59 seconds ago" && ago(60) == "1 min ago" && ago(7200) == "2 hours ago")
#expect(ago(86400) == "24 hours ago")                                       // still relative at exactly a day
// 86401 s before 24 December 2026, 12:00 → "12/23/2026", long "Dec 23, 2026"
// columns, all 100 tall, gap 22: [0,1,0,1]; heights [400,100,100,100] → [0,1,1,1]; 2 cards or 17: alternate whatever their heights
```

- [ ] **Run** both suites: do not compile. **Implement.** Columns: for 3 to 16 cards, over every arrangement with the first card on the left, take the least `max(|left − right|, half the median height)`, and within 1 point of each other the one that moves the fewest cards from alternating (tabs.js:3471). **Run**: pass.
- [ ] **Commit** `feat: say numbers, times and dates as the web does`

### Task 3: Match history and the match sheet

**Files:** Create `GolfCore/Models/MatchDetail.swift`, `GolfCore/Logic/MatchSheetWords.swift`, `GolfAPI/Stores/HistoryStore.swift`, `GolfFeatures/History/MatchCard.swift`, `MatchSheet.swift`; replace the inside of `MatchHistoryPage.swift`; modify `MatchSummary.swift`, `MatchHistoryCard.swift`. Test `GolfCoreTests/MatchSheetWordsTests.swift`, `GolfAPITests/HistoryStoreTests.swift`.

**Interfaces:** Consumes `MatchSummary`, `MatchWords.length`, `StatWords`. Produces

```swift
public struct MatchDetail: Decodable, Equatable, Sendable, Identifiable {      // the fields of D2 §6.3
    public struct Player: Equatable, Sendable { public let id: String?, name: String, avatar: String?, seat: Int; public var opens: Bool }
    public struct Game: Equatable, Sendable { public let number: Int, points: [Int], winner: Int?, endedAt: Double? }
}
extension MatchSummary { public let detail: MatchDetail }                      // read from the same object
public struct MatchSheetWords: Equatable, Sendable {
    public init(_ match: MatchDetail, now: Double, words: StatWords)
    public let title: String, pills: [String], winner: Int?, games: [MatchDetail.Game], totals: [Int], wins: [Int]
}
public enum HistoryList: String, CaseIterable, Sendable { case pvp, tournament, solo   // title, intro, empty: D2 §6.1–6.2
    public var title: String { get }; public var intro: String { get }; public var empty: String { get } }
@MainActor @Observable public final class HistoryStore {
    public struct Page: Equatable, Sendable { public let matches: [MatchDetail]; public let hasMore, isLoading: Bool; public let problem: String? }
    public init(client: any APIClient)
    public func page(_ list: HistoryList) -> Page
    public func show(_ list: HistoryList) async      // asks the first time only
    public func more(_ list: HistoryList) async
    public func retry(_ list: HistoryList) async     // starts that list over
}
```

- [ ] **Write the failing tests**

```swift
#expect(solo.pills == ["5 mins ago", "Vs Golfbot", "Play until you leave", "Abandoned", "1.7.0"])
#expect(voided.pills[2] == "Voided")                        // whatever its status, D2 §6.3
// "interrupted" → "Interrupted by server restart"; "ended" → "ended"; patch nil → "Earlier patches"
#expect(soloDetail.players[1].name == "Golfbot")            // whatever name was saved
#expect(MatchDetail.Player(id: "local:2", …).opens == false)
@Test func aListIsAskedForHoweverItIsReached() async        // show(.solo) → "GET api/history" with kind=solo&limit=12&offset=0; show again → nothing
@Test func moreComesOnceAtATime() async                     // two calls while held → one request, offset=12; next_offset nil → none
@Test func aFailureReplacesTheListAndCanBeTriedAgain() async // 503 → problem set, matches empty; retry → offset=0
```

- [ ] **Run**: do not compile. **Implement; run**: pass. The web never loads a list first reached by a swipe (D2 §6.2, "Quirk"); the app does.
- [ ] **Draw** D2 §6.1–6.3: three lists on `HomePager` with a bar at the foot, `Your table is still open — head back any time.` while seated, 12 more within 400 points of the end. `LazyVStack` with a fixed row height takes the place of the web's piecemeal drawing (D2 §6.5). Rows of the Play tab's card become buttons that open the match sheet (D2 §6.6). A player opens their profile, or at a table their card (Task 9). VoiceOver reads a game as one element: `Game 3, Ada 12, Grace 20, won by Ada`. Finished tournaments join the middle list in P7.
- [ ] **Run** *CI*: pictures of each list, a voided match, a 40-game Solo match, the sheet. **Commit** `feat: look back on every match`

**Amendments** ([gap ledger](../specs/2026-12-25-web-parity-gaps-design.md)):

- **LT-8** (ROADMAP §3, M6): a Fog of War or Rule Bonanza match is labelled with the mode's name on its card, in the match sheet and on profiles (Task 8). Take the strings from `web/app.js` at `5b0f48f`; do not write them. Test: `aFogMatchIsNamed`, over a captured history answer.
- **SV-10** (A §4.8): `GameResult` reads every key of a history entry. Besides the seven it reads now (`round`, `scores`, `winner`, `turns`, `game_rating`, `mmr`, `series_forfeit`): `rules`, `drafted`, `house_rules`, `house_version`, `patch`, `ended_at`, `first`, `first_random`, `spectators`, `started_at`, `timeline`, `local_hours`, `move_seconds`, `move_counts`, `moves`, `emote_spam`, `long_waits`, `activations`, `subrule_activations`, `divisors`, `modifier_counts`, `streak`, `emotes`, `series_winner` and `forfeit`; those A §4.8 marks optional may be absent, as most are on a forfeit entry. `RatingChange.rd` stays unread (SV-9). Test: `aHistoryEntryKeepsEveryKey`, over a captured Ranked entry and a forfeit entry.

### Task 4: The boards

**Files:** Create `GolfCore/Models/Boards.swift`, `GolfCore/Logic/BoardRow.swift`, `GolfAPI/Stores/BoardsStore.swift`, `GolfFeatures/Aces/AcesTab.swift`, `BoardView.swift`. Test `GolfCoreTests/BoardRowTests.swift`, `GolfAPITests/BoardsStoreTests.swift`.

**Interfaces:** Produces

```swift
public struct Boards: Decodable, Equatable, Sendable {
    public let pvp: [PvPEntry], solo: [SoloEntry], puzzles: [PuzzleEntry]              // D2 §7.2
    public let records: [RecordKey: RecordEntry], personal: [String: RecordEntry], alwaysInPlay: [String]
    public let split: Split?
}
public struct Split: Decodable, Equatable, Sendable { public let number: Int, startsAt: Double?, endsAt: Double
    public func line(now: Double) -> String }
public enum AcesView: String, CaseIterable, Sendable { case records, pvp, solo, puzzles
    public func title(split: Split?, now: Double) -> (title: String, line: String)     // I §7.3
    public var next: AcesView { get } }
public enum BoardMove: Equatable, Sendable { case up(Int), down(Int), new }
public struct BoardRow: Equatable, Sendable, Identifiable {
    public enum Look: Sendable { case leader, mine, other }
    public let id: String, place: Int, name: String, avatar: String?, look: Look, lines: [String], number: Int
    public let now: Int?, isNowLit: Bool, opens: Bool, move: BoardMove?, label: String
    public static func rows(_ view: AcesView, in boards: Boards, viewer: String?, moves: [String: BoardMove], words: StatWords) -> [BoardRow]
}
@MainActor @Observable public final class BoardsStore {
    public init(client: any APIClient, storage: any DeviceStorage, clock: any Clock<Duration>)
    public private(set) var boards: Boards?; public var view: AcesView
    public func refresh() async throws
    public func gameEnded()                          // asks 900 ms later, app.js:3590
}
```

- [ ] **Write the failing tests**

```swift
#expect(split2.line(now: endsAt - 864_000) == "Split 2 · ends in 10 days" && split2.line(now: endsAt - 86_400) == "Split 2 · ends tonight")
#expect(AcesView.pvp.title(split: nil, now: 0).line == "Ranked by MMR from Ranked series")
#expect(pvp[1].label == "2. Birdie, 1172 MMR, series 12–9–0, games 44–37–1, up 1 place")
#expect(pvp[1].lines == ["Series 12W–9L–0D", "Games 44W–37L–1D"] && pvpWithoutGames.lines[1] == "Games —")
#expect(solo[0].label == "1. Ann, best streak 9, currently 3, 40–12–3")
#expect(soloAfterADraw.isNowLit == false && soloAfterADraw.now == 3)          // after a draw, I §7.4
#expect(puzzles[0].lines == ["31 puzzles", "Best move 64%"])
#expect(guestRow.opens == false && meFirst.look == .leader && meSecond.look == .mine)
#expect(AcesView.puzzles.next == .records)
@Test func aLaterServersExtraRecordDoesNotHideTheBoards() throws              // unknown key in records is skipped
@Test func twoGamesInARowAskOnce() async                                      // ManualClock, 900 ms after the second
```

- [ ] **Run**: do not compile. **Implement; run**: pass. Register the tab with `HomeStore` (fresh and refresh times: I §3.1).
- [ ] **Draw** I §7.1–7.4, D2 §7.4: strip, titles, rows, empty boards. Tapping Aces on the bar again goes to `view.next`; a swipe never does. A row opens `.profile(id)`, your own the You tab.
- [ ] **Run** *CI*: pictures of each board with five rows, and empty, at 402 and 1180 wide. **Commit** `feat: the PvP, Solo and Puzzles boards`

### Task 5: Record cards

**Files:** Create `GolfCore/Logic/RecordCard.swift`, `GolfFeatures/Aces/RecordCardView.swift`, `CardGrid.swift`. Test `GolfCoreTests/RecordCardTests.swift`.

**Interfaces:** Consumes `Boards`, `StatWords`, `CardColumns`. Produces

```swift
public enum RecordKey: String, CaseIterable, Sendable { … }        // the 22 keys of D2 §7.5, in the web's order
public struct RecordEntry: Decodable, Equatable, Sendable {        // fields differ by key, H §12.2
    public let id: String?, label: String?, avatar: String?, at: Double?, ids: [String]
    public func number(_ field: String) -> Double?; public func text(_ field: String) -> String?; public func list(_ field: String) -> [String]
}
public struct RecordCard: Equatable, Sendable, Identifiable {
    public struct Holder: Equatable, Sendable { public let id: String, name: String, avatar: String? }
    public struct Own: Equatable, Sendable { public let value: String?, unit: String?, words: String }
    public let id: String, title: String, symbol: String, tint: String     // the web's class, "c-p3"
    public let value: String?, unit: String?, holder: Holder?, boldLead: String?, line: String, note: String?, own: Own?, isAllTime: Bool
    public static func board(_ boards: Boards, viewer: String?, now: Double, words: StatWords) -> [RecordCard]   // always 22
    public static func held(_ records: [RecordKey: RecordEntry], now: Double, words: StatWords) -> [RecordCard]
    public static func personal(_ values: [String: RecordEntry], of id: String, mine: [String: RecordEntry]?, records: [RecordKey: RecordEntry], now: Double, words: StatWords) -> [RecordCard]   // H §12.4
}
```

- [ ] **Write the failing tests**. One row per key in a table of `(key, entry, value, unit, line)` taken from I §7.5's examples, one per key for the empty text, one per key for the caption, so all 22 cards are pinned. And:

```swift
#expect(comeback.line == "was 40 pts behind Bob and won 12–30 · 3 hours ago" && threeBehind.line.contains("behind 3 players"))
#expect(longest.holder?.name == "Ann" && longest.boldLead == nil && longest.line == "finished 12 to 30 after 64 turns")
#expect(longestDraw.holder == nil && longestDraw.boldLead == "Ann vs Bob")
#expect(recruitToday.value == "Today" && recruitToday.unit == nil && recruitYesterday.unit == "day ago" && recruitUnknown.value == "New")
#expect(cpu.line == "is behind everyone put together: 1,100 pts to the players' 900 over 60 games of solo play (lowest wins)")
#expect(common.note == "Leaves out Poisoned Card, which comes into play every game it's on.")
#expect(mine.own == .init(value: nil, unit: nil, words: "You hold this record"))       // also when `ids` has you
#expect(tied.own?.words == "Ties the record" && commonRule.own?.words == "Yours: Beggars")   // 4, 5, 6, 14 never tie
#expect(personalGolfbot.map(\.title).first == "Wins vs people")
```

- [ ] **Run**: does not compile. **Implement; run**: pass.
- [ ] **Draw** D2 §7.5 and H §12.3: `CardGrid` measures its cards, then places them with `CardColumns.sides`. VoiceOver reads a card as one element, a button when it has a holder: `Biggest comeback: Ann's profile`.
- [ ] **Run** *CI*: pictures of all 22 held, all 22 empty, at 402 and 1180. **Commit** `feat: the record cards`

### Task 6: What has changed since you last looked

**Files:** Create `GolfCore/Logic/AcesSeen.swift`, `RecordNews.swift`, `GolfFeatures/Aces/RecordNewsPill.swift`; modify `BoardsStore.swift`, `HomeStore.swift` (Aces' badge), `RootView`. Test `GolfCoreTests/AcesSeenTests.swift`, `GolfAPITests/BoardsStoreTests.swift`.

**Interfaces:** Produces

```swift
public struct AcesSeen: Codable, Equatable, Sendable {             // `golf-aces-seen`, the web's shape (I §7.6)
    public var records: [String: String], pvp: [String], solo: [String], puzzles: [String]
    public init(_ boards: Boards)
    public func moves(_ view: AcesView, in boards: Boards) -> [String: BoardMove]
    public func newRecords(in boards: Boards) -> [RecordKey]
    public func count(_ view: AcesView, in boards: Boards) -> Int  // climbed or joined, not those who fell
}
public struct RecordNews: Equatable, Sendable, Identifiable {
    public let key: RecordKey, isMine: Bool, taker: String?
    public static let watched: [RecordKey]                         // the 14 of tabs.js:3387
    public static func since(_ before: [RecordKey: String], in boards: Boards, viewer: String) -> [RecordNews]
}
// BoardsStore gains: counts: [AcesView: Int], moves: [String: BoardMove], newRecords: Set<RecordKey>, news: [RecordNews]
//   look(at: AcesView?), recordWasOnScreen(_ key: RecordKey), dismissNews()
```

- [ ] **Write the failing tests**

```swift
// seen pvp [a, b, c], now [b, d, a, c] → moves b .up(1), d .new, a .down(2), c .down(1); count 2
@Test func aPhoneThatHasNeverLookedStartsFromTheBoardsAsTheyAre() async // empty storage: counts all 0, news empty, both keys written
@Test func aViewInFrontIsSeenButKeepsItsMarks() async    // look(at: .pvp) → count 0, moves still there; look(at: .solo) and back → gone
@Test func aRecordsMarkGoesFiveSecondsAfterItWasSeen() async // not on screen: stays; on screen at 1 s → there at 5.9, gone at 6
@Test func aRecordWonAndOneLostAreTold() async           // two news, in the web's order; isMine true, then taker "Grace"
@Test func aSignOutDoesNotReadAsALoss() async            // viewer changes from account:1 to browser:x → no news about account:1
@Test func theDailyStreakIsWatchedAndTheRuleRecordsAreNot()
```

- [ ] **Run**: do not compile. **Implement; run**: pass.
- [ ] **Draw** the pill with P4's `SocialPill` body and motion (420 ms in, 260 ms out): `Record broken!` with `The record is yours!`, or `Record lost` with `Taken by {name}`, and `Dismiss`. Haptic `win` or `lose`. It waits its turn, stays until dismissed, also over a table. VoiceOver hears it.
- [ ] **Run** *CI*: pictures of `+2`, `−1`, `NEW` and both pills. **Commit** `feat: mark what is new on Aces`

**Amendments** ([gap ledger](../specs/2026-12-25-web-parity-gaps-design.md)):

- **RC-8** (D2 §12.4): `AppModel` (`AppModel.swift`) calls `BoardsStore.refresh()` once at launch, so a record that changed hands while away is told. `FlagsStore` does not exist until Task 10, so Task 10 completes the order, after `FlagsStore.refresh()`, and the test's check of it. Test: `launchAsksForTheBoardsAfterTheFlags`.

### Task 7: The stats table

**Files:** Create `GolfCore/Models/PlayerStats.swift`, `GolfCore/Logic/StatsTable.swift`, `GolfDesign/Controls/StatsTableView.swift`; modify `GolfAPI/Endpoint.swift`. Test `GolfCoreTests/StatsTableTests.swift`.

**Interfaces:** Produces

```swift
public struct StatsAnswer: Decodable, Equatable, Sendable { public let player: PlayerStats?, comparison: PlayerStats? }
public struct PlayerStats: Decodable, Equatable, Sendable { public let profile: StatsProfile, overall: Sums, headToHead: Sums?, ratings: Ratings? }   // player_stats.py:198
extension Endpoint where Response == StatsAnswer { public static func stats(of id: String, against other: String?) -> Self }
public struct StatsTable: Equatable, Sendable {
    public enum Scope: Sendable { case overall, headToHead }
    public struct Cell: Equatable, Sendable { public let main: String, small: String? }
    public struct Row: Equatable, Sendable, Identifiable { public let label: String, cells: [Cell], isPart: Bool }
    public init(_ entries: [PlayerStats], scope: Scope, words: StatWords)
    public let columns: [String], rows: [Row], notes: [String], rules: [RuleBlock]
}
```

- [ ] **Write the failing tests** (D2 §8.3)

```swift
#expect(Endpoint.stats(of: "account:1", against: nil).query == ["player": "account:1", "opponent": "", "house_rules": "false"])
// the empty opponent is sent: leaving it out compares with Golfbot (D2 §8.1)
#expect(row("Went first").cells == [.init(main: "50%", small: "(2 of 4)")] && rowWithNoneKnown("Went first").cells[0].main == "—")
#expect(row("Average point advantage").cells[0].main == "-1.50" && row("Best / worst game").cells[0].main == "-4 / 38")
#expect(guest.rows.first?.label == "Games played")                       // no rating rows without ratings
#expect(account.rows.prefix(2).map(\.label) == ["MMR (series rating)", "Game rating"])
#expect(account.rows[0].cells[0] == .init(main: "1,042?", small: "±61 · 3W-1L-0D"))
#expect(nobody.notes.contains("No games match this selection."))
#expect(rules("J-J / Q-Q").parts.map(\.label) == ["Queen-Queen", "Jack-Jack"])
```

- [ ] **Run**: does not compile. **Implement; run**: pass. **Draw** as a `Grid`; a row is one VoiceOver element: `Went first, 50%, 2 of 4`.
- [ ] **Run** *CI*: one and two columns. **Commit** `feat: every number a player has`

### Task 8: Profiles and Compare Players

**Files:** Create `GolfCore/Models/Profile.swift`, `GolfCore/Logic/ProfileWords.swift`, `CompareTable.swift`, `GolfAPI/Stores/ProfileStore.swift`, `GolfFeatures/Profiles/ProfilePage.swift`, `ProfileParts.swift`; modify P4's friend rows (a name opens the profile). Test `GolfCoreTests/ProfileWordsTests.swift`, `GolfAPITests/ProfileStoreTests.swift`.

**Interfaces:** Consumes Tasks 5 and 7, `FriendsStore`, `ChallengeSheet`. Produces

```swift
public enum Friendship: WireEnum { case none, incoming, outgoing, friend, me, signedOut; case unknown(String) }   // `self`, `signin`
public struct Profile: Decodable, Equatable, Sendable, Identifiable { … }         // every field of H §5.1
public struct NumberRow: Equatable, Sendable, Identifiable {
    public let title: String, symbol: String, tint: String, value: String, unit: String?, now: Int?, label: String
    public static func rows(_ profile: Profile, stats: PlayerStats?, words: StatWords) -> [NumberRow]   // H §5.4
}
public struct FriendButtonWords: Equatable, Sendable { public let text: String, symbol: String, isEnabled: Bool; public init?(_ friendship: Friendship?) }
public struct CompareTable: Equatable, Sendable { public init(_ left: StatsAnswer?, words: StatWords); public let rows: [StatsTable.Row] }
public struct CompareChoice: Equatable, Sendable, Identifiable { public let id: String, label: String, avatar: String?
    public static func all(for player: String, viewer: String, friends: [Friend], board: [PvPEntry]) -> [CompareChoice] }
@MainActor @Observable public final class ProfileStore {
    public init(client: any APIClient, session: SessionStore, notify: @escaping (String) -> Void)
    public private(set) var profile: Profile?, stats: StatsAnswer?, problem: String?, friendship: Friendship?
    public func open(_ id: String) async
    public func askToBeFriends() async
    public func compare(with id: String) async
}
```

- [ ] **Write the failing tests**

```swift
#expect(rows.map(\.title) == ["Current MMR", "Last Split", "Solo Streak", "PvP Streak", "Puzzle Level", "Flags", "Time Played"])
#expect(settling.value == "1,042?" && unranked.value == "—" && unranked.unit == nil && noLastSplit.count == 6)
#expect(rows[2].label == "Best 9, now 3" && flags.value == "7" && flags.unit == "/ 36")
#expect(golfbot.map(\.title) == ["Record vs People", "Win Rate", "Best Win Streak", "Time Played"])
#expect(puzzleBot.map(\.title) == ["Puzzle Attempts", "Attempts Today", "Players Faced"])
#expect(FriendButtonWords(.incoming)?.text == "Accept friend request" && FriendButtonWords(.outgoing)?.isEnabled == false && FriendButtonWords(.signedOut) == nil)
#expect(compare("Went first")[0].main == "50%" && compare("Went first")[0].small == "(2/4)" && compare("MMR")[0].small == "±61")
#expect(choices.map(\.label) == ["You", "@lin", "Birdie"])               // nobody twice, not the player themselves
@Test func anAnswerForSomeoneElseIsDropped() async    // open a (held), open b, release a → profile is b's
@Test func askingAnswersInWords() async               // outcome requested → "Friend request sent.", button off; accepted → "You're friends now!"
@Test func aFailedCompareKeepsTheTable() async        // 422 → told, table unchanged; the first load's 422 → both columns "—", nothing told
@Test func yourOwnIdOpensTheYouTab() async
```

- [ ] **Run**: do not compile. **Implement; run**: pass. `/api/profile` is needed; `/api/stats` and the boards may fail quietly (H §5.1).
- [ ] **Draw** H §5.2–5.8 in its order. The entrance runs once per opening, none with Reduce Motion. `Router.link` to a player opens this page, in place of P3's toast.
- [ ] **Run** *CI*: a friend, a stranger, Golfbot, a guest with nothing, unreachable; at 402 and 1180. **Commit** `feat: open a player's profile and compare`

### Task 9: Players at the table

**Files:** Create `GolfCore/Logic/SeriesTally.swift`, `GolfFeatures/Profiles/TableProfileSheet.swift`, `PlayerCardSheet.swift`; modify `AppModel.swift` (`TableView`'s `onOpenStats` opens the sheet). Test `GolfCoreTests/SeriesTallyTests.swift`.

**Interfaces:** Consumes Tasks 5, 7, 8. Produces `SeriesTally(table: TableSnapshot, about seat: Int, words: StatWords)` with `heading: String`, `pills: [String]`, `rulesPill: String`, `games: [Int]?` (an opponent's points), `wholeTable: MatchDetail?` (your own, or spectating), `wins: String`, `total: String?`; `PlayerCard: Decodable` for `GET api/player-card`; views `TableProfileSheet(seat:)`, `PlayerCardSheet(playerID:)`.

- [ ] **Write the failing tests** (H §5.9): `Game 2 of 5` with pills `Ranked`, `Total points`, `5 games`; best of 3 → `Best of`, `3 games · first to 2`; no length → `Game 4`, `Play until you leave`, `No set length`; rules `House rules`, `4 rules in play`, `1 rule in play`, `Vanilla`; an opponent before any game ends → `No games finished yet`; `Total` only when points decide; your own → `wholeTable` with no winner until there is one.
- [ ] **Run**: does not compile. **Implement; run**: pass.
- [ ] **Draw** H §5.9–5.10 and D2 §9: the series part shows at once and stays when the rest fails, with the message under it. Your own sheet adds `Flags In Progress` from Task 10's list, once that task is done. A name inside a sheet opens the player card in its place. Nobody's hidden card or rule in play is shown here.
- [ ] **Run** *CI*: an opponent mid-series, yourself, a spectator's view, Golfbot. **Commit** `feat: see who you are playing`

### Task 10: Flags

**Files:** Create `GolfCore/Models/FlagState.swift`, `GolfCore/Logic/FlagCatalog.swift`, `GolfAPI/Stores/FlagsStore.swift`, `GolfFeatures/Flags/FlagsTab.swift`, `FlagCardView.swift`. Test `GolfCoreTests/FlagCatalogTests.swift`, `GolfAPITests/FlagsStoreTests.swift`.

**Interfaces:** Produces

```swift
public struct FlagState: Codable, Equatable, Sendable {            // GET api/flags, kept whole as `golf-flags`
    public let earned, emotes, themes, cards, unclaimed: [String], puzzleCard: String?, progress: [String: Int], share: [String: Double]
}
public struct Flag: Equatable, Sendable, Identifiable {
    public enum Reward: Equatable, Sendable { case theme(ThemeID), saying(String), face(String), cards([String], name: String), none }
    public let name: String, how: String, reward: Reward, isSecret: Bool, added: String?, isAtEnd: Bool
    public func isNew(at now: Double) -> Bool
    public func text(isEarned: Bool) -> String                     // the secret one says "???"
}
public enum FlagCatalog {
    public static let all: [Flag]                                  // tabs.js:3256, 36 in the web's order
    public static func ordered(_ state: FlagState, now: Double) -> [Flag]
    public static func shareWords(_ percent: Double?) -> String?
    public static func keyed(to emote: String) -> Flag?            // whose reward it is; also for a theme or a design
}
@MainActor @Observable public final class FlagsStore {
    public init(client: any APIClient, storage: any DeviceStorage, preferences: PreferencesStore, clock: any Clock<Duration>)
    public private(set) var state: FlagState                       // the kept copy, else all empty
    public var unlockedEmotes: Set<String> { get }
    public func refresh() async
    public func gameEnded(isWatching: Bool)                        // asks 700 ms later, app.js:3587
}
```

- [ ] **Write the failing tests**

```swift
#expect(FlagCatalog.all.count == 36 && FlagCatalog.all[20].text(isEarned: false) == "???")
#expect(Set(FlagCatalog.all.map(\.name)) == Set(captured.progress.keys))         // the server's own list
#expect(aceOfClubs.isNew(at: 1_797_897_599) && !aceOfClubs.isNew(at: 1_797_897_600))   // 15 Dec 2026 plus 7 days, UTC
#expect(FlagCatalog.shareWords(12.4) == "12% of players" && FlagCatalog.shareWords(9.5) == "9.5% of players" && FlagCatalog.shareWords(9) == "9% of players")
// order: 80 % before 20 %; earned last; a week-old atEnd flag after the rest, a new one first; ties keep the list's order
@Test func flagsAreThereBeforeTheServerAnswers() async   // storage has golf-flags → state read in init
@Test func aFailureChangesNothing() async                // 503 → same state, nothing told
@Test func aPuzzleOrAWatchedGameAsksForNothing() async
```

- [ ] **Run**: do not compile. **Implement; run**: pass. The app model calls `refresh()` at start and when Flags or You comes to the front.
- [ ] **Draw** H §7.4–7.5: the badge, `NEW`, the reward blurred under a lock or in focus. The logo in a theme's colours comes from `LogoView` with that theme in its environment. VoiceOver: `Tear it up!, 66%, Activate the Ripped 5 rule in 3 games., unlocks a card skin`.
- [ ] **Run** *CI*: none earned, twelve earned, two themes. **Commit** `feat: the Flags tab`

### Task 11: Flag Complete, and what a flag unlocks

**Files:** Create `GolfFeatures/Flags/FlagCompleteSheet.swift`; modify `FlagsStore.swift`, `PreferencesStore.swift`, `AppModel.swift`, P3's theme sheet, P4's emote tray. Test `GolfAPITests/FlagsStoreTests.swift`, `PreferencesStoreTests.swift`.

**Interfaces:** Produces `FlagsStore.toClaim: [Flag]`, `FlagsStore.claim() async`, `PreferencesStore.earn(_ themes: [String])` (called by `FlagsStore` with each answer), `AppModel.flagSheetIsDue: Bool`, and `Endpoint.claimFlags(_ names: [String])`.

- [ ] **Write the failing tests**

```swift
@Test func theSheetWaitsForHome() async             // unclaimed ["Tear it up!"]: at a table or under a sheet → not due; home for 500 ms → due
@Test func claimingSendsEveryNameAndClosesAtOnce() async // body {"flags": ["Tear it up!", "Washed?"]}; toClaim empty while the request is held
@Test func aFailedClaimComesBackLater() async       // 503: nothing told; after the next refresh, toClaim has them again
@Test func anUnknownFlagIsLeftAlone() async         // unclaimed ["Later flag"] → not due, never claimed
@Test func anEarnedThemeIsWorn() async              // values.theme .pool, answer has "pool" → theme == .pool, and nothing sent to the account
@Test func aLockedThemeIsKeptButNotDrawn() async    // values.theme .pool, answer without it → theme == .golf, stored still "pool"
```

- [ ] **Run**: the new tests fail. **Implement; run**: pass. The emote tray and editor take `unlockedEmotes`; a locked theme in the sheet says `Earn "{flag}"` (D1 §9.3).
- [ ] **Draw** H §8. No Close button; the shade puts it away without claiming. Haptic `win`.
- [ ] **Run** *CI*: one flag, three flags. **Commit** `feat: celebrate a flag, and wear what it unlocks`

### Task 12: Your Deck, decided

**Files:** Create `GolfCore/Logic/DeckPick.swift`, `GolfAPI/Stores/DeckStore.swift`; modify P2's `GolfCore/Logic/CardDesign.swift` (adds `flag` and `collectable`), `GolfAPI/App/AppModel.swift` (the table gets the deck as `designs`). Test `GolfCoreTests/DeckPickTests.swift`, `GolfAPITests/DeckStoreTests.swift`.

**Interfaces:** Consumes `FlagsStore`, `PreferencesStore`, P2's `CardDesign` (`id`, `card`, `name`, `look`, `all`, `design(_:for:)`). Produces

```swift
public typealias CardKey = String                                        // "QH", the web's key: label, then suit
extension CardDesign {                                                   // added to P2's type
    public var flag: String? { get }                                     // H §9.1; nil for one no flag gives
    public static func collectable(puzzleCard: String?) -> [CardDesign]  // of the 39 puzzle cards, only yours
}
public struct DeckContents: Equatable, Sendable {                        // GolfCore, so DeckPick can read it
    public init(choices: [CardKey: String], unlocked: Set<String>, puzzleCard: String?)
    public func worn(_ card: CardKey) -> String?; public func box(_ suit: Suit) -> [DeckKey]; public func locked(_ suit: Suit) -> [CardDesign]
}
public enum DeckKey: Hashable, Sendable { case deck(CardKey), classic(CardKey), design(String) }
public struct DeckPick: Equatable, Sendable {
    public enum Outcome: Equatable, Sendable { case pickedUp(DeckKey), putDown, swapped(card: CardKey, design: String?) }
    public private(set) var held: DeckKey?
    public mutating func tap(_ key: DeckKey?, in deck: DeckContents) -> Outcome?   // nil key: anywhere else
    public static func arePartners(_ a: DeckKey, _ b: DeckKey) -> Bool
}
@MainActor @Observable public final class DeckStore {
    public private(set) var contents: DeckContents; public private(set) var newDesigns: Set<String>
    public init(client: any APIClient, storage: any DeviceStorage, preferences: PreferencesStore, flags: FlagsStore)
    public func wear(_ design: String?, on card: CardKey)
    public func markSeen(_ design: String)
    public func tell() async                                             // POST api/deck, when there are choices
    public func tableShows(_ skins: [String: String], at table: String)  // tells once per table if they differ
}
```

- [ ] **Write the failing tests** (H §9.3–9.5)

```swift
// tap QH → picked up; tap goose-qh → .swapped(card: "QH", design: "goose-qh"); tap a card in the box that is not its partner → that one is picked up
#expect(store.contents.box(.hearts) == [.design("raccoon-jh"), .classic("QH")])   // J before Q; QH wears its goose
@Test func aSwapIsKeptInBothPlacesAndSentAtOnce() async
// golf-deck and prefs.deck == {"QH":"goose-qh"}; body {"choices": {"QH": "goose-qh"}}
@Test func aLockedChoiceIsKeptAndDrawnClassic() async    // stored buck-kh, not in cards → worn("KH") nil, choice still in storage and in the next POST
@Test func aSwapOfflineIsSentLater() async               // unreachable: nothing told; tell() at the next launch sends it
@Test func theAccountsDeckWins() async                   // sync with preferences.deck {"QH":…} over this phone's {"JS":…} → only QH, sent to the server
@Test func anAccountWithNoDeckGetsThisPhones() async
@Test func whatIsAlreadyUnlockedIsNotNewOnANewPhone() async // no golf-deck-seen → newDesigns only those whose flag is unclaimed
@Test func aTableIsToldOnce() async                      // skins differ twice at T1 → one POST; at T2 → another
```

- [ ] **Run**: do not compile. **Implement; run**: pass. **Commit** `feat: choose which design a card wears`

### Task 13: Your Deck, drawn

**Files:** Create `GolfFeatures/Deck/DeckPage.swift`, `DeckCard.swift`, `DeckDrag.swift`; `GolfCore/Logic/DeckCarry.swift`. Test `GolfCoreTests/DeckCarryTests.swift`, pictures.

**Interfaces:** Consumes Task 12, `PointerStateMachine`, `SpringIntegrator`, P2's card face. Produces `DeckCarry` (`press(at:now:)`, `move(to:now:) -> Step` with `.waiting, .scroll, .carrying`, `lift(over: DeckKey?)`, `lean: Double`).

- [ ] **Write the failing tests** (H §9.3): still for 219 ms → `.waiting`, 220 → `.carrying`; 9 points before that → `.scroll` for the rest of the press; a pointer carries after 5 points; lean is `velocity × 0.02` within ±20 and 0 after 70 ms still; let go over its partner → swap, elsewhere → put down, without having moved → still picked up.
- [ ] **Run**: does not compile. **Implement; run**: pass.
- [ ] **Draw** H §9.2–9.4. The page does not scroll while a card is carried. The swap takes 520 ms, at once with Reduce Motion. VoiceOver: each card is a button with the web's label, and `Wear` or `Take off` as its action in place of the two taps. Leaving the page puts a card down.
- [ ] **Run** *CI*: nothing unlocked, everything unlocked, a card picked up; Original and Night Golf. **Commit** `feat: Your Deck`

### Task 14: The split recap

**Files:** Create `GolfCore/Models/SplitRecap.swift`, `GolfCore/Logic/RecapWords.swift`, `Fireworks.swift`, `GolfAPI/Stores/RecapStore.swift`, `GolfFeatures/Recap/SplitRecapSheet.swift`, `FireworksView.swift`. Test `GolfCoreTests/RecapWordsTests.swift`, `FireworksTests.swift`, `GolfAPITests/RecapStoreTests.swift`.

**Interfaces:** Produces `RecapWords(_ recap: SplitRecap, now: Double, words: StatWords)` with `headline`, `line`, `top: [BoardRow]`, `mine: Mine?`, `satOut: String?`, `next: String`, `button: String`, `isPodium: Bool`; `Fireworks` with `init(size: CGSize, seed: UInt64)`, `sparks(at seconds: Double) -> [Spark]`; `RecapStore` with `init(client:session:clock:isNewHere:)`, `offer(isHomeInFront: Bool, isCovered: Bool)`, `recap: SplitRecap?`, `close()`.

- [ ] **Write the failing tests** (app.js:1743–1785)

```swift
// n 2, players 12: rank 1 → "You won Split 2!", "Top of the board, out of 12. Congratulations!"
// rank 3 → "You made the podium!", "3rd of 12 in Split 2. Congratulations!"; rank 4 → "Split 2 is over!", "You finished 4th of 12."
// no `me` → "Here's how the board finished." and "You didn't play Ranked in Split 2. Split 3 is on now: finish a Ranked series and you're on the board."
// next: 1 day → "Split 3 has begun · ends tonight"; 7 → "in a week"; 14 → "in 2 weeks"; 13 → "in 13 days"
@Test func itWaitsForAQuietHomeScreen() async    // 400 ms; under a sheet it looks again every 1.5 s; asked for once an app session
@Test func closingItMarksItSeen() async          // {"split": 2, "csrf_token": "…"}; a preview sends nothing
@Test func aNewcomerIsNotShownIt() async         // guest, no `me`, isNewHere → marked seen, recap nil
@Test func leavingHomeWhileItLoadsAsksAgainLater() async
@Test func fireworksAreTheSameForASeed()         // none before 0.5 s; every spark is gone 1.7 s after its burst
```

- [ ] **Run**: do not compile. **Implement; run**: pass.
- [ ] **Draw** H §11.3–11.4: `Canvas` in a `TimelineView`, nothing with Reduce Motion, stopped in the background. Silver and bronze are two new `Palette`s. Haptic `win` on the podium.
- [ ] **Run** *CI*: first, third, seventh, sat out. **Commit** `feat: look back on a split`

### Task 15: Accounts

The server takes a Google ID token whose nonce is the session's (accounts.py:15). Everything after that token is built and tested here with a stand-in provider. On a local server, `tools/ios/debug_server.py` starts GolfBot in its own process with `server.verify_google_token` replaced, so that `test:ada` signs in as `ada`. GolfBot's files are not changed (its own tests do the same, tests/test_friends.py:306).

**Files:** Create `tools/ios/debug_server.py`, `GolfCore/Logic/UniqueName.swift`, `GolfAPI/Stores/AccountStore.swift`, `GolfAPI/AuthProvider.swift`, `GolfFeatures/Account/SignInButton.swift`, `UniqueNameSheet.swift`, `AccountSheet.swift`; modify `tools/ios/serve_golfbot.sh`, `GolfAPI/Endpoint.swift`, `AppConfiguration.swift`, `AppModel.swift`, P3's `LeaveDialog`, P4's `FriendsBox` and `InviteWelcomeSheet`. Test `GolfCoreTests/UniqueNameTests.swift`, `GolfAPITests/AccountStoreTests.swift`.

**Interfaces:** Consumes `SessionStore.send`, `.adopt`, `PreferencesStore.sync(with:)`, `DeckStore.tell()`, `InviteStore`, `LeaveQuestion`. Produces

```swift
@MainActor public protocol AuthProvider: AnyObject {
    var kind: SignInKind { get }                                    // .google, .apple
    func credential(nonce: String) async throws -> String?          // nil: the player closed the sheet
}
public enum UniqueName { public static func cleaned(_ typed: String) -> String; public static func problem(_ typed: String) -> String? }
@MainActor @Observable public final class AccountStore {
    public enum Standing: Equatable, Sendable { case guest, needsName, signedIn(uniqueName: String) }
    public init(session: SessionStore, preferences: PreferencesStore, deck: DeckStore, invites: InviteStore, providers: [any AuthProvider], clock: any Clock<Duration>, notify: @escaping (String) -> Void)
    public var standing: Standing { get }; public var asksForName: Bool; public private(set) var isBusy: Bool
    public var offers: [SignInKind] { get }                         // empty: every Sign in button is left out
    public func refusal(tableID: String?, isOwnPractice: Bool) -> String?    // app.js:4014
    public func signIn(with kind: SignInKind) async -> Bool
    public func chooseName(_ typed: String) async -> Bool
    public func signOut() async
}
extension AppModel { public func signInAndLeave(with kind: SignInKind) async }     // a guest leaving Practice
```

- [ ] **Write the failing tests** (D2 §5.2–5.4)

```swift
#expect(UniqueName.cleaned(" Ada_1 ") == "ada_1" && UniqueName.problem("ab") == "Use 3–12 letters, numbers or underscores for your unique name.")
@Test func signingInTakesTheAccountsNameAndSettings() async {
    // provider gives "test:ada"; the answer has display_name "Ada L", preferences {"theme": "focus"}
    // body {"credential": "test:ada", "csrf_token": "…"}; player.username == "Ada L"; told ["Signed in as @ada"]
}
@Test func aSeatTakenMeanwhileIsKept() async          // sit(at: "T9") while held → tableID == "T9" and account set
@Test func aNewAccountIsAskedForItsName() async       // unique_name null → asksForName, nothing told yet
@Test func choosingANameMakesFriendsWithTheInviter() async // body has invited_by "grace"; username == "newbie"; 1800 ms later "You and @grace are now friends!"
@Test func anOldAccountAcceptsTheRememberedInviter() async // 1500 ms after signing in: POST api/invite/accept
@Test func closingTheSheetSaysNothing() async         // provider gives nil → false, no request, nothing told
@Test(arguments: [401, 409, 429, 503]) func aRefusalIsToldInTheServersWords(status: Int) async
@Test func noProviderNoButton() async                 // providers [] or a session with no google_client_id → offers == []
@Test func signingOutKeepsThisPhonesNameAndSettings() async // POST api/auth/logout; 409 → told, still signed in
@Test func aGuestLeavingPracticeKeepsTheirStreak() async // sign in, table left without asking, home, "Your solo game and streak are saved."
```

- [ ] **Run**: do not compile. **Implement; run**: pass. In `DEBUG`, `-golf-sign-in <name>` adds a provider that answers `test:<name>`. `GoogleAuthProvider` is not written here (see Blocked): `AppModel` is given its list of providers, empty in a release build.
- [ ] **Draw** the button (`Sign in` in every place D2 §5.2 lists), the unique-name sheet and the account sheet (D2 §5.4). With one kind offered the button opens it at once; with two, a sheet asks which. With `LeaveQuestion` `canSignIn: true` the leave dialog's wide button becomes `Sign in` in place of `Keep playing`, and a ✕ labelled `Keep playing` appears at the top right (C2 §10.3); P3 Task 16 already shows the web's words. The text field takes no capitals or corrections; problems show under it and are read out.
- [ ] **Run** *CI*: both sheets, an error, the leave dialog. **Commit** `feat: sign in, choose a unique name, sign out`

**Amendments** ([gap ledger](../specs/2026-12-25-web-parity-gaps-design.md)):

- **AC-8** (H §7.2, §18.10): after a sign-in succeeds, `POST /api/clock` is sent again. Test: `signingInTellsTheTimeZoneAgain`.

### Task 16: The You tab

**Files:** Create `GolfFeatures/You/YouTab.swift`, `AccountButton.swift`; `GolfAPI/Stores/YouStore.swift`; remove `YouStandIn.swift`; modify P4's `EmoteBarEditor` placement. Test `GolfAPITests/YouStoreTests.swift`.

**Interfaces:** Consumes Tasks 5, 7, 8, 11–13, 15. Produces `YouStore`: `init(client:session:clock:notify:)`, `view: YouView { profile, deck }`, `profile: Profile?`, `stats: StatsState { hidden, loading, shown(StatsTable), message(String) }`, `savedAt: Double?`, `type(_ name: String)`, `commitName() async`, `choose(avatar:) async`, `refresh() async`, `toggleStats() async`.

- [ ] **Write the failing tests** (D2 §5.3; H §6)

```swift
@Test func aNameIsSaved700MillisecondsAfterTheLastLetter() async // "Ad", 500 ms, "Ada", 699 ms → nothing; 700 → POST api/name once
@Test func returnSavesAtOnceAndNotTwice() async        // commitName during the wait → one request
@Test func anEmptyNameIsNotSaved() async               // "   " → no request, the old name stays
@Test func aGuestsNameGoesWithPresence() async         // no POST api/name; the next presence body has it; savedAt set
@Test func aRefusedNameIsToldAndNotMarkedSaved() async
@Test func numbersThatFailAreLeftOut() async           // profile nil, nothing told (tabs.js:3602)
@Test func statsSayWhenThereAreNone() async            // 422 → "No saved games yet. Finish a game to see your stats."
```

- [ ] **Run**: does not compile. **Implement; run**: pass. Unlike the web, `Show my stats` shows that it is loading (P0: every wait has a way out).
- [ ] **Draw** H §6 in its order, with the deck's `{n} new card skins` badge on the strip and on the tab. The emote bar editor moves here from Settings and takes `FlagsStore.unlockedEmotes`.
- [ ] **Run** *CI*: guest, needs a name, signed in with everything; at 402 and 1180. **Commit** `feat: the You tab`

**Amendments** ([gap ledger](../specs/2026-12-25-web-parity-gaps-design.md)):

- **HM-17** (H §6): tapping You on the bar while on You switches between `Profile` and `Your Deck`. Test: `tappingYouAgainSwitchesItsView`.

### Task 17: Delete account, ready for the server

Apple requires it wherever an account can be made. The route does not exist yet (DESIGN §13 S3), so the button is shown only when the server says it does.

**Files:** Create `GolfFeatures/Account/DeleteAccountSheet.swift`; modify `AccountStore.swift`, `Session.swift` (`canDeleteAccount: Bool`, from `account_delete`, absent → false), `Endpoint.swift`, `docs/ios-port/DESIGN.md` §13 S3 (name that flag). Test `AccountStoreTests.swift`.

**Interfaces:** Produces `AccountStore.delete(typed: String) async -> Bool`, `Endpoint.deleteAccount(token:)` (`POST api/account/delete {csrf_token}`, answers a session).

- [ ] **Write the failing tests**: no flag in the session → `canDelete` false; `delete(typed: "adb")` for `@ada` sends nothing; `"ada"` sends one request with the token, then `standing == .guest` and the remembered deck and settings stay on the phone; a 409 is told and nothing changes.
- [ ] **Run**: fail. **Implement; run**: pass.
- [ ] **Draw:** `Delete account` under `Sign out`. The sheet's words are new, since the web has none: title `Delete your account?`; text `Your account, unique name, friends, flags and saved settings are removed for good. Games you played stay in other players' history without your name.`; field `Type @{name} to confirm`; red `Delete account`, off until it matches; `Keep my account`.
- [ ] **Run** *CI*: a picture with the flag set by a fixture. **Commit** `feat: delete an account, once the server can`

### Task 18: Played for real

**Files:** Modify `GolfAPITests/LiveServerTests.swift`, `GolfUITests/PlayTests.swift`, `docs/ios-port/ROADMAP.md`, `PARITY.md`.

- [ ] **Live, Windows**, against `debug_server.py`:
  - `aGuestSignsInChoosesANameAndKeepsTheirStreak`: win or lose one Practice game, sign in with `test:<new>`, name it; the Solo board row is the account's; sign out; sign in on a second `Device` and find the same settings.
  - `everyScreensAnswerDecodes`: history (three lists), boards, stats with and without an opponent, profile of a player, Golfbot and PuzzleBot, player card, flags, `recap?preview=1`.
  - `aDeckIsKeptByTheAccount`: a debug server hands out every design (H §8); wear `goose-qh`, and see it in `skins` at a table and on the second device.
  - `aRankedGameReachesHistoryAndTheBoards`, with P4's seeded `ada` and `grace`.
- [ ] **Run** `GOLFBOT_URL=http://127.0.0.1:8000/golf/ GOLFBOT_ACCOUNTS=<file> swift test --package-path GolfKit --filter LiveServerTests`: pass.
- [ ] **Simulator, CI:** launch with `-golf-sign-in ada` → You → `Sign in` → name → Aces → a profile → Flags → Your Deck. A picture at each.
- [ ] Update `ROADMAP.md` and `PARITY.md` with what was run and seen. **Commit** `test: records and accounts against a real server`

## Blocked or deferred

| What | Needs |
|---|---|
| `GoogleAuthProvider` (Google Sign-In SDK, web client as `serverClientID`, the session's nonce; DESIGN §11.1) and the first real sign-in | An iOS client ID in the game's Google project (Alex). If the SDK cannot give the server's audience or nonce, also server part S1 |
| `AppleAuthProvider`, and offering both buttons, which the App Store asks for | Server part S2 deployed, and an Apple developer account (Spencer) |
| `Delete account` being visible | Server part S3 deployed (Alex). The screen is Task 17 |
| Links to a player that open the app; notifications of records | P8, with server parts S4 and S5 |
| Finished tournaments in Match history | P7 |
| How the deck drag and haptics feel | An iPhone |

## Questions

1. **What is left of a deleted account's games?** Other players' history needs something there. *Planned: the games stay, under `Deleted player` (P8 Task 22), since `Guest` is also what a real guest is called; the sheet says so.*
2. **May a TestFlight build offer Google alone,** if its client ID comes before the server can take Apple's? The App Store wants both. *Planned: yes on TestFlight, never in the App Store.*
