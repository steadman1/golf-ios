# P3 Home, Menus, Solo Play and the Tutorial Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A newcomer opens Golf, is welcomed, learns in the Tutorial, and then plays Solo from a full home screen, with every menu, setting, sheet and result the web has for one player.

**Architecture:** Decisions are plain values in `GolfCore/Logic`. Stores, `AppModel` and `Router` are in `GolfAPI`. Both build and test on Windows. `GolfDesign` gets the missing shared components, `GolfTable` what stands over the table, `GolfFeatures` one folder of views per screen. A view shows what a value says and tells a store what was tapped. It decides nothing.

**Tech Stack:** Swift 6, Observation, SwiftUI, Swift Testing.

**Spec:** [DESIGN](../../ios-port/DESIGN.md) M4; appendices B §5, I, D1 §6–12, D2 §10–12, G §1–8, E §1, C1 §10, C2 §9–10. Web line numbers are of GolfBot `5b0f48f`, read for this plan; where the appendix differs, the source wins.

## Global Constraints

All of [the master plan](2026-12-24-p0-remaining-features.md): its constraints, "Where things go", "Names fixed here". Needed most here:

- Nothing fails silently: a toast with the server's `detail` or `APIError.message`. Every wait has a way out.
- Copy is the web's, word for word. The only new words are in "Stand-ins", and the button `Try again` where the web says to refresh the page.
- Sizes are the web's rem through `Unit`; colours come from `Theme`. New files go in `GolfKit`, never in `Golf/`.
- Commits go to `alex-qwen` and end with `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`.

**Checking.** *Windows*: `swift test --package-path GolfKit --filter <Suite>`, seen to fail before the code and pass after it. *CI*: push, then read the pull request's "Swift tests" job (`GolfDesignTests`) or "App build and snapshots" job (pictures). A picture is accepted by comparing it with the web screen; its reference image is committed with the task.

**In the tests below,** `practice[8]` is the ninth table in `Fixtures/snapshots/practice.json`; `server.log` is `FakeTransport.log`; `said` is every message `notify` was given. `…` in a test body is the set-up its name describes.

## Review Focus

1. **A guest in the middle of Practice starts the Tutorial.** They are asked first, and staying keeps the seat and starts nothing. (Task 22)
2. **An account's older settings arrive after the Tutorial was finished on this phone.** The larger `tutorial` stands. (Task 1)
3. **iOS closes the app on Tutorial step 7, while Golfbot is held.** The coach resumes there, and Golfbot is still let go. (Task 20)
4. **A tab is swiped past half-way and back in one drag.** The bar returns to the first tab, and nothing opens twice. (Task 8)
5. **The next game starts while the results are still being read.** A tap on them sends no second `nextRound`. (Task 18)

## Consumed from P1 and P2

| Name | Used as |
|---|---|
| `AppModel` with `launch`, `start()`, `table`, `isOpening`, `playSolo()`, `resumeTable()`, `leaveTable()`; `Router.show(_:)`; `RootView`, `HomeView` (P1) | Extended, not renamed. P1's `.home` and `.table` stay |
| `ResultWords` with `big`, `small`, `match`, `tiles`, `main` (P1) | Used as it is. Only `ResultsView`'s inside is replaced (Task 18) |
| `TableView`, `TableLayout.placement(of:)`, `Destination`, `TapRules`, `TableSpot` (P1, P2) | The coach's boxes come from the layout; taps and destinations are filtered by `TableStore.allows` (Task 20) |
| Every web kind on `Haptics` (P2 Task 17) | `snap`, `lose`, `win`, `tie`. The first task here that needs a missing one adds it |
| `TableMotion.restsIn(at:)`, ms until the table is at rest (P2 Task 6) | `ResultsHold` (Task 17) |
| `EffectParser.symbol(for:)` and `.parts(of:)` (P2 Task 7) | `RuleBook.icon` returns the first; `RulesSheetContent.split` makes its `Row` from the second. Neither table is written twice |

Leave prompts and `AppModel.giveUpSeat()` are built here, in Task 16; P4 to P7 use them.

## Stand-ins until later plans land

| Place | Until then | Replaced by |
|---|---|---|
| Flags, Watch, Aces | The tab's title and a `c-fw` panel: `This part of Golf is on the website for now.`, button `Open on the website` → `<server>/flags`, `/watch`, `/aces` | P5, P6, P5 |
| You | Title, name field and avatar wheel, both working | P5 |
| Play | No Daily Puzzle section, no Friends box | P6, P4 |
| Start a Game | Only the modes in `StartGame.offered`: `resume`, `friends`, `solo` | P4, P6 widen the set |
| Play with Friends | Title and `Host a Table`, whose `Players` offers only `Solo` | P4 |
| `Match history` in Settings | The Play tab's card as a page, all matches | P5 |
| A guest leaving Practice | [RS-14] The web's own prompt without its `Sign in` button: `Sign in to keep your streak`, `Save your streak by signing in, otherwise it will be lost.`, `Leave` and `Keep playing` | P5 Task 15: the `Sign in` button |
| Notifications → Preferences | Rows dimmed under `Notifications can't be sent to this device yet. They're all kept in History.` | P8 |
| Invite, tournament and profile links | Home, and the toast `Open this link on the website for now.` | P4, P7, P5 |

## File structure

```
GolfCore/Models/  Catalog  Notifications  MatchSummary
GolfCore/Logic/   Preferences RuleBook WhatsNew AgoWords TabTitle HomePager NavBarLayout StartGame SettingsRows
                  SetupDraft AvatarWheel LeaveQuestion ResultsHold ResultLetters ChartScale
                  RulesSheetContent TableMenu Coach CoachWords LessonWords CoachBubble WelcomeRule
GolfAPI/Stores/   PreferencesStore CatalogStore HomeStore NotificationsStore CoachStore    GolfAPI/App/ (extended)
GolfDesign/       Controls/ and Overlays/: the missing sections of B §5
GolfTable/        Results/ RulesSheet/ TableMenu/ Coach/ VoidOfferDialog
GolfFeatures/     Home/ Pages/ Settings/ Notifications/ Setup/ Dialogs/ Welcome/
```

---

### Task 1: Preferences, by the web's keys

**Files:** Create `GolfCore/Logic/Preferences.swift`; modify `GolfCore/Models/JSONValue.swift` (`Encodable`). Test `GolfCoreTests/PreferencesTests.swift`.

**Interfaces:** Produces
```swift
public struct Preferences: Equatable, Sendable {
    public enum Key: String, CaseIterable, Sendable {
        case contrastCards, autoQueue, autoAccept, confirm, hideTips, showOdds, reduceMotion, haptics
        case raceIntroHidden, draftIntroHidden, bonanzaIntroHidden, fogIntroHidden
        case alerts, turnAlerts, queueAlerts, casualAlerts, recordAlerts, inviteAlerts, challengeAlerts, dropAlerts
        public static let alertKinds: [Key]; public var staysOnDevice: Bool    // the last 7; the last 8 (ui.js:447)
    }
    public init(); public init(stored: String); public var stored: String { get }    // the text under `golf-prefs`
    public subscript(key: Key) -> Bool { get set }
    public var theme: ThemeID; public var tutorial: Int
    public var padDrag, patchSeen, puzzleIntroHidden, deck, puzzleAddons, emoteFaces, emoteWords: String
    public var forAccount: [String: JSONValue] { get }
    public mutating func adopt(_ saved: [String: JSONValue]); public mutating func toggleAlert(_ key: Key)
}
```
- [ ] **Failing tests** (defaults ui.js:341-374; migrations :406-431; adopting :465-476; alerts app.js:2128-2151)
```swift
@Test func startsAsTheWebDoes() {
    let new = Preferences()
    #expect(new.theme == .golf && new[.confirm] && new[.autoAccept] && new[.showOdds] && new[.haptics] && new[.dropAlerts])
    #expect(!new[.autoQueue] && !new[.alerts] && !new[.fogIntroHidden])
    #expect(new.emoteWords == "luck,thanks,oops,wow,save,ofc,tempo,ranked,wellplayed")
}
@Test func settingsNeverChosenGoBackToTheDefault() {
    let old = Preferences(stored: #"{"autoQueue":true,"emoteWords":"luck,thanks,oops,wow,save"}"#)
    #expect(!old[.autoQueue] && old.emoteWords == Preferences().emoteWords)
    #expect(Preferences(stored: #"{"autoQueue":true,"autoQueueChosen":true}"#)[.autoQueue])
}
@Test func oldAlertSwitchesTurnTheMainOneOn() {
    let one = Preferences(stored: #"{"turnAlerts":true}"#), none = Preferences(stored: #"{"turnAlerts":false}"#)
    #expect(one[.alerts] && one[.turnAlerts] && !one[.queueAlerts])
    #expect(!none[.alerts] && none[.turnAlerts] && none[.queueAlerts])
}
@Test func unknownSettingsAreKept() {
    let again = Preferences(stored: Preferences(stored: #"{"later":"x","theme":"lava"}"#).stored)
    #expect(again.theme == .golf && again.forAccount["later"] == .string("x") && again.forAccount["theme"] == .string("lava"))
}
@Test func brokenTextGivesTheDefaults() { #expect(Preferences(stored: "{") == Preferences()) }
@Test func anAccountNeverUndoesTheTutorial() {
    var mine = Preferences(stored: #"{"tutorial":100,"alerts":true}"#)
    mine.adopt(["tutorial": .int(40), "alerts": .bool(false), "autoQueue": .bool(true), "theme": .string("night"), "odd": .int(1)])
    #expect(mine.tutorial == 100 && mine[.alerts] && !mine[.autoQueue] && mine.theme == .night && mine.forAccount["odd"] == nil)
}
@Test func onlyPortableSettingsGoToTheAccount() {
    var mine = Preferences(); mine[.autoQueue] = true
    #expect(mine.forAccount["autoQueueChosen"] == .bool(true) && mine.forAccount["alerts"] == nil)
}
@Test func turningAlertsOnWithEveryKindOffTurnsAllOn() {
    var mine = Preferences(); for kind in Preferences.Key.alertKinds { mine[kind] = false }
    mine.toggleAlert(.alerts); #expect(mine[.alerts] && Preferences.Key.alertKinds.allSatisfy { mine[$0] })
}
```
- [ ] **Implement** over one `[String: JSONValue]`, every property computed from it, so unknown keys survive. *Windows* `PreferencesTests`. Commit `feat: preferences by the web's keys and migrations`.

### Task 2: PreferencesStore and the account hook

**Files:** Create `GolfAPI/Stores/PreferencesStore.swift`; modify `Endpoint.swift`, `Session.swift`, `AppModel.swift`, `RootView.swift`, and the eight `accessibilityReduceMotion` reads in `GolfDesign`. Test `GolfAPITests/PreferencesStoreTests.swift`.

**Interfaces:** Consumes `Preferences`, `DeviceStorage`, `ThemeLock`. Produces
```swift
// Session gains `public let preferences: [String: JSONValue]?` (server.py:2397)
extension Endpoint where Response == Acknowledgement {
    public static func savePreferences(_ values: [String: JSONValue]) -> Self    // POST api/account/preferences
    public static func clock(zone: String) -> Self }                            // POST api/clock
@MainActor @Observable public final class PreferencesStore {
    public init(storage: any DeviceStorage, client: any APIClient, clock: any Clock<Duration> = ContinuousClock())
    public private(set) var values: Preferences; public private(set) var earnedThemes: [String]   // from `golf-flags`, which P5 writes
    public let isNewHere: Bool             // settled in `init`, before anything is written
    public var theme: ThemeID { get }      // the one drawn
    public func change(_ edit: (inout Preferences) -> Void)
    public func sync(with session: Session) }   // at launch; P5 calls it after signing in or out
// GolfDesign: EnvironmentValues.reducesMotion, true for the system's setting or `.reduceMotion`
```
- [ ] **Failing tests** (E §1.6; tabs.js:1694)
```swift
@Test(arguments: ["golf-welcomed", "golf-name", "golf-avatar", "golf-prefs", "golf-played-patch", "golf-flags", "golf-deck"])
func anyTraceOfTheGameMeansNotNew(key: String) { … #expect(!store.isNewHere) }
@Test func changesAreKeptAtOnceAndSentTogetherAfter400Milliseconds() async { … #expect(await server.log == ["POST api/account/preferences"]) }
@Test func aGuestSendsNothing() async { … #expect(await server.log.isEmpty) }        // and so does an alert switch
@Test func theAccountsSettingsWinAndAreNotSentBack() async { … #expect(store.theme == .night); #expect(await server.log.isEmpty) }
@Test func anAccountWithoutSettingsGetsThisDevices() async { … #expect(await server.log.count == 1) }
@Test func aFailedSaveIsStillKeptHere() async { … #expect(Preferences(stored: kept)[.confirm] == false && said.isEmpty) }
@Test func aLockedThemeIsDrawnAsOriginal() { … #expect(store.theme == .golf && store.values.theme == .pool) }
```
- [ ] **Implement.** A failed save has no toast, as on the web: the choice is safe on the device (app.js:4727-4734). `RootView` takes theme, high-contrast suits, reduced motion and haptics (off: `NoopHaptics`) from the store.
- [ ] *Windows* `PreferencesStoreTests`; *CI* "Swift tests" for the old sticker tests. Commit `feat: settings are kept, applied and offered to the account`.

**Amendments** ([gap ledger](../specs/2026-12-25-web-parity-gaps-design.md)):

- **SH-11**, **TR-50** (B §6.8, C1 §1.13): on Pool, `Caustics` is mounted in `RootView` above every page (the table included), sheet, banner and toast, taking no taps; only `ModalHost`'s dialogs are over it. Test: picture `home-pool`, `table-pool` and `sheet-pool`.

### Task 3: CatalogStore and the rule book

**Files:** Create `GolfCore/Models/Catalog.swift`, `GolfCore/Logic/RuleBook.swift`, `GolfAPI/Stores/CatalogStore.swift`; modify `Endpoint.swift`, `tools/ios/capture_snapshots.py`, `Fixtures/answers.json`. Test `RuleBookTests.swift`, `CatalogStoreTests.swift`.

**Interfaces:** Produces
```swift
public struct RuleInfo: Decodable, Equatable, Sendable { public let key, name, title, description: String }
public struct MatchOptions: Decodable, Equatable, Sendable { public let houseRules: Set<String>; public let patch: String }
public struct PatchNotes: Decodable, Equatable, Sendable { public let current: String; public let patches: [Patch] }
public struct Patch: Decodable, Equatable, Sendable {
    public struct Block: Equatable, Sendable { public let title: String; public let notes: [String] }
    public let version: String; public let intro: String?; public var blocks: [Block] { get } }    // the web's order, no empty ones
public struct RuleExample: Equatable, Sendable { public let caption: String; public let cards: [String?]; public let otherCaption: String?; public let otherCards: [String?] }
public enum RuleBook {
    public static func short(_ key: String) -> String?; public static func icon(_ key: String) -> String    // app.js:37, board.js:18
    public static func variants(_ key: String) -> [(icon: String, label: String)]                          // board.js:44
    public static func examples(_ key: String) -> [RuleExample]                                            // C2 §9.4
    public static func isPopular(_ key: String) -> Bool; public static func isNew(_ key: String) -> Bool   // app.js:61-70
    public static func summary(of rules: Set<String>, in catalog: [RuleInfo]) -> String }
@MainActor @Observable public final class CatalogStore {    // avatars stay in SessionStore; P4 adds the emotes
    public init(client: any APIClient); public private(set) var rules: [RuleInfo]; public private(set) var options: MatchOptions?
    public func load() async throws; public func patchNotes() async throws -> PatchNotes }    // the notes are fetched once
```
- [ ] **Capture** `rules`, `match-options`, `patch-notes`, `notifications` (empty and filled) and `history` (one Solo, one Ranked) into `answers.json` from a local server.
- [ ] **Failing tests**
```swift
@Test func everyRuleOnTheServerIsInTheBook() throws { for rule in catalog { #expect(RuleBook.short(rule.key) != nil && !RuleBook.examples(rule.key).isEmpty) } }
@Test func houseRulesReadAsOnTheWeb() throws {
    #expect(RuleBook.summary(of: options.houseRules, in: catalog) == "J-J/Q-Q, Angels, K-Q Colors, V10, Ripped 5, V2, Poison, Suited rows, All in")
    #expect(RuleBook.summary(of: [], in: catalog) == "Base scoring only") }
@Test func aRuleAddedLaterIsStillShown() { #expect(RuleBook.icon("later") == "star.fill" && RuleBook.summary(of: ["later"], in: [later]) == later.name) }
@Test func patchBlocksKeepTheWebsOrder() throws { … #expect(patch.blocks.map(\.title) == ["Rule revisions", "Rule additions", "9 New Rules!", "Play and interface"]) }
@Test func notesAreFetchedOnce() async throws { … #expect(await server.log == ["GET api/patch-notes"]) }
```
- [ ] **Implement**; `labels` overrides the three fixed headings (D1 §7.4). *Windows* `RuleBookTests`, `CatalogStoreTests`. Commit `feat: the rule book, match options and patch notes`.

### Task 4: Every route, and the way Back

**Files:** Modify `Router` and `Route` in `GolfAPI/App/`, `RootView.swift`; create `GolfDesign/Pages/PageEntrance.swift`. Test `GolfAPITests/RouterTests.swift`.

**Interfaces:** Produces
```swift
public enum HomeTab: String, CaseIterable, Sendable { case flags, you, play, watch, aces }
public enum SetupStep: Sendable { case match, rules }
public enum PageMotion: Sendable { case none, spring, glide }
// Route gains: welcome, setup(SetupStep), notifications, patchNotes, howToPlay, history, openTables (Play with Friends),
//              tableReview(String), passAndPlay, profile(String), tournament(String)      (the last four are drawn by P4–P7)
@MainActor @Observable public final class Router {
    public private(set) var route: Route; public private(set) var tab: HomeTab; public private(set) var motion: PageMotion
    public func show(_ route: Route); public func showHome(_ tab: HomeTab = .play); public func back(isSeated: Bool)
    public enum Link: Equatable, Sendable { case tab(HomeTab), page(Route) }
    public static func link(_ url: URL, server: URL) -> Link? }
```
- [ ] **Failing tests** (D2 §12.2–12.3; app.js:5685-5719)
```swift
@Test(arguments: [Route.history, .patchNotes, .howToPlay, .notifications]) func menuPagesGoBackToTheTable(page: Route) {
    router.show(page); router.back(isSeated: true); #expect(router.route == .table)
    router.show(page); router.back(isSeated: false); #expect(router.route == .home && router.tab == .play) }
@Test func setupGoesBackOneStep() { router.show(.setup(.rules)); router.back(isSeated: false); #expect(router.route == .setup(.match)) }   // then .openTables, then .home
@Test func aProfileGoesBackToItsTab() { router.showHome(.aces); router.show(.profile("x")); router.back(isSeated: false); #expect(router.route == .home && router.tab == .aces) }
@Test func theFirstPageJustAppears() { #expect(router.motion == .none); router.show(.openTables); #expect(router.motion == .spring); router.showHome(); #expect(router.motion == .glide) }
@Test(arguments: [("aces", HomeTab.aces), ("spectate", .watch), ("leaderboard", .aces), ("stats", .you), ("account", .you), ("puzzle", .play), ("nonsense", .play)])
func webAddressesOpenTheirTab(path: String, tab: HomeTab) { #expect(Router.link(server.appending(path: path), server: server) == .tab(tab)) }
```
- [ ] **Implement.** Back from `.table` closes the visit and keeps the seat: `TableStore.close()`, not `leave()`. A page enters from 1.2rem below at 0.985 and no opacity, over 0.35 s; at once with `reducesMotion` (B §7.3). `RootView` switches with no `default`, so a later plan cannot miss a page.
- [ ] *Windows* `RouterTests`; *CI* "App build and snapshots". Commit `feat: the router knows every page and its way back`.

**Amendments** ([gap ledger](../specs/2026-12-25-web-parity-gaps-design.md)):

- **SH-12** (D1 §17): the status bar's style follows the theme: light content on Poker, Night Golf and Focus. Test: `theStatusBarIsLightOnDarkThemes`.
- **SH-13** (DESIGN §8.5): a swipe from the left edge is Back on every page except home and a table. Test: `anEdgeSwipeGoesBackExceptAtHomeAndATable`.

### Task 5: Shared components that hold things

**Files:** Create in `GolfDesign/Controls/`: `Panel`, `Pill`, `Chip`, `Boxed`, `Badge`, `Loading`, `Note`, `PlayerRow`, `AvatarBadge`, `LogoView`, `SelectorStrip`, `TallyTable`, `WebLink`; `GolfCore/Logic/TabTitle.swift`. Modify `PageScaffold.swift` (logo in the bar, a slot for P4's `QueueBanner`, a `foot` that stays down). Test `GolfCoreTests/TabTitleTests.swift`, `GolfDesignTests/ComponentTests.swift`, one gallery picture per theme.

**Interfaces:** Produces `Panel(_ palette:content:)`, `Pill(_:palette:)`, `Chip(_:systemImage:isSelected:action:)`, `Boxed(_ label:palette:content:)`, `Badge(count: Int?, label: String)` (no count: a dot), `Loading(_:)`, `Note(_:isDark:)`, `PlayerRow(name:avatar:mark:trailing:)` with `NameMark { you, friend }`, `AvatarBadge(systemImage:palette:size:)`, `LogoView(onTap:)`, `SelectorStrip(items:selection:badges:)`, `TallyTable(rows:)`, `WebLink(_:url:)`, `TabTitle.size(for: String) -> CGFloat?`.

- [ ] **Failing tests** (tabs.js:41; B §5.23–5.24)
```swift
@Test func longTitlesAreSetSmaller() {
    #expect(TabTitle.size(for: "Match History") == nil && TabTitle.size(for: String(repeating: "a", count: 48)) == 1.8)
    #expect(abs((TabTitle.size(for: "Friendly Golf Night") ?? 0) - 2.982) < 0.001) }        // 34 / (19 × 0.6)
@Test func theStripsArrowStandsUnderItsItem() { #expect(SelectorStrip.arrowOffset(selection: 1, count: 2, width: 200) == 150) }
@Test func aDotSaysSomethingIsNew() { #expect(Badge.label(count: nil, label: "") == "Something new") }
```
- [ ] **Implement** B §5.1, 5.6–5.8, 5.10, 5.12, 5.14, 5.21–5.24 and the logo, in rem. Scrollbars (§5.13) are the system's. Badges arrive in 420 ms, change in 380, go in 260; the arrow slides 420 ms; all at once with `reducesMotion`.
- [ ] *Windows* `TabTitleTests`; *CI*, both jobs. Commit `feat: panels, chips, pills, boxes, badges and the logo`.

**Amendments** ([gap ledger](../specs/2026-12-25-web-parity-gaps-design.md)):

- **DS-13** (B §3.1): `…` is drawn in SF Rounded Bold in every Seurat text, not only inside `StickerText`; `Note` and `Loading` do this for their callers. Test: `anEllipsisInPlainSeuratTextIsRounded`.
- **DS-14** (B §5.12): the launch line is 1.6rem in `--on-bg2` and fades in over 0.25 s. Test: picture `launch-slow`.
- **DS-15** (B §5.17): the toast's close mark uses `StickerPress`. Test: `theToastCloseMarkTicks`.
- **DS-17** (B §1.4): record reference pictures of a page, a sheet and a toast on a device shape with a home bar, beside the web's at 402 × 874; if `PageScaffold`, `SheetHost` or `ToastHost` counts an inset twice, or `SheetHost` takes 86 % of the safe-area height instead of the screen's, correct it. Test: pictures `page-insets`, `sheet-insets`, `toast-insets`.
- **DS-2** (B §5.2): `PageScaffold` takes an optional `extra` view under the title. No test beyond the gallery.
- **DS-10**, **HM-18** (B §7.1, I §2.5): list rows and cards enter with the web's `row-in` and `card-pop` staggers, through one modifier `.rowEntrance(index:)` that Match History, Friends, Aces, record cards, flag cards, open tables and history use. Test: `rowsEnterInOrderAndAtOnceWithReducedMotion`.
- **HM-20**, **PL-12** (B §7.6): while `ProcessInfo.isLowPowerModeEnabled`, `.rowEntrance` does nothing, as idle drift already does; move `PARITY.md`'s row for this rule from Proposed once Spencer agrees. Test: `rowsArriveWithThePageInLowPowerMode`.
- **DS-7** (B §5.13): `PageScaffold` (`GolfDesign/Pages/PageScaffold.swift`) and `SheetHost` (`GolfDesign/Overlays/SheetHost.swift`) stop hiding the scroll indicator, so the system's is shown, as `PARITY.md` records. Test: `pagesAndSheetsShowTheSystemScrollIndicator`.

### Task 6: Shared components that are pressed

**Files:** Create `Field`, `PickerField`, `InfoField`, `SettingRow`, `ThemeRow`, `CheckRow`, `Collapse` in `GolfDesign/Controls/`; `ModalHost`, `DialogCard` in `GolfDesign/Overlays/`. Modify `StickerButton+Init.swift`. Test `GolfDesignTests/ControlTests.swift`, `ModalTests.swift`.

**Interfaces:** Produces
```swift
extension StickerButton { public enum Size: Sendable { case full, small, menuRow, start } }    // 7.2, 4.8, 5.6, 6.4 rem (B §5.3)
public struct Field: View { public init(_ label: String, text: Binding<String>, limit: Int, systemImage: String?) }
public struct PickerField<Value: Hashable>: View { public init(_ label: String, selection: Binding<Value>, options: [(Value, String)], isLocked: Bool) }
public struct SettingRow: View { public init(_ label: String, systemImage: String, value: String, isLit: Bool, isEnabled: Bool, action: @escaping () -> Void) }
@MainActor @Observable public final class ModalPresenter {     // environment `golfModalPresenter`; P2's guess and arrange use it too
    public func present(id: String, closesOnShade: Bool, onClose: @escaping () -> Void, content: @escaping () -> AnyView)
    public func dismiss(id: String); public func shadeTapped(); public var top: String? { get } }
```
- [ ] **Failing tests**
```swift
@Test func aNameStopsAtTwelveLetters() { #expect(Field.limited("Bartholomew the 3rd", to: 12) == "Bartholomew ") }
@Test func aModalStandsOverASheet() { … modals.dismiss(id: "leave"); #expect(modals.top == nil && sheets.isPresented) }
@Test func aQuestionThatMustBeAnsweredIgnoresTheShade() { … modals.shadeTapped(); #expect(modals.top == "void" && closed == 0) }
@Test func theSameModalAgainOnlyChangesItsContent() { … #expect(modals.entrances == 1) }
```
- [ ] **Implement** B §5.4, 5.5, 5.9, 5.11, 5.15 (modal), 5.16, 5.20: modal at most 37rem wide, dialog 42rem, `Collapse` 0.45 s on `(0.3, 1, 0.3, 1)`. `PickerField` opens a system `Menu`, the native form of the web's `select`. A `SettingRow` is a switch to VoiceOver, with its value.
- [ ] *CI*, both jobs. Commit `feat: fields, switches, collapses and dialogs`.

**Amendments** ([gap ledger](../specs/2026-12-25-web-parity-gaps-design.md)):

- **DS-3** (B §5.15): `AnySheetRoute` carries `palette: Palette`, `subtitle: String?` and `showsClose: Bool`, and `SheetHost` draws them; section headings are a `SheetHeading` view. Task 19 and P5 Tasks 9 and 11 use these. Test: `aSheetWearsItsOwnPaletteAndCanHaveNoClose`, picture `sheet-purple-no-close`.
- **DS-4** (B §5.15): one `Scrim` view blurs what is behind it by 3 px (nothing under Reduce Transparency) and is used by `SheetHost`, `ModalHost`, the results and the newer-version overlay. Test: picture `sheet-blur`.
- **DS-1** (B §5.3): `StickerButton` gains the states `pending` (breathing), `dimmed`, `unavailable` (0.5) and `armed`; a disabled close button is opacity 0.6 only. Test: `aDisabledCloseButtonIsSixtyPercent`, the gallery's button row.
- **DS-16** (B §11): sheet notes balance their lines. No test.
- **SH-17** (D1 §4.1): `Field(limit:)` counts grapheme clusters, and every display-name field passes 12. Test: `aNameStopsAtTwelveGraphemes` with a family emoji.

### Task 6a: The guess and arrange dialogs, on the shared modal

**Files:** Modify `GolfKit/Sources/GolfTable/ChoiceDialog.swift`, `GolfKit/Sources/GolfAPI/Stores/TableStore.swift`, `GolfKit/Sources/GolfAPI/App/AppModel.swift`. Test `GolfKit/Tests/GolfAPITests/GuessSaveTests.swift`, `GolfKit/Tests/GolfTableTests/ChoiceDialogTests.swift`; pictures `dialog-beggars`, `dialog-fantastic4`.

**Interfaces:** Consumes Task 6's `ModalHost`, `ModalPresenter` and `SettingRow`. Produces `TableStore.guessSave`:
```swift
public var guessSave: Bool     // on TableStore; outlives the dialog, carried to the next table by AppModel
```

- [ ] **Failing tests** (RS-11, RS-12; C1 §10.8, C2 §1.8)
```swift
// GuessSaveTests
@Test func theSaveChoiceIsStillOnAtTheNextGuess()        // set true, dismiss, present again: true
@Test func theSaveChoiceIsStillOnAtTheNextTable()        // new TableStore from AppModel: true
@Test func theSaveChoiceGoesOffOnceAGuessIsAccepted()    // C2 §1.8: accepted → false; refused → still true
// ChoiceDialogTests
@Test func theSaveSwitchIsAnnouncedAsASwitch()
```
- [ ] **Implement.** The dialogs are drawn by `ModalHost` (3 px blur, 0.2 s fade, a 0.4 s pop, a hard 0.4rem shadow) and labelled `Beggars rank guess` and `Arrange four of a kind`. Rank stickers are 3.8rem with a 5.6rem minimum height and idle drift. Fantastic 4's choices are 4.8rem high, radius 1.6rem, 2rem type, and `Keep layout` is a small button. The save switch is a `SettingRow` in `c-p4` at 1.5rem with the `snap` haptic and the switch trait. The saved choice moves out of the view: `TableStore` gains `public var guessSave: Bool`, which outlives the dialog and is carried to the next table by `AppModel`. It goes back to off only after a guess is accepted; refused, it stays as set (C2 §1.8).
- [ ] *Windows* `GuessSaveTests`; *CI*, both jobs. Commit `feat: the guess and arrange dialogs on the shared modal`.

### Task 7: What's new, Patch Notes and How to Play

**Files:** Create `GolfCore/Logic/WhatsNew.swift`, `GolfFeatures/Pages/WhatsNewSheet.swift`, `PatchNotesPage.swift`, `HowToPlayPage.swift`; modify `AppModel.swift`. Test `WhatsNewTests.swift`, `AppModelTests.swift`.

**Interfaces:** Produces `WhatsNew(patch: String?, playedPatch: String?, hasPlayedBefore: Bool, patchSeen: String)` with `isFirstVisit: Bool`, `chip: String?`, `showsSheet: Bool`; `AppModel.whatsNew: WhatsNew`, `AppModel.notes: Patch?` (the sheet is up while it is set), `AppModel.markPatchSeen()`.

- [ ] **Failing tests** (app.js:1626-1661, 1877-1887)
```swift
@Test func anUpdateIsPointedOut() {
    let here = WhatsNew(patch: "1.7.0", playedPatch: "1.6.2", hasPlayedBefore: true, patchSeen: "")
    #expect(here.chip == "Updated to 1.7: see what's new" && here.showsSheet)
    #expect(!WhatsNew(patch: "1.7.0", playedPatch: "1.6.2", hasPlayedBefore: true, patchSeen: "1.7.0").showsSheet) }    // read on another device
@Test func aFirstVisitHasNothingToCatchUpOn() { let new = WhatsNew(patch: "1.7.0", playedPatch: nil, hasPlayedBefore: false, patchSeen: ""); #expect(new.isFirstVisit && new.chip == nil && !new.showsSheet) }
@Test func openingATableMarksThePatchSeen() async { … #expect(storage.string(forKey: "golf-played-patch") == "1.7.0") }
@Test func notesThatDoNotComeAreAskedForNextTime() async { … #expect(app.notes == nil && said.isEmpty); … #expect(await server.log.count == 2) }
```
- [ ] **Implement**, then the sheet (`New update`, `Patch 1.7.0`, `Start golfing!`; D1 §7.3) and the pages (D2 §10.1–10.2: `Latest update` in `p4`, `Previous update` in `fw`, `Loading patch notes…`, an error with `Try again`). How to Play lists the catalog's rules and ends with `Play tutorial`, or `Replay tutorial` once `tutorial > 0` (app.js:4982), wired in Task 22.
- [ ] *Windows*, then *CI* pictures. Commit `feat: what's new, patch notes and how to play`.

### Task 8: The pager and the bar, in numbers

**Files:** Create `GolfCore/Logic/HomePager.swift`, `NavBarLayout.swift`. Test `HomePagerTests.swift`, `NavBarLayoutTests.swift`.

**Interfaces:** Produces
```swift
public struct HomePager: Equatable, Sendable {
    public enum Claim: Sendable { case undecided, sideways, scroll }
    public static func claim(dx: CGFloat, dy: CGFloat) -> Claim
    public init(count: Int, index: Int, width: CGFloat)
    public private(set) var index: Int; public private(set) var offset: CGFloat; public var isAtRest: Bool { get }
    public mutating func drag(to dx: CGFloat) -> Bool        // true: the tab changed, so play `snap`
    public mutating func release(speed: CGFloat) -> Bool     // px per ms, over the last 120 ms
    public mutating func step(milliseconds: Double)
    public static func opacity(at pages: CGFloat) -> Double }
public struct NavBarLayout: Equatable, Sendable {
    public struct Item: Equatable, Sendable { public let x, width: CGFloat; public let lean: Double }
    public init(iconWidths: [CGFloat], current: Int, width: CGFloat, rem: CGFloat); public let items: [Item] }
```
- [ ] **Failing tests** (I §2.1, §4.2; at width 402 a page is 434 with its 32 gap, so half is 217 and 30 % is 130.2)
```swift
@Test func aDragIsDecidedAfterEightPoints() {
    #expect(HomePager.claim(dx: 7, dy: 0) == .undecided && HomePager.claim(dx: 10, dy: 9) == .scroll && HomePager.claim(dx: 12, dy: 9) == .sideways) }
@Test func aTabChangesHalfWayAndCanChangeBack() {
    var pager = HomePager(count: 5, index: 2, width: 402)
    #expect(!pager.drag(to: -216) && pager.index == 2); #expect(pager.drag(to: -218) && pager.index == 3); #expect(pager.drag(to: -200) && pager.index == 2) }
@Test func theEndsGiveOnlyALittle() {
    var pager = HomePager(count: 5, index: 0, width: 402)
    _ = pager.drag(to: 100); #expect(pager.offset == 30); _ = pager.drag(to: 300); #expect(pager.offset == 56) }
@Test(arguments: [(-120, 0, false), (-131, 0, true), (-10, -0.3, true), (-5, -0.3, false)]) func aFarOrFastDragTurnsThePage(dx: CGFloat, speed: CGFloat, turns: Bool) {
    var pager = HomePager(count: 5, index: 2, width: 402); _ = pager.drag(to: dx); _ = pager.release(speed: speed); #expect(pager.index == (turns ? 3 : 2)) }
@Test func itSettlesWithinASecond() { … for _ in 0..<60 { pager.step(milliseconds: 16) }; #expect(pager.isAtRest && pager.offset == 0) }
@Test func thePageBesideFades() { #expect(abs(HomePager.opacity(at: 0.5) - 0.6464) < 0.0001) }
@Test(arguments: [(2, [10, 93.5, 151.1, 268.8, 335.4], [83.5, 57.5, 117.7, 66.6, 56.6]), (0, [10, 135.5, 200.1, 254.8, 328.4], [125.5, 64.5, 54.7, 73.6, 63.6])])
func theBarMatchesTheWebs(current: Int, x: [CGFloat], widths: [CGFloat]) { … each within 0.2; #expect(items.map(\.lean) == (0..<5).map { Double($0 - current) * 6 }) }
```
- [ ] **Implement.** Settling: `a = −144x − 24v`, steps clamped to 1–32 ms, done at `|x| < 1` and `|v| < 20`, first speed clamped to `±(12|x| + 400)`. *Windows*. Commit `feat: the pager's and the bar's arithmetic`.

**Amendments** ([gap ledger](../specs/2026-12-25-web-parity-gaps-design.md)):

- **HM-13** (I §2.1): while swiping, the incoming page arrives at its top, the top bar glides 520 ms, and scroll is restored on a drag back. Test: `anIncomingPageStartsAtItsTop`.
- **HM-24** (I §4.1): above 560 px the bar is 2.8rem wider on each side than the strip. Test: `theBarWidensAboveFiveSixty`.

### Task 9: The home shell

**Files:** Create `GolfAPI/Stores/HomeStore.swift`; in `GolfFeatures/Home/`: `HomeView` (P1's inside replaced), `HomeTabPager`, `NavBar`, `TabStandIn`, `YouStandIn`. Test `GolfAPITests/HomeStoreTests.swift`, pictures of all five tabs.

**Interfaces:** Consumes Tasks 4, 5, 8, `PresenceStore`. Produces
```swift
@MainActor @Observable public final class HomeStore {
    public init(client: any APIClient, presence: PresenceStore, clock: any Clock<Duration>, notify: @escaping (String) -> Void)
    /// P4–P6 give their tab its loader here: Play 15 s fresh, Watch 4 s and every 5 s, Aces 30 s (I §3.1–3.2).
    public func register(_ tab: HomeTab, freshFor: Duration, every: Duration?, load: @escaping () async throws -> Void)
    public func visit(_ tab: HomeTab) async; public func setInFront(_ tab: HomeTab?)    // nil: something covers home
    public private(set) var isOffline: Bool; public var badges: HomeBadges { get } }
public struct HomeBadges: Equatable, Sendable { public let play, friendRequests, watch: Int; public var playLabel: String { get }; public var watchLabel: String { get } }
```
- [ ] **Failing tests**
```swift
@Test func aFreshTabIsNotAskedForAgain() async { … #expect(loads == 1); await clock.advance(by: .seconds(2)); await home.visit(.play); #expect(loads == 2) }   // visits at 0, 14 and 16 s
@Test func twoVisitsShareOneRequest() async { … #expect(loads == 1) }
@Test func onlyTheTabInFrontKeepsItselfCurrent() async { … #expect(loads == 3); home.setInFront(nil); … #expect(loads == 3) }    // every 5 s, for 11 s
@Test func aFailureIsToldOnlyForTheTabInFront() async { … #expect(said == ["Nope"]) }    // 503 in front, then behind; no connection says nothing and sets isOffline
@Test func badgesReadAsWords() { #expect(HomeBadges(play: 1, friendRequests: 0, watch: 6).playLabel == "1 player in queue" && HomeBadges(play: 1, friendRequests: 0, watch: 6).watchLabel == "6 games to watch") }
```
- [ ] **Implement** the store; *Windows* `HomeStoreTests`.
- [ ] **The view.** One drag drives `HomePager`, stepped by a `TimelineView` while it moves. A tap moves the bar first (640 ms on `(0.4, 0, 0.1, 1)`, arrows 340 ms), then fades the page in over 0.26 s once its data has come or 2500 ms have passed; it never slides (I §2.4, §4.4). A swipe is refused with Start a Game, a sheet or a dialog open, and when it starts on the avatar wheel, a text field or a wide table (I §2.2). Tapping the current tab goes to its top (I §2.3).
- [ ] Bar 9rem plus `max(0, bottom inset − 2rem)`; pages end 11rem above the foot, Play 31rem; column at most 48rem (I §1.3). VoiceOver: a bar named `Golf`, arrows `Previous tab` and `Next tab` (I §4.6). Tabs with no content yet show their stand-in.
- [ ] *CI*, both jobs. Commit `feat: the home screen's five tabs`.

**Amendments** ([gap ledger](../specs/2026-12-25-web-parity-gaps-design.md)):

- **HM-17** (I §2.3): tapping the tab already in front on the bar tells that tab to reset: `HomeStore` gains `reselect(_ tab: HomeTab)`, which counts up `resets[tab]`, a number the tab's view watches. Flags and Play scroll to the top; P5 Task 16 gives You its switch and P6 Task 6 Watch its refetch. Test: `tappingTheFrontTabTellsItToReset`.
- **HM-19** (I §2.6): nothing redraws while the pager or bar is moving, and idle drift pauses. Test: `aPollDuringASwipeIsDrawnAfterIt`.

### Task 10: The Play tab

**Files:** Create `GolfCore/Models/MatchSummary.swift`, `GolfCore/Logic/AgoWords.swift`, `GolfFeatures/Home/PlayTab.swift`, `MatchHistoryCard.swift`, `GolfFeatures/Pages/MatchHistoryPage.swift`; modify `HomeStore.swift`, `Endpoint.swift` (`query:` on `fetch`). Test `MatchSummaryTests.swift`, `HomeStoreTests.swift`.

**Interfaces:** Produces
```swift
public struct MatchPage: Decodable, Equatable, Sendable { public let matches: [MatchSummary]; public let nextOffset: Int? }
public struct MatchSummary: Decodable, Equatable, Sendable, Identifiable {
    public enum Kind: Equatable, Sendable { case tournament, ranked, limited(LimitedMode), ruleDraft, quickPlay, passAndPlay, solo(bestStreak: Int), friends }
    public struct Player: Equatable, Sendable { public let name: String; public let avatar: String?; public let isYou: Bool; public let ratingChange: Int }
    public let id: String; public let kind: Kind; public let players: [Player]; public let leader: Int?; public let endedAt: Double }
public enum AgoWords { public static func since(_ then: Double, now: Double) -> String }
extension Endpoint where Response == MatchPage { public static func myMatches(limit: Int, offset: Int) -> Self }
extension HomeStore { public private(set) var matches: [MatchSummary]?; public func loadMoreMatches() async }
```
- [ ] **Failing tests** (tabs.js:65-114, 2210-2238)
```swift
@Test func timesReadAsOnTheWeb() { #expect([59, 300, 10_800, 172_800].map { AgoWords.since(0, now: $0) } == ["just now", "5m ago", "3h ago", "2d ago"]) }
@Test func anUnfinishedSeriesIsLedByWinsThenPoints() throws { … #expect(match.leader == 1); … #expect(level.leader == nil) }    // wins 1–1, points 20–14; then all level
@Test func threeThenSixMore() async { … #expect(queries == ["mine=true&limit=3&offset=0", "mine=true&limit=6&offset=3"]); #expect(Set(ids).count == ids.count) }
@Test func aFailedPageIsAskedForAgain() async { … #expect(said.isEmpty); await home.loadMoreMatches(); #expect(home.matches?.count == 9) }    // tabs.js:2233
```
- [ ] **Implement**; *Windows*. A limited-time match has its mode's name and symbol (tabs.js:68, not in I §5.2).
- [ ] **The tab**, in order (I §5.1): what's-new chip, notifications chip (Task 13), Tutorial button (Task 22), Match History card, credit `Designed by Spencer & Alex` with its two links. Card: `Loading…`, `Finish a game and it shows up here.`, `Loading more…`. With no connection: `You're Offline` and `Try again` (P6 writes the rest). Rows become buttons when P5 brings the match sheet; `MatchHistoryPage` is the same rows.
- [ ] *CI* pictures. Commit `feat: the Play tab and recent matches`.

### Task 11: Start a Game

**Files:** Create `GolfCore/Logic/StartGame.swift`, `GolfFeatures/Home/StartGameList.swift`. Test `StartGameTests.swift`, pictures closed, open and seated.

**Interfaces:** Produces
```swift
public enum StartMode: String, CaseIterable, Sendable { case resume, friends, ranked, quickPlay, solo, puzzles, ruleBonanza, fogOfWar, ruleDraft, puzzleRush }
public struct StartRow: Equatable, Sendable { public let mode: StartMode; public let title: String; public let subtitle: String?; public let symbol: String }
public enum StartGame {
    public static let offered: Set<StartMode>; public static func rows(isSeated: Bool, offered: Set<StartMode>) -> [StartRow]
    public static func line(for queue: QueueStatus, isAcceptedForYou: Bool) -> String? }
```
- [ ] **Failing tests** (tabs.js:2269-2278; I §5.3)
```swift
@Test func rowsStandInTheWebsOrder() {
    let rows = StartGame.rows(isSeated: true, offered: Set(StartMode.allCases))
    #expect(rows.map(\.title) == ["Resume your table", "Play with Friends", "Play Ranked", "Quick Play", "Play Solo", "Play Puzzles", "Rule Bonanza", "Fog of War", "Rule Draft", "Puzzle Rush"])
    #expect(rows[0].subtitle == "Pick up where you left off" && rows[1].subtitle == "or Pass & Play" && rows[4].subtitle == nil) }
@Test func resumeNeedsATable() { #expect(StartGame.rows(isSeated: false, offered: StartGame.offered).map(\.mode) == [.friends, .solo]) }
@Test func theButtonSaysWhichQueueYouAreIn() { … #expect(waiting == "Ranked · In queue… tap to leave" && offered == "Ranked · Match found!") }
```
- [ ] **Implement**; *Windows*.
- [ ] **The view** (I §5.3–5.4): `c-p3`, min 6.4rem, `figure.golf` either side, `Close` while open; its corner shows `play.fill` (`You have a table to resume`) and the queue count. Rows spring up bottom first, 45 ms apart, 420 ms, over a 35 % shade that closes it; haptic `snap`. `Resume your table` opens `.table`; a table that is gone (`404`) says why, and the row goes.
- [ ] *CI*. Commit `feat: Start a Game`.

**Amendments** ([gap ledger](../specs/2026-12-25-web-parity-gaps-design.md)):

- **HM-30** (I §5.3): the page is blurred 0.8rem behind Start a Game and the bar. Test: picture `start-a-game-open`.
- **HM-32** (I §5.4): on a short screen the open list scrolls between the safe-area top and the button. Test: picture at 375 × 667.
- **HM-5** (D1 §12): Play Solo shows no loading state; home stays as it is until the table arrives. Test: `playSoloDimsNothing`.

### Task 12: Settings and themes

**Files:** Create `GolfCore/Logic/SettingsRows.swift`; in `GolfFeatures/Settings/`: `SettingsSheet`, `PreferenceRows`, `ThemeSheet`. Test `SettingsRowsTests.swift`, pictures of both sheets.

**Interfaces:** Produces `SettingsRow { id: SettingsRow.ID (.theme, .toggle(Preferences.Key)), label, symbol, value: String, isLit: Bool }`, `SettingsRows.preferences(_: Preferences, hasHaptics: Bool) -> [SettingsRow]`, `ThemeChoice { id: ThemeID, isChosen: Bool, lockedBy: String? }`, `ThemeChoice.all(chosen: ThemeID, earned: [String]) -> [ThemeChoice]`, `SettingsSheet(showsPages: Bool)` (the table menu passes `false`).

- [ ] **Failing tests** (app.js:1903-1933; D1 §9.3)
```swift
@Test func rowsReadAsOnTheWeb() {
    let rows = SettingsRows.preferences(Preferences(), hasHaptics: true)
    #expect(rows.map(\.label) == ["Theme", "High contrast cards", "Join Ranked on open", "Auto-accept matches", "Confirm moves", "Show tooltips", "Show win chances", "Reduce motion", "Haptics"])
    #expect(rows.map(\.value) == ["Original", "Off", "Off", "On", "On", "On", "On", "Off", "On"]) }
@Test func lockedThemesNameTheirFlag() { #expect(ThemeChoice.all(chosen: .golf, earned: ["pool"]).map(\.lockedBy) == [nil, "Let's go gambling!", "Just one more game", nil, "Black out!"]) }
```
- [ ] **Implement**; *Windows*. The sheet (D1 §9.1, app.js:2309-2327): `Resume your table` when seated and not there, `How to play`, `Match history`, `Notifications` with its badge, `Patch notes`, `Privacy` (`<server>/privacy`), the rows, the closing note. A locked theme cannot be chosen, reads `Earn "{flag}"`, and is `A locked theme: earn the flag {flag}` to VoiceOver.
- [ ] Left out and recorded in `PARITY.md`: `Offline play` (the engine is in the app, ROADMAP §7), `Controller: trigger drag` (P8), debug tools. *CI*. Commit `feat: settings and themes`.

### Task 13: Notifications and its History

**Files:** Create `GolfCore/Models/Notifications.swift`, `GolfAPI/Stores/NotificationsStore.swift`, `GolfFeatures/Notifications/NotificationsPage.swift`; modify `Endpoint.swift`. Test `NotificationsStoreTests.swift`, pictures of both views.

**Interfaces:** Produces
```swift
public struct NotificationHistory: Decodable, Equatable, Sendable { public let items: [NotificationItem]; public let unread: Int }
public struct NotificationItem: Decodable, Equatable, Sendable { public let id: Int; public let at: Double; public let kind, title: String; public let body: String?; public let isUnread: Bool }
@MainActor @Observable public final class NotificationsStore {
    public init(client: any APIClient, storage: any DeviceStorage)
    public private(set) var history: NotificationHistory?; public private(set) var problem: String?; public private(set) var unread: Int
    public var chip: String? { get }; public var newSettings: Set<Preferences.Key> { get }     // less those in `golf-settings-seen`
    public private(set) var readings: Int; public func told(unread: Int, askedAt readings: Int)
    public func openHistory() async; public func openPreferences() -> Set<Preferences.Key> }   // the rows that wear NEW now
```
- [ ] **Failing tests** (app.js:2008-2122)
```swift
@Test func openingHistoryReadsIt() async { … #expect(await server.log == ["GET api/notifications", "POST api/notifications/read"]); #expect(store.unread == 0 && store.history?.items[0].isUnread == true) }
@Test func nothingUnreadIsNotMarkedRead() async { … #expect(await server.log == ["GET api/notifications"]) }
@Test func anOlderCountDoesNotComeBack() async { let asked = store.readings; await store.openHistory(); store.told(unread: 2, askedAt: asked); #expect(store.unread == 0) }
@Test func theChipCounts() { … #expect([0, 1, 2].map(chip) == [nil, "1 new notification", "2 new notifications"]) }
@Test func newSettingsAreNewOnce() { #expect(store.openPreferences() == [.casualAlerts, .dropAlerts, .challengeAlerts]); #expect(store.openPreferences().isEmpty) }
@Test func aFailedHistorySaysWhy() async { … #expect(store.problem == "Nope" && store.history == nil) }
```
- [ ] **Implement**; *Windows*. The web leaves `Loading…` up for good when History fails; the app shows `problem` with `Try again`. Feed `told` from `PresenceStore`.
- [ ] **The page** (D1 §8.2, 8.5–8.6): strip `Preferences` / `History`, opening on History until P8; an icon per kind; the empty and "off" lines (app.js:2112-2118); the red dot on the gear; NEW pills for 5 s, going in 260 ms. The browser's two Home Screen panels are left out.
- [ ] *CI*. Commit `feat: the notifications page and its history`.

### Task 14: Match setup, decided

**Files:** Create `GolfCore/Logic/SetupDraft.swift`, `AvatarWheel.swift`; modify `Endpoint.swift`. Test `SetupDraftTests.swift`, `AvatarWheelTests.swift`, `APIClientTests.swift`.

**Interfaces:** Consumes `RuleBook`, `StartPolicy`, `TableSettings`. Produces
```swift
public struct SetupDraft: Equatable, Sendable {
    public enum Players: Sendable { case solo, two, many }; public enum Style: Sendable { case single, wins, points, continuous }
    public enum Preset: Sendable { case house, vanilla, random, custom }
    public init(offered: [Players], houseRules: Set<String>)     // P3 offers [.solo]; P4 all three
    public var players: Players; public var style: Style; public var length: Int; public var name: String; public var first: StartPolicy
    public var showsPreview: Bool; public var showsOdds: Bool; public private(set) var rules: Set<String>; public private(set) var preset: Preset
    public var styleHint: String { get }; public var firstHint: String? { get }     // a hint means `Who goes first` is locked
    public mutating func apply(_ preset: Preset, catalog: [String], using random: inout some RandomNumberGenerator)
    public mutating func toggle(_ rule: String)
    public func groups(in catalog: [RuleInfo]) -> [(title: String, rules: [RuleInfo])] }    // In-Play, Popular, Others
public enum AvatarWheel {
    public struct Pose: Equatable, Sendable { public let x, y, scale, opacity, blur: CGFloat; public let angle: Double }
    public static func pose(of index: Int, position: CGFloat, pitch: CGFloat) -> Pose
    public static func eased(_ shown: CGFloat, toward target: CGFloat, milliseconds: Double) -> CGFloat }
// GolfAPI: TableSettings.init(_ draft: SetupDraft); Endpoint<TableSnapshot>.solo(_: TableSettings, as: Identity)
```
- [ ] **Failing tests** (D1 §11.1–11.8; app.js:3084-3107; server.py:4904-4931)
```swift
@Test func hintsReadAsOnTheWeb() {
    #expect(hint(.wins, 3) == "The first player to win 2 games, is the overall winner." && hint(.single, 3) == "One game. The lowest score wins.")
    #expect(hint(.points, 5) == "After 5 games, the player with the lowest sum of game scores is the overall winner.")
    #expect(hint(.continuous, 3) == "Play as many games as you like. The series is decided when everyone leaves.") }
@Test func vanillaKeepsTheBonusSwap() { … #expect(draft.rules == ["royal_pairs"]) }
@Test func randomRulesAreNeverNone() { … #expect(draft.rules.count == 1) }                 // every draw above 0.45
@Test func changingOneRuleMakesItYourOwn() { draft.toggle("holdem"); #expect(draft.preset == .custom && draft.rules == houseRules.union(["holdem"])) }
@Test func houseRulesDecideWhoGoesFirst() { #expect(draft.firstHint == "House rules always pick a random first player."); draft.toggle("holdem"); #expect(draft.firstHint == nil) }
@Test func theRequestIsTheWebs() throws { … #expect(body["best_of"] is NSNull && body["house_rules"] as? Bool == true && body["practice"] as? Bool == false && body["game_type"] as? String == "1v1" && body["name"] as? String == "Friendly Golf") }
@Test func theWheelStandsAsTheWebs() {
    let next = AvatarWheel.pose(of: 1, position: 0, pitch: 88)
    #expect(abs(next.x - 87.46) < 0.01 && abs(next.y - 8.44) < 0.01 && abs(next.scale - 0.92) < 0.001)
    #expect(AvatarWheel.pose(of: 0, position: 0, pitch: 88).scale == 1.35 && AvatarWheel.pose(of: 7, position: 0, pitch: 88).opacity == 0)
    #expect(abs(AvatarWheel.eased(0, toward: 88, milliseconds: 16) - 38.30) < 0.01) }
```
- [ ] **Implement** (the wheel's formulas: D1 §11.7). *Windows*. Commit `feat: match setup and the avatar wheel, decided`.

**Amendments** ([gap ledger](../specs/2026-12-25-web-parity-gaps-design.md)):

- **HM-6** (D1 §12): Play Solo's body is exactly `{practice: true, best_of: null, username, avatar, house_rules: true}`. Test: `practiceSendsFiveKeys`.
- **MS-8** (D1 §18.8): the draft's fields last for the launch, and Pass & Play starts from the rules last chosen. Test: `passAndPlayInheritsTheLastRules`.

### Task 15: Match setup, drawn

**Files:** Create in `GolfFeatures/Setup/`: `SetupPage`, `RulesPicker`, `AvatarWheelView`, `OpenTablesStandIn`; modify `AppModel.swift`, `SessionStore.swift`, `YouStandIn.swift`. Test `AppModelTests.swift`, `SessionStoreTests.swift`, pictures of both steps.

**Interfaces:** Consumes Task 14. Produces `AppModel.setup: SetupDraft`, `startSetup()`, `submitSetup() async`; `SessionStore.hasChosenProfile: Bool` (both `golf-name` and `golf-avatar` are kept).

- [ ] **Failing tests**
```swift
@Test func submittingOpensTheTable() async { … #expect(await server.log.last == "POST api/solo"); #expect(app.router.route == .table) }
@Test func aRefusalKeepsThePage() async { … #expect(said == ["The server has too many tables."] && app.router.route == .setup(.rules) && !app.isOpening) }
@Test func anAnswerAfterLeavingThePageOpensNothing() async { … #expect(app.router.route == .home && session.tableID == "t") }    // so `Resume your table` shows
@Test func aKnownPlayerIsNotAskedWhoTheyAre() { … #expect(session.hasChosenProfile) }
```
- [ ] **Implement**; *Windows*. The pages (D1 §11.3, 11.5, 11.7–11.8): the wheel is drawn over a horizontal `ScrollView` with a stop per avatar; `snap` as each passes; chosen 90 ms after it stops; to VoiceOver one adjustable `Avatar`. `Continue`, then `Let’s Play!`. The rules cascade in once when the list opens.
- [ ] *CI*. Commit `feat: match setup, the avatar wheel and the rules picker`.

### Task 16: Play Solo, and leaving asked properly

**Files:** Create `GolfCore/Logic/LeaveQuestion.swift`, `GolfFeatures/Dialogs/LeaveDialog.swift`; modify `AppModel.swift`. Test `LeaveQuestionTests.swift`, `AppModelTests.swift`, `LiveServerTests.swift`.

**Interfaces:** Consumes P1's `playSolo()` and `leaveTable()`. Produces
```swift
public struct LeaveQuestion: Equatable, Sendable { public let title, text: String; public let offersSignIn: Bool
    public static func needed(for table: TableSnapshot, isGuest: Bool, canSignIn: Bool) -> LeaveQuestion? }
extension AppModel { public private(set) var leaveQuestion: LeaveQuestion?
    public func giveUpSeat() async -> Bool; public func answerLeave(_ leaves: Bool) }    // web `abandonExisting`; false: still seated
```
- [ ] **Failing tests** (app.js:3114-3126, 3347-3445; server.py:4904-4915)
```swift
@Test func rankedWarnsOfItsCost() throws {
    #expect(ask(ranked[4])?.text == "Leaving loses this game and the series, and costs you 130 MMR.")
    #expect(ask(ranked[12])?.text == "Leaving loses the series and costs you 130 MMR. Completed games are kept.") }
@Test func aGuestIsToldTheirStreakGoes() throws {
    let asked = LeaveQuestion.needed(for: practice[4], isGuest: true, canSignIn: true)
    #expect(asked?.title == "Sign in to keep your streak" && asked?.text == "Save your streak by signing in, otherwise it will be lost." && asked?.offersSignIn == true)
    let without = LeaveQuestion.needed(for: practice[4], isGuest: true, canSignIn: false)
    #expect(without?.title == asked?.title && without?.text == asked?.text && without?.offersSignIn == false) }
@Test func otherTablesAreLeftAtOnce() throws { for table in [tutorial[3], quick[3], house[7]] { #expect(ask(table) == nil) }; #expect(LeaveQuestion.needed(for: practice[4], isGuest: false, canSignIn: true) == nil) }
@Test func aTournamentMatchGoesToTheOpponent() throws { … #expect(asked?.text == "Leaving gives this tournament match to your opponent.") }
@Test func theWordsFollowTheTable() async { … #expect(app.leaveQuestion?.text.hasPrefix("Leaving loses the series") == true) }    // the game ends while asked
@Test func stayingSendsNothing() async { … app.answerLeave(false); #expect(await left == false); #expect(await server.log.isEmpty) }
@Test func aTableNotOnScreenIsLookedAtFirst() async { … #expect(await server.log == ["GET api/lobbies/t/state", "POST api/lobbies/t/leave"]) }
@Test func aGameResetByAnUpdateSaysSo() async { … #expect(said == ["Your saved game was reset for this update. Your solo streak is preserved."]) }
@Test func practiceIsLeftAndStartedAgain() async throws { … #expect(second.info.id != first.info.id) }    // live, as a guest: a game, `nextRound`, leave, Play Solo
```
- [ ] **Implement**; *Windows*, then with `GOLFBOT_URL`. `leaveTable()` goes through `giveUpSeat()`; opening any table marks the patch seen. A `404` on `/state` means the table is gone: stand up and return `true`. A second ask while one is up means stay. The dialog (C2 §10.3): `Leave` small at the left, in `p1` for Practice and `p2` elsewhere, `Keep playing` wide; the shade means stay; an open sheet closes first. [RS-14] A guest in Practice gets the web's title and text whether or not sign-in is offered; until P5 Task 15, `canSignIn` is false and the wide button is `Keep playing`.
- [ ] *CI*. Commit `feat: Play Solo, and a question before leaving where it costs something`.

### Task 17: The results, decided

**Files:** Create `GolfCore/Logic/ResultsHold.swift`, `ResultLetters.swift`, `ChartScale.swift`. Test `ResultsTests.swift`, `ChartScaleTests.swift`.

**Interfaces:** Produces
```swift
public struct ResultsHold: Equatable, Sendable { public init(); public mutating func wait(for table: TableSnapshot, now: Double, restIn: Double) -> Double }
public enum ResultLetters { public static func sag(_ index: Int) -> Int }
public struct ChartScale: Equatable, Sendable {
    public enum View: Sendable { case game, games, series; public var title: String { get } }
    public static func views(for table: TableSnapshot) -> [View]; public static func opening(for table: TableSnapshot) -> View?
    public init(scores: [[Int]]); public let low, high: Int; public let ticks: [Int]    // a row per point, a score per player
    public func x(_ point: Int) -> CGFloat; public func y(_ score: Int) -> CGFloat; public func point(nearest x: CGFloat) -> Int
    public static func tagPlaces(_ ends: [CGFloat]) -> [CGFloat]; public static func shortName(_ name: String) -> String
    public static func fittedWidth(width: CGFloat, height: CGFloat, over: CGFloat) -> CGFloat }
```
- [ ] **Failing tests** (C1 §10.1–10.7; board.js:3528-3545, 3645-3690, 3726-3743)
```swift
@Test func resultsWaitForTheTable() { … #expect(waits == [750, 1280, 0]) }    // at rest; 930 ms from rest; arriving at a finished game
@Test func aLimitedTimeModeIsNamed() throws { #expect(ResultWords(table: fog[11])?.match == "Fog of War · 1 game played") }    // board.js:3730, not in C1
@Test func lettersSag() { #expect([0, 1, 2, 4, 5, 6, 7].map(ResultLetters.sag) == [3, -5, 7, 6, -3, 5, -7]) }
@Test func theScaleHoldsZeroAndSixPoints() {
    #expect(ChartScale(scores: [[1, 0], [2, 1]]).high == 6 && ChartScale(scores: [[0, 0], [30, -4]]).ticks == [30, -4, 0, 13])
    #expect(ChartScale(scores: [[0, 0], [30, -2]]).ticks == [30, -2, 14])                  // 0 is too near −2
    let scale = ChartScale(scores: [[20, 0], [8, 20]]); #expect(scale.x(0) == 24 && scale.x(1) == 216 && scale.y(20) == 12 && scale.y(0) == 138) }
@Test func tagsKeepApart() { #expect(ChartScale.tagPlaces([100, 105]) == [100, 119] && ChartScale.tagPlaces([130, 135]) == [119, 138]) }
@Test func longNamesAreCut() { #expect(ChartScale.shortName("Golfbot") == "Golfbot" && ChartScale.shortName("Bartholomew") == "Bartho…") }
@Test func aSeriesOpensOnItsTotalsFromHalfWay() throws { #expect(ChartScale.opening(for: practice[8]) == .game); … #expect(ChartScale.opening(for: bestOfThreeAfterOne) == .series) }
@Test func aShortScreenNarrowsTheGraph() { #expect(ChartScale.fittedWidth(width: 378, height: 200, over: 48) == 283.5 && ChartScale.fittedWidth(width: 378, height: 200, over: 400) == 189) }
```
- [ ] **Implement**. *Windows*. Commit `feat: the results, decided`.

### Task 18: The results, drawn

**Files:** Create in `GolfTable/Results/`: `ResultWordView`, `PointsChart`, `ResultTiles`; replace the inside of `ResultsView`; modify `TableStore.swift`. Test `TableStoreTests.swift`, pictures: win, lose, draw, two games, closed, a short screen, each theme once.

**Interfaces:** Consumes Task 17, `ResultWords`. Produces `TableStore.act(_ move: Move) async -> Bool`, which waits up to 8000 ms for a move on its way and then sends (app.js:3903-3927); `ResultsView(store:onLeave:onViewLesson:)`.

- [ ] **Failing tests**
```swift
@Test func aResultsTapWaitsForTheMoveBeforeIt() async { … #expect(await server.log.count == 2) }
@Test func aTapAfterTheNextGameStartedIsNotSent() async { … #expect(await store.act(.nextRound) == false); #expect(await server.log.isEmpty) }
@Test func aMoveThatNeverLandsLetsTheTapGo() async { … await clock.advance(by: .seconds(8)); #expect(await tapped.value == false && !said.isEmpty) }
```
- [ ] **Implement**; *Windows*. The view (C1 §10.3–10.7): letters come 60 ms apart and hop, or slump, by verdict; the chart with its view button, tags and scrub readout; tiles by score, then seat; `Quit`, the main button, `View`. `View` or a tap beside the panel sets it aside, `Results` brings it back. It fades in 220 ms when the next game is dealt and takes no taps meanwhile. A closed table shows the server's message and `Back to menu`. No motion with `reducesMotion`.
- [ ] The haptic plays once per `id|round|status`; the chart reads out the web's sentence (C1 §10.6, last line). The emote tab is P4's. *CI*, both jobs. Commit `feat: the full results`.

**Amendments** ([gap ledger](../specs/2026-12-25-web-parity-gaps-design.md)):

- **RS-2**, **RS-3** (C1 §10.4): `You Lose` is filled `theme.sad`; the small line sits in a 0.225rem rounded `--black` outline, 0.9rem lower under a loss. Test: picture `results-lose`.

### Task 19: Rules sheet, table menu and void offer

**Files:** Create `GolfCore/Logic/RulesSheetContent.swift`, `TableMenu.swift`; `RulesSheet`, `RuleCard`, `TableMenuSheet`, `VoidOfferDialog` in `GolfTable/`. Test `RulesSheetContentTests.swift`, `TableMenuTests.swift`, a picture of each.

**Interfaces:** Consumes `RuleBook`, `CatalogStore`, `giveUpSeat()`. `GolfTable` cannot see `GolfFeatures`, so `TableMenuSheet(store:onPick:settings:)` is handed Task 12's rows as a view. Produces
```swift
public struct RulesSheetContent: Equatable, Sendable {
    public init(table: TableSnapshot, player: Int, catalog: [RuleInfo], house: Set<String>)
    public struct Section: Equatable, Sendable { public let title: String?; public let rules: [RuleInfo] }
    public let subtitle: String; public let tally: [Row]; public let sections: [Section]; public let isEditable: Bool
    public struct Row: Equatable, Sendable { public let name: String; public let amount: String? }
    public static func split(_ effect: String) -> Row }
public enum TableMenu {
    public enum Item: Hashable, Sendable { case rules, howToPlay, copyLink, offerVoid(isEnabled: Bool), leave, stopWatching }
    public static func items(for table: TableSnapshot) -> [Item]; public static func line(for table: TableSnapshot) -> String
    public static func voidSeconds(until: Double, now: Double) -> Int }
```
- [ ] **Failing tests** (C2 §9.3–9.6, §10.1, §10.4)
```swift
@Test func effectsAreSplitAsOnTheWeb() { #expect(split("Column 2 pair: 0 (-14)") == Row(name: "Column 2 pair", amount: "0 (-14)") && split("V10 engine /5") == Row(name: "V10 engine", amount: "/5") && split("Odd").amount == nil) }
@Test func rulesOneMoveAwayComeFirst() throws { #expect(content(everyRule[7]).sections[0].rules.prefix(2).map(\.key) == ["royal_pairs", "v_color"]) }
@Test func soloRulesChangeUntilTheFirstFlip() throws { #expect(content(practice[0]).sections.map(\.title) == ["In-Play", "Not In-Play"] && !content(practice[2]).isEditable) }
@Test func aHandWithNothingSaysSo() throws { #expect(content(practice[0]).tally[1].name == "No rules are affecting this hand yet") }
@Test func menusByTable() throws {
    #expect(TableMenu.items(for: practice[4]) == [.rules, .howToPlay, .leave] && TableMenu.items(for: house[7]) == [.rules, .howToPlay, .copyLink, .leave])
    #expect(TableMenu.items(for: ranked[4]) == [.rules, .howToPlay, .copyLink, .offerVoid(isEnabled: true), .leave])
    #expect(TableMenu.line(for: practice[4]) == "Game 1 · Play until you leave") }
@Test func theOfferCountsDown() { #expect(TableMenu.voidSeconds(until: 1030.2, now: 1000) == 30 && TableMenu.voidSeconds(until: 999, now: 1000) == 0) }
```
- [ ] **Implement**; *Windows*. **Rules sheet**: in step with the table; a card just switched glides 520 ms above the rest, the others 380 ms (C2 §9.2); `View` opens the examples, the live hand first; a switch sends `.setRule`. **Player's sheet** (C2 §9.7): the series block; P5 puts the profile above it.
- [ ] **Table menu**: the items, then the preference rows. `Copy invite link` copies `<server>/lobby/<id>` and says `Invite link copied.` **Void offer**: one dialog per `id|by|expiresAt`; the shade does not close it; `Decline` and `Accept` only for the other player; it goes when a table without the offer comes.
- [ ] *CI*. Commit `feat: rules sheet, table menu and void offers`.

**Amendments** ([gap ledger](../specs/2026-12-25-web-parity-gaps-design.md)):

- **RS-23**, **RS-24**, **RS-25** (C2 §9.1–9.5): the rules sheet remembers its scroll per table and player and each example's open state per player and rule; it has the `Match` tally, `Turn order · {n} decks` and the footer. Test: `theRulesSheetKeepsItsPlaceThroughAnUpdate`, `theRulesSheetHasItsThreeClosingBlocks`.
- **SV-8** (A §7): the void offer's countdown from `expires_at` is measured against the server's clock: `LiveAPIClient`, which every transport hands its `HTTPURLResponse` to, records the difference between each response's `Date` header and the device's clock and exposes it as `clockOffset`; the caller of `TableMenu.voidSeconds(until:now:)` passes `now` corrected by it. Test: `aCountdownAllowsForADeviceClockTwoMinutesFast` in `GolfKit/Tests/GolfAPITests/APIClientTests.swift`, the fake transport answering with a `Date` two minutes behind the device.
- **RS-13** (C2 §10.1): the menu's header is `{state.name}`, as the server sends it; P1's invented `Solo table` (`TableView.swift`) is removed with the old menu. Test: `theMenuIsHeadedByTheTablesOwnName`.

### Task 20: The coach, decided

**Files:** Create `GolfCore/Logic/Coach.swift`, `CoachWords.swift`, `LessonWords.swift`, `CoachBubble.swift`; `GolfAPI/Stores/CoachStore.swift`; modify `TableStore.swift`, `Endpoint.swift`. Test `CoachTests.swift`, `CoachStoreTests.swift`.

**Interfaces:** Produces
```swift
public enum CoachSpot: Hashable, Sendable { case card(seat: Int, index: Int), hand(seat: Int), scoreTag(seat: Int), drawPile, discardPile, heldCard, actions, confirm }
public struct CoachCard: Equatable, Sendable {
    public enum Kind: Sendable { case read, act, wait, choice }
    public let kind: Kind; public let label, title, foot: String?; public let text: String; public let spots: [CoachSpot]; public let showsValues, hasDoor: Bool }
public enum CoachEffect: Equatable, Sendable { case hold(Bool), lesson(Int?), pauseLesson, resumeLesson, quit }
public struct Coach: Equatable, Sendable {
    public enum Choice: Sendable { case learn, quit, door }
    public init(table: TableSnapshot, catalog: [RuleInfo], houseRuleCount: Int, place: String?)
    public var place: String { get }; public var step: Int { get }; public var percent: Int { get }    // "<table>[|lesson:<n>]#<step>"
    public mutating func update(_ table: TableSnapshot) -> [CoachEffect]
    public mutating func tap(afterMilliseconds: Double) -> [CoachEffect]; public mutating func press(_ choice: Choice) -> [CoachEffect]
    public func card(confirms: Bool, staged: Move?) -> CoachCard?; public func allows(_ move: Move) -> Bool }
public enum CoachBubble { public static func top(height: CGFloat, screen: CGFloat, spots: [ClosedRange<CGFloat>]) -> CGFloat }
@MainActor @Observable public final class CoachStore {
    public init(table: TableStore, client: any APIClient, preferences: PreferencesStore, storage: any DeviceStorage, catalog: CatalogStore, notify: @escaping (String) -> Void)
    public private(set) var coach: Coach?; public private(set) var refusals: Int }        // goes up: shake, haptic `lose`
// TableStore gains `public var allows: (Move) -> Bool`, asked by `send` and by every destination and tap P2 offers.
// Endpoint<TableSnapshot>: tutorial(as:), tutorialLesson(_: Int?, pause: Bool, resume: Bool, at: String). Endpoint<Acknowledgement>: holdTutorial(_: Bool, at: String)
```
- [ ] **Capture** `tutorial-lesson` (lessons 1 and 9) with `capture_snapshots.py`.
- [ ] **Failing tests** (G §4.3, §5–7; board.js:4937-5003, 5155-5250)
```swift
@Test func theDiscardPairsWithTheCardShown() throws {
    let coach = Coach(table: tutorial[3], catalog: catalog, houseRuleCount: 9, place: "\(tutorial[3].info.id)#6")
    #expect(coach.card(confirms: true, staged: nil)?.text == "The discard is a 4, and you already have a 4. Pair them up: drag the discard onto the face-down card above your 4. (You can also tap the discard, then that card.) Then tap Confirm.")
    #expect(coach.allows(.swap(index: 0)) && !coach.allows(.swap(index: 1)) && !coach.allows(.draw)) }
@Test func comingBackAtStepSevenStillLetsGolfbotGo() throws { … #expect(coach.update(tutorial[3]) == [.hold(true)]); … #expect(coach.step == 7); #expect(coach.tap(afterMilliseconds: 400) == [.hold(false)]) }
@Test func aDoubleTapDoesNotSkipAStep() throws { … _ = coach.tap(afterMilliseconds: 349); #expect(coach.step == 0); _ = coach.tap(afterMilliseconds: 350); #expect(coach.step == 1) }
@Test func progressCountsTheSteps() { #expect((1...15).map(Coach.percent) == [7, 13, 20, 27, 33, 40, 47, 53, 60, 67, 73, 80, 87, 93, 100]) }
@Test func aFreshDealStartsAgain() throws { #expect(Coach(table: tutorial[0], catalog: catalog, houseRuleCount: 9, place: "\(tutorial[0].info.id)#9").step == 0) }
@Test func strayingHidesTheCoach() throws { … _ = coach.update(tutorial[4]); #expect(coach.card(confirms: true, staged: nil) == nil && coach.allows(.draw)) }
@Test func theHouseRulesAreOfferedAfterTheGame() throws { … #expect(coach.card(confirms: true, staged: nil)?.title == "Learn the house rules?" && coach.press(.learn) == [.lesson(0)]) }    // tutorial[8]
@Test func lessonsSayWhereYouAre() throws { … #expect(first?.label == "House Rule 1 of 9" && last?.foot == "That's every house rule! Tap anywhere for your results") }
@Test func aRuleWithNoWordsIsStillTaught() throws { … #expect(card?.title == later.name && card?.text == later.description) }
@Test func theBubbleKeepsClear() {    // web/frontend.test.cjs
    func top(_ height: CGFloat, _ spots: ClosedRange<CGFloat>...) -> CGFloat { CoachBubble.top(height: height, screen: 874, spots: spots) }
    #expect(top(100) == 387 && top(100, 518...810) == 384 && top(100, 100...300) == 334 && top(100, 64...346, 372...502, 377...507) == 541)
    #expect(top(115, 722...884, 64...346) == 573 && top(400, 100...800) == 12) }
// CoachStoreTests
@Test func aRefusedMoveSendsNothing() async { … #expect(await table.send(.draw) == false && coach.refusals == 1); #expect(await server.log.isEmpty) }
@Test func golfbotIsNotLeftHeld() async { … #expect(await server.log == ["POST api/lobbies/t/tutorial-hold", "POST api/lobbies/t/tutorial-hold"]); #expect(said.count == 1) }    // letting go is tried twice, then told
@Test func aFinishedGameFinishesTheTutorial() async { … #expect(preferences.values.tutorial == 100) }
@Test func oneLessonIsAskedForAtATime() async { … #expect(await server.log.count == 1) }
```
- [ ] **Implement** from G §5–7: one `switch` for the 15 steps, one for a lesson's. The place is kept under `golf-tutor` in `DeviceStorage`: the web keeps it for the tab, and iOS closes apps unasked. *Windows*. Commit `feat: the Tutorial's coach, decided`.

### Task 21: The coach, drawn

**Files:** Create `CoachLayer`, `CoachBubbleView`, `CardValuesRow` in `GolfTable/Coach/`; modify P2's table view to ask `allows`. Test pictures: steps 1, 2, 7, 13, the offer, lesson 1; phone and iPad.

**Interfaces:** Consumes Task 20, `TableLayout`. Produces `CoachLayer(store: CoachStore, layout: TableLayout)`.

- [ ] **Draw** (G §4, §6.2): shade black 0.6 with holes 10 pt larger than each spot, radius 14; a line to the first; the bubble `min(36rem, width − 2.4rem)` at `CoachBubble.top`; new words fade up in 220 ms. `read` and `choice` take every touch, `act` and `wait` let them through.
- [ ] A refusal plays `lose` and shakes the bubble 0, −0.7, 0.6, −0.4, 0 rem in 360 ms. A lesson wears its label and a door, `Leave the house rules for now`; on the results `View` then sends `resumeLesson`. VoiceOver is told each new text, and a `read` step is one button.
- [ ] *CI*, both jobs. Commit `feat: the Tutorial's coach`.

### Task 22: The welcome, the ways into the Tutorial, and launch

**Files:** Create `GolfCore/Logic/WelcomeRule.swift`, `GolfFeatures/Welcome/WelcomeView.swift`, `GolfFeatures/Home/TutorialButton.swift`; modify `AppModel.swift`, `RootView.swift`, `HowToPlayPage.swift`. Test `WelcomeRuleTests.swift`, `AppModelTests.swift`, pictures.

**Interfaces:** Produces `WelcomeRule.isDue(isNewHere:isSignedIn:isSeated:isOffline:tutorial:) -> Bool`; `TutorialButton.line(for percent: Int) -> String?` (in `CoachWords.swift`); `AppModel.startTutorial() async`, `leaveWelcome(learns: Bool) async`. `AppModel.launch` and `start()` stay as P1 wrote them.

- [ ] **Failing tests** (tabs.js:1561-1570, 1694-1770; D2 §12.4; app.js:5685-5824)
```swift
@Test func aNewcomerIsWelcomedOnce() async { … #expect(app.router.route == .welcome); await app.leaveWelcome(learns: false); #expect(app.router.route == .home && storage.string(forKey: "golf-welcomed") == "1") }
@Test func aSeatAnAccountOrAStartedTutorialMeansNoWelcome() { … #expect(due == [true, false, false, false, false, false]) }    // each condition alone turns it off
@Test func aTutorialThatWillNotOpenGoesHome() async { … await app.leaveWelcome(learns: true); #expect(app.router.route == .home && said == ["The server has too many tables."]) }
@Test func aSeatedPlayerLandsOnHome() async { … #expect(app.router.route == .home && session.tableID == "t") }    // app.js:5719
@Test func theTutorialAsksBeforeLeavingAnotherTable() async { … #expect(app.leaveQuestion != nil); app.answerLeave(false); #expect(await server.log.isEmpty && session.tableID == "t") }
@Test func rulesThatDoNotComeFailTheLaunch() async { … #expect(app.launch == .failed("Can't reach Golf. Check your connection.")); await app.start(); #expect(app.launch == .ready) }
@Test func aTimeZoneThatIsRefusedSaysNothing() async { … #expect(app.launch == .ready && said.isEmpty) }
@Test func theTutorialButtonCounts() { #expect([0, 47, 100].map(TutorialButton.line) == ["Learn the basics in a few turns", "47% Completed", nil]) }
```
- [ ] **Implement**; *Windows*. The Tutorial leaves another table through `giveUpSeat()`; at its own table the server deals again.
- [ ] **Launch order:** preferences (so `isNewHere` is true to the last launch) → session and catalogs together → `sync(with:)` → time zone, silent → first page → presence → the what's-new sheet once home is up. P4 adds auto-join after the first presence; P5 the flags, and the split recap after the sheet.
- [ ] **The welcome** (G §8.2–8.4): `Welcome to` over the logo, `A custom version of the classic card game, designed by Spencer and Alex.`, `Skip`, `Learn to Play!`; letters arrive one by one; it leaves in 380 ms; still with `reducesMotion`. *CI*. Commit `feat: the welcome, the Tutorial's ways in, and the launch order`.

### Task 23: Played for real

**Files:** Modify `LiveServerTests.swift`, P1's simulator test, `PARITY.md`, `ROADMAP.md`, `DESIGN.md` §9.3.

- [ ] **Live, Windows** with `GOLFBOT_URL`: `theTutorialIsTaughtToItsEnd` plays only moves the coach `allows`, through 15 steps, the game's end, the offer and all nine lessons, and expects `percent == 100`; `aLessonIsLeftAndPickedUpAgain`; `aSoloTableWithChosenRulesIsPlayed` (Vanilla, best of 3); `soloRulesChangeBeforeTheFirstFlip`.
- [ ] **Simulator, CI**: fresh install → welcome → `Learn to Play!` → step 3 → leave → Settings → themes → `Play Solo` → two flips → table menu → `Leave table`; a picture at each stop.
- [ ] Tick the `PARITY.md` rows this closes and note the differences from Tasks 12, 13 and 20. Correct DESIGN §9.3: a seated player lands on home. Run every Windows suite and read every CI job. Commit `test: home, Solo and the Tutorial against a real server`.

## Blocked or deferred

| What | Needs |
|---|---|
| The feel of the pager, avatar wheel and haptics; the frame rate of the blur band | An iPhone |
| `Sign in` when a guest leaves Practice; settings syncing for a real account | Google and Apple accounts, then P5. The hook and its tests are here |
| Turning notifications on | An Apple developer account and a server deploy, then P8. History needs neither |
| `Privacy`: the page describes the website, not the app | Spencer or Alex, before release |

## Questions

1. **When iOS closes the app in the middle of a game, where should it open again?** DESIGN §9.3 says at the table. The web opened from the Home Screen lands on Play with `Resume your table`. *Planned: as the web.*
2. **The closing note in Settings** says "This website has been programmed by …". *Planned: "app" in place of "website", nothing else changed (DESIGN O9).*
