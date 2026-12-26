# P7: Tournaments Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** a player can host, join, follow, play and win a tournament of 2 to 32, in all three formats, as on the web.

**Architecture:** the server runs the tournament: it seeds, fills, deals, forfeits and ranks. The app asks for the whole view every 2 seconds and draws it. What it draws (words, places, colours, where each card and arrow lies, what changed since the last look) is worked out by value types in `GolfCore`. `TournamentStore` in `GolfAPI` holds the page's view, its poll and its buttons; `AppModel` takes the player to a match that is ready. `GolfFeatures/Tournament` draws.

**Tech Stack:** Swift 6, SwiftUI, Swift Testing, FastAPI's test client (captures only).

**Spec:** [`D2`](../../ios-port/D2-screens-lobbies-stats-tournaments.md) §13, [`A`](../../ios-port/A-server-contract.md) §9, [DESIGN](../../ios-port/DESIGN.md) M8. Master plan: [`P0`](2026-12-24-p0-remaining-features.md). `tournament.js`, `app.js`, `board.js`, `style.css`, `server.py` and `tournament.py` below are GolfBot at `5b0f48f`; they win over the spec.

## Global Constraints

- Everything in P0's "Global constraints", "Where things go" and "Names fixed here".
- **Needs P1–P4 only.** Three things join P5 and P6 where those are in: profiles, Tournament History, and watching. Task 13 has the joins.
- `GolfCore` and `GolfAPI` tests: `swift test --package-path GolfKit --filter <Suite>` on Windows, seen to fail before the code and to pass after. Views: the pull request's "Swift tests" and "App build and snapshots" jobs.
- The app never works out who meets whom, who is out or who won. `BracketLayout` places the matches it is given and nothing else.
- Commit messages end with `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`.

## Review Focus

1. **The app is put away while a match starts.** An absent player forfeits after 180 s (server.py:1259). The first answer after coming back takes the player to the match, once, whether it was the page or presence that asked. (Task 7)
2. **An answer asked for before `Leave` or `Start` arrives after it.** It is dropped: a page that was left does not come back. (Task 6)
3. **The server has forgotten the tournament** (a restart, or 12 idle hours). The player is told once and lands on Play with Friends; the poll stops. (Task 6)
4. **A later server sends a format, status or note this app does not know.** The page still opens, with the matches in columns by round and no arrows. (Tasks 1, 4)
5. **The bracket changes while a finger is scrolling it.** Nothing jumps, and the round the player tapped stays lit until they move the bracket. (Tasks 5, 11)

## What earlier plans provide

| From | Used here |
|---|---|
| P1 | `AppModel` (`router`, `table`, `isOpening`), `ResultWords`, `TableStore.close()`, `serve_golfbot.sh`, `GolfUITests` |
| P2 | `TableView` (`onLeave:`), `Haptics` |
| P3 | `Router.show(_:)`, `.showHome(_:)`, `.back(isSeated:)`, `.link(_:server:)`, `Route.tournament(String)`, `.setup(SetupStep)`; `SetupDraft`, `SetupPage`, `RulesPicker`; `LeaveQuestion` (it has the tournament sentence); `AppModel.giveUpSeat()`; `Panel`, `Pill`, `Chip`, `Boxed`, `Loading`, `Note`, `AvatarBadge`, `PickerField`, `Field`, `SelectorStrip`, `ModalPresenter`, `RulesSheet` |
| P4 | `MatchWords.length(bestOf:seriesMode:)`, `LobbyStore`, `OpenTablesView`, `WebLinks`, `InviteDialog`, `PresenceStore` (`.card`, `.place`, `.invite`), `SocialPill`, `AppModel.enter(_:)`, `.answer(_:accept:)`, `EmoteCatalog`, `EmoteTray`, `seed_accounts.py`, `Device(name:account:)` |

P3's stand-in that ends here: tournament links.

## File map

| File | Holds |
|---|---|
| `GolfCore/Models/Tournament.swift`, `TournamentRow.swift` | What the server sends |
| `GolfCore/Logic/TournamentWords.swift`, `TournamentStandings.swift`, `TournamentColors.swift` | Wording, the table, colours |
| `GolfCore/Logic/BracketLayout.swift`, `BracketRounds.swift`, `BracketChange.swift` | Places and arrows; the round bar; what moved |
| `GolfCore/Logic/TournamentEmotes.swift`, `TournamentDraft.swift` | Whose emote is up; hosting |
| `GolfAPI/Stores/TournamentStore.swift`, `GolfAPI/App/AppModel+Tournament.swift` | The page and its poll; into and out of matches |
| `GolfFeatures/Tournament/` | `TournamentPage`, `TournamentLobby`, `BracketView`, `MatchCard`, `RoundBar`, `TournamentDashboard`, `StandingsCard`, `HostTools`, `TournamentRows` |

---

### Task 1: What the server sends, and what is asked of it

**Files:** Create `GolfCore/Models/Tournament.swift`, `TournamentRow.swift`. Modify `GolfCore/Models/Presence.swift` (`Invitation.tournament` gets its type), `GolfAPI/Endpoint.swift`, `tools/ios/capture_snapshots.py`, `Fixtures/answers.json` (its output). Test `GolfCoreTests/TournamentTests.swift`, `GolfAPITests/TournamentRoutesTests.swift`.

**Interfaces:** Consumes `WireEnum`, `StartPolicy`, `SeriesMode`, `TableSettings`, `Identity`. Produces

```swift
public struct Tournament: Decodable, Equatable, Sendable, Identifiable {           // A §9; server.py:5641-5705
    public enum Status: WireEnum { case open, live, finished; case unknown(String) }
    public enum Format: WireEnum { case single, double, roundRobin; case unknown(String) }
    public enum Place: Equatable, Sendable { case entrant(String), bye, undecided }
    public let id, name, formatName: String, status: Status, format: Format
    public let isSeededByMMR, isRanked, fillsWithCPU, canStart: Bool               // seeding, ranked, fill, can_start
    public let host: String, champion: String?, capacity: Int, finishedAt: Double?
    public let settings: Settings, entrants: [Entrant], matches: [Match], standings: [Standing]
    public let sittingOut: [Int: String]                                           // sent with string keys
    public let emotes: [Emote]?                                                    // nil: a saved tournament takes none
    public let you: You
    public struct Settings: Decodable, Equatable, Sendable { public let bestOf: Int, seriesMode: SeriesMode, houseRules: Bool, rules: [String: Bool] }
    public struct Entrant: Decodable, Equatable, Sendable, Identifiable {
        public let id, name: String, avatar: String?, isCPU: Bool, seed, rating: Int?, hasLeft, isOut: Bool, playerID: String? }
    public struct Match: Decodable, Equatable, Sendable, Identifiable {
        public enum Bracket: WireEnum { case winners, losers, final, round; case unknown(String) }        // W L F R
        public enum Progress: WireEnum { case pending, live, done; case unknown(String) }
        public enum Note: WireEnum { case bye, forfeit, awarded; case unknown(String) }
        public let id: String, bracket: Bracket, round, index: Int, label: String, places: [Place]
        public let progress: Progress, winner: Int?, score: [Double]?, note: Note?, tableID: String?, live: Live? }
    public struct Live: Decodable, Equatable, Sendable { public let game: Int, wins, points: [Double], watchers: Int }
    public struct Standing: Decodable, Equatable, Sendable { public let id: String, wins, draws, losses, points: Int, score: Double }
    public struct Emote: Decodable, Equatable, Sendable { public let entrant, id: String, sequence, age: Double }
    public struct You: Decodable, Equatable, Sendable { public let entrant: String?, isHost: Bool, match, tableID: String? }
    public func entrant(_ id: String?) -> Entrant?
}
public struct TournamentRow: Decodable, Equatable, Sendable, Identifiable {        // server.py:5714-5757
    public let id, name, formatName, host: String, format: Tournament.Format, status: Tournament.Status, isRanked, isMine: Bool
    public let entrants, live, watchers, friends: Int, settings: Tournament.Settings   // friends: how many have entered
    public let champion: String?, activeAt, startedAt, createdAt, finishedAt: Double? }
public struct TournamentInvite: Decodable, Equatable, Sendable {                   // Invitation.tournament; server.py:4174
    public let id, name, formatName: String, isRanked, houseRules: Bool, bestOf: Int, seriesMode: SeriesMode }
public enum TournamentSeeding: String, Sendable { case random, mmr };  public enum TournamentFill: String, Sendable { case ai, byes }
extension Endpoint where Response == [TournamentRow] { static var tournaments: Self; static var tournamentHistory: Self }
extension Endpoint where Response == Tournament {
    static func tournament(_ id: String) -> Self;  static func join(tournament: String, as: Identity, viaLink: Bool) -> Self
    static func hostTournament(_ settings: TableSettings, format: Tournament.Format, seeding: TournamentSeeding, fill: TournamentFill, isRanked: Bool, as: Identity) -> Self
    static func start(tournament: String) -> Self;  static func remove(entrant: String, from: String) -> Self
    static func award(match: String, to place: Int, in: String) -> Self;  static func emote(_ id: String, inTournament: String) -> Self
    static func acceptTournamentInvitation(_ id: String, as: Identity) -> Self }
extension Endpoint where Response == Acknowledgement { static func leave(tournament: String) -> Self; static func invite(_ playerID: String, toTournament: String) -> Self }
```

- [ ] **Capture.** In `answers`, through the test client: `cupLobby` (host, one guest, `fill: ai`), `cupDouble` (4 people and 4 CPU, double, just started), `cupDoubleDone` (the same, every live match awarded by the host until it ends), `cupByes` (5 people, single, byes, started), `cupDoubleByes` (5 people, double, byes, started), `cupRobin` (5 people, byes, two rounds awarded), `cupMine` (the view of a player whose match is on), `cupList`, `cupHistory`, `cupInvited` (presence). Replace tournament ids with `cup`, table ids and times with fixed ones, so a second run gives the same file.
- [ ] **Write the failing tests**

```swift
@Test func aDoubleEliminationIsRead() throws {
    let cup: Tournament = try capturedAnswer("cupDouble")
    #expect(cup.matches.count == 14)                                      // tests/test_tournament.py: W 4/2/1, L 2/2/1/1, F 1
    #expect(cup.matches.first { $0.bracket == .final }?.places == [.undecided, .undecided]) }
@Test func fiveEntrantsGetThreeByes() throws {                            // seeds 1, 2 and 3 go straight through
    #expect(byes.matches.filter { $0.note == .bye }.count == 3)
    #expect(byes.matches.filter { $0.progress == .live }.map(\.id) == ["W1-2", "W2-2"]) }     // seeds 2 and 3 meet at once
@Test func aSittingOutPlayerIsFoundByRound() throws { #expect(robin.sittingOut[1] != nil) }
@Test func aLaterServersWordsStillOpenThePage() throws { … #expect(cup.format == .unknown("swiss") && cup.matches[0].note == .unknown("walkover")) }
@Test func anInvitationNamesItsTournament() throws { #expect(presence.invitations[0].tournament?.formatName == "Double elimination") }
@Test func joiningThroughALinkSaysSo() throws { #expect(body(.join(tournament: "cup", as: ada, viaLink: true))["via"] as? String == "link") }
@Test func hostingSendsTheTablesChoicesAndItsOwn() throws { … #expect(body["game_type"] as? String == "1v1" && body["best_of"] as? Int == 1 && body["format"] as? String == "double" && body["seeding"] as? String == "random" && body["fill"] as? String == "byes" && body["ranked"] as? Bool == false) }
```

- [ ] **Run** `--filter "TournamentTests|TournamentRoutesTests"`: does not compile. **Implement**; an entrant, match or emote that cannot be read is left out with `decodeReadable`. Paths are `api/tournaments/{id}/…` (server.py:5714-5930). **Run**: pass, and `PresenceTests` still pass.
- [ ] **Commit** `feat: read a tournament, and ask for one`

---

### Task 2: What a tournament says

**Files:** Create `GolfCore/Logic/TournamentWords.swift`. Test `GolfCoreTests/TournamentWordsTests.swift`.

**Interfaces:** Consumes `MatchWords.length`. Produces

```swift
public enum TournamentWords {
    public static func pills(_ cup: Tournament) -> [String]                         // format, seeding, length, Ranked, fill
    public static func subtitle(_ row: TournamentRow, date: (Double) -> String) -> String
    public static func progress(_ cup: Tournament) -> String
    public static func lobbyHint(_ cup: Tournament) -> String
    public static func detail(_ entrant: Tournament.Entrant, in cup: Tournament) -> String     // Host, Player, CPU opponent
    public static func invitation(_ invite: TournamentInvite) -> String
    public static func watchCard(_ row: TournamentRow) -> (label: String, line: String, foot: String, spoken: String)   // tabs.js:2385
    public static func banner(_ cup: Tournament) -> (name: String, line: String)?   // finished only
    public static func yourLine(_ cup: Tournament) -> String?                       // live, for an entrant with no match on
    public static func arrival(_ table: TableSnapshot) -> String                    // the toast on being taken to a match
}
public struct MatchCardWords: Equatable, Sendable {
    public enum Tint: Sendable { case live, done, waiting }                         // s4, p1, fw
    public enum Opens: Equatable, Sendable { case nothing, play(String), watch(String) }
    public struct Row: Equatable, Sendable { public let entrant: String?, name: String, seed: Int?, mmr: String?, isCPU, isMe, isWinner, isLoser: Bool, score: String }
    public let edge: String, tint: Tint, unit: String, rows: [Row], opens: Opens
    public init(_ match: Tournament.Match, in cup: Tournament) }
```

- [ ] **Write the failing tests** (tournament.js:163-204, 268-307, 458-495; D2 §13.3, 13.6–13.8)

```swift
#expect(words.pills(double) == ["Double elimination", "Random seeds", "Single game", "CPU fills empty places"])
#expect(words.lobbyHint(one) == "1 of up to 32 players. A tournament needs at least two players.")
#expect(words.lobbyHint(two) == "2 of up to 32 players. The host starts when everyone is in. CPU opponents fill any places left over.")
#expect(words.subtitle(openRow, date: day) == "Single elimination · Ranked · Hosted by Ada · 1 player so far · waiting to start")
#expect(words.subtitle(liveRow, date: day) == "Round robin · 5 players · 2 matches in play")
#expect(words.subtitle(doneRow, date: day) == "Double elimination · 8 players · 24 Dec · Ada won")
#expect(words.progress(byes) == "In progress · 0 of 4 matches played · 5 entrants")   // byes are neither done nor to play
#expect(words.banner(noWinner)?.name == "Nobody" && words.banner(noWinner)?.line == "No winner this time")
#expect(words.yourLine(out) == "You're out of this one. Thanks for playing! You can still watch.")
#expect(words.yourLine(between) == "Waiting for your next match. You'll be taken to it when it's ready.")
#expect(words.invitation(invite) == "Double elimination · Single game · House rules")
#expect(words.watchCard(liveRow) == ("Round Robin · 5-players", "2 matches in play", "Tap to follow!", "Friday Cup: 2 matches in play"))
#expect(words.watchCard(liveRowWithTwoFriends).line == "2 friends entered" && words.watchCard(liveRowWatchedByFour).foot == "4 spectating now")
#expect(card(live).edge == "Live · game 2" && card(liveWatchedByThree).edge == "3 spectating now")
#expect(card(forfeit).edge == "Forfeit" && card(drawn).edge == "Drawn" && card(done).edge == "Match finished" && card(done).tint == .done)
#expect(card(known).edge == "Starting Soon" && card(halfKnown).edge == "Still Seeding" && card(halfKnown).rows[1].name == "To be decided")
#expect(card(mine).opens == .play("T9") && card(theirs).opens == .watch("T8") && card(done).opens == .nothing)
#expect(card(cpu).rows[0].mmr == nil && card(cpu).rows[0].isCPU && card(demo).rows[0].mmr == "1,240MMR")   // a CPU's 1000 is a stand-in
#expect(card(points).unit == "pts" && card(points).rows[0].score == "0")
```

- [ ] **Run**, **implement** (a word not in a test is in the lines cited), **run**. **Commit** `feat: say what a tournament is doing`

---

### Task 3: Colours and standings

**Files:** Create `GolfCore/Logic/TournamentColors.swift`, `TournamentStandings.swift`. Test `GolfCoreTests/TournamentStandingsTests.swift`.

**Interfaces:** Produces

```swift
public enum TournamentColors { public static func seats(_ cup: Tournament) -> [String: Int] }   // entrant → 0…7, for Palette.seat(_:in:)
public struct TournamentStandings: Equatable, Sendable {
    public enum Status: Sendable { case winner, left, out, live, done, waiting
        public var word: String { get }; public var symbol: String { get } }
    public struct Row: Equatable, Sendable, Identifiable {
        public let id: String, seed: Int, rank, record: String, status: Status, opens: MatchCardWords.Opens, profile: String?, isMe: Bool }
    public init(_ cup: Tournament);  public let rows: [Row];  public let note: String? }
```

- [ ] **Write the failing tests**. The colour numbers were made by running the web's own `entrantColor` (tournament.js:229-255) in Node.

```swift
@Test func coloursAreDealtAsOnTheWeb() {                                  // ten entrants e1…e10, seeds 1…10
    #expect(dealt("cup") == [3, 1, 5, 6, 0, 7, 4, 2, 3, 2] && dealt("T1") == [4, 0, 2, 7, 5, 3, 1, 6, 3, 5]) }
@Test func theDealFollowsTheSeedNotTheList() { #expect(dealt("cup", seeds: Array((1...10).reversed())) == [2, 3, 2, 4, 7, 0, 6, 5, 1, 3]) }
@Test func thoseLevelShareAPlace() { #expect(robin.rows.map(\.rank) == ["1st", "2nd", "2nd", "4th", "5th"]) }   // score and points equal
@Test func anEliminationRanksByLossesThenWins() { #expect(double.rows.first?.status == .winner && double.rows.first?.rank == "1st") }
@Test func whereEachStands() { #expect(statuses(["withdrawn", "out", "live", "between", "bye only"]) == [.left, .out, .live, .waiting, .waiting]) }
@Test func aFinishedRobinIsDone() { #expect(finishedRobin.rows.last?.status == .done) }      // checkmark.seal.fill
@Test func aCPUOpensGolfbotsProfile() { #expect(row(cpu).profile == "bot:golfbot" && row(guest).profile == nil) }
@Test func elevenToThirteenAreTh() { #expect([11, 12, 13, 21].map(TournamentStandings.ordinal) == ["11th", "12th", "13th", "21st"]) }
```

- [ ] **Implement.** The deal, exactly: `h = 2166136261`; for each UTF-16 unit of the id, `h = (h ^ unit) &* 16777619` on `UInt32`. Then `next() = (h = h &* 1664525 &+ 1013904223)`, over 2³². Sort entrants by seed (none counts 999), then id. Take from a deck of 0…7, refilled and shuffled when empty (`for i in 7…1: swap(i, Int(next() * (i + 1)))`), always the last card. Record equality: champion alone; round robin `score` and `points`; else losses, wins, draws (tournament.js:423-435).
- [ ] **Run** `--filter TournamentStandingsTests`: pass. **Commit** `feat: deal the colours and rank the entrants`

---

### Task 4: Where the bracket lies

**Files:** Create `GolfCore/Logic/BracketLayout.swift`. Test `GolfCoreTests/BracketLayoutTests.swift`.

**Interfaces:** Produces

```swift
public struct BracketLayout: Equatable, Sendable {
    public struct Card: Equatable, Sendable, Identifiable { public let id: String, frame: CGRect, roundName: String? }   // name over a column's top card
    public struct Column: Equatable, Sendable { public let round: Int, label: String, x: CGFloat }
    public struct Title: Equatable, Sendable { public let text: String, y: CGFloat }          // double only; stays at the left edge
    public struct Arrow: Equatable, Sendable, Identifiable { public let id: String, winner: String, line, head: String }   // SVG path data
    public struct Rest: Equatable, Sendable { public let text: String, center: CGPoint }      // "{name} sits out"
    public init(_ cup: Tournament, unit: CGFloat)
    public let size: CGSize, cards: [Card], columns: [Column], titles: [Title], arrows: [Arrow], rests: [Rest]
    public static let cardWidth = 27.0, cardHeight = 11.6, columnGap = 5.6, cardGap = 2.2                       // rem
}
```

- [ ] **Write the failing tests**, unit 10 (style.css:9769-9790, 10018-10072, 10268-10292; tournament.js:308-345, 620-665):

```swift
@Test func eachRoundStandsLevelWithTheTwoBeforeIt() {                     // single, 8 entrants
    #expect(single.size == CGSize(width: 954, height: 594))
    #expect(frames(["W1-1", "W1-2", "W2-1", "W3-1"]).map(\.origin) == [.init(x: 16, y: 52), .init(x: 16, y: 190), .init(x: 342, y: 121), .init(x: 668, y: 259)]) }
@Test func anArrowRunsFromTheWinnersRowToTheirNextRow() {                 // W1-1's first player, first in W2-1
    #expect(arrow("W1-1").line == "M151 91 H295.4 Q304.8 91 304.8 100.4 V150.6 Q304.8 160 314.2 160 H333")
    #expect(arrow("W1-1").head == "M327 154 L333 160 L327 166") }
@Test func aLevelArrowIsStraight() { #expect(arrow(level).line.filter { $0 == "Q" }.isEmpty) }
@Test func theTwoBracketsStandOneOverTheOther() {                         // double, 8 entrants
    #expect(double.titles.map(\.text) == ["Winners bracket", "Losers bracket"] && double.titles.map(\.y) == [56, 686])
    #expect(double.columns.map(\.label) == ["Quarterfinal", "Semifinal", "Winners final", "Grand final"])      // the final ends the winners' row
    #expect(frame("L1-1").minY == 770 && double.size.height == 1036) }
@Test func theLosersFinalHasNoArrow() { #expect(doubleDone.arrows.contains { $0.id == "L4-1" } == false && doubleDone.arrows.contains { $0.id == "W3-1" }) }
@Test func aMeetingOfTwoByesIsNotDrawn() { #expect(double5.cards.contains { $0.id == "L1-2" } == false && double5.cards.contains { $0.id == "L1-1" }) }     // 5 entrants, byes
@Test func aReplayGetsAColumnOfItsOwn() { #expect(replayed.columns.suffix(2).map(\.label) == ["Grand final", "Grand final replay"]) }
@Test func aRoundRobinHangsFromTheTop() { #expect(Set(robinTops) == [52] && robin.arrows.isEmpty && robin.rests.count == 5) }
@Test func anUnknownFormatIsDrawnByRound() { #expect(swiss.columns.count == 3 && swiss.arrows.isEmpty) }
```

The ids and labels above were printed by running `tournament.py` itself. `cupDouble` is the 8-entrant fixture, `cupDoubleByes` is `double5`, and `replayed` has a hand-made `F2-1`.

- [ ] **Run**: does not compile. **Implement.** Page padding 5.2 / 1.6 / 1.2 rem. In an elimination, a column of `n` cards in a row `H` high (the tallest column) leaves `(H − n·card − (n−1)·gap) / n` between cards beyond the gap, half of it before the first. Double: title 0.4 above, 2.8 high, 4.4 below, then a 1.2 gap; the same again under the winners' row. A row's middle is `0.4 + 1.6 + 1.9` rem below the card's top for the first player and 4.4 more for the second. Arrow: `x1` = the card's middle, `x2` = next card's left − 9, `r = min(10, |dy|/2, span/5)`, turn at `right + 0.4·span`; straight under 1 point. Next match: the same bracket one round on, or from the last winners' round into the final.

The web's cards grow with their text; ours are 11.6 rem high (0.8 border, 2.6 padding, two rows of 3.8, 0.6 between), so nothing has to be measured first.

- [ ] **Run** `--filter BracketLayoutTests`: pass. **Commit** `feat: lay out all three brackets`

---

### Task 5: The rounds, and what has changed

**Files:** Create `GolfCore/Logic/BracketRounds.swift`, `BracketChange.swift`. Test `GolfCoreTests/BracketRoundsTests.swift`, `BracketChangeTests.swift`.

**Interfaces:** Consumes Task 4. Produces

```swift
public struct BracketRounds: Equatable, Sendable {
    public struct Item: Equatable, Sendable { public let number: Int, label, short: String }
    public init(_ cup: Tournament);  public let items: [Item]
    public private(set) var current: Int
    public static func isNeeded(content: CGFloat, viewport: CGFloat, rounds: Int) -> Bool
    public mutating func pick(_ index: Int)                                   // stays until `takenByHand`
    public mutating func takenByHand()
    public mutating func scrolled(to x: CGFloat, viewport: CGFloat, layout: BracketLayout, unit: CGFloat)
    public mutating func update(_ cup: Tournament) }                          // keeps `current`; another tournament starts at 0
public struct BracketChange: Equatable, Sendable {
    public enum Step: Equatable, Sendable { case hop(match: String), pop(match: String, place: Int), crown(match: String, place: Int)
        case fade(match: String, place: Int), arrive(match: String, place: Int), draw(arrow: String) }
    public static func steps(from old: Tournament?, to new: Tournament) -> [Step] }
```

- [ ] **Write the failing tests** (tournament.js:498-530, 557-600, 697-768)

```swift
#expect(rounds(double).items.map(\.short) == ["Quarters", "Semis", "Final", "Grand"] && rounds(single).items.last?.short == "Finals")
#expect(rounds(replayed).items.count == 4)                                 // the replay shares `Grand`; `current` never passes the last item
#expect(rounds(robin).items.map(\.short) == ["One", "Two", "Three", "Four", "Five"] && rounds(robin).items[0].label == "Round 1")
#expect(!BracketRounds.isNeeded(content: 401, viewport: 400, rounds: 3) && BracketRounds.isNeeded(content: 402, viewport: 400, rounds: 3))
// single of 8, unit 10, viewport 400: scrolled to 160 → 0; 170 → 1; 550 (within 4 of the end) → 2
@Test func aTappedRoundStaysLit() { … rounds.pick(2); rounds.scrolled(to: 170, …); #expect(rounds.current == 2); rounds.takenByHand(); rounds.scrolled(to: 170, …); #expect(rounds.current == 1) }
@Test func theRoundIsKeptAsTheTournamentMovesOn() { … #expect(rounds.current == 1) }
@Test func aFinishedMatchMovesFiveThings() {
    #expect(steps(before, after) == [.hop(match: "W1-1"), .crown(match: "W1-1", place: 0), .fade(match: "W1-1", place: 1), .arrive(match: "W2-1", place: 0), .draw(arrow: "W1-1")]) }
@Test func aScoreThatMovesPops() { … #expect(steps == [.pop(match: "W1-1", place: 0)]) }
@Test func theFirstLookMovesNothing() { #expect(BracketChange.steps(from: nil, to: after).isEmpty) }
```

- [ ] **Run**, **implement**, **run** `--filter "BracketRoundsTests|BracketChangeTests"`. **Commit** `feat: know the round in view, and what moved`

---

### Task 6: `TournamentStore`

**Files:** Create `GolfAPI/Stores/TournamentStore.swift`. Test `GolfAPITests/TournamentStoreTests.swift`.

**Interfaces:** Consumes Task 1, `SessionStore`, `ManualClock`. Produces

```swift
@MainActor @Observable public final class TournamentStore {
    public enum Question: Equatable, Sendable { case leave, award(match: String, place: Int) }
    public enum Ending: Equatable, Sendable { case gone, left }
    public init(id: String, client: any APIClient, session: SessionStore, clock: any Clock<Duration>, notify: @escaping (String) -> Void)
    public private(set) var view: Tournament?;  public private(set) var isBusy: Bool;  public private(set) var armed: Question?
    public var onReady: ((_ tableID: String) -> Void)?;  public var onEnd: ((Ending) -> Void)?
    public func take(_ view: Tournament)                       // an answer from hosting, or from an accepted invitation
    public func setActive(_ active: Bool) async                // the page is on screen and the app in front
    public func join(viaLink: Bool) async;  public func start() async;  public func remove(_ entrant: String) async
    public func ask(_ question: Question) async                // the first tap arms it, the second does it; a host alone in the lobby leaves at once
    public var canLeave: Bool { get }                          // live, entered, not out, not withdrawn (tournament.js:485)
}
```

- [ ] **Write the failing tests**

```swift
@Test func itAsksEveryTwoSecondsAfterAnAnswer() async { … #expect(await server.log.count == 1); await clock.advance(by: .milliseconds(1999)); #expect(await server.log.count == 1); await clock.advance(by: .milliseconds(1)); #expect(await server.log.count == 2) }
@Test func aFinishedOneIsAskedForOnlyWhileItTakesEmotes() async { … #expect(await server.log.count == 1) }      // cupDoubleDone without `emotes`
@Test func nothingIsAskedInTheBackground() async { … #expect(await server.log.count == 1) }
@Test func aForgottenTournamentEndsThePageOnce() async { … #expect(said == ["That tournament is no longer available."] && endings == [.gone]) }   // 404 twice in a row
@Test func aLostConnectionKeepsThePageAndTriesAgain() async { … #expect(said == ["Can't reach Golf. Check your connection."] && store.view != nil && endings.isEmpty) }   // said once however long it lasts
@Test func anOlderAnswerDoesNotUndoStart() async { … #expect(store.view?.status == .live) }                    // GET held, POST start answered, GET released with "open"
@Test func leavingIsAskedTwice() async { await store.ask(.leave); #expect(await server.log.isEmpty && store.armed == .leave); await store.ask(.leave); #expect(await server.log == ["POST api/tournaments/cup/leave"] && said == ["You left the tournament."] && endings == [.left]) }
@Test func aQuestionLapsesAfterFourSeconds() async { … await clock.advance(by: .seconds(4)); #expect(store.armed == nil) }
@Test func anotherQuestionTakesItsPlace() async { await store.ask(.leave); await store.ask(.award(match: "W1-1", place: 0)); #expect(store.armed == .award(match: "W1-1", place: 0)) }
@Test func aHostAloneClosesTheLobbyAtOnce() async { await store.ask(.leave); #expect(said == ["Tournament closed."] && endings == [.left]) }
@Test func aHostWithGuestsIsAskedFirst() async { await store.ask(.leave); #expect(await server.log.isEmpty && store.armed == .leave) }    // Question 1
@Test func aRefusalIsToldAndThePageStays() async { … #expect(said == ["A tournament holds up to 32 players."] && !store.isBusy) }
@Test func twoTapsStartItOnce() async { … }
```

- [ ] **Run**: does not compile. **Implement.** Every request takes a number; an answer older than the last button's is dropped. Unlike the web, which leaves the page on any failure, only `404` ends it (P0: every wait has a way out; a train tunnel is not the end of a tournament). `onReady` fires on every view with `you.tableID`; Task 7 decides whether to go.
- [ ] **Run** `--filter TournamentStoreTests`: pass. **Commit** `feat: keep a tournament's page up to date`

---

### Task 7: To your match, and back to the bracket

**Files:** Create `GolfAPI/App/AppModel+Tournament.swift`. Modify `AppModel.swift`, `Router.swift`, `GolfCore/Logic/ResultWords.swift`. Test `GolfAPITests/TournamentFlowTests.swift`, `GolfCoreTests/ResultWordsTests.swift`.

**Interfaces:** Consumes Task 6, `AppModel.enter(_:)`, `.giveUpSeat()`, `PresenceStore`, `Endpoint.state(_:)`. Produces

```swift
public enum TournamentOrigin: Sendable { case watch, friends, history }                      // web `tournamentBack`
extension AppModel {
    public private(set) var tournament: TournamentStore? { get }
    public func openTournament(_ id: String, from origin: TournamentOrigin, viaLink: Bool = false) async
    public func backFromTournament() async                       // .watch → the Watch tab, .friends → .openTables, .history → .history
    public func followTournament() async                         // after every presence update and every page answer
    public func playYourMatch() async                            // the page's own button: goes even if already entered once
    public func returnToBracket() async }                        // from the results
// ResultWords gains: public enum Extra: Equatable, Sendable { case none, bracket(label: String) };  public let bracket: Extra
```

- [ ] **Write the failing tests** (tournament.js:84-110; board.js:3600-3652)

```swift
@Test func aReadyMatchIsEnteredOnce() async {                    // presence and the page both report T9
    #expect(await count("GET api/lobbies/T9/state") == 1 && app.router.route == .table && said == ["Golf Tournament · Quarterfinal"]) }
@Test func goingBackToTheBracketDoesNotSendYouInAgain() async { await app.returnToBracket(); await presence.poll(); #expect(app.router.route == .tournament("cup")) }
@Test func playYourMatchAlwaysGoes() async { … #expect(app.router.route == .table) }
@Test func theNextMatchIsEnteredToo() async { … #expect(app.table?.table.id == "T12") }
@Test func comingBackFromTheBackgroundGoesAtOnce() async { … }   // setActive(true) → presence asked at once → /state → table
@Test func aMatchThatCannotBeOpenedIsNotToldAndIsTriedAgain() async { … #expect(said.isEmpty && await count("GET api/lobbies/T9/state") == 2) }
@Test func openSheetsCloseFirst() async { … }                    // AppModel's `onOpenTable` hook, which RootView uses to dismiss sheets and dialogs
@Test func openingAPageLeavesAWatchedTableAndKeepsASeat() async { … #expect(await server.log.contains("POST api/lobbies/T1/leave") == false) }
@Test func backGoesWhereYouCameFrom() async { #expect(back(from: .friends) == .openTables && back(from: .history) == .history && backTab(from: .watch) == .watch) }
// ResultWords: a match over with the table closed → main nil, bracket(label: "Back to the bracket"); still open, or watching → bracket(label: "Return"), main nil
@Test func aTableThatIsStillNeededIsNotGivenUp() async { … }     // series not over: returnToBracket keeps the seat; closed: POST leave behind the page
```

- [ ] **Run**, **implement**, **run** `--filter "TournamentFlowTests|ResultWordsTests"`. A tournament's table has no `Rematch` and P4's `requeue` stays nil for it. Leaving mid-match asks P3's question, then lands on the bracket, not home.
- [ ] **Commit** `feat: go to your match, and back to the bracket`

---

### Task 8: Emotes in a tournament

**Files:** Create `GolfCore/Logic/TournamentEmotes.swift`. Modify `TournamentStore.swift`. Test `GolfCoreTests/TournamentEmotesTests.swift`, `GolfAPITests/TournamentStoreTests.swift`.

**Interfaces:** Consumes `Emote`, `EmoteCatalog`. Produces `TournamentEmotes` with `shown: [String: Bubble]` (`Bubble { emote: Emote, sequence: Double, startedAt: Double }`), `take(_:at:)`, `say(_:from:at:)`, `withdraw(from:)`, `expire(at:)`; `TournamentStore.emotes`, `.emote(_ id: String) async`, `.canEmote: Bool`.

- [ ] **Write the failing tests** (tournament.js:350-422, 828-869)

```swift
// first seen at 10 with age 1.2 → startedAt 10, gone at 14.1; with age 3 → startedAt 7, gone at 11.1 (already past 2.5 s)
// the same sequence again → unchanged; a later one → starts over
// an emote this app does not know is left out; `emotes` nil → nothing is shown and canEmote is false
@Test func yourOwnShowsAtOnceWhenItIsOver() async { … #expect(store.emotes.shown["e1"]?.emote.id == "luck") }     // while the request is held
@Test func aRefusedOneIsTakenBack() async { … #expect(store.emotes.shown.isEmpty && said == ["Emotes are for the lobby and for once the tournament is over."]) }
@Test func onlyEntrantsMaySpeak() { #expect(!visitor.canEmote && !entrantWhilePlaying.canEmote && entrantInLobby.canEmote) }
```

- [ ] **Run**, **implement** (4000 ms each, taken down at 4100), **run**. **Commit** `feat: emotes in the lobby and at the end`

---

### Task 9: Hosting

**Files:** Create `GolfCore/Logic/TournamentDraft.swift`. Modify P3's `SetupDraft.swift`, `SetupPage.swift`, `AppModel.submitSetup()`, P4's `OpenTablesView.swift` (`Host a Tournament`, `trophy.fill`, p4). Test `GolfCoreTests/TournamentDraftTests.swift`, `GolfAPITests/TournamentFlowTests.swift`, pictures of both steps.

**Interfaces:** Consumes `SetupDraft`. Produces

```swift
public struct TournamentDraft: Equatable, Sendable {
    public var name = "Golf Tournament";  public var format = Tournament.Format.single          // name: 48 letters at most
    public var seeding = TournamentSeeding.random;  public var fill = TournamentFill.byes;  public var isRanked = false
    public var formatHint, fillHint, rankedInfo: String { get }
    public static func lengthHint(_ style: SetupDraft.Style, _ length: Int) -> String
    public func finishesOnFirstStep(hasProfile: Bool) -> Bool }                                 // Ranked, and the profile is chosen
// SetupDraft gains: public var tournament: TournamentDraft?   (nil: a table);  public var starters: [StartPolicy] { get }
```

- [ ] **Write the failing tests** (app.js:2772-2865, 3062, 3300-3327; D2 §13.1)

```swift
#expect(TournamentDraft.lengthHint(.wins, 1) == "Every match-up: one game. The lowest score wins.")
#expect(draft(.roundRobin, .byes).fillHint == "With an odd number of players, one player sits out each round.")
#expect(draft(.double, .ai).fillHint == "Empty places in the bracket go to CPU opponents, who can advance and win.")
#expect(draft(ranked: true).rankedInfo == "Matches between players count toward MMR, and are played on House rules. Matches against a CPU never count.")
#expect(setup.starters.contains(.host) == false && setup.starters.contains(.guest) == false)    // app.js:3062, not in D2
#expect(ranked.finishesOnFirstStep(hasProfile: true) && !ranked.finishesOnFirstStep(hasProfile: false) && !plain.finishesOnFirstStep(hasProfile: true))
@Test func rankedIsPlayedOnHouseRules() async { … #expect(body["house_rules"] as? Bool == true && body["first"] as? String == "random") }
@Test func hostingOpensItsLobby() async { … #expect(await server.log.last == "POST api/tournaments" && app.router.route == .tournament("cup")) }
@Test func aRefusalKeepsTheChoices() async { … #expect(said == ["Leave your current tournament before hosting another."] && app.router.route == .setup(.rules)) }
```

- [ ] **Run**, **implement**, **run**. **Draw** the fields in the web's order (app.js:2841-2860), heading `Host a Tournament`, button `Create Tournament`. **CI**. **Commit** `feat: host a tournament`

---

### Task 10: The lobby

**Files:** Create `TournamentPage.swift`, `TournamentLobby.swift` in `GolfFeatures/Tournament/`. Modify `RootView.swift`, P4's `InviteDialog.swift`, `WebLinks.swift` (`tournament(_ id:)`), `PresenceStore.swift` (`invite(_:toTournament:) async -> Bool`). Test `GolfAPITests/WebLinksTests.swift`, `InvitationTests.swift`, pictures.

**Interfaces:** Consumes Tasks 2, 6, 7, 8, `EmoteTray`. Produces `TournamentPage(store:onBack:)`; `InviteTarget { case table(String), tournament(String) }` on `InviteDialog`.

- [ ] **Failing tests:** `links.tournament("cup").absoluteString == "https://golf.test/golf/tournament/cup"`; `invite(_:toTournament:)` → `POST api/tournaments/cup/invite` with `player_id`, and 409 `This tournament is not taking players.` is told; `Router.link` reads `…/tournament/cup` as `.page(.tournament("cup"))`.
- [ ] **Run**, **implement**, **run**.
- [ ] **Draw** D2 §13.3 (tournament.js:163-204): loading `Loading the tournament…` with Back; name and pills; the link with `Copy` for entrants; a row each in seat colour `index % 8` by joining order, the host's `Remove {name}` acting at once; `Invite a Player` and `Start Tournament`; or `Waiting for the host…` with `Leave` / `Sure?`; or `Join Tournament` with the avatar wheel until a profile is chosen. The host's Back is `ask(.leave)`, and reads `Sure?` while armed; everyone else's goes to Play with Friends and leaves nothing. The rules chip beside the pills opens P3's rules sheet. The Invite dialog for a tournament has no friends-away part and the hint of app.js:1397. The chat button in your own row opens `EmoteTray` with no mute. VoiceOver: a row is one element, `Ada, Host, 1,042 MMR`; Start says why it is off.
- [ ] **CI**: pictures of host alone, host of three, entrant, visitor, full. **Commit** `feat: the tournament lobby`

---

### Task 11: The bracket on screen

**Files:** Create `BracketView.swift`, `MatchCard.swift`, `RoundBar.swift` in `GolfFeatures/Tournament/`; `RoughEdge.roughLine(_ pathData: String) -> String` in `GolfCore/Logic/RoughEdge.swift`. Test `GolfCoreTests/RoughEdgeTests.swift`, `GolfDesignSnapshotTests/BracketSnapshotTests.swift`.

**Interfaces:** Consumes Tasks 2–5. Produces `BracketView(cup: Tournament, canWatch: Bool, onOpen: (MatchCardWords.Opens) -> Void)`. `canWatch` is false until P6's `AppModel.watch(_:)` is in; somebody else's match is then not a button.

- [ ] **Failing test:** `roughLine` of `M0 0 H40` keeps both ends where they were, moves some point between by more than 0 and none by more than the grain's amplitude, and gives the same answer twice (tournament.js:667-692; octave seeds 11, 13, 17, 19).
- [ ] **Run**, **implement**, **run** `--filter RoughEdgeTests`.
- [ ] **Draw.** One horizontal `ScrollView` the width of the screen; arrows in a `Canvas` under the cards: 8.5 points of paper, then 3.5 of the winner's colour. Titles stay at the left edge as the rows pass. It snaps to columns (`scrollTargetBehavior(.viewAligned)`), and is centred when it fits. Vertical scrolling belongs to the page. The round bar floats at the foot while the bracket is taller than the screen and is hidden unless `isNeeded`. `BracketChange.steps` drives the motion of D2 §13.5: hop 1 → 1.05 → 1 in 520 ms, score to 1.35, trophy after 150 ms in 700, a new player from −1.4 rem after 350 ms in 480, an arrow after 200 ms in 600, its head at 760. None of it with Reduce Motion.
- [ ] A new view while a finger is down changes the cards in place and leaves the scroll offset alone; a view keyed by match id, never by index, is what does it.
- [ ] VoiceOver: a column is a container named by its round; a card reads `Semifinal. Live, game 2. Ada 1, Grace 0.` and is a button when it opens, `Go to your match` or `Watch`. Not opened by the drag that scrolls.
- [ ] **CI**: pictures at 402 × 874 and 1194 × 834 of single 8, double 8 half played and finished, robin 5, single 32, in Original and Focus. Compare with the demo tournaments of a debug server in a browser at the same size. **Commit** `feat: draw the bracket`

---

### Task 12: The dashboard and standings

**Files:** Create `TournamentDashboard.swift`, `StandingsCard.swift`, `HostTools.swift` in `GolfFeatures/Tournament/`. Test pictures; `GolfAPITests/TournamentStoreTests.swift`.

**Interfaces:** Consumes Tasks 2, 3, 6, 8, 11.

- [ ] **Failing tests:** `awardingAsksTwice`: `ask(.award(match: "W1-1", place: 1))` twice → `POST api/tournaments/cup/matches/W1-1/award` with `{"winner": 1}`; a refusal says `That match cannot be awarded.` and asks for the view again. `leavingIsOfferedOnlyWhileYouArePlaying`: `canLeave` is false for a visitor, once finished, once out, once withdrawn.
- [ ] **Run**, **implement**, **run**.
- [ ] **Draw** D2 §13.4, 13.6–13.9 (tournament.js:458-495, 423-457): progress line, the winner's banner, `Your match is on.` with `Play your match`, the bracket, `Standings`, `Host tools` closed in a `Collapse` with `{name} wins` / `Sure? {name} wins`, `Leave`. The status word is hidden up to 480 points wide and stays in the VoiceOver label. A row's status opens the match. The banner is announced once, when the tournament ends on screen, with the `win` haptic if it is yours.
- [ ] **CI**: pictures in play, out, finished with and without a winner, host tools open. **Commit** `feat: the tournament's dashboard, standings and host tools`

---

### Task 13: Finding one: invitations, rows and links

**Files:** Create `GolfFeatures/Tournament/TournamentRows.swift`. Modify `PresenceStore.swift`, `AppModel+People.swift`, `LobbyStore.swift`, `SocialPill.swift`, `OpenTablesView.swift`; from P5 `HistoryStore.swift` and `MatchHistoryPage.swift`, from P6 `WatchStore.swift` and `WatchTab.swift`. Test `GolfAPITests/InvitationTests.swift`, `LobbyStoreTests.swift`.

**Interfaces:** Consumes Tasks 1, 2, 7. Produces `TournamentRowView(row:onOpen:)`, `LobbyStore.tournaments: [TournamentRow]`.

- [ ] **Write the failing tests.** Replace P4's `tournamentInvitationsWaitForP7`:

```swift
@Test func aTournamentInvitationIsShown() async throws { #expect(store.card == .invitation(invitation)) }
@Test func acceptingOpensTheLobbyFromPlayWithFriends() async throws {
    #expect(await server.log.contains("POST api/invitations/i1/respond") && app.router.route == .tournament("cup"))
    await app.backFromTournament(); #expect(app.router.route == .openTables) }                   // app.js:5308-5312
@Test func acceptingAsksBeforeLeavingATable() async throws { … }                                  // stays → nothing sent, the pill stays
@Test func openOnesAndYourOwnStandAboveTheTables() async { #expect(lobby.tournaments.map(\.id) == ["open", "mine-live"]) }   // app.js:3455
@Test func aListThatFailsHidesOnlyItself() async { … #expect(lobby.tables?.count == 5 && lobby.tournaments.isEmpty && said.isEmpty) }
```

- [ ] **Run**, **implement**, **run**. The pill: `Tournament invite!`, `{host} · {name}`, then `TournamentWords.invitation`.
- [ ] **Draw** the rows (tournament.js:20-60). A link opens the page with `viaLink: true`, so joining says so.
- [ ] **Joins with P5 and P6.** Each is its own commit, made by whichever plan lands second; nothing stands in before that.
  - *P5 Task 3:* `HistoryStore.finishedTournaments: [TournamentRow]?`, asked for with the first page of `.tournament` (`GET api/tournament-history`, 50 at most) and shown above its matches; opens `from: .history`. Test: `aFailedListOfTournamentsStillShowsTheMatches`; the empty line `No tournament has finished yet.` shows only when both are empty (app.js:4406-4408).
  - *P6 Task 6:* `WatchStore.tournaments: [TournamentRow]`, loaded beside the games; only live ones. The section `Tournaments` / `Golf tournaments being played right now!` stands first and is left out when empty (tabs.js:2352-2369). The card is `TournamentWords.watchCard`, its corner P6's `Live`-for-90-seconds rule on `activeAt`; it opens `from: .watch`. Then `canWatch` is true.
  - *P5 Task 8:* a standings row opens `Route.profile`.
- [ ] **CI**, **Commit** `feat: find a tournament, or be invited to one`

**Amendments** ([gap ledger](../specs/2026-12-25-web-parity-gaps-design.md)):

- **RC-4** (D2 §6.2): when history holds both, finished tournaments come first and the matches follow under the title `Tournament Matches`. Test: `historyTitlesTheMatchesUnderTournaments`.

---

### Task 14: Played for real

**Files:** Create `GolfAPITests/LiveTournamentTests.swift`. Modify `GolfUITests/PlayTests.swift`, `docs/ios-port/ROADMAP.md`, `PARITY.md`.

- [ ] **Step 1: Live tests** in a suite of their own, `.timeLimit(.minutes(10))`, on `Device`s against a local debug server:
  - `aDoubleEliminationOfEightEnds`: two devices and six CPU, best of 1. Both devices only follow `followTournament` and play the first reachable move. Expect a champion, both devices back on `.tournament`, and each match entered once.
  - `aRobinOfThreeSitsEveryoneOutOnce`; `aRankedOneMovesRatings` (seeded `ada`, `grace`); `aHostEndsAStuckMatch` (one device stops playing; award; the other is told `This match is over…` by the server); `aLeaverForfeitsTheRest`; `theHostClosingTheLobbyFreesEveryone`.
- [ ] **Step 2: Run** `GOLFBOT_URL=http://127.0.0.1:8000/golf/ GOLFBOT_ACCOUNTS=<file> swift test --package-path GolfKit --filter LiveTournamentTests`. Expected: PASS.
- [ ] **Step 3: One app and one web player** (DESIGN M8's exit). With `GOLFBOT_WEB_PARTNER=1` the first test prints the lobby's address, waits up to five minutes for a person to join from a browser on this PC, and lets CPU opponents fill the rest. Run it once by hand and write down what was seen on both sides.
- [ ] **Step 4: UI test** `testHostingATournament`: host with CPU opponents, start, get taken to the match, play it to its end with P1's `Player`, `Return`, scroll the bracket to the last round, a picture at each stop. Push. Expected: "Plays in the simulator" passes.
- [ ] **Step 5:** Update `ROADMAP.md` and `PARITY.md` with what was run and seen, and these intended differences: a lost connection does not close the page (Task 6); cards of one height (Task 4). **Commit** `test: tournaments from hosting to the final`

## Blocked or deferred

- **A tournament link that opens the app** instead of the website: needs the server's S5 and an Apple team (P8). The route works today from inside the app and from tests.
- **Being told of a match while the app is closed:** the server sends no such notification on the web either. Forfeit after 180 s is the server's rule.
- **The feel of dragging a 32-player bracket and its frame rate:** needs an iPhone.
- **Profiles from the standings, Tournament History, watching somebody's match and the Watch tab's `Tournaments` section:** need P5 and P6 in; the joins are in Task 13.

Nothing else here waits for an account, a deploy or Spencer.

## Questions

1. **The host's Back closes an open lobby for everyone, with no question** (tournament.js:195). On a phone, Back is easy to hit by mistake. *Planned: as the web when the host is alone; `Sure?` on the first tap once anybody else has joined.*
