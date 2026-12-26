import Foundation
import GolfAPI
import GolfCore
import Testing

private let liveServer = ProcessInfo.processInfo.environment["GOLFBOT_URL"]

/// The client against a real GolfBot server, over real HTTP and a real socket.
///
/// Off unless `GOLFBOT_URL` names one. It must be a debug server, which seats a player who
/// queues alone against Golfbot and has every limited-time mode open. Never point it at the
/// public one. From a GolfBot checkout:
///
///     GOLFBOT_DEBUG=1 GOLFBOT_HISTORY_DB=/tmp/golf.sqlite3 python -m uvicorn server:app --port 8765
///     GOLFBOT_URL=http://127.0.0.1:8765/ swift test --filter LiveServerTests
@MainActor @Suite(.enabled(if: liveServer != nil), .timeLimit(.minutes(2)))
struct LiveServerTests {
    /// One player's device: a cookie store of its own, and everything built on it.
    @MainActor private final class Device {
        let environment: APIEnvironment
        let transport: URLSessionTransport
        let client: LiveAPIClient
        let session: SessionStore
        var player: Identity { session.player }
        private(set) var told: [String] = []
        private(set) var opened: TableSnapshot?

        init(name: String) async throws {
            environment = try GolfAPITests.environment(liveServer ?? "")
            transport = URLSessionTransport(configuration: .ephemeral)
            client = LiveAPIClient(environment: environment, transport: transport)
            session = SessionStore(client: client, storage: FakeStorage(["golf-name": name]))
            try await session.open()
        }

        func open(_ id: String) async throws -> TableConnection {
            let connection = try TableConnection(
                tableID: id, environment: environment, client: client, sockets: transport)
            await connection.setActive(true)
            return connection
        }

        func sit(at table: TableSnapshot) throws -> TableStore {
            TableStore(
                table: table,
                connection: try TableConnection(
                    tableID: table.id, environment: environment, client: client,
                    sockets: transport),
                client: client, session: session, notify: { [weak self] in self?.told.append($0) })
        }

        func presence() -> PresenceStore {
            PresenceStore(
                client: client, session: session, notify: { [weak self] in self?.told.append($0) },
                openTable: { [weak self] in self?.opened = $0 })
        }
    }

    /// Any one move the server would take, or `nil` when it is not this player's to make.
    private func anyMove(at table: TableSnapshot) -> Move? {
        guard let game = table.game else { return nil }
        let (legal, deriver) = (game.legal, MoveDeriver(table: table))
        var moves: [Move] =
            legal.flip.map { .flip(index: $0) } + legal.swap.map { .swap(index: $0) }
        moves += [.draw, .discard, .endTurn, .guess(rank: 7, save: false), .arrange(columns: nil)]
        moves += legal.pick.map(Move.pick)
        if legal.trade.count == 2, let mine = legal.trade[0].first, let other = legal.trade[1].first
        {
            moves.append(.exchange(mine, other))
        }
        for (one, other) in zip(game.tableRefs, game.tableRefs.dropFirst()) {
            moves.append(.exchange(one, other))
        }
        return moves.filter(deriver.allows).randomElement()
    }

    /// Plays until the game is over. Returns every version of the table that was seen.
    private func play(_ first: TableSnapshot, on device: Device) async throws -> [TableSnapshot] {
        let store = try device.sit(at: first)
        await store.setActive(true)
        var (seen, wentLive) = ([first], false)
        while store.table.status == .playing {
            if let move = anyMove(at: store.table) {
                let wasPlayed = await store.send(move)
                #expect(wasPlayed, "\(move) was refused: \(device.told)")
                guard wasPlayed else { break }
            } else {
                try await Task.sleep(for: .milliseconds(5))
            }
            wentLive = wentLive || store.connection == .live
            if store.table.version != seen.last?.version { seen.append(store.table) }
        }
        #expect(wentLive && store.table.game?.phase == .over)
        #expect(await store.leave() && device.session.tableID == nil)
        return seen
    }

    /// Golfbot moves in Practice only while the socket is open, so finishing a game proves
    /// that the server took the socket for the player's own.
    @Test func practiceIsPlayedToTheEnd() async throws {
        let device = try await Device(name: "Ada")
        let seen = try await play(
            try await device.client.send(.practice(as: device.player)), on: device)
        #expect(seen.last?.info.practice == true && seen.last?.status == .roundOver)
        #expect(seen.last?.history.count == 1)
    }

    @Test(arguments: [(QueueMode.fogOfWar, LimitedMode.fogOfWar), (.ruleBonanza, .ruleBonanza)])
    func aLimitedTimeModeIsPlayedToTheEnd(queue: QueueMode, mode: LimitedMode) async throws {
        let device = try await Device(name: "Grace")
        #expect(device.session.session?.limitedModes[mode.wireName]?.open == true)
        let presence = device.presence()
        await presence.poll()
        #expect(presence.problem == nil && presence.queue == .off(notice: nil))
        // A debug server seats a lone player at once.
        #expect(await presence.join(queue))
        let table = try #require(device.opened)
        #expect(device.told == [table.info.matchGreeting])
        let seen = try await play(table, on: device)
        #expect(seen.allSatisfy { $0.info.limitedMode == mode && $0.isPlayable })
        // The fog lifts once, at the scoring reveal, which can come before the game is over.
        let fogged = seen.map { $0.game?.fog == true }
        let clear = fogged.drop { $0 }
        #expect(fogged.first == (mode == .fogOfWar))
        #expect(!clear.isEmpty && !clear.contains(true))
    }

    @Test func twoPlayersShareATable() async throws {
        let (host, guest) = (try await Device(name: "Ada"), try await Device(name: "Grace"))
        let opened = try await host.client.send(.host(TableSettings(), as: host.player))
        #expect(opened.status == .waiting)
        #expect(try await guest.client.send(.table(opened.id)).names.first == "Ada")
        let hosting = try await host.open(opened.id)
        _ = try await guest.client.send(.join(opened.id, as: guest.player))
        let joined = try await guest.open(opened.id)
        var dealt: TableSnapshot?
        for await event in hosting.events {
            guard case .snapshot(let table) = event, table.connected == [true, true] else {
                continue
            }
            dealt = table
            break
        }
        #expect(dealt?.game?.phase == .setup && dealt?.moveSeconds == 90)
        #expect(dealt?.clock?.seats == [0, 1], "with both here, the move clock runs")
        await joined.close()
        await hosting.close()
        _ = try await host.client.send(.leave(opened.id))
        let left = try await guest.client.send(.state(opened.id))
        #expect(left.status == .closed)
    }

    /// A player with no seat is turned away before the socket opens, which looks the same
    /// as any other failure until the server is asked.
    @Test func aTableWithoutASeatIsGivenUp() async throws {
        let (host, stranger) = (try await Device(name: "Ada"), try await Device(name: "Alan"))
        let table = try await host.client.send(.practice(as: host.player))
        let connection = try await stranger.open(table.id)
        for await event in connection.events where event == .state(.seatLost) { break }
        await connection.close()
    }

    @Test func aRefusedMoveComesWithTheServersReason() async throws {
        let device = try await Device(name: "Ada")
        let table = try await device.client.send(.practice(as: device.player))
        // Whose turn it is differs from game to game; an out-of-date move is always refused.
        let late = VersionedMove(.draw, version: table.version + 100)
        let refusal = APIError.http(
            status: 409, detail: "The table changed. Please try your action again.")
        await #expect(throws: refusal) {
            try await device.client.send(.action(late, at: table.id))
        }
    }

    @Test func appModelPlaysSoloToResultsPlaysAgainAndLeaves() async throws {
        let env = try GolfAPITests.environment(liveServer ?? "")
        let transport = URLSessionTransport(configuration: .ephemeral)
        let client = LiveAPIClient(environment: env, transport: transport)
        var told: [String] = []
        let model = AppModel(
            environment: env,
            client: client,
            sockets: transport,
            storage: FakeStorage(["golf-name": "SoloTester"]),
            notify: { told.append($0) }
        )

        await model.start()
        #expect(model.launch == .ready)

        await model.playSolo()
        #expect(model.router.route == .table)
        let store = try #require(model.table)

        while store.table.status == .playing {
            let deriver = MoveDeriver(table: store.table)
            if let move = firstReachableMove(deriver: deriver, table: store.table) {
                let played = await store.send(move)
                #expect(played, "Move \(move) refused: \(told)")
                guard played else { break }
            } else {
                try await Task.sleep(for: .milliseconds(10))
            }
        }

        let results = try #require(ResultWords(table: store.table))
        guard case .play(_, _, let nextMove) = results.main else {
            Issue.record("Expected playable main button on results, got \(results.main)")
            return
        }
        #expect(await store.send(nextMove))
        #expect(store.table.status == .playing)
        #expect(store.table.round == 2)

        await model.leaveTable()
        #expect(model.router.route == .home)
        #expect(model.table == nil)
        #expect(model.session.tableID == nil)
    }

    private func firstReachableMove(deriver: MoveDeriver, table: TableSnapshot) -> Move? {
        guard table.acceptsMoves, let game = table.game else { return nil }
        if let choice = deriver.choice {
            switch choice {
            case .guess: return .guess(rank: 7, save: false)
            case .arrange: return .arrange(columns: nil)
            }
        }
        if let pick = game.legal.pick.first {
            return .pick(pick)
        }
        var spots: [TableSpot] = [.held, .card(.draw), .card(.discard)]
        for seat in game.players.indices {
            for idx in 0..<game.players[seat].count {
                spots.append(.card(.hand(player: seat, index: idx)))
            }
        }
        for spot in spots {
            if let flip = deriver.flip(at: spot) { return flip }
            if let dest = deriver.destinations(from: spot).first { return dest.move }
        }
        for action in TableAction.allCases {
            if let move = deriver.move(for: action, selection: []) { return move }
        }
        return nil
    }
}
