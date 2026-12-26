import Foundation
import GolfAPI
import GolfCore
import GolfTestSupport
import Testing

@MainActor @Suite(.timeLimit(.minutes(1))) final class AppModelTests {
    private let transport = FakeTransport()
    private let sockets = FakeSockets()
    private let clock = ManualClock()
    private let storage = FakeStorage()
    private var told: [String] = []

    private func makeModel() throws -> AppModel {
        let env = try environment()
        let client = LiveAPIClient(environment: env, transport: transport)
        return AppModel(
            environment: env,
            client: client,
            sockets: sockets,
            storage: storage,
            clock: clock,
            notify: { [weak self] in self?.told.append($0) }
        )
    }

    private func routeSession(tableID: String? = nil) async throws {
        await transport.route(
            "api/session",
            .status(
                200,
                try capturedAnswerData("session") { doc in
                    doc["room_id"] = tableID ?? NSNull()
                }
            )
        )
        await transport.route("api/avatars", .status(200, try capturedAnswerData("avatars")))
    }

    @Test func aLaunchOpensTheSession() async throws {
        try await routeSession()
        let model = try makeModel()
        #expect(model.launch == .connecting)
        await model.start()
        #expect(model.launch == .ready)
        #expect(model.router.route == .home)
    }

    @Test func aFailedLaunchSaysWhyAndCanBeTriedAgain() async throws {
        await transport.route("api/session", .failure(.timedOut))
        await transport.route("api/avatars", .failure(.timedOut))
        let model = try makeModel()
        await model.start()
        #expect(model.launch == .failed("Can't reach Golf. Check your connection."))

        try await routeSession()
        await model.start()
        #expect(model.launch == .ready)
    }

    @Test func playSoloSitsThePlayerDown() async throws {
        try await routeSession()
        let tableData = try referenceData("practice")
        let table: TableSnapshot = try reference("practice")
        await transport.route("api/solo", .status(200, tableData))

        let model = try makeModel()
        await model.start()
        await model.playSolo()

        #expect(model.router.route == .table)
        #expect(model.session.tableID == table.id)
        #expect(model.table?.table.id == table.id)
        #expect(!model.isOpening)
        await model.table?.close()
    }

    @Test func twoTapsOpenOneTable() async throws {
        try await routeSession()
        await transport.route("api/solo", .status(200, try referenceData("practice")))
        await transport.hold("api/solo")

        let model = try makeModel()
        await model.start()

        let first = Task { await model.playSolo() }
        #expect(await eventually { await transport.isHolding })
        #expect(model.isOpening)
        let second = Task { await model.playSolo() }
        await transport.release()
        await first.value
        await second.value

        let soloRequests = await transport.requests.filter { $0.url?.path.hasSuffix("api/solo") == true }
        #expect(soloRequests.count == 1)
        await model.table?.close()
    }

    @Test func aRefusedTableIsExplained() async throws {
        try await routeSession()
        await transport.route(
            "api/solo",
            .status(409, Data(#"{"detail":"Already at a table."}"#.utf8))
        )

        let model = try makeModel()
        await model.start()
        await model.playSolo()

        #expect(told == ["Already at a table."])
        #expect(model.router.route == .home)
        #expect(!model.isOpening)
        #expect(model.table == nil)
    }

    @Test func resumingATableThatIsGoneGoesHome() async throws {
        try await routeSession(tableID: "gone-table")
        await transport.route(
            "api/lobbies/gone-table/state",
            .status(404, Data(#"{"detail":"Table not found."}"#.utf8))
        )

        let model = try makeModel()
        await model.start()
        #expect(model.session.tableID == "gone-table")

        await model.resumeTable()
        #expect(told == ["Table not found."])
        #expect(model.session.tableID == nil)
        #expect(model.router.route == .home)
    }

    @Test func resumingWithoutAConnectionKeepsTheSeat() async throws {
        try await routeSession(tableID: "my-table")
        await transport.route("api/lobbies/my-table/state", .failure(.timedOut))

        let model = try makeModel()
        await model.start()
        await model.resumeTable()

        #expect(told == ["Can't reach Golf. Check your connection."])
        #expect(model.session.tableID == "my-table")
        #expect(model.router.route == .home)
    }

    @Test func losingTheSeatGoesHome() async throws {
        try await routeSession()
        let table: TableSnapshot = try reference("practice")
        await transport.route("api/solo", .status(200, try referenceData("practice")))
        await transport.route("api/lobbies/\(table.id)/state", .status(404))

        let model = try makeModel()
        await model.start()
        var opened = sockets.opened.makeAsyncIterator()
        await model.playSolo()
        let socket = try #require(await opened.next())
        socket.close()

        #expect(await eventually { model.router.route == .home })
        #expect(model.table == nil)
        #expect(model.session.tableID == nil)
        #expect(told == ["This table is no longer open."])
    }

    @Test func leavingGoesHome() async throws {
        try await routeSession()
        let table: TableSnapshot = try reference("practice")
        await transport.route("api/solo", .status(200, try referenceData("practice")))
        await transport.route("api/lobbies/\(table.id)/leave", .status(200))

        let model = try makeModel()
        await model.start()
        await model.playSolo()
        await model.leaveTable()

        #expect(model.router.route == .home)
        #expect(model.table == nil)
        #expect(model.session.tableID == nil)
    }

    @Test func leavingWhileOfflineStaysAtTheTable() async throws {
        try await routeSession()
        let table: TableSnapshot = try reference("practice")
        await transport.route("api/solo", .status(200, try referenceData("practice")))
        await transport.route("api/lobbies/\(table.id)/leave", .failure(.timedOut))

        let model = try makeModel()
        await model.start()
        await model.playSolo()
        await model.leaveTable()

        #expect(told == ["Can't reach Golf. Check your connection."])
        #expect(model.router.route == .table)
        #expect(model.table != nil)
        await model.table?.close()
    }

    @Test func comingBackAsksAgainOnlyAfterAFailedLaunch() async throws {
        await transport.route("api/session", .failure(.timedOut))
        await transport.route("api/avatars", .failure(.timedOut))
        let model = try makeModel()
        await model.start()
        #expect(model.launch == .failed("Can't reach Golf. Check your connection."))

        try await routeSession()
        await model.setActive(true)
        #expect(model.launch == .ready)

        let countAfterReady = await transport.requests.filter {
            $0.url?.path.hasSuffix("api/session") == true
        }.count
        await model.setActive(true)
        let countAfterSecondActive = await transport.requests.filter {
            $0.url?.path.hasSuffix("api/session") == true
        }.count
        #expect(countAfterSecondActive == countAfterReady)
    }

    @Test func aTableTheAppCannotReadSaysSo() async throws {
        try await routeSession()
        let table: TableSnapshot = try reference("practice")
        await transport.route("api/solo", .status(200, try referenceData("practice")))
        await transport.route(
            "api/lobbies/\(table.id)/state",
            .status(200, Data(#"{"future":true}"#.utf8))
        )
        await transport.route("api/lobbies/\(table.id)/leave", .status(200))

        let model = try makeModel()
        await model.start()
        var opened = sockets.opened.makeAsyncIterator()
        await model.playSolo()
        let socket = try #require(await opened.next())
        socket.deliver(Data(#"{"future":true}"#.utf8))

        #expect(await eventually { model.table?.connection == .updateRequired })
        #expect(model.router.route == .table)
        #expect(model.table != nil)

        await model.leaveTable()
        #expect(model.router.route == .home)
    }

    @Test func leavingATableThatIsAlreadyGoneGoesHome() async throws {
        try await routeSession()
        let table: TableSnapshot = try reference("practice")
        await transport.route("api/solo", .status(200, try referenceData("practice")))
        await transport.route(
            "api/lobbies/\(table.id)/leave",
            .status(404, Data(#"{"detail":"Table not found."}"#.utf8))
        )

        let model = try makeModel()
        await model.start()
        await model.playSolo()
        await model.leaveTable()

        #expect(model.router.route == .home)
        #expect(model.table == nil)
        #expect(model.session.tableID == nil)
        #expect(told == ["Table not found."])
    }

    @Test func twoLeaveTapsSendOneRequest() async throws {
        try await routeSession()
        let table: TableSnapshot = try reference("practice")
        await transport.route("api/solo", .status(200, try referenceData("practice")))
        await transport.route("api/lobbies/\(table.id)/leave", .status(200))
        await transport.hold("api/lobbies/\(table.id)/leave")

        let model = try makeModel()
        await model.start()
        await model.playSolo()

        let first = Task { await model.leaveTable() }
        #expect(await eventually { await transport.isHolding })
        let second = Task { await model.leaveTable() }
        await transport.release()
        await first.value
        await second.value

        let leaveRequests = await transport.requests.filter {
            $0.url?.path.hasSuffix("/leave") == true
        }
        #expect(leaveRequests.count == 1)
    }
}
