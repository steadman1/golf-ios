# GolfCore review remediation implementation plan

> **Status, 24 December 2026: closed.** R1–R3 were done here. R4–R6 are covered by `TableConnection` and `MoveSender` in `GolfKit`, using the web's rules rather than the ones below. `Packages/GolfCore` no longer exists. See the [unified roadmap](../../ios-port/ROADMAP.md#4-where-the-two-codebases-disagreed).

> **For agentic workers:** Use `superpowers:subagent-driven-development` with independent review per task, or `superpowers:executing-plans` for inline execution. Track steps with checkboxes. This document authorizes no implementation by itself.

**Goal:** Restore the first Practice flip and ensure only a synchronized, current seat can submit a server-offered move once.

**Architecture:** Keep `TurnOptions` pure. `RoomStore` owns version ordering, presence and pending request identity. `RoomConnection` owns socket lifetime, recovery and serialized delivery with an explicit source and generation. `GolfAPI` protects requests at the transport boundary.

**Tech Stack:** Swift 6, SwiftPM, Foundation, conditional FoundationNetworking, XCTest and injected fakes. No new runtime dependencies.

**Spec:** Read the [porting study](../specs/2026-12-19-golf-ios-port.md), [roadmap verification contract](2026-12-19-ios-port.md#working-agreement-and-verification), [A1–A4](2026-12-19-first-online-turn.md) and [B1](2026-12-19-house-practice.md). This is one portable repair slice before SwiftUI integration.

## Global constraints

- GolfBot owns deals, legality, decisions and results. Never infer targets, hidden cards or a winner from visible cards.
- Require standard two-seat House 14 and exactly the nine enabled keys in `waiting.rules`. Preserve approval of setup flips for either seat. Reject an unsupported mandatory decision.
- Input requires active, connected, synchronized state, a matching room, seat, generation and version, and no pending submission. A version, seat or room change invalidates staged input. A5/B2 own the actual UI selection.
- Keep [the reference capture](../reference/golfbot-4dd1b2b.json) and its bundled copy unchanged. Modify only in-memory copies. Keep the byte comparison and credential/hidden-card tests.
- Preserve Swift 6 isolation, the existing provisional iOS 17 and macOS 14 floors, HTTPS/WSS prefixes, one player session and cookie store, and exact move JSON. No live traffic, credentials, app target or server changes.
- Use one writer per file. Work serially below. R1 and R2 are independent. R3 → R4 → R5 share the connection. R6 combines all five.

---

## Baseline and review decisions

Original review `db2412b..ee8e6c0`. Rechecked by inspection on `alex-qwen` at `fee2fc5`. The original 85-test report predates three commits. It is not acceptance evidence for this revision.

| Finding | Evidence at planning time | Owner |
|---|---|---|
| 3 | `537952b` checks safe state, but treating every `set_rules` as mandatory blocks both `practice` and `soloAgain`. Both offer six flips. | R1 |
| 12 | The two-order test compares two unrestricted hands. | R1 |
| 4 | The production data task can follow a redirect before the response check. | R2 |
| 5, 6 | `fee2fc5` validates HTTP room IDs and `420c400` fixes root socket URLs. Existing tests cover both. | Verify only |
| 9 | Real presence is lost, equal versions replace gameplay, and recovery HTTP uses the socket callback without a source. | R3 |
| 2, 8 | Stale completions and timers can replace sockets. Opening a socket resets the retry budget. | R4, R5 |
| 1, 7 | The board can appear connected during failed sync or after background socket loss. | R5 |
| 10 | `537952b` checks `move.version == current.version` before allocating a UUID. | Verify only |
| 11, 13 | Tests omit actual generation and pending-state checks. The secondary stream retains every frame. | R4–R6 |

### Preflight for the implementing agent

- [ ] From the repository root, inspect the current branch, changes and commits since this plan. If the head moved, map new fixes to the rows above before editing. Preserve other work. Never revert a working fix to manufacture a red test.

```powershell
git status --short --branch
git log --oneline ee8e6c0..HEAD
git diff --stat fee2fc5 HEAD -- Packages/GolfCore
swift --version
swift test --package-path Packages/GolfCore
```

- [ ] On this Windows checkout, if Swift or XCTest DLLs are missing from PowerShell, use Git Bash at the repository root and source `. .superpowers/sdd/2026-12-19-ios-port/swift-env.sh` in that shell if present. That helper is local. Other checkouts need a working Swift 6 environment.
- [ ] Confirm nonzero XCTest discovery and inspect the results of `testHTTPRoutesRejectInvalidRoomIDs`, `testSocketRejectsInvalidRoomIDs`, both `testSocketResolvesRoot…` cases and `testStaleMoveVersionIsRejected`. Reopen only failed requirements. Distinguish baseline failures from new failures.
- [ ] For each task run its focused command before and after the change. Confirm the expected assertion fails first for new behavior. Then run `swift test --package-path Packages/GolfCore` and `git diff --check`, review against the named cases, and commit only the task files when green. A missing check stays pending. The trailing Swift Testing report can show zero even when XCTest ran.

### File map

All paths below expand from **Core** = `Packages/GolfCore/Sources/GolfCore/` and **Tests** = `Packages/GolfCore/Tests/GolfCoreTests/`. Line references describe `fee2fc5`.

| Files | Responsibility |
|---|---|
| Core/TurnOptions.swift, Tests/TurnOptionsTests.swift | Submitted intent and legal target matrix |
| Core/GolfAPI.swift, Tests/GolfAPITests.swift | URLSession redirect handling and existing request contracts |
| Core/Models.swift, Core/RoomStore.swift, Tests/RoomStoreTests.swift | Decode presence and reconcile equal versions |
| Core/RoomConnection.swift, Tests/RoomConnectionTests.swift | Delivery source, generations, timers, activation, recovery and bounded snapshots |
| Tests/ConnectionTestSupport.swift (new) | Deterministic controls for suspended operations and ordered observations |

### Task R1 · Restore legal Practice openings and test both action orders

**Modify** Core/TurnOptions.swift (52–103) and Tests/TurnOptionsTests.swift (116–134, 174–208). Consume `RoomSnapshot.game` and `LegalMoves`. Preserve `TurnOptions.move(for: TurnIntent) -> Move?`.

- [x] Add the following regression to `TurnOptionsTests`. Keep the existing negative case for `set_rules` on `narrow`.

```swift
func testPracticeOpeningsAllowServerFlips() throws {
    for key in ["practice", "soloAgain"] {
        let room = try fixture(key, as: RoomSnapshot.self)
        let legal = try XCTUnwrap(room.game?.legal)
        XCTAssertTrue(legal.setRules)
        XCTAssertEqual(legal.flip, Array(0..<6))
        let options = TurnOptions(room: room)
        for index in legal.flip {
            XCTAssertEqual(options.move(for: .flip(index)),
                           .flip(index: index, version: room.version), key)
        }
        XCTAssertNil(options.move(for: .draw))
    }
}
```

- [x] Run `swift test --package-path Packages/GolfCore --filter TurnOptionsTests`. Expect nil flips at versions 0 and 4. A regression here prevents the first playable turn.
- [x] Pass `game.phase` into `hasUnknownMandatoryDecision(_ legal: LegalMoves, phase: String) -> Bool`. Use this predicate. Keep the safe-state, playing status, version, exact rule set, deciding seat and legal-array checks. Never generate a rule-edit action.

```swift
!legal.pick.isEmpty || !legal.arrange.isEmpty ||
legal.trade.contains { !$0.isEmpty } || legal.guess || legal.bonus ||
legal.keepLayout || (legal.setRules && phase != "setup")
```

- [x] Replace the misleading two-order test. Use `drawn` → flip 4 → `narrow` for the captured order. For the other order, use `revealed` → draw → a **synthetic** response with seat 1, held card, legal swap [2], discard true, no draw, flip or end turn. Supply the server response explicitly in the test. Neither order is simulated by deriving moves from cards. Compare single-target behavior at each server-selected index.

```swift
let drawn = try fixture("drawn", as: RoomSnapshot.self)
let revealed = try fixture("revealed", as: RoomSnapshot.self)
XCTAssertEqual(TurnOptions(room: drawn).move(for: .flip(4)), .flip(index: 4, version: 6))
XCTAssertEqual(TurnOptions(room: revealed).move(for: .draw), .draw(version: 9))
let second = try mutatedFixture("revealed") { object in
    var game = try XCTUnwrap(object["game"] as? [String: Any])
    var legal = try XCTUnwrap(game["legal"] as? [String: Any])
    game["phase"] = "drawn_revealed"
    game["held"] = ["rank": 1, "label": "A", "suit": "C", "points": 1]
    legal["draw"] = false
    legal["end_turn"] = false
    legal["discard"] = true
    legal["swap"] = [2]
    game["legal"] = legal
    object["game"] = game
    object["version"] = 10
}
let first = try fixture("narrow", as: RoomSnapshot.self)
for (room, target) in [(first, 4), (second, 2)] {
    let options = TurnOptions(room: room)
    XCTAssertEqual((0..<6).filter { options.move(for: .swap($0)) != nil }, [target])
    XCTAssertEqual(options.move(for: .discard), .discard(version: room.version))
    XCTAssertNil(options.move(for: .draw))
    XCTAssertNil(options.move(for: .endTurn))
    XCTAssertTrue((0..<6).allSatisfy { options.move(for: .flip($0)) == nil })
}
```

- [x] Change the test helper parameter to `_ mutate: (inout [String: Any]) throws -> Void` and call `try mutate(&object)`. Repeat the alternate order with a scripted seat-1 `revealed` copy whose server lists [4] before and after drawing, asserting both orders now return exactly [4]. Keep the [2] case to catch hardcoding.
- [x] Verify a missing viewer, unknown phase, extra enabled rule, unknown version and nonempty pick, arrange or trade all yield nil. Retain `seatOne` and the five exact JSON comparisons. Repeat the focused and full checks. Commit `fix: preserve legal House opening flips and test narrowed decisions`.

### Task R2 · Reject redirects before URLSession follows them

**Modify** Core/GolfAPI.swift (109–133, 231–233, 269–290) and Tests/GolfAPITests.swift (286–315). Consume `HTTPTransport.data(for:)`. Preserve the injected URLSession and `GolfAPIError.crossOriginRedirect(URL)`.

- [x] Add a production transport test using a test-only `URLProtocol` in an ephemeral session. Return a 307 from `golf.test` to `other.test` and count every request to the second host. Intercept **both** hosts so no traffic can escape. Check the typed error and zero second requests. Also cover 302, a port change, scheme downgrade and protocol-relative Location. Keep the recording test for classification.
- [x] Where FoundationNetworking cannot simulate a redirected URLProtocol request, exercise the actual delegate decision directly without emitting a redirect from URLProtocol. Use `@testable import GolfCore` for the internal delegate. Use this independent callback check on every platform.

```swift
func testTransportDeclinesRedirectBeforeFollow() async throws {
    let source = try XCTUnwrap(URL(string: "https://golf.test/golf/api/solo"))
    let target = try XCTUnwrap(URL(string: "https://other.test/collect"))
    let response = try XCTUnwrap(HTTPURLResponse(url: source, statusCode: 307,
        httpVersion: nil, headerFields: ["Location": target.absoluteString]))
    let session = URLSession(configuration: .ephemeral)
    defer { session.invalidateAndCancel() }
    let task = session.dataTask(with: source) // Never resume.
    let decision: URLRequest? = await withCheckedContinuation { continuation in
        RedirectGuard().urlSession(session, task: task,
            willPerformHTTPRedirection: response, newRequest: URLRequest(url: target)) {
                continuation.resume(returning: $0)
            }
    }
    XCTAssertNil(decision)
}
```

- [x] Run `swift test --package-path Packages/GolfCore --filter GolfAPITests`. Expect the missing guard or an attempted second request. Test the production wiring as well as the helper. Record unsupported integration coverage separately.
- [x] Refuse all redirects for these exact API routes, including same-origin redirects, matching the portable client's existing rejection of raw 3xx. Preserve the original response for `checkRedirect`. Keep the existing origin comparison including the effective port. A final-URL comparison alone cannot prevent a second request. Replace the continuation in `URLSessionTransport.data(for:)` with the task delegate path. Verify the selected Swift 6 toolchain actually invokes the delegate. If it lacks per-task support, use a delegate-backed player session with the same cookie store and require it for that transport. Do not silently fall back to an unguarded shared session.

```swift
final class RedirectGuard: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

// Inside URLSessionTransport.data(for:)
let (data, response) = try await session.data(for: request, delegate: RedirectGuard())
guard let http = response as? HTTPURLResponse else { throw GolfAPIError.invalidResponse }
return (data, http)
```

- [x] Confirm same-origin redirects produce `invalidResponse`, 401 refresh still happens only once, and timeout/invalid JSON never cause a second POST. Update misleading comments about automatic redirects. Repeat the focused and full checks. Commit `fix: refuse API redirects before following the target`.

### Task R3 · Keep live presence separate from gameplay

**Modify** Core/Models.swift (139–222), Core/RoomStore.swift (49–78), Core/RoomConnection.swift (83, 111–124, 216, 277, 308), Tests/RoomStoreTests.swift (15–22, 71–87) and Tests/RoomConnectionTests.swift (194–206). Consume `RoomStore.accept(_:from:generation:) -> Bool`. Produce `RoomSnapshot.connected: [Bool]?` and a source-aware sink.

- [x] Replace the `name` presence proxy in store tests. Use in-memory versions of `practice` and `practiceFlip` with the same ID, viewer and version but different hands and presence. This deliberately inconsistent payload detects wholesale replacement.

```swift
func testEqualLiveFrameOnlyChangesPresence() throws {
    let base = try fixture("practice", as: RoomSnapshot.self)
    var object = try fixtureObject("practiceFlip")
    object["version"] = base.version
    let live = try decodeFixture(object, as: RoomSnapshot.self)
    var store = RoomStore(initial: base, generation: 1)
    let id = try XCTUnwrap(store.begin(.flip(index: 4, version: base.version)))
    XCTAssertFalse(store.accept(live, from: .socket, generation: 1))
    XCTAssertEqual(store.current.game, base.game)
    XCTAssertEqual(store.pendingRequest, id)
    XCTAssertEqual(store.current.connected, [true, true])
    XCTAssertFalse(store.accept(base, from: .http, generation: 1))
    XCTAssertEqual(store.current.connected, [true, true])
}
```

- [x] Run `swift test --package-path Packages/GolfCore --filter RoomStoreTests`. Expect missing `connected`, then changed gameplay with the old wholesale assignment.
- [x] Add `connected` to CodingKeys, decode with `decodeIfPresent([Bool].self, forKey: .connected)`, and append a defaulted `connected: [Bool]? = nil` to the public initializer. Declare `public private(set) var connected: [Bool]?`. Inside `RoomSnapshot` add the helper below. Only call it after store identity checks in the equal-version socket branch. Ignore absent or malformed presence without erasing known values. Retain newer-version replacement.

```swift
mutating func mergePresence(from live: RoomSnapshot) {
    guard let seats = live.connected, seats.count == Self.supportedSeatCount else { return }
    connected = seats
}
```

- [x] Add a labeled `onSnapshot:` initializer with `typealias SnapshotSink = @Sendable (RoomSnapshot, SnapshotSource, Int) -> Void`. Keep the two-argument `onFrame:` initializer as an adapter for observers. Use the new sink for store delivery. At all three delivery sites pass the captured generation. Keep the public snapshot stream as an observation surface. Replace the stored `onFrame` closure with `private let onSnapshot: SnapshotSink`. Have the old initializer delegate with `onSnapshot: { room, _, token in onFrame(room, token) }`. The new initializer stores `onSnapshot` and the existing dependencies.

```swift
private func publish(_ room: RoomSnapshot, from source: SnapshotSource, generation token: Int) {
    guard token == generation, !isDisconnected, room.id == currentRoomID else { return }
    onSnapshot(room, source, token)
    framesContinuation?.yield(room)
}
```

- [x] Assert a socket frame reports `.socket` and foreground/decode recovery reports `.http`. Feed both through one serialized store. Test a delayed equal HTTP response after live presence, the existing 12 → 13 → 14 → late 13 trace, and rejected room/seat/generation changes. Repeat focused tests plus `swift test --package-path Packages/GolfCore --filter RoomConnectionTests` and full checks. Commit `fix: preserve live presence without replacing equal-version gameplay`.

### Task R4 · Invalidate stale opens, responses and timers

**Modify** Core/RoomConnection.swift (96–155, 180–220, 248–373), Tests/RoomConnectionTests.swift (13–176, 271–289, 368–385, 684–700). **Create** Tests/ConnectionTestSupport.swift. Consume `RoomSocketFactory.makeSocket(url:)` and R3's `SnapshotSink`. Keep `connect(roomID:)`, `disconnect()` and public `generation: Int`.

- [ ] Add a deterministic first-open gate. Use `waitUntil` in the existing test file to bound arrival checks. Always resolve parked continuations, including on failure. Keep the existing clock and lock-protected socket.

```swift
actor PausedFactory: RoomSocketFactory {
    private var pending: CheckedContinuation<any RoomSocket, Error>?
    let next = FakeRoomSocket()
    private var first = true
    var waiting: Bool { pending != nil }
    func makeSocket(url: URL) async throws -> any RoomSocket {
        if !first { return next }
        first = false
        return try await withCheckedThrowingContinuation { pending = $0 }
    }
    func resume(_ result: Result<any RoomSocket, Error>) {
        let saved = pending
        pending = nil
        saved?.resume(with: result)
    }
}
```

- [ ] Generalize the test factory parameter to `any RoomSocketFactory`. Add the following test body. Extend it with open A → open B → release A, and a late failure after B wins. Verify B still delivers, A is closed, and no retry or membership refresh is started for A.

```swift
let (api, _) = makeAPIWithSession(roomID: "solo-demo")
let factory = PausedFactory()
let connection = makeConnection(api: api, socketFactory: factory, clock: FakeClock()) { _, _ in }
let attempt = Task { try await connection.connect(roomID: "solo-demo") }
let parked = await waitUntil { await factory.waiting }
XCTAssertTrue(parked)
await connection.disconnect()
let late = FakeRoomSocket()
await factory.resume(.success(late))
_ = await attempt.result
let state = await connection.recoveryState
XCTAssertEqual(state, .idle)
do { try await late.send("ping")
    XCTFail("late socket still open")
} catch FakeRoomSocket.FakeSocketError.closed { }
```

- [ ] Run `swift test --package-path Packages/GolfCore --filter RoomConnectionTests`. Expect a late open to replace idle or B. Also schedule a retry for A, connect B, advance the clock past A's deadline and assert no third factory call.
- [ ] Centralize invalidation. Before a replacement or disconnect, advance the generation, cancel pending retry/heartbeat and receive work, synchronously close the obsolete socket, finish its stream and clear references. On disconnect clear `currentRoomID`. A new open reserves its generation **before** suspending. Call the same open path for explicit connects and retries. Only reset the retry budget for a new explicit attempt or after verified sync.

```swift
private func owns(_ token: Int, roomID: String) -> Bool {
    !isDisconnected && token == generation && currentRoomID == roomID
}

// In the shared open path after assigning the room and reserving a generation
let token = generation
let socket = try await openSocket(roomID: roomID)
guard owns(token, roomID: roomID), !Task.isCancelled else {
    socket.close()
    throw CancellationError()
}
currentSocket = socket
```

- [ ] Guard **both** success and catch paths after socket open, membership check, state request and control sends. Ignore superseded cancellation. Capture the original generation in timer closures and verify it on firing. Use a separate incrementing `syncID: Int` for overlapping syncs within one generation. Invalidate it on visibility changes and before new reconciliation. Never compare an actor property with itself.
- [ ] Record `(RoomSnapshot, SnapshotSource, Int)` synchronously in a lock-protected sink. Read via a synchronous snapshot accessor. Remove the per-frame unstructured recording tasks from ordering assertions. Assert exact generations for A and B, including reconnect to the same room. A delayed success **and** error from A must leave B's state, frame count and timer count unchanged. Repeat focused and full checks. Commit `fix: invalidate obsolete room operations across actor suspension`.

### Task R5 · Require a successful sync before enabling input

**Modify** Core/RoomConnection.swift (49–68, 136–173, 214–244, 248–366), Core/Models.swift (242–261), Tests/RoomConnectionTests.swift (216–269, 417–550, 578–683) and Tests/ConnectionTestSupport.swift. Consume R4's generation and sync identity. Produce `RoomConnection.isSynchronized: Bool` for the submission boundary. A safe waiting room still offers no move.

- [ ] Add a controllable state request. Never use `sessionData` as a successful state body. Give each scenario an explicit script for the paths it calls. Use `stateData(version:)` for a valid Practice state and separate session replies for membership checks.

```swift
actor PausedState: HTTPTransport {
    private var pending: CheckedContinuation<Data, Error>?
    var waiting: Bool { pending != nil }
    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        guard let url = request.url, url.path.hasSuffix("/state"), pending == nil,
              let response = HTTPURLResponse(url: url, statusCode: 200,
                  httpVersion: nil, headerFields: nil) else { throw URLError(.badURL) }
        let body = try await withCheckedThrowingContinuation {
            (c: CheckedContinuation<Data, Error>) in pending = c
        }
        return (body, response)
    }
    func resume(_ result: Result<Data, Error>) {
        let saved = pending
        pending = nil
        saved?.resume(with: result)
    }
}
```

- [ ] With Foundation and conditional FoundationNetworking imports, add this foreground case to `RoomConnectionTests`. Repeat with timeout, background before response, an unsafe playing state, and disconnect while suspended. Ensure no stale reply reaches the sink.

```swift
let transport = PausedState()
let api = GolfAPI(baseURL: URL(string: "https://golf.test/golf/")!, transport: transport)
let factory = FakeSocketFactory()
factory.enqueue(FakeRoomSocket())
let connection = makeConnection(api: api, socketFactory: factory, clock: FakeClock()) { _, _ in }
let body = try stateData(version: 7)
try await connection.connect(roomID: "solo-demo")
let activation = Task { await connection.setActive(true) }
let parked = await waitUntil { await transport.waiting }
XCTAssertTrue(parked)
let during = await connection.recoveryState
XCTAssertEqual(during, .reconciling)
await transport.resume(.success(body))
await activation.value
let after = await connection.recoveryState
XCTAssertEqual(after, .connected)
await connection.disconnect()
```

- [ ] Run `swift test --package-path Packages/GolfCore --filter RoomConnectionTests`. Expect early `.connected`. Replace legacy assertions that treated creation of a fake socket as proof of synchronization. Keep the live text/binary and malformed frame assertions.
- [ ] Enter `.reconciling` **before** awaiting visible or HTTP. Reuse one synchronization path after every active open, activation and decode failure. A valid live frame during an outstanding foreground fetch may advance the store but cannot release the gate. Only current, safe, matching state can signal success. Require a game for `status == "playing"`, keeping a game-less waiting room safe.

```swift
public var isSynchronized: Bool {
    isActive && !isDisconnected && currentSocket != nil && recoveryState == .connected
}

// In the sync operation, after reserving syncID and capturing token and roomID
let operation = syncID
let snapshot = try await api.state(roomID: roomID)
guard owns(token, roomID: roomID), operation == syncID,
      isActive, currentSocket != nil else { return }
guard snapshot.id == roomID, snapshot.isStateSafe else {
    recoveryState = .updateRequired
    return
}
publish(snapshot, from: .http, generation: token)
retryCount = 0
recoveryState = .connected
```

- [ ] Apply the same identity check on errors. Bind the first valid viewer for a room in the actor. Keep it across reconnects to that room. Check both HTTP and live deliveries against it. Reject a changed viewer, disable input and recheck membership. Clear the binding for a deliberate disconnect or new room. For the same seat on a new generation, initialize a fresh store from the last accepted snapshot, retaining its version floor. Ignore old callbacks and reconcile any ambiguous submission before enabling new input. Never adopt a new generation simply because a callback carries it. Verify the following transitions with the fake clock and explicit transport scripts.

| Event | Expected observation |
|---|---|
| Inactive or no successful sync yet | Input blocked even when an old room is still visible. No heartbeat or retry while inactive. |
| Background during retry or receive failure | Cancel timers, invalidate outstanding sync, send hidden when possible, never leave. Clear a dead socket even when inactive. Advancing 60 seconds creates no socket. |
| Foreground with dead socket | Open exactly one replacement, send visible once, fetch matching state and start one 20-second ping timer. A second activation adds no timer. |
| Refusal or state 403/404 | Recheck membership. Nil room returns home. A reported room is the only retry target. A different seat or room invalidates the old store. A transient session failure consumes the bounded retry budget. |
| Timeout, failed send, failed receive or open followed by failure before sync | Close failed socket once. Retry only while active after 1, 2, 4 seconds. Fourth consecutive failure yields `.retryExhausted`. A manual Retry starts a fresh budget. |
| Safe sync after a retry | Clear budget. Next loss starts at one second. Reject malformed/incompatible state with `.updateRequired` and no input. |

- [ ] Ensure every test that expects automatic retry activates the scene first. Test activation before connect as well as connect before activation. Prevent canceled callbacks from starting a heartbeat after background. Repeat focused and full checks. Commit `fix: gate room input on active synchronized recovery`.

### Task R6 · Prove one submission survives a lost response and bound the stream

**Modify** Core/RoomConnection.swift (126–130, 376–381) and Tests/RoomConnectionTests.swift (368–415, 551–576). Use Tests/ConnectionTestSupport.swift for the test harness. Consume `RoomStore.begin(_:) -> UUID?`, `finish(_:)`, `RoomConnection.isSynchronized` and R3's source-aware sink. Preserve `frames: AsyncStream<RoomSnapshot>` as a latest-state observation stream.

- [ ] Add a slow-consumer test. Capture `connection.frames` before delivering versions 1 through 100. Wait for the ordered sink to observe all 100 socket deliveries before pulling the first stream element. Use a bounded expectation for the observer. Expect version 100. Verify a disconnected stream completes and an old stream cannot deliver into a new store. Keep a separate two-frame test on the ordered sink.
- [ ] Run `swift test --package-path Packages/GolfCore --filter RoomConnectionTests`. Expect version 1 on the unbounded stream. Bound only this secondary observation path. Keep the source-aware sink lossless for reconciliation. Return an already finished stream when idle.

```swift
// In beginNewFramesStream(), finish the old continuation first.
let (stream, continuation) = AsyncStream<RoomSnapshot>.makeStream(
    bufferingPolicy: .bufferingNewest(1))
currentFrames = stream
framesContinuation = continuation

// In the frames getter
currentFrames ?? AsyncStream { $0.finish() }
```

- [ ] Replace the hand-issued POST count test with an integration test of the existing portable components. Put one real `RoomStore` behind a synchronous lock in a test harness. Use a synchronous `withStore<T>(_ body: (inout RoomStore) -> T) -> T` method. Never hold the lock across an await. Route the connection's `onSnapshot` directly through `accept`. Capture a harness initialized at generation zero in the sink, then assign `RoomStore(initial: initial, generation: token)` inside `withStore` after connect and before activation. Capture `token` from `await connection.generation` outside the lock. Script a version 1 state, a timed-out action and a version 2 recovery. Use a fresh harness per scenario. Use `@unchecked Sendable` only if every mutable field is protected by the same lock. Keep `import GolfCore` in the helper and conditional FoundationNetworking imports for HTTP types.

```swift
final class SubmissionHarness: @unchecked Sendable {
    private let lock = NSLock()
    private var store: RoomStore
    init(initial: RoomSnapshot, generation: Int) {
        store = RoomStore(initial: initial, generation: generation)
    }
    func withStore<T>(_ body: (inout RoomStore) -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return body(&store)
    }
    func prepare(_ intent: TurnIntent, synchronized: Bool, generation: Int) -> (Move, UUID)? {
        withStore { store in
            guard synchronized, generation == store.generation, store.current.canAcceptInput,
                  let move = TurnOptions(room: store.current).move(for: intent),
                  let id = store.begin(move) else { return nil }
            return (move, id)
        }
    }
}
```

- [ ] Assert zero prepared moves before sync. After activation, pass the real connection readiness and generation to `prepare`. Unwrap the first flip, call `api.send` once with its captured room ID and assert the timeout. Attempt another tap through the same preparation path before reconciling. It must return nil while the original UUID remains pending. Deliver live version 2 and then an equal HTTP recovery. Assert current version 2, one gameplay transition and cleared pending state. Start a second request without sending it, finish the old UUID and assert the second UUID survives. Count exactly one `/action` and verify its JSON version was 1. Use this sequence with the activated `connection`, `harness`, `token`, `api`, `transport` and `socket` from the setup. Have the sink increment a transition counter only when `accept` returns true.

```swift
let ready = await connection.isSynchronized
let (move, requestID) = try XCTUnwrap(harness.prepare(.flip(4), synchronized: ready, generation: token))
let roomID = harness.withStore { $0.roomID }
do {
    _ = try await api.send(move, roomID: roomID)
    XCTFail("expected the scripted timeout")
} catch let error as URLError {
    XCTAssertEqual(error.code, .timedOut)
}
XCTAssertNil(harness.prepare(.flip(5), synchronized: ready, generation: token))
XCTAssertEqual(harness.withStore { $0.pendingRequest }, requestID)
socket.deliver(.binary(try stateData(version: 2)))
let advanced = await waitUntil { harness.withStore { $0.current.version == 2 } }
XCTAssertTrue(advanced)
let recovery = try await api.state(roomID: roomID)
XCTAssertFalse(harness.withStore { $0.accept(recovery, from: .http, generation: token) })
XCTAssertNil(harness.withStore { $0.pendingRequest })
let nowReady = await connection.isSynchronized
let (_, newerID) = try XCTUnwrap(harness.prepare(.flip(5), synchronized: nowReady, generation: token))
harness.withStore { $0.finish(requestID) }
XCTAssertEqual(harness.withStore { $0.pendingRequest }, newerID)
XCTAssertEqual(actionRequestCount(transport), 1)
let action = try XCTUnwrap(transport.requests.first { $0.url?.path.hasSuffix("/action") == true })
let data = try XCTUnwrap(action.httpBody)
let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
XCTAssertEqual(json["version"] as? Int, 1)
await connection.disconnect()
```
- [ ] Repeat using 409 and an HTTP state refresh without a live frame. Confirm failed refresh retains the gate. A matching, authoritative equal-version refresh may explicitly finish the matching request once its outcome has been reconciled. An unsolicited equal presence frame cannot. Do not add automatic action replay.
- [ ] Test store replacement with a new room or viewer at the same numeric version. Discard prior intent and reject prior generation. A test harness proves the package contract only. A5/B2 must separately exercise the real app submission path and staged selection reset.
- [ ] Repeat focused and full checks. Commit `test: cover lost action recovery and bound the room snapshot stream`.

## Final verification and handoff

- [ ] Inspect the branch diff and verify neither fixture changed. Run these from the repository root on the final candidate.

```powershell
git diff --check fee2fc5 HEAD
git diff --exit-code db2412b -- docs/superpowers/reference/golfbot-4dd1b2b.json
git diff --exit-code ee8e6c0 -- Packages/GolfCore/Tests/GolfCoreTests/Fixtures/golfbot-4dd1b2b.json
swift test --package-path Packages/GolfCore
git status --short --branch
```

- [ ] Confirm nonzero XCTest results for ModelsTests, GolfAPITests, EndpointsTests, TurnOptionsTests, RoomStoreTests and RoomConnectionTests. Require the byte comparison, exact move JSON, negative decisions, suspended-operation races, membership loss, retry exhaustion and one-POST scenarios to run. Repeat the asynchronous suite with the fake clock to catch scheduler dependence.
- [ ] Request fresh-context review of the full candidate against the four product rules and all 13 findings. Record the revision, test counts, unresolved findings and any unavailable platform checks. Never mark an unobserved redirect path verified.
- [ ] Keep actual iPhone cookie delivery, live WSS recovery, SwiftUI staging and device play in their existing roadmap gates. Passing these portable checks closes only the package repair slice.
