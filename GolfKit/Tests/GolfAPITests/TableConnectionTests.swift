import Foundation
import GolfCore
import GolfTestSupport
import Testing

@testable import GolfAPI

/// One visit to a table, with the socket, the server and the clock in the test's hands.
@Suite(.timeLimit(.minutes(1))) struct TableConnectionTests {
    private let transport = FakeTransport()
    private let sockets = FakeSockets()
    private let clock = ManualClock()

    private func connect() async throws -> Visit {
        let environment = try environment()
        let connection = try TableConnection(
            tableID: "solo-demo", environment: environment,
            client: LiveAPIClient(environment: environment, transport: transport),
            sockets: sockets, clock: clock)
        await connection.setActive(true)
        return Visit(
            connection: connection, events: connection.events.makeAsyncIterator(),
            sockets: sockets.opened.makeAsyncIterator())
    }

    /// Reads what the connection does, one thing at a time.
    private struct Visit {
        let connection: TableConnection
        var events: AsyncStream<TableConnection.Event>.AsyncIterator
        var sockets: AsyncStream<FakeSocket>.AsyncIterator

        mutating func socket() async throws -> FakeSocket { try #require(await sockets.next()) }
        mutating func event() async -> TableConnection.Event? { await events.next() }
        mutating func snapshot() async throws -> (version: Int, source: SnapshotSource) {
            guard case .snapshot(let table, let source) = await events.next() else {
                throw ReferenceError.notFound("a snapshot")
            }
            return (table.version, source)
        }

        /// A first frame, which is what makes a connection live.
        mutating func goLive(on socket: FakeSocket, version: Int = 1) async throws {
            socket.deliver(try TableConnectionTests.frame(version: version))
            #expect(await event() == .state(.live))
            #expect(try await snapshot().version == version)
        }
    }

    private static func frame(
        version: Int, _ change: (inout [String: Any]) -> Void = { _ in }
    ) throws -> Data {
        try referenceData("practice") { table in
            table["version"] = version
            table["connected"] = [true, true]
            change(&table)
        }
    }

    // MARK: - While it is open

    @Test func framesArriveInOrder() async throws {
        var visit = try await connect()
        let socket = try await visit.socket()
        try await visit.goLive(on: socket)
        for version in 2...50 { socket.deliver(try Self.frame(version: version)) }
        for version in 2...50 {
            let next = try await visit.snapshot()
            #expect(next.version == version && next.source == .socket)
        }
        await visit.connection.close()
    }

    @Test func theServerHearsWhenTheAppIsInFront() async throws {
        var visit = try await connect()
        let socket = try await visit.socket()
        var said = socket.sent.makeAsyncIterator()
        #expect(await said.next() == "visible")
        await visit.connection.setActive(false)
        #expect(await said.next() == "hidden")
        await visit.connection.setActive(true)
        #expect(await said.next() == "visible")
        await visit.connection.close()
        #expect(await said.next() == nil, "leaving the page closes the socket and says no more")
    }

    @Test func oneHeartbeatGoesOutEveryTwentySeconds() async throws {
        var visit = try await connect()
        var said = try await visit.socket().sent.makeAsyncIterator()
        #expect(await said.next() == "visible")
        await visit.connection.setActive(true)
        for _ in 0..<3 {
            #expect(await eventually { clock.waits == [.seconds(20)] })
            clock.advance(by: .seconds(20))
            #expect(await said.next() == "ping")
        }
        await visit.connection.close()
        #expect(await eventually { clock.waits.isEmpty })
    }

    // MARK: - Frames that cannot be used

    @Test(arguments: ["{nope", #"{"id":"other-table","version":2,"viewer":0,"status":"playing"}"#])
    func aFrameThatCannotBeReadIsAskedForInstead(frame: String) async throws {
        var visit = try await connect()
        let socket = try await visit.socket()
        try await visit.goLive(on: socket)
        await transport.script(.status(200, try Self.frame(version: 7)))
        socket.deliver(Data(frame.utf8))
        let next = try await visit.snapshot()
        #expect(next.version == 7 && next.source == .http)
        #expect(await transport.log == ["GET api/lobbies/solo-demo/state"])
        await visit.connection.close()
    }

    @Test func aTableThatCannotBeReadAtAllNeedsAnUpdate() async throws {
        var visit = try await connect()
        let socket = try await visit.socket()
        try await visit.goLive(on: socket)
        await transport.script(.status(200, Data(#"{"unexpected":true}"#.utf8)))
        socket.deliver(Data("{nope".utf8))
        #expect(await visit.event() == .state(.updateRequired))
        // A frame it can read is as good as ever.
        try await visit.goLive(on: socket, version: 8)
        await visit.connection.close()
    }

    @Test func aServerThatCannotBeReachedIsNoReasonToUpdate() async throws {
        var visit = try await connect()
        let socket = try await visit.socket()
        try await visit.goLive(on: socket)
        await transport.script(.failure(.timedOut))
        socket.deliver(Data("{nope".utf8))
        socket.deliver(try Self.frame(version: 9))
        #expect(try await visit.snapshot().version == 9)
        await visit.connection.close()
    }

    // MARK: - Coming back

    /// web: a fixed 1800 ms, for as long as it takes (app.js:3552-3560).
    @Test func aDroppedSocketIsReplacedHoweverLongItTakes() async throws {
        var visit = try await connect()
        var socket = try await visit.socket()
        try await visit.goLive(on: socket)
        socket.close()
        #expect(await visit.event() == .state(.reconnecting))
        for _ in 0..<8 {
            #expect(await eventually { clock.waits == [.milliseconds(1800)] })
            clock.advance(by: .milliseconds(1800))
            socket = try await visit.socket()
            socket.close()
        }
        #expect(await eventually { clock.waits == [.milliseconds(1800)] })
        clock.advance(by: .milliseconds(1800))
        try await visit.goLive(on: try await visit.socket(), version: 2)
        await visit.connection.close()
    }

    @Test func theBackgroundWaitsAndTheFrontDoesNot() async throws {
        var visit = try await connect()
        let socket = try await visit.socket()
        try await visit.goLive(on: socket)
        await visit.connection.setActive(false)
        socket.close()
        #expect(await visit.event() == .state(.reconnecting))
        #expect(await eventually { clock.waits.isEmpty }, "nothing is retried in the background")
        await visit.connection.setActive(true)
        try await visit.goLive(on: try await visit.socket(), version: 2)
        await visit.connection.close()
    }

    @Test func comingToTheFrontDoesNotWaitOutARetry() async throws {
        var visit = try await connect()
        let socket = try await visit.socket()
        try await visit.goLive(on: socket)
        socket.close()
        #expect(await visit.event() == .state(.reconnecting))
        #expect(await eventually { clock.waits == [.milliseconds(1800)] })
        await visit.connection.setActive(false)
        await visit.connection.setActive(true)
        let replacement = try await visit.socket()
        #expect(await eventually { clock.waits == [.seconds(20)] }, "the retry was called off")
        try await visit.goLive(on: replacement, version: 2)
        await visit.connection.close()
    }

    /// The server can stop including a socket and leave it open (A §3.3).
    @Test func aSocketTheServerForgotIsReplaced() async throws {
        var visit = try await connect()
        let socket = try await visit.socket()
        try await visit.goLive(on: socket)
        socket.deliver(try Self.frame(version: 2) { $0["connected"] = [false, true] })
        #expect(try await visit.snapshot().version == 2)
        #expect(await visit.event() == .state(.reconnecting))
        #expect(await eventually { clock.waits == [.milliseconds(1800)] })
        clock.advance(by: .milliseconds(1800))
        try await visit.goLive(on: try await visit.socket(), version: 3)
        await visit.connection.close()
    }

    // MARK: - Losing the seat

    @Test(arguments: [403, 404])
    func aRefusedSocketWithNoSeatEndsTheVisit(status: Int) async throws {
        await transport.script(.status(status))
        var visit = try await connect()
        try await visit.socket().close()
        #expect(await visit.event() == .state(.reconnecting))
        #expect(await visit.event() == .state(.seatLost))
        #expect(clock.waits.isEmpty)
        await visit.connection.close()
    }

    @Test func aServerThatIsDownDoesNotEndTheVisit() async throws {
        await transport.script(.status(502, Data("<html>".utf8)))
        var visit = try await connect()
        try await visit.socket().close()
        #expect(await visit.event() == .state(.reconnecting))
        #expect(await eventually { clock.waits == [.milliseconds(1800)] })
        await visit.connection.close()
    }

    // MARK: - Leaving the page

    @Test func nothingComesAfterClosing() async throws {
        var visit = try await connect()
        let socket = try await visit.socket()
        try await visit.goLive(on: socket)
        await visit.connection.close()
        socket.deliver(try Self.frame(version: 2))
        await visit.connection.setActive(false)
        await visit.connection.setActive(true)
        #expect(await visit.event() == nil)
        #expect(await eventually { clock.waits.isEmpty })
        #expect(await transport.requests.isEmpty)
    }

    /// The question about the seat is still out when the player leaves.
    @Test func anAnswerThatComesAfterClosingChangesNothing() async throws {
        let paused = PausedTransport()
        let environment = try environment()
        let connection = try TableConnection(
            tableID: "solo-demo", environment: environment,
            client: LiveAPIClient(environment: environment, transport: paused),
            sockets: sockets, clock: clock)
        await connection.setActive(true)
        var opened = sockets.opened.makeAsyncIterator()
        var events = connection.events.makeAsyncIterator()
        let socket = try #require(await opened.next())
        socket.close()
        #expect(await events.next() == .state(.reconnecting))
        #expect(await eventually { await paused.isWaiting })
        await connection.close()
        await paused.answer(404)
        #expect(await events.next() == nil)
        #expect(clock.waits.isEmpty)
    }
}

#if canImport(FoundationNetworking)
    import FoundationNetworking
#endif

/// Holds its one request until the test answers it, cancelled or not.
private actor PausedTransport: HTTPTransport {
    private var pending: CheckedContinuation<Int, Never>?
    var isWaiting: Bool { pending != nil }

    func answer(_ status: Int) {
        pending?.resume(returning: status)
        pending = nil
    }

    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let status = await withCheckedContinuation { pending = $0 }
        guard let url = request.url,
            let response = HTTPURLResponse(
                url: url, statusCode: status, httpVersion: nil, headerFields: nil)
        else { throw URLError(.badURL) }
        return (Data("{}".utf8), response)
    }
}
