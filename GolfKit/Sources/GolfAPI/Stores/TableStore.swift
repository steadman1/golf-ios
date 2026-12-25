import GolfCore
import Observation

/// One visit to a table: what is on it, how the connection stands, and the player's moves.
///
/// Make one when the table is shown, run ``follow()`` for as long as it is, and call
/// ``close()`` when the page goes, or ``leave()`` to give up the seat too.
@MainActor @Observable public final class TableStore {
    public var table: TableSnapshot { room.current }
    /// `.seatLost` sends the player home, and `.updateRequired` asks for a newer app.
    public private(set) var connection = ConnectionState.connecting
    /// Whether a move is on its way. The table takes no other until its answer comes.
    public private(set) var isSending = false
    /// The cards picked out, in order.
    public var selection: [CardRef] = []

    private var room: RoomStore
    private let live: TableConnection
    private let client: any APIClient
    private let session: SessionStore
    private let notify: (String) -> Void
    /// A flip asked for while another move was on its way.
    private var keptFlip: Move?
    private var isActive = false
    private var isClosed = false

    /// - Parameter notify: shows the player a message.
    public init(
        table: TableSnapshot, connection: TableConnection, client: any APIClient,
        session: SessionStore, notify: @escaping (String) -> Void
    ) {
        room = RoomStore(initial: table)
        live = connection
        self.client = client
        self.session = session
        self.notify = notify
        if !table.spectator { session.sit(at: table.id) }
    }

    // MARK: - The connection

    /// Shows what the server sends until the visit ends.
    public func follow() async {
        if let notice = table.resumeNotice { notify(notice) }
        for await event in live.events {
            switch event {
            case .snapshot(let table): accept(table)
            case .state(let next): move(to: next)
            }
        }
    }

    /// The app came to the front, or left it.
    public func setActive(_ active: Bool) async {
        isActive = active
        await live.setActive(active)
    }

    /// Ends the visit. The player keeps their seat.
    public func close() async {
        isClosed = true
        keptFlip = nil
        await live.close()
    }

    private func move(to next: ConnectionState) {
        // web: app.js:3558
        if connection == .live, next == .reconnecting, isActive {
            notify("Reconnecting to the table…")
        }
        if next == .seatLost { session.stand(from: table.id) }
        connection = next
    }

    @discardableResult
    private func accept(_ next: TableSnapshot) -> Bool {
        let before = table.game
        guard !isClosed, room.accept(next) else { return false }
        // Another choice, or another player's: what was picked out was for the one before.
        if before?.phase != next.game?.phase
            || before?.decisionPlayer != next.game?.decisionPlayer
        {
            selection = []
        }
        return true
    }

    // MARK: - Moves

    /// Plays a move, and tells the player why when it does not work.
    ///
    /// One is sent at a time. A flip or a draw asked for meanwhile is kept, the latest only,
    /// and sent once the move before it is done. web: `move`, app.js:3866, and `flipMove`,
    /// board.js:3873
    ///
    /// - Returns: whether the server took it.
    @discardableResult
    public func send(_ move: Move) async -> Bool {
        guard !isClosed, table.voidOffer == nil else { return false }
        guard !isSending else {
            if move.survivesTableChange { keptFlip = move }
            return false
        }
        isSending = true
        let wasPlayed = await attempt {
            // Not checked against `legal` first: the server knows why a move cannot be made.
            let answer = try await MoveSender(client: client).send(
                VersionedMove(move, version: table.version), at: table
            ) { await self.accept($0) }
            let isNews = accept(answer)
            selection = []
            // After a flip the only card that can move is the one just turned over.
            if isNews, case .flip = move, let game = answer.game, game.legal.swap.count == 1 {
                selection = game.legal.swap.map { .hand(player: answer.viewer, index: $0) }
            }
        }
        isSending = false
        sendKeptFlip()
        return wasPlayed
    }

    private func sendKeptFlip() {
        guard let flip = keptFlip else { return }
        keptFlip = nil
        guard MoveDeriver(table: table).allows(flip) else { return }
        Task { await send(flip) }
    }

    // MARK: - Around the game

    @discardableResult
    public func emote(_ name: String) async -> Bool {
        await show(.emote(name, at: table.id))
    }

    /// Ranked: offers to call the game off.
    @discardableResult
    public func offerVoid() async -> Bool {
        await show(.offerVoid(at: table.id))
    }

    @discardableResult
    public func answerVoid(accept: Bool) async -> Bool {
        await show(.answerVoid(accept: accept, at: table.id))
    }

    /// Gives up the seat and ends the visit. When that fails the player is still here.
    public func leave() async -> Bool {
        let id = table.id
        guard await attempt({ _ = try await client.send(.leave(id)) }) else { return false }
        session.stand(from: id)
        await close()
        return true
    }

    private func show(_ request: Endpoint<TableSnapshot>) async -> Bool {
        await attempt { accept(try await client.send(request)) }
    }

    /// Runs something the player asked for. An answer that comes once the visit is over is
    /// nothing to them.
    private func attempt(_ action: () async throws -> Void) async -> Bool {
        do {
            try await action()
            return !isClosed
        } catch {
            if !isClosed, !(error is CancellationError) {
                notify((error as? APIError ?? .unreadable).message)
            }
            return false
        }
    }
}
