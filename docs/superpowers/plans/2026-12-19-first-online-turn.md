# A · First online turn implementation plan

[Roadmap and checks](2026-12-19-ios-port.md) · [Next — complete House Practice](2026-12-19-house-practice.md)

> For agentic workers, use Superpowers’ subagent-driven-development or executing-plans skill to implement the tasks in order after review. Tick each box only after verifying the step.

**Goal** — On an iPhone, a guest starts online Practice, chooses two opening cards, waits for Golfbot if necessary and completes a normal turn by flipping and keeping a card. A browser opponent can replace Golfbot in a controlled second test.

**Architecture** — One SwiftUI target presents a Swift package that owns the session, room transport and snapshot updates. GolfBot owns every deal, decision and score. Solo and cross-play share one board and one set of action requests.

**Tools** — Swift, SwiftUI, Foundation URLSession, XCTest, Swift Package Manager and Xcode on macOS. See the [porting study](../specs/2026-12-19-golf-ios-port.md) for the protocol and release sequence.

## Scope and evidence

This engineering build exercises one legal path through a turn. A full game, all House abilities, hosting from iPhone, account login and distribution follow in later milestones. Offline execution is deferred. A lost connection disables moves and offers recovery.

The reference is [GolfBot 4dd1b2b](https://github.com/alexslep04/GolfBot/tree/4dd1b2b15bb8ab00a4258a640cb234998fb423c0). A local in-memory FastAPI test reported patch 1.7.0 and House version "14". A guest started Practice at version 0 with legal flips 0 through 5. Flipping index 4 returned HTTP 200. The HTTP snapshot and the socket frame both showed version 1. The card identity varies. The test used an explicit WSS URL on the same host under /golf/. A relative socket path failed in the test harness. Confirm cookie delivery independently on device.

## Global constraints

- Keep the first deployment configurable. Use a test server with HTTPS and WSS. Production credentials, player data and hardcoded personal hostnames stay out of this repository.
- Use one session and cookie store per player. Preserve the base URL path. Show the active room before any operation that might replace it.
- Render only information returned for the viewer. Never compute a hidden card, bot move, legal target or score locally.
- Use controlled test deals for deterministic UI checks. On a random live deal, stop at an unsupported decision and record the phase. Never skip a mandatory decision.
- Select the deployment target against the actual test phones before creating the app target. Run package tests from `Packages/GolfCore`. Use a Mac with Xcode for the simulator and physical device checks.

## Review focus

| Failure to reproduce | Expected behavior | Task |
| --- | --- | --- |
| Waiting snapshot has no game | Show waiting state, retain room ID | 1 |
| Socket loses the base path or secure cookie | Refuse input and recover the session | 2 and 4 |
| Bot advances before the flip response arrives | No rollback or second animation | 3 |
| Backgrounding overlaps an action timeout | One active connection and no replay | 4 |
| Browser host closes the room during join | No phantom seat or abandoned existing game | 6 |

## Files and order

Tasks 1–4 create `Packages/GolfCore/Package.swift`, source files under `Sources/GolfCore/` and matching tests under `Tests/GolfCoreTests/` within the package. Task 5 adds the app and UI tests. Task 6 reuses both targets. All file names below are proposed. Commit only the named work after its checks pass.

### 1. Decode what one player can see

- [ ] Create the GolfCore library and XCTest target. Add `.build/`, `DerivedData/` and `xcuserdata/` to the root `.gitignore`. Copy the [reference examples](../reference/golfbot-4dd1b2b.json) into `Tests/GolfCoreTests/Fixtures/` and register that directory as test resources. Check byte parity with the source when updating it. In `Fixture.swift`, load JSON by key from Bundle.module using `func fixture<T: Decodable>(_ name: String, as type: T.Type) throws -> T`. Decode the selected object only. Public lobby, preview and guest session responses have different schemas.
- [ ] In `ModelsTests.swift`, assert that the waiting room has a nil game, setup has legal flips 0…5 and the first flip shows slot 4 with the remaining hidden slots still unknown. Omit version in a negative fixture and require a decoding error. Scan fixture keys for credentials.
- [ ] Run `swift test --filter ModelsTests`. Confirm failure on missing models.
- [ ] Add `Models.swift` with Decodable Session, RoomSnapshot, Game, Slot, Card and LegalMoves. Map room_id to roomID, end_turn to endTurn and retain viewer, status, version, phase, players, decision player, scores and legal targets. Require room identity and version. Allow game and slot.card to be nil. Ignore additive fields.
- [ ] Preserve the distinction between the room's `players` count and `game.players` arrays. In the supported two-seat mode require two hands of six and a valid viewer before rendering. A malformed hand or unknown phase must disable input and offer refresh. Expose only the public package types and members needed by the app.
- [ ] Repeat the filtered tests, then run `swift test`. Commit the package and sanitized fixtures.

Use these assertions in ModelsTests. The complementary seatZero fixture has the same version and a different viewer.

```swift
func testSetupBelongsToBothSeats() throws {
    let room = try fixture("seatOne", as: RoomSnapshot.self)
    let game = try XCTUnwrap(room.game)
    XCTAssertEqual(room.viewer, 1)
    XCTAssertEqual(game.decisionPlayer, 0)
    XCTAssertEqual(game.legal.flip, Array(0...5))
    XCTAssertNil(game.players[1][4].card)
    let waiting = try fixture("waitingForOpening", as: RoomSnapshot.self)
    XCTAssertEqual(waiting.game?.legal.flip, [])
}
```

### 2. Open a session and send an intentional move

- [ ] Write `GolfAPITests.swift` using a recording URLProtocol. Assert that both root and /golf/ bases work, Practice sends practice true and best_of null, and a flip contains exactly the three fields shown below. Verify a 409 is distinguishable from a 403 and a bad response cannot trigger an automatic second POST.

```json
{"action":"flip","index":4,"version":12}
```

- [ ] Run `swift test --filter GolfAPITests` and confirm the missing client fails.
- [ ] In `Endpoints.swift` define `Endpoints(baseURL: URL)` and `func socket(roomID: String) throws -> URL`. Verify that https://golf.test/golf/ resolves to wss://golf.test/golf/ws/duel-demo for room duel-demo. Reject a room identifier containing a slash, dot segment or percent escape. Check the final host, port and prefix before attaching the session.
- [ ] Add `GolfAPI.swift` with injected base URL and URLSession. Implement `session() async throws -> Session`, `practice(username: String) async throws -> RoomSnapshot`, `state(roomID: String) async throws -> RoomSnapshot` and `send(_ move: Move, roomID: String) async throws -> RoomSnapshot`. Use the relative routes in the study. Define Move with flip(index, version) and endTurn(version) cases. Encode endTurn as end_turn without an index.
- [ ] Run both test suites with `swift test`. Check the recorded request bodies and commit the client and tests.

### 3. Reconcile the HTTP and live views

- [ ] Write `RoomStoreTests.swift` with the following trace. Add cases for an old connection generation, a new room with a lower version, equal-version presence changes and a second tap while a move is pending.

```swift
func testLateHTTPDoesNotUndoBotMove() {
    var store = RoomStore(initial: snapshot(12), generation: 1)
    XCTAssertTrue(store.accept(snapshot(13), from: .socket, generation: 1))
    XCTAssertTrue(store.accept(snapshot(14), from: .socket, generation: 1))
    XCTAssertFalse(store.accept(snapshot(13), from: .http, generation: 1))
    XCTAssertEqual(store.current.version, 14)
}
```

- [ ] Define the test helper `snapshot(_ version: Int) -> RoomSnapshot` using a copy of the setup fixture with the supplied version. Run `swift test --filter RoomStoreTests` and verify failure before implementing the store.
- [ ] Create `RoomStore.swift`. Implement the initializer and mutating `accept(_:from:generation:) -> Bool` from the test. Return true only for a newer gameplay version in the active room and generation. Merge live presence at equal versions without emitting another gameplay transition. A new room gets a new store. Keep pending request identity separate from gameplay version.
- [ ] Permit one submission at a time. Clear selection when the accepted version changes. On timeout or conflict, refresh state before re-enabling controls. Verify with `swift test` and commit.

Add `RoomStore.begin(_ move: Move) -> UUID?` and `finish(_ request: UUID)` as mutating methods. A second begin returns nil until the matching request completes or reconciliation replaces it. A late completion must never clear a newer pending request. Test this with two distinct UUIDs. Replacing the room or viewer resets both the store and generation.

### 4. Keep the seat across interruptions

- [ ] In `RoomConnectionTests.swift` inject a fake socket, clock and HTTP client. Verify two activations create one heartbeat, a stale close event has no effect, background sends hidden without leave, and a lost response followed by a changed state causes exactly one POST.
- [ ] Replay text and UTF-8 binary frames. Reject malformed JSON, invalid viewer indices and frames belonging to another room. Never keep the last board interactive after a decoding failure. Reconcile from the state endpoint and show an update message if that payload is also incompatible.
- [ ] Run `swift test --filter RoomConnectionTests` and verify the connection type is missing.
- [ ] Add `RoomConnection.swift` with `connect(roomID: String) async throws`, `setActive(_ active: Bool) async` and `disconnect()`. Reuse the API session. Deliver decoded frames to the active store on a single serialized path. Send visible on activation and text ping every 20 seconds while connected. Cancel obsolete receive loops and timers.
- [ ] Expose `RoomConnection.frames: AsyncStream<RoomSnapshot>` for the current connection. Recreate the stream on a new connection and cancel the previous consumer. Deliver each frame with its captured generation to the store. Test WSS refusal followed by a session with no room, then a transient transport failure. For the former return home. For the latter retry while active after 1, 2 and 4 seconds, then offer Retry. Reset on successful sync.
- [ ] On refusal, refresh session and verify membership. Reconnect only to the reported room. On foreground, fetch authoritative state before allowing moves. If the room disappeared, return home with an explanation. Prove those branches with the fake transport and run `swift test`. Commit.

### 5. Play a controlled Practice turn in SwiftUI

- [ ] Create `Golf.xcodeproj`, shared scheme Golf, `Golf/App/GolfApp.swift` and `GolfUITests/PracticeTests.swift`. Link the local package. Use a launch argument to select fixture transport in debug tests only.
- [ ] Create `Golf/App/TableModel.swift` as a main-actor observable owner of RoomStore and RoomConnection. Expose `snapshot: RoomSnapshot?`, `canSubmit: Bool`, `open(_ room: RoomSnapshot) async` and `submit(_ move: Move) async`. Feed HTTP results and socket frames through the same store. Capture each request's room, generation and ID before awaiting it. Use a controllable debug transport in `Golf/Debug/FixtureTransport.swift` with a test-only copy of the reference file, excluded from Release. Run separate UI scenarios per viewer.
- [ ] Test Resume instead of automatic replacement, two legal opening taps, waiting for the bot, flip then End Turn, duplicate delivery and a lost connection. Assert a hidden slot exposes no rank in its accessibility label. Verify an invalid tap sends zero requests.
- [ ] Use practice → practiceFlip for the first two frames. For the second flip and following normal turn, build a debug-only script using copies of choose, revealed and kept. Normalize the scripted copies to room solo-demo, viewer 0, consecutive versions and consistent visible slots. Remap the actor, decision player and legal options together. Assert the chosen first card stays visible through every transition. Keep the unaltered examples for decoder tests.
- [ ] Select an installed simulator with `xcrun simctl list devices available`. Set SIMULATOR_UDID to its identifier. Run the following from the repository root and confirm the expected UI assertions fail.

```sh
xcodebuild test -project Golf.xcodeproj -scheme Golf \
  -destination "platform=iOS Simulator,id=$SIMULATOR_UDID"
```

- [ ] Implement `Golf/Features/Home/HomeView.swift` and `Golf/Features/Table/TableView.swift`. Present guest session, Practice, Resume, connection state, both six-slot hands and End Turn. Keep server indices stable when the viewer is seat 1. Enable flips only for legal indices and End Turn only when legal.endTurn is true. Animate changed slots once.
- [ ] Add a test for explicit departure. Cancel the leave dialog, background and foreground, then deliberately leave. Expect one request only after confirmation. Add `GolfAPI.leave(roomID: String) async throws` and POST to api/lobbies/{id}/leave with no body. Accept left true, invalidate the old generation and return home. On an ambiguous response recheck the session before allowing a new game. Warn about losing an unfinished guest Practice streak. Verify an existing seat returns 409 if another table is requested.
- [ ] Repeat the simulator run. On an iPhone, verify the service returns the same room over HTTP and WSS, then lock and unlock during a bot turn. If the bot never advances, check the active WSS seat before changing the turn logic. Deliberately leave before trying A6. Record device, OS, patch, result and any unsupported phase in `docs/testing/first-online-turn.md`. Commit once the checks pass.

### 6. Validate the same board with a browser host

- [ ] Add `GolfUITests/CrossPlayTests.swift` and extend `GolfAPITests.swift`. Test a waiting House 1v1, a full room, a closed room and an existing active seat. Inspecting a link must send no join or leave request. Check viewer 1 sees their own hand below the piles.
- [ ] In `CrossPlayTests.swift`, have both seats flip from version 1. Let the browser move succeed and the phone receive 409 “The table changed.” Verify the phone refreshes, clears the stale selection and shows the remaining legal flips without a blocking alert. Assert no second POST until the player taps again, then use the refreshed version.
- [ ] Run the package and simulator checks and confirm the absent join flow fails.
- [ ] Add `lobby(id: String) async throws -> LobbySummary` and `join(id: String, username: String) async throws -> RoomSnapshot` to GolfAPI. Define LobbySummary in Models.swift using the public lobby response. In `Golf/Features/Home/JoinView.swift`, accept a pasted lobby link from the configured host and base path. Reject foreign hosts, unsupported modes and closed tables. Require explicit confirmation with no existing seat. Handle a race to the last place by refreshing the lobby.
- [ ] Apply the URL acceptance tests from [C2](2026-12-19-cross-play-beta.md) before requesting any URL. Parse an ID locally and call the configured API. Never fetch a pasted URL directly.
- [ ] Restrict the first demonstration to waiting, unrated House 14 standard 1v1 tables, best of three wins. Use `{"username":"Sam","via":"link"}` for the sample join. A successful join starts the game immediately. Test that neither player sends a separate ready or start request. During setup use legal.flip even when decisionPlayer differs from viewer. After setup enforce the deciding seat and legal targets.
- [ ] Run all tests. Host a controlled game in a separate browser session. Join on iPhone, make the opening flips, play a normal turn from each side and compare the public board and scores. Verify a third guest cannot read either seat’s private state. Interrupt the phone connection and recover the same seat. Record results and commit.

## Exit and next plan

The demonstration passes when both online journeys work on a physical phone, duplicate snapshots produce one visual change, and recovery never submits an extra move. Record any failed gate explicitly. The next plan completes draw, swap, discard, House bonuses, final scoring, results and redeal before expanding cross-play to iPhone hosting and shareable invites. Keep offline engine work outside these milestones.
