import Foundation

// MARK: - Wire frame

/// One WebSocket data frame as pushed by the server. Text frames carry a JSON
/// `RoomSnapshot`; binary frames carry the same JSON as UTF-8 bytes.
public enum RoomFrame: Sendable, Equatable {
    case text(String)
    case binary(Data)
}

// MARK: - Socket abstraction

/// One live room socket. Injected so unit tests drive the connection with a
/// fake; production supplies a `URLSessionWebSocketTask`-backed adapter.
public protocol RoomSocket: Sendable {
    /// Send a control message (`visible`, `hidden`, `ping`).
    func send(_ text: String) async throws
    /// Suspend until the next frame arrives, or throw when the socket dies.
    func nextFrame() async throws -> RoomFrame
    /// Close the socket. Cancellation is synchronous; wake any parked reader.
    func close()
}

/// Creates the socket for a room URL.
public protocol RoomSocketFactory: Sendable {
    func makeSocket(url: URL) async throws -> RoomSocket
}

// MARK: - Timer abstraction

/// A cancellable scheduled timer.
public protocol ConnectionTimer: Sendable {
    func cancel()
}

/// Schedules the heartbeat and reconnect retries. Injected so unit tests can
/// advance virtual time deterministically.
public protocol ConnectionClock: Sendable {
    func schedule(
        after interval: TimeInterval,
        repeating: Bool,
        handler: @escaping @Sendable () async -> Void
    ) -> any ConnectionTimer
}

// MARK: - Recovery state

/// The connection's recovery posture. A5 reads this to gate input and to drive
/// the return-home / Retry UI. It is the single source of truth for "may the
/// board be interactive right now?".
public enum RoomRecoveryState: Sendable, Equatable {
    /// Not connected; nothing to show yet.
    case idle
    /// A socket is being established.
    case connecting
    /// A live socket is connected and frames are flowing.
    case connected
    /// A frame failed to decode; reconciling from the state endpoint.
    case reconciling
    /// A transport failure is being retried; `attempt` counts 1, 2, 3.
    case reconnecting(attempt: Int)
    /// The 1/2/4-second retries are exhausted; the UI must offer Retry.
    case retryExhausted
    /// The authoritative state could not be made safe; signal an update.
    case updateRequired
    /// The room is gone or membership changed; signal return home.
    case returnHome(reason: String)
}

// MARK: - RoomConnection

/// Owns one room socket and keeps the seat across interruptions: visibility,
/// heartbeat, cancellation, bounded retry and a recovery state machine.
///
/// Concurrency: `RoomConnection` is an actor, so all mutable state lives on one
/// serialized path. The receive loop is a child task that calls back into the
/// actor; every callback is bound to the generation captured when its socket
/// was opened, so a stale socket can never mutate a newer connection.
public actor RoomConnection {
    /// Observer callback for clients that do not distinguish live and HTTP data.
    public typealias FrameSink = @Sendable (RoomSnapshot, Int) -> Void
    /// Synchronous delivery to the store with the original source and generation.
    public typealias SnapshotSink = @Sendable (RoomSnapshot, SnapshotSource, Int) -> Void

    /// Heartbeat cadence while connected (seconds).
    public static let heartbeatInterval: TimeInterval = 20
    /// Bounded reconnect backoff (seconds): 1, then 2, then 4.
    public static let retryDelays: [TimeInterval] = [1, 2, 4]

    private let api: GolfAPI
    private let endpoints: Endpoints
    private let socketFactory: any RoomSocketFactory
    private let clock: any ConnectionClock
    private let onSnapshot: SnapshotSink

    private var currentRoomID: String?
    private var currentSocket: (any RoomSocket)?
    private var receiveTask: Task<Void, Never>?
    private var heartbeatTimer: (any ConnectionTimer)?
    private var retryTimer: (any ConnectionTimer)?
    private var retryCount = 0
    private var isActive = false
    private var isDisconnected = true
    private var framesContinuation: AsyncStream<RoomSnapshot>.Continuation?
    private var currentFrames: AsyncStream<RoomSnapshot>?

    /// The recovery posture A5 observes.
    public private(set) var recoveryState: RoomRecoveryState = .idle
    /// Monotonic counter; increments on every (re)connection.
    public private(set) var generation: Int = 0

    public init(
        api: GolfAPI,
        endpoints: Endpoints,
        socketFactory: any RoomSocketFactory,
        clock: any ConnectionClock,
        onFrame: @escaping FrameSink
    ) {
        self.init(
            api: api, endpoints: endpoints, socketFactory: socketFactory, clock: clock,
            onSnapshot: { room, _, token in onFrame(room, token) }
        )
    }

    public init(
        api: GolfAPI,
        endpoints: Endpoints,
        socketFactory: any RoomSocketFactory,
        clock: any ConnectionClock,
        onSnapshot: @escaping SnapshotSink
    ) {
        self.api = api
        self.endpoints = endpoints
        self.socketFactory = socketFactory
        self.clock = clock
        self.onSnapshot = onSnapshot
    }

    /// The frames stream for the current connection. Recreated on every new
    /// connection; the previous stream is finished so its consumer stops.
    public var frames: AsyncStream<RoomSnapshot> {
        currentFrames ?? AsyncStream { _ in }
    }

    // MARK: Lifecycle

    /// Establish the socket for `roomID`. Throws on refusal after driving the
    /// recovery state (return-home when the room is gone, otherwise a retry).
    public func connect(roomID: String) async throws {
        isDisconnected = false
        currentRoomID = roomID
        recoveryState = .connecting
        beginNewFramesStream()
        generation += 1
        let myGeneration = generation

        do {
            let socket = try await openSocket(roomID: roomID)
            currentSocket = socket
            receiveTask?.cancel()
            receiveTask = Task { [weak self] in
                await self?.runReceive(socket: socket, generation: myGeneration, roomID: roomID)
            }
            retryCount = 0
            recoveryState = .connected
        } catch {
            await handleConnectFailure(roomID: roomID)
            throw error
        }
    }

    /// Move the connection between foreground and background. Foreground sends
    /// `visible`, starts the single heartbeat and resyncs authoritative state;
    /// background sends `hidden` and stops the timers — never `leave`.
    public func setActive(_ active: Bool) async {
        guard isActive != active else { return }
        isActive = active
        if active {
            try? await currentSocket?.send("visible")
            startHeartbeat()
            await resyncForeground()
        } else {
            try? await currentSocket?.send("hidden")
            stopHeartbeat()
        }
    }

    /// Tear the connection down: cancel the receive loop and timers, close the
    /// socket and finish the frames stream. Nothing here needs to await the
    /// network, but the method is `async` because `RoomConnection` is an actor:
    /// a synchronous method cannot be called from outside the actor, and A5 must
    /// be able to disconnect when the user leaves the room.
    public func disconnect() async {
        isDisconnected = true
        isActive = false
        receiveTask?.cancel()
        receiveTask = nil
        stopHeartbeat()
        retryTimer?.cancel()
        retryTimer = nil
        currentSocket?.close()
        currentSocket = nil
        framesContinuation?.finish()
        framesContinuation = nil
        currentFrames = nil
        recoveryState = .idle
    }

    // MARK: Receive loop

    /// The single serialized path that decodes frames and delivers them. Runs
    /// as a child task; every delivery is bound to `generation`.
    private func runReceive(socket: any RoomSocket, generation: Int, roomID: String) async {
        while !Task.isCancelled {
            let frame: RoomFrame
            do {
                frame = try await socket.nextFrame()
            } catch {
                if Task.isCancelled || isDisconnected { return }
                guard generation == self.generation else { return }
                await handleTransportFailure(roomID: roomID, generation: generation)
                return
            }
            if Task.isCancelled || isDisconnected { return }
            guard generation == self.generation else { return }

            if let snapshot = Self.decodeFrame(frame, roomID: roomID) {
                retryCount = 0
                publish(snapshot, from: .socket, generation: generation)
            } else {
                await handleDecodeFailure(roomID: roomID, generation: generation)
            }
        }
    }

    private func publish(_ room: RoomSnapshot, from source: SnapshotSource, generation token: Int) {
        guard token == generation, !isDisconnected, room.id == currentRoomID else { return }
        onSnapshot(room, source, token)
        framesContinuation?.yield(room)
    }

    /// Decode and validate one frame. Returns nil for malformed JSON, an
    /// out-of-range viewer index, or a frame belonging to another room.
    static func decodeFrame(_ frame: RoomFrame, roomID: String) -> RoomSnapshot? {
        let data: Data
        switch frame {
        case .text(let string): data = Data(string.utf8)
        case .binary(let data): return validate(data, roomID: roomID)
        }
        return validate(data, roomID: roomID)
    }

    private static func validate(_ data: Data, roomID: String) -> RoomSnapshot? {
        guard let snapshot = try? JSONDecoder().decode(RoomSnapshot.self, from: data) else {
            return nil
        }
        guard snapshot.id == roomID else { return nil }
        if let viewer = snapshot.viewer, !(0..<RoomSnapshot.supportedSeatCount).contains(viewer) {
            return nil
        }
        return snapshot
    }

    // MARK: Heartbeat

    private func startHeartbeat() {
        guard heartbeatTimer == nil, !isDisconnected else { return }
        heartbeatTimer = clock.schedule(after: Self.heartbeatInterval, repeating: true) { [weak self] in
            await self?.sendHeartbeat()
        }
    }

    private func stopHeartbeat() {
        heartbeatTimer?.cancel()
        heartbeatTimer = nil
    }

    private func sendHeartbeat() async {
        guard let socket = currentSocket, !isDisconnected else { return }
        try? await socket.send("ping")
    }

    // MARK: Foreground resync

    /// On foreground, fetch authoritative state before allowing moves so a
    /// backgrounded client never acts on a stale board. Best-effort: a failed
    /// resync does not drop the connection.
    private func resyncForeground() async {
        guard let roomID = currentRoomID, !isDisconnected else { return }
        let token = generation
        do {
            let snapshot = try await api.state(roomID: roomID)
            guard !isDisconnected, token == generation else { return }
            if snapshot.isStateSafe {
                retryCount = 0
                publish(snapshot, from: .http, generation: token)
            } else {
                recoveryState = .updateRequired
            }
        } catch {
            // Leave the current board in place; A5 gates input on recoveryState.
        }
    }

    // MARK: Failure handling

    /// A socket died. Retry only while the app is active, with bounded backoff.
    private func handleTransportFailure(roomID: String, generation: Int) async {
        guard generation == self.generation, !isDisconnected else { return }
        guard isActive else { return }
        currentSocket = nil
        scheduleNextRetry(roomID: roomID)
    }

    /// A frame failed to decode. Never keep the last board interactive: gate to
    /// `.reconciling`, then pull the state endpoint. An incompatible payload
    /// signals `.updateRequired`.
    private func handleDecodeFailure(roomID: String, generation: Int) async {
        guard generation == self.generation, !isDisconnected else { return }
        recoveryState = .reconciling
        do {
            let snapshot = try await api.state(roomID: roomID)
            guard generation == self.generation, !isDisconnected else { return }
            if snapshot.isStateSafe {
                retryCount = 0
                publish(snapshot, from: .http, generation: generation)
                recoveryState = .connected
            } else {
                recoveryState = .updateRequired
            }
        } catch {
            recoveryState = .updateRequired
        }
    }

    /// A connect refusal. Refresh the session and verify membership: no room (or
    /// an unreadable session) signals return home; a live room is retried.
    private func handleConnectFailure(roomID: String) async {
        do {
            let session = try await api.session()
            guard !isDisconnected else { return }
            if let reportedRoom = session.roomID {
                currentRoomID = reportedRoom
                scheduleNextRetry(roomID: reportedRoom)
            } else {
                recoveryState = .returnHome(reason: "This room is no longer active")
            }
        } catch {
            recoveryState = .returnHome(reason: "Couldn't refresh your session")
        }
    }

    private func scheduleNextRetry(roomID: String) {
        retryTimer?.cancel()
        if retryCount < Self.retryDelays.count {
            let delay = Self.retryDelays[retryCount]
            retryCount += 1
            recoveryState = .reconnecting(attempt: retryCount)
            retryTimer = clock.schedule(after: delay, repeating: false) { [weak self] in
                await self?.attemptReconnect(roomID: roomID)
            }
        } else {
            recoveryState = .retryExhausted
        }
    }

    private func attemptReconnect(roomID: String) async {
        guard !isDisconnected else { return }
        do {
            let socket = try await openSocket(roomID: roomID)
            currentSocket = socket
            generation += 1
            let myGeneration = generation
            beginNewFramesStream()
            receiveTask?.cancel()
            receiveTask = Task { [weak self] in
                await self?.runReceive(socket: socket, generation: myGeneration, roomID: roomID)
            }
            retryCount = 0
            recoveryState = .connected
        } catch {
            scheduleNextRetry(roomID: roomID)
        }
    }

    // MARK: Helpers

    private func openSocket(roomID: String) async throws -> any RoomSocket {
        let url = try endpoints.socket(roomID: roomID)
        return try await socketFactory.makeSocket(url: url)
    }

    private func beginNewFramesStream() {
        framesContinuation?.finish()
        let (stream, continuation) = AsyncStream<RoomSnapshot>.makeStream()
        currentFrames = stream
        framesContinuation = continuation
    }
}
