import XCTest
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import GolfCore

// MARK: - Fake socket

/// A scripted WebSocket stand-in. The test delivers frames or failures on
/// demand; `nextFrame()` parks until something arrives, so the connection's
/// receive loop stays alive while the test drives it.
final class FakeRoomSocket: RoomSocket, @unchecked Sendable {
    enum FakeSocketError: Error, Equatable { case closed }

    private let lock = NSLock()
    private var queue: [RoomFrame] = []
    private var parked: CheckedContinuation<RoomFrame, Error>?
    private var pendingError: Error?
    private var closed = false
    private var _sent: [String] = []

    var sentMessages: [String] {
        lock.lock(); defer { lock.unlock() }
        return _sent
    }

    func send(_ text: String) async throws {
        try sendLocked(text)
    }

    // NSLock may not be touched directly from an async context, so the critical
    // section lives in this synchronous helper.
    private func sendLocked(_ text: String) throws {
        lock.lock(); defer { lock.unlock() }
        guard !closed else { throw FakeSocketError.closed }
        _sent.append(text)
    }

    func nextFrame() async throws -> RoomFrame {
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<RoomFrame, Error>) in
            lock.lock()
            if closed { lock.unlock(); cont.resume(throwing: FakeSocketError.closed); return }
            if let error = pendingError { pendingError = nil; lock.unlock(); cont.resume(throwing: error); return }
            if !queue.isEmpty { let frame = queue.removeFirst(); lock.unlock(); cont.resume(returning: frame); return }
            parked = cont
            lock.unlock()
        }
    }

    func deliver(_ frame: RoomFrame) {
        lock.lock()
        if let cont = parked { parked = nil; lock.unlock(); cont.resume(returning: frame) }
        else { queue.append(frame); lock.unlock() }
    }

    func fail(_ error: Error) {
        lock.lock()
        if let cont = parked { parked = nil; lock.unlock(); cont.resume(throwing: error) }
        else { pendingError = error; lock.unlock() }
    }

    func close() {
        lock.lock()
        guard !closed else { lock.unlock(); return }
        closed = true
        let cont = parked
        parked = nil
        lock.unlock()
        cont?.resume(throwing: FakeSocketError.closed)
    }
}

/// Hands out preconfigured sockets (or scripted make failures).
final class FakeSocketFactory: RoomSocketFactory, @unchecked Sendable {
    private let lock = NSLock()
    private var sockets: [FakeRoomSocket] = []
    private var makeError: Error?
    private var _madeURLs: [URL] = []

    var madeURLs: [URL] { lock.lock(); defer { lock.unlock() }; return _madeURLs }
    var socketCount: Int { lock.lock(); defer { lock.unlock() }; return sockets.count }

    func enqueue(_ socket: FakeRoomSocket) { lock.lock(); sockets.append(socket); lock.unlock() }
    func failNextMake(_ error: Error) { lock.lock(); makeError = error; lock.unlock() }

    func makeSocket(url: URL) async throws -> RoomSocket {
        try makeSocketLocked(url: url)
    }

    // NSLock may not be touched directly from an async context, so the critical
    // section lives in this synchronous helper.
    private func makeSocketLocked(url: URL) throws -> RoomSocket {
        lock.lock(); defer { lock.unlock() }
        _madeURLs.append(url)
        if let error = makeError { makeError = nil; throw error }
        guard !sockets.isEmpty else { throw FakeRoomSocket.FakeSocketError.closed }
        return sockets.removeFirst()
    }
}

// MARK: - Fake clock

/// A virtual clock the test advances. Handlers run in deadline order; repeating
/// timers reschedule themselves.
final class FakeClock: ConnectionClock, @unchecked Sendable {
    private struct Entry {
        let interval: TimeInterval
        let repeating: Bool
        let handler: @Sendable () async -> Void
        var nextFire: TimeInterval
        var cancelled: Bool
    }

    private let lock = NSLock()
    private var entries: [UUID: Entry] = [:]
    private var currentTime: TimeInterval = 0

    var now: TimeInterval { lock.lock(); defer { lock.unlock() }; return currentTime }

    /// Number of live repeating timers (the heartbeat is the only one).
    var repeatingTimerCount: Int {
        lock.lock(); defer { lock.unlock() }
        return entries.values.filter { !$0.cancelled && $0.repeating }.count
    }

    var activeTimerCount: Int {
        lock.lock(); defer { lock.unlock() }
        return entries.values.filter { !$0.cancelled }.count
    }

    func schedule(after interval: TimeInterval, repeating: Bool, handler: @escaping @Sendable () async -> Void) -> any ConnectionTimer {
        lock.lock()
        let id = UUID()
        entries[id] = Entry(interval: interval, repeating: repeating, handler: handler, nextFire: currentTime + interval, cancelled: false)
        lock.unlock()
        return FakeClockTimer(id: id, clock: self)
    }

    func cancel(_ id: UUID) {
        lock.lock(); entries[id]?.cancelled = true; lock.unlock()
    }

    func advance(by delta: TimeInterval) async {
        let target = currentTimeSnapshot() + delta
        while let handler = popNextExpired(until: target) {
            await handler()
        }
    }

    private func currentTimeSnapshot() -> TimeInterval {
        lock.lock(); defer { lock.unlock() }
        return currentTime
    }

    // Picks the earliest expired timer, advances virtual time and reschedules or
    // cancels it, then hands back its handler to run outside the lock.
    private func popNextExpired(until target: TimeInterval) -> (@Sendable () async -> Void)? {
        lock.lock(); defer { lock.unlock() }
        var best: (id: UUID, entry: Entry)?
        for (id, entry) in entries where !entry.cancelled && entry.nextFire <= target {
            if best == nil || entry.nextFire < best!.entry.nextFire { best = (id, entry) }
        }
        guard let (id, entry) = best else { currentTime = target; return nil }
        currentTime = entry.nextFire
        if entry.repeating { entries[id]?.nextFire = entry.nextFire + entry.interval }
        else { entries[id]?.cancelled = true }
        return entry.handler
    }
}

struct FakeClockTimer: ConnectionTimer {
    let id: UUID
    let clock: FakeClock
    func cancel() { clock.cancel(id) }
}

// MARK: - Fixture-driven helpers

private func frameData(id: String, version: Int, viewer: Int) throws -> Data {
    var object = try fixtureObject("practice")
    object["id"] = id
    object["version"] = version
    object["viewer"] = viewer
    return try JSONSerialization.data(withJSONObject: object)
}

private func sessionData(roomID: String?) throws -> Data {
    var object: [String: Any] = [
        "username": "Player", "avatar": "club", "account": NSNull(), "patch": "1.7.0",
    ]
    if let roomID { object["room_id"] = roomID } else { object["room_id"] = NSNull() }
    return try JSONSerialization.data(withJSONObject: object)
}

private func makeConnection(
    api: GolfAPI,
    socketFactory: FakeSocketFactory,
    clock: FakeClock,
    onFrame: @escaping @Sendable (RoomSnapshot, Int) -> Void
) -> RoomConnection {
    let endpoints = Endpoints(baseURL: URL(string: "https://golf.test/golf/")!)
    return RoomConnection(api: api, endpoints: endpoints, socketFactory: socketFactory, clock: clock, onFrame: onFrame)
}

private func actionRequestCount(_ transport: RecordingTransport) -> Int {
    transport.requests.filter { $0.url?.path.hasSuffix("/action") == true }.count
}

/// Hold a state response until the test has observed the intervening live frame.
private actor PausedState: HTTPTransport {
    private var pending: CheckedContinuation<Data, Error>?
    var waiting: Bool { pending != nil }

    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        guard let url = request.url, url.path.hasSuffix("/state"), pending == nil,
              let response = HTTPURLResponse(url: url, statusCode: 200,
                                             httpVersion: nil, headerFields: nil)
        else { throw URLError(.badURL) }
        let body = try await withCheckedThrowingContinuation { pending = $0 }
        return (body, response)
    }

    func resume(_ result: Result<Data, Error>) {
        let saved = pending
        pending = nil
        saved?.resume(with: result)
    }
}

/// Record synchronously so the test can consume snapshots in delivery order.
private final class SnapshotRecorder: @unchecked Sendable {
    typealias Event = (room: RoomSnapshot, source: SnapshotSource, generation: Int)
    private let lock = NSLock()
    private var events: [Event] = []

    var snapshots: [Event] { lock.withLock { events } }

    func record(_ room: RoomSnapshot, _ source: SnapshotSource, _ generation: Int) {
        lock.withLock { events.append((room, source, generation)) }
    }
}

// MARK: - Tests

final class RoomConnectionTests: XCTestCase {

    // MARK: Presence and heartbeat

    func testVisibleOnActivationAndHiddenOnBackgroundWithoutLeave() async throws {
        let (api, _) = makeAPIWithSession(roomID: "solo-demo")
        let socket = FakeRoomSocket()
        let factory = FakeSocketFactory()
        factory.enqueue(socket)
        let clock = FakeClock()
        let connection = makeConnection(api: api, socketFactory: factory, clock: clock) { _, _ in }

        try await connection.connect(roomID: "solo-demo")
        await connection.setActive(true)
        XCTAssertEqual(socket.sentMessages, ["visible"])

        await connection.setActive(false)
        XCTAssertEqual(socket.sentMessages, ["visible", "hidden"])
        XCTAssertFalse(socket.sentMessages.contains("leave"), "backgrounding must not send leave")
    }

    func testTwoActivationsCreateOneHeartbeat() async throws {
        let (api, _) = makeAPIWithSession(roomID: "solo-demo")
        let socket = FakeRoomSocket()
        let factory = FakeSocketFactory()
        factory.enqueue(socket)
        let clock = FakeClock()
        let connection = makeConnection(api: api, socketFactory: factory, clock: clock) { _, _ in }

        try await connection.connect(roomID: "solo-demo")
        await connection.setActive(true)
        await connection.setActive(true)
        XCTAssertEqual(clock.repeatingTimerCount, 1, "two foreground events must leave one heartbeat")

        await clock.advance(by: 20)
        XCTAssertEqual(socket.sentMessages.filter { $0 == "ping" }.count, 1)
        await clock.advance(by: 20)
        XCTAssertEqual(socket.sentMessages.filter { $0 == "ping" }.count, 2)
    }

    func testHeartbeatCancelledOnBackground() async throws {
        let (api, _) = makeAPIWithSession(roomID: "solo-demo")
        let socket = FakeRoomSocket()
        let factory = FakeSocketFactory()
        factory.enqueue(socket)
        let clock = FakeClock()
        let connection = makeConnection(api: api, socketFactory: factory, clock: clock) { _, _ in }

        try await connection.connect(roomID: "solo-demo")
        await connection.setActive(true)
        XCTAssertEqual(clock.repeatingTimerCount, 1)
        await connection.setActive(false)
        XCTAssertEqual(clock.repeatingTimerCount, 0, "backgrounding stops foreground timers")
        await clock.advance(by: 60)
        XCTAssertFalse(socket.sentMessages.contains("ping"))
    }

    // MARK: Stale socket events

    func testStaleCloseHasNoEffect() async throws {
        let (api, _) = makeAPIWithSession(roomID: "solo-demo")
        let first = FakeRoomSocket()
        let second = FakeRoomSocket()
        let factory = FakeSocketFactory()
        factory.enqueue(first)
        factory.enqueue(second)
        let clock = FakeClock()
        let connection = makeConnection(api: api, socketFactory: factory, clock: clock) { _, _ in }

        try await connection.connect(roomID: "solo-demo")
        // Replacing the connection while the first socket is still live.
        try await connection.connect(roomID: "solo-demo")
        XCTAssertEqual(factory.socketCount, 0)
        // Closing the obsolete socket must not disconnect its replacement.
        first.close()
        let staleState = await connection.recoveryState
        XCTAssertEqual(staleState, .connected)
    }

    // MARK: Frame decoding and validation

    func testReplayTextAndUTF8BinaryFrames() async throws {
        let (api, _) = makeAPIWithSession(roomID: "solo-demo")
        let socket = FakeRoomSocket()
        let factory = FakeSocketFactory()
        factory.enqueue(socket)
        let clock = FakeClock()
        let received = FrameRecorder()
        let connection = makeConnection(api: api, socketFactory: factory, clock: clock) { snapshot, generation in
            Task { await received.record(snapshot, generation) }
        }

        try await connection.connect(roomID: "solo-demo")
        socket.deliver(.text(try String(data: frameData(id: "solo-demo", version: 1, viewer: 0), encoding: .utf8)!))
        socket.deliver(.binary(try frameData(id: "solo-demo", version: 2, viewer: 0)))
        let frames = await received.waitCount(2)
        XCTAssertEqual(frames.map(\.version), [1, 2])
    }

    func testRejectMalformedJSON() async throws {
        let (api, _) = makeAPIWithSession(roomID: "solo-demo")
        let socket = FakeRoomSocket()
        let factory = FakeSocketFactory()
        factory.enqueue(socket)
        let clock = FakeClock()
        let received = FrameRecorder()
        let connection = makeConnection(api: api, socketFactory: factory, clock: clock) { snapshot, generation in
            Task { await received.record(snapshot, generation) }
        }

        try await connection.connect(roomID: "solo-demo")
        socket.deliver(.text("{not json"))
        // A malformed frame must not be delivered; the connection reconciles instead.
        socket.deliver(.text(try String(data: frameData(id: "solo-demo", version: 1, viewer: 0), encoding: .utf8)!))
        let frames = await received.waitCount(1)
        XCTAssertEqual(frames.map(\.version), [1])
    }

    func testRejectInvalidViewerIndex() async throws {
        let (api, _) = makeAPIWithSession(roomID: "solo-demo")
        let socket = FakeRoomSocket()
        let factory = FakeSocketFactory()
        factory.enqueue(socket)
        let clock = FakeClock()
        let received = FrameRecorder()
        let connection = makeConnection(api: api, socketFactory: factory, clock: clock) { snapshot, generation in
            Task { await received.record(snapshot, generation) }
        }

        try await connection.connect(roomID: "solo-demo")
        socket.deliver(.text(try String(data: frameData(id: "solo-demo", version: 1, viewer: 7), encoding: .utf8)!))
        socket.deliver(.text(try String(data: frameData(id: "solo-demo", version: 2, viewer: 0), encoding: .utf8)!))
        let frames = await received.waitCount(1)
        XCTAssertEqual(frames.map(\.version), [2])
    }

    func testRejectFrameFromAnotherRoom() async throws {
        let (api, _) = makeAPIWithSession(roomID: "solo-demo")
        let socket = FakeRoomSocket()
        let factory = FakeSocketFactory()
        factory.enqueue(socket)
        let clock = FakeClock()
        let received = FrameRecorder()
        let connection = makeConnection(api: api, socketFactory: factory, clock: clock) { snapshot, generation in
            Task { await received.record(snapshot, generation) }
        }

        try await connection.connect(roomID: "solo-demo")
        socket.deliver(.text(try String(data: frameData(id: "duel-demo", version: 1, viewer: 0), encoding: .utf8)!))
        socket.deliver(.text(try String(data: frameData(id: "solo-demo", version: 2, viewer: 0), encoding: .utf8)!))
        let frames = await received.waitCount(1)
        XCTAssertEqual(frames.map(\.version), [2])
    }

    // MARK: Frames stream and generation binding

    func testLivePresenceSurvivesDelayedForegroundAndDecodeRecovery() async throws {
        let base = try fixture("practice", as: RoomSnapshot.self)
        let body = try stateData(version: base.version)
        var object = try fixtureObject("practiceFlip")
        object["version"] = base.version
        let live = try JSONSerialization.data(withJSONObject: object)
        let url = try XCTUnwrap(URL(string: "https://golf.test/golf/"))
        let transport = PausedState()
        let socket = FakeRoomSocket()
        let factory = FakeSocketFactory()
        factory.enqueue(socket)
        let received = SnapshotRecorder()
        let connection = RoomConnection(
            api: GolfAPI(baseURL: url, transport: transport), endpoints: Endpoints(baseURL: url),
            socketFactory: factory, clock: FakeClock(), onSnapshot: received.record
        )

        try await connection.connect(roomID: base.id)
        let token = await connection.generation
        let activation = Task { await connection.setActive(true) }
        guard await waitUntil({ await transport.waiting }) else {
            await connection.disconnect()
            return XCTFail("Expected a foreground state request")
        }
        socket.deliver(.binary(live))
        let delivered = await waitUntil { received.snapshots.count == 1 }
        XCTAssertTrue(delivered)
        await transport.resume(.success(body))
        await activation.value
        XCTAssertEqual(received.snapshots.map(\.source), [.socket, .http])

        socket.deliver(.text("{not json"))
        let recoveryStarted = await waitUntil { await transport.waiting }
        XCTAssertTrue(recoveryStarted)
        await transport.resume(.success(body))
        let recovered = await waitUntil { received.snapshots.count == 3 }
        XCTAssertTrue(recovered)
        await connection.disconnect()

        let events = received.snapshots
        XCTAssertEqual(events.map(\.source), [.socket, .http, .http])
        XCTAssertEqual(events.map(\.generation), [token, token, token])
        var store = RoomStore(initial: base, generation: token)
        for event in events {
            XCTAssertFalse(store.accept(event.room, from: event.source, generation: event.generation))
            XCTAssertEqual(store.current.connected, [true, true])
            XCTAssertEqual(store.current.game, base.game)
        }
    }

    func testFramesStreamDeliversWithCapturedGeneration() async throws {
        let (api, _) = makeAPIWithSession(roomID: "solo-demo")
        let socket = FakeRoomSocket()
        let factory = FakeSocketFactory()
        factory.enqueue(socket)
        let clock = FakeClock()
        let connection = makeConnection(api: api, socketFactory: factory, clock: clock) { _, _ in }

        try await connection.connect(roomID: "solo-demo")
        let generation = await connection.generation
        let stream = await connection.frames
        socket.deliver(.text(try String(data: frameData(id: "solo-demo", version: 3, viewer: 0), encoding: .utf8)!))

        var iterator = stream.makeAsyncIterator()
        let frame = await iterator.next()
        XCTAssertEqual(frame?.version, 3)
        XCTAssertGreaterThanOrEqual(generation, 1)
    }

    // MARK: Lost response reconciliation

    func testLostResponseThenChangedStateCausesExactlyOnePOST() async throws {
        let transport = RecordingTransport()
        let api = GolfAPI(baseURL: URL(string: "https://golf.test/golf/")!, transport: transport)
        let socket = FakeRoomSocket()
        let factory = FakeSocketFactory()
        factory.enqueue(socket)
        let clock = FakeClock()
        let received = FrameRecorder()
        let connection = makeConnection(api: api, socketFactory: factory, clock: clock) { snapshot, generation in
            Task { await received.record(snapshot, generation) }
        }

        try await connection.connect(roomID: "solo-demo")
        await connection.setActive(true)
        // The move POST is sent but its response is lost.
        transport.script([.failure(URLError(.timedOut))])
        _ = try? await api.send(.flip(index: 4, version: 1), roomID: "solo-demo")
        XCTAssertEqual(actionRequestCount(transport), 1, "the move POST was sent once")

        // The live socket then reports the changed state; this reconciles the board.
        socket.deliver(.text(try String(data: frameData(id: "solo-demo", version: 2, viewer: 0), encoding: .utf8)!))
        let frames = await received.waitCount(1)
        XCTAssertEqual(frames.map(\.version), [2], "the changed state is delivered")
        // Reconciliation must never re-POST the move.
        XCTAssertEqual(actionRequestCount(transport), 1, "a changed state must not duplicate the move POST")
    }

    // MARK: Retry and recovery

    func testTransientFailureRetriesThenOffersRetry() async throws {
        let (api, _) = makeAPIWithSession(roomID: "solo-demo")
        let socket = FakeRoomSocket()
        let factory = FakeSocketFactory()
        factory.enqueue(socket)
        let clock = FakeClock()
        let connection = makeConnection(api: api, socketFactory: factory, clock: clock) { _, _ in }

        try await connection.connect(roomID: "solo-demo")
        await connection.setActive(true)
        let initialState = await connection.recoveryState
        XCTAssertEqual(initialState, .connected)

        // A transient transport failure drops the connection.
        socket.fail(URLError(.networkConnectionLost))
        let reachedOne = await waitUntil { await connection.recoveryState == .reconnecting(attempt: 1) }
        XCTAssertTrue(reachedOne, "expected reconnecting(1)")

        await clock.advance(by: 1)
        let reachedTwo = await waitUntil { await connection.recoveryState == .reconnecting(attempt: 2) }
        XCTAssertTrue(reachedTwo, "expected reconnecting(2)")

        await clock.advance(by: 2)
        let reachedThree = await waitUntil { await connection.recoveryState == .reconnecting(attempt: 3) }
        XCTAssertTrue(reachedThree, "expected reconnecting(3)")

        await clock.advance(by: 4)
        let exhausted = await waitUntil { await connection.recoveryState == .retryExhausted }
        XCTAssertTrue(exhausted, "after 1, 2 and 4 seconds offer Retry")
    }

    func testWSSRefusalWithNoRoomSignalsReturnHome() async throws {
        // The session reports no room after the socket is refused.
        let transport = RecordingTransport()
        let api = GolfAPI(baseURL: URL(string: "https://golf.test/golf/")!, transport: transport)
        transport.script([
            .response(status: 200, body: try sessionData(roomID: nil), headers: [:]),
        ])
        let factory = FakeSocketFactory()
        factory.failNextMake(URLError(.cannotConnectToHost))
        let clock = FakeClock()
        let connection = makeConnection(api: api, socketFactory: factory, clock: clock) { _, _ in }

        do {
            try await connection.connect(roomID: "solo-demo")
            XCTFail("expected connect to throw on refusal")
        } catch {
            // connect reports the failure; the recovery state drives return home.
        }
        let returnedHome = await waitUntil {
            let state = await connection.recoveryState
            if case .returnHome = state { return true }
            return false
        }
        XCTAssertTrue(returnedHome, "expected returnHome")
    }

    // MARK: - Brief coverage: decode failure, foreground, stream, disconnect

    func testDecodeFailureReconcilesFromSafeState() async throws {
        // A frame that fails to decode triggers a reconcile against the state
        // endpoint; a compatible payload restores an interactive board.
        let transport = RecordingTransport()
        let api = GolfAPI(baseURL: URL(string: "https://golf.test/golf/")!, transport: transport)
        transport.script([
            .response(status: 200, body: try stateData(version: 7), headers: [:]),
        ])
        let socket = FakeRoomSocket()
        let factory = FakeSocketFactory()
        factory.enqueue(socket)
        let clock = FakeClock()
        let received = FrameRecorder()
        let connection = makeConnection(api: api, socketFactory: factory, clock: clock) { snapshot, generation in
            Task { await received.record(snapshot, generation) }
        }

        try await connection.connect(roomID: "solo-demo")
        socket.deliver(.text("{not json"))

        let frames = await received.waitCount(1)
        XCTAssertEqual(frames.map(\.version), [7], "a safe state payload reconciles the board")
        let state = await connection.recoveryState
        XCTAssertEqual(state, .connected)
    }

    func testDecodeFailureSignalsUpdateWhenStateIncompatible() async throws {
        // If the state endpoint's payload is also incompatible, the connection
        // must not keep the last board interactive; it signals an update.
        let transport = RecordingTransport()
        let api = GolfAPI(baseURL: URL(string: "https://golf.test/golf/")!, transport: transport)
        transport.script([
            .response(status: 200, body: Data(#"{"unexpected":true}"#.utf8), headers: [:]),
        ])
        let socket = FakeRoomSocket()
        let factory = FakeSocketFactory()
        factory.enqueue(socket)
        let clock = FakeClock()
        let connection = makeConnection(api: api, socketFactory: factory, clock: clock) { _, _ in }

        try await connection.connect(roomID: "solo-demo")
        socket.deliver(.text("{not json"))

        let updateSignaled = await waitUntil { await connection.recoveryState == .updateRequired }
        XCTAssertTrue(updateSignaled, "an incompatible state payload must signal an update")
        let state = await connection.recoveryState
        XCTAssertNotEqual(state, .connected, "the last board must not stay interactive")
    }

    func testForegroundFetchesAuthoritativeStateBeforeMoves() async throws {
        // Bringing the scene to the foreground re-syncs from the authoritative
        // state endpoint before any move is allowed.
        let transport = RecordingTransport()
        let api = GolfAPI(baseURL: URL(string: "https://golf.test/golf/")!, transport: transport)
        transport.script([
            .response(status: 200, body: try stateData(version: 7), headers: [:]),
        ])
        let socket = FakeRoomSocket()
        let factory = FakeSocketFactory()
        factory.enqueue(socket)
        let clock = FakeClock()
        let received = FrameRecorder()
        let connection = makeConnection(api: api, socketFactory: factory, clock: clock) { snapshot, generation in
            Task { await received.record(snapshot, generation) }
        }

        try await connection.connect(roomID: "solo-demo")
        await connection.setActive(true)

        let frames = await received.waitCount(1)
        XCTAssertEqual(frames.map(\.version), [7], "foreground resync delivers the authoritative state")
        let state = await connection.recoveryState
        XCTAssertEqual(state, .connected)
    }

    func testNewConnectionRecreatesStreamAndCancelsPreviousConsumer() async throws {
        let (api, _) = makeAPIWithSession(roomID: "solo-demo")
        let first = FakeRoomSocket()
        let second = FakeRoomSocket()
        let factory = FakeSocketFactory()
        factory.enqueue(first)
        factory.enqueue(second)
        let clock = FakeClock()
        let connection = makeConnection(api: api, socketFactory: factory, clock: clock) { _, _ in }

        try await connection.connect(roomID: "solo-demo")
        let oldStream = await connection.frames
        var oldIterator = oldStream.makeAsyncIterator()

        try await connection.connect(roomID: "solo-demo")
        let newStream = await connection.frames
        var newIterator = newStream.makeAsyncIterator()

        // The previous consumer is cancelled: the old stream is finished.
        let staleFrame = await oldIterator.next()
        XCTAssertNil(staleFrame, "the previous stream's consumer must be cancelled")

        // The new stream delivers frames from the new socket.
        second.deliver(.text(try String(data: frameData(id: "solo-demo", version: 5, viewer: 0), encoding: .utf8)!))
        let frame = await newIterator.next()
        XCTAssertEqual(frame?.version, 5)
    }

    func testRefusalReconnectsOnlyToReportedRoom() async throws {
        // After a refusal the session reports a room; the retry must target
        // that reported room, not the one originally requested.
        let transport = RecordingTransport()
        let api = GolfAPI(baseURL: URL(string: "https://golf.test/golf/")!, transport: transport)
        transport.script([
            .response(status: 200, body: try sessionData(roomID: "duel-demo"), headers: [:]),
        ])
        let socket = FakeRoomSocket()
        let factory = FakeSocketFactory()
        factory.failNextMake(URLError(.cannotConnectToHost))
        factory.enqueue(socket)
        let clock = FakeClock()
        let connection = makeConnection(api: api, socketFactory: factory, clock: clock) { _, _ in }

        do {
            try await connection.connect(roomID: "solo-demo")
            XCTFail("expected connect to throw on refusal")
        } catch {
            // The refusal is handled via the recovery state.
        }

        await clock.advance(by: 1)
        let reconnected = await waitUntil { await connection.recoveryState == .connected }
        XCTAssertTrue(reconnected, "expected a successful reconnect to the reported room")
        let lastURL = factory.madeURLs.last
        XCTAssertTrue(lastURL?.absoluteString.contains("duel-demo") == true,
                      "the retry must target the reported room, got \(lastURL?.absoluteString ?? "none")")
    }

    func testDisconnectCancelsTimersAndClosesSocket() async throws {
        let (api, _) = makeAPIWithSession(roomID: "solo-demo")
        let socket = FakeRoomSocket()
        let factory = FakeSocketFactory()
        factory.enqueue(socket)
        let clock = FakeClock()
        let connection = makeConnection(api: api, socketFactory: factory, clock: clock) { _, _ in }

        try await connection.connect(roomID: "solo-demo")
        await connection.setActive(true)
        XCTAssertEqual(clock.repeatingTimerCount, 1, "heartbeat is active while foreground")

        await connection.disconnect()
        XCTAssertEqual(clock.repeatingTimerCount, 0, "disconnect cancels timers")
        let state = await connection.recoveryState
        XCTAssertEqual(state, .idle)
        do {
            try await socket.send("ping")
            XCTFail("expected the socket to be closed after disconnect")
        } catch {
            // The socket is closed.
        }
    }

    func testSuccessfulReconnectResetsRetryState() async throws {
        let (api, _) = makeAPIWithSession(roomID: "solo-demo")
        let first = FakeRoomSocket()
        let second = FakeRoomSocket()
        let factory = FakeSocketFactory()
        factory.enqueue(first)
        factory.enqueue(second)
        let clock = FakeClock()
        let received = FrameRecorder()
        let connection = makeConnection(api: api, socketFactory: factory, clock: clock) { snapshot, generation in
            Task { await received.record(snapshot, generation) }
        }

        try await connection.connect(roomID: "solo-demo")
        await connection.setActive(true)
        first.fail(URLError(.networkConnectionLost))
        let retrying = await waitUntil { await connection.recoveryState == .reconnecting(attempt: 1) }
        XCTAssertTrue(retrying, "expected a retry after the transient failure")

        await clock.advance(by: 1)
        let reconnected = await waitUntil { await connection.recoveryState == .connected }
        XCTAssertTrue(reconnected, "a successful reconnect resets the retry state")

        second.deliver(.text(try String(data: frameData(id: "solo-demo", version: 9, viewer: 0), encoding: .utf8)!))
        let frames = await received.waitCount(1)
        XCTAssertEqual(frames.map(\.version), [9], "the reconnected socket delivers frames again")
    }
}

// MARK: - Small test utilities

private func makeAPIWithSession(roomID: String?, stateVersion: Int? = nil) -> (GolfAPI, RecordingTransport) {
    let transport = RecordingTransport()
    let api = GolfAPI(baseURL: URL(string: "https://golf.test/golf/")!, transport: transport)
    var script: [RecordingTransport.Script] = [
        .response(status: 200, body: (try? sessionData(roomID: roomID)) ?? Data(), headers: [:]),
    ]
    if let stateVersion {
        script.append(.response(status: 200, body: (try? stateData(version: stateVersion)) ?? Data(), headers: [:]))
    }
    transport.script(script)
    return (api, transport)
}

private func stateData(version: Int) throws -> Data {
    var object = try fixtureObject("practice")
    object["version"] = version
    return try JSONSerialization.data(withJSONObject: object)
}

/// Records delivered frames and lets a test await an expected count. Polls with
/// a timeout so a missing frame fails the assertion instead of hanging the suite.
actor FrameRecorder {
    private var frames: [(snapshot: RoomSnapshot, generation: Int)] = []

    func record(_ snapshot: RoomSnapshot, _ generation: Int) {
        frames.append((snapshot, generation))
    }

    func waitCount(_ count: Int, timeout: TimeInterval = 3.0) async -> [RoomSnapshot] {
        let start = Date()
        while frames.count < count && Date().timeIntervalSince(start) < timeout {
            try? await Task.sleep(nanoseconds: 5_000_000)
        }
        return frames.map(\.snapshot)
    }
}

/// Polls `condition` until it holds or the timeout elapses. The receive loop is
/// a background task on the cooperative pool, so state changes are observed by
/// polling rather than a fixed sleep (which is racy).
private func waitUntil(timeout: TimeInterval = 3.0, _ condition: () async -> Bool) async -> Bool {
    let start = Date()
    while true {
        if await condition() { return true }
        if Date().timeIntervalSince(start) > timeout { return false }
        try? await Task.sleep(nanoseconds: 5_000_000)
    }
}
