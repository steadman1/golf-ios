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
@Suite(.enabled(if: liveServer != nil), .timeLimit(.minutes(2)))
struct LiveServerTests {
    /// One player's device: a cookie store of its own, and everything built on it.
    private struct Device {
        let environment: APIEnvironment
        let transport: URLSessionTransport
        let client: LiveAPIClient
        let player: Identity

        init(name: String) async throws {
            environment = try GolfAPITests.environment(liveServer ?? "")
            transport = URLSessionTransport(configuration: .ephemeral)
            client = LiveAPIClient(environment: environment, transport: transport)
            player = Identity(username: name, avatar: "club")
            _ = try await client.send(Endpoint<Session>.session)
        }

        func open(_ id: String) async throws -> TableConnection {
            let connection = try TableConnection(
                tableID: id, environment: environment, client: client, sockets: transport)
            await connection.setActive(true)
            return connection
        }
    }

    /// Any one move the server would take, or `nil` when it is not this player's to make.
    private func anyMove(at table: TableSnapshot) -> VersionedMove? {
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
        return moves.compactMap(deriver.versioned).randomElement()
    }

    /// Plays from the socket's snapshots until the game is over. Returns every table seen.
    private func play(_ first: TableSnapshot, on device: Device) async throws -> [TableSnapshot] {
        let connection = try await device.open(first.id)
        let sender = MoveSender(client: device.client)
        var (store, seen, wentLive) = (RoomStore(initial: first), [first], false)
        for await event in connection.events {
            guard case .snapshot(let table, let source) = event else {
                if event == .state(.live) { wentLive = true }
                continue
            }
            guard store.accept(table, from: source) else { continue }
            seen.append(store.current)
            if store.current.status != .playing { break }
            // One answer can leave this player to move again, with no frame to say so.
            while let move = anyMove(at: store.current) {
                let answer = try await sender.send(move, at: store.current) { _ in }
                store.accept(answer, from: .http)
                seen.append(store.current)
            }
            if store.current.status != .playing { break }
        }
        await connection.close()
        #expect(wentLive)
        #expect(store.current.game?.phase == .over)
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
        let session = try await device.client.send(Endpoint<Session>.session)
        #expect(session.limitedModes[mode.wireName]?.open == true)
        let status = try await device.client.send(.joinQueue(queue, as: device.player))
        guard case .matched = status else {
            Issue.record("a debug server seats a lone player at once, and answered \(status)")
            return
        }
        let seen = try await play(try await device.client.send(.enterMatch), on: device)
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
            guard case .snapshot(let table, _) = event, table.connected == [true, true] else {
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
}
