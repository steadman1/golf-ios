import Foundation
import GolfCore

/// One table's open socket.
public protocol TableSocket: Sendable {
    func send(_ text: String) async throws
    /// The next frame, as JSON. Throws once the socket is gone, and when the server
    /// never accepted it.
    func receive() async throws -> Data
    /// Closes the socket, which also ends a `receive` that is waiting.
    func close()
}

public protocol TableSocketFactory: Sendable {
    func open(_ url: URL) -> any TableSocket
}

/// How a table's connection stands. It never decides what may be played: moves are
/// ordinary requests, and go through while the socket is down (DESIGN §9.3).
public enum ConnectionState: Hashable, Sendable {
    case connecting
    /// The server is sending snapshots.
    case live
    /// The socket dropped. Another is on its way.
    case reconnecting
    /// The server is sending something this build cannot read.
    case updateRequired
    /// The player no longer has a seat here: the app goes home.
    case seatLost
}

/// Keeps one seat's socket open for as long as its table is on screen.
///
/// Make one for each visit to a table, read ``events`` until they end, and call
/// ``close()`` when the player leaves the page. That does not leave the table.
public actor TableConnection {
    public enum Event: Equatable, Sendable {
        case state(ConnectionState)
        case snapshot(TableSnapshot, SnapshotSource)
    }

    /// web: app.js:3548
    static let heartbeat = Duration.seconds(20)
    /// web: app.js:3560. Always the same, for as long as it takes.
    static let retryDelay = Duration.milliseconds(1800)

    /// Everything that happens, in order.
    public nonisolated let events: AsyncStream<Event>

    private let output: AsyncStream<Event>.Continuation
    private let tableID: String
    private let url: URL
    private let client: any APIClient
    private let sockets: any TableSocketFactory
    private let clock: any Clock<Duration>

    private var state = ConnectionState.connecting
    private var active = false
    private var closed = false
    private var socket: (any TableSocket)?
    /// Counts the sockets opened. Work begun for an earlier one finds it changed after
    /// every wait, and does nothing.
    private var generation = 0
    private var hasReceived = false
    private var receiving: Task<Void, Never>?
    private var beating: Task<Void, Never>?
    private var retrying: Task<Void, Never>?

    public init(
        tableID: String, environment: APIEnvironment, client: any APIClient,
        sockets: any TableSocketFactory, clock: any Clock<Duration> = ContinuousClock()
    ) throws {
        self.tableID = tableID
        self.url = try environment.socketURL(tableID: tableID)
        self.client = client
        self.sockets = sockets
        self.clock = clock
        (events, output) = AsyncStream.makeStream()
    }

    // MARK: - What the app says

    /// The scene came to the front, or left it.
    ///
    /// The server sends turn notifications only while no socket of the player's is in
    /// front, so it is told of both. Coming back to a socket that died in the background
    /// opens another at once.
    public func setActive(_ nowActive: Bool) async {
        guard !closed, active != nowActive else { return }
        active = nowActive
        guard let socket else {
            retrying?.cancel()
            if active { open() }
            return
        }
        // The answer to any message is a fresh snapshot (A §3.2).
        try? await socket.send(active ? "visible" : "hidden")
    }

    /// Ends the visit. Nothing more comes from ``events``.
    public func close() {
        closed = true
        drop()
        receiving?.cancel()
        retrying?.cancel()
        output.finish()
    }

    // MARK: - The socket

    private func open() {
        drop()
        receiving?.cancel()
        generation += 1
        hasReceived = false
        let (socket, token) = (sockets.open(url), generation)
        self.socket = socket
        receiving = Task { await receive(from: socket, token: token) }
        beating = Task { await beat(on: socket, token: token) }
    }

    /// Lets go of the socket. The task reading from it ends by itself: it may be the one
    /// that called this, on its way to ``reconnect(token:)``.
    private func drop() {
        beating?.cancel()
        socket?.close()
        socket = nil
    }

    private func isCurrent(_ token: Int) -> Bool {
        !closed && token == generation && socket != nil
    }

    private func beat(on socket: any TableSocket, token: Int) async {
        try? await socket.send(active ? "visible" : "hidden")
        while (try? await clock.sleep(for: Self.heartbeat)) != nil, isCurrent(token) {
            try? await socket.send("ping")
        }
    }

    private func receive(from socket: any TableSocket, token: Int) async {
        while let frame = try? await socket.receive() {
            guard isCurrent(token) else { return }
            if let table = read(frame) {
                hasReceived = true
                move(to: .live)
                output.yield(.snapshot(table, .socket))
                if isForgotten(table) { break }
            } else {
                await readAgain(token: token)
            }
        }
        guard isCurrent(token) else { return }
        await reconnect(token: token)
    }

    private func read(_ frame: Data) -> TableSnapshot? {
        guard let table = try? JSONDecoder().decode(TableSnapshot.self, from: frame),
            table.id == tableID
        else { return nil }
        return table
    }

    /// A frame could not be read. If the table cannot be read by request either, this
    /// build is too old for it.
    private func readAgain(token: Int) async {
        do {
            let table = try await client.send(.state(tableID))
            guard isCurrent(token) else { return }
            output.yield(.snapshot(table, .http))
        } catch APIError.unreadable {
            guard isCurrent(token) else { return }
            move(to: .updateRequired)
        } catch {
            // The socket is still up, so the next frame settles it.
        }
    }

    /// After a send that took too long the server stops including a socket in what it
    /// sends out, and says so only by calling the seat disconnected (A §3.3).
    private func isForgotten(_ table: TableSnapshot) -> Bool {
        !table.spectator && table.connected.indices.contains(table.viewer)
            && !table.connected[table.viewer]
    }

    // MARK: - Coming back

    private func reconnect(token: Int) async {
        let wasRefused = !hasReceived
        drop()
        move(to: .reconnecting)
        // A refused handshake looks like any other failure. Only the server knows
        // whether the seat is gone (A §3.1).
        if wasRefused, await seatIsGone() {
            guard !closed, token == generation, socket == nil else { return }
            return move(to: .seatLost)
        }
        // In the background nothing is retried: coming back opens a socket at once.
        guard !closed, token == generation, socket == nil, active else { return }
        retrying = Task {
            guard (try? await clock.sleep(for: Self.retryDelay)) != nil else { return }
            guard !closed, token == generation, active else { return }
            open()
        }
    }

    /// Only a plain answer counts. A server that cannot be reached has not said anything.
    private func seatIsGone() async -> Bool {
        do {
            _ = try await client.send(.state(tableID))
            return false
        } catch APIError.http(let status, _) {
            return status == 403 || status == 404
        } catch {
            return false
        }
    }

    private func move(to next: ConnectionState) {
        guard state != next else { return }
        state = next
        output.yield(.state(next))
    }
}
