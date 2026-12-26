import Foundation
import GolfAPI
import GolfCore
import GolfTestSupport
import Testing

/// The table the player is at. web: `move`, app.js:3866-3903, and board.js:3873-3932
@MainActor @Suite(.timeLimit(.minutes(1))) final class TableStoreTests {
    private let transport = FakeTransport()
    private let sockets = FakeSockets()
    private let clock = ManualClock()
    private var told: [String] = []

    private struct Visit {
        let store: TableStore
        let session: SessionStore
        let socket: FakeSocket
    }

    /// Sits down at the reference game, version 5, unless told otherwise.
    private func sitDown(
        at name: String = "choose", _ change: (inout [String: Any]) -> Void = { _ in }
    ) async throws -> Visit {
        let environment = try environment()
        let client = LiveAPIClient(environment: environment, transport: transport)
        let session = SessionStore(client: client, storage: FakeStorage())
        let table: TableSnapshot = try reference(name) {
            $0["version"] = 5
            change(&$0)
        }
        let connection = try TableConnection(
            tableID: table.id, environment: environment, client: client, sockets: sockets,
            clock: clock)
        let store = TableStore(
            table: table, connection: connection, client: client, session: session,
            notify: { [weak self] in self?.told.append($0) })
        await store.setActive(true)
        var opened = sockets.opened.makeAsyncIterator()
        return Visit(
            store: store, session: session, socket: try #require(await opened.next()))
    }

    private func path(_ visit: Visit, _ route: String) -> String {
        "api/lobbies/\(visit.store.table.id)/\(route)"
    }

    private func answer(
        _ name: String, version: Int, _ change: (inout [String: Any]) -> Void = { _ in }
    ) throws -> FakeTransport.Answer {
        .status(
            200,
            try referenceData(name) {
                $0["version"] = version
                change(&$0)
            })
    }

    private var moves: [String] {
        get async throws {
            try await transport.bodies.compactMap { try jsonObject($0)["action"] as? String }
        }
    }

    // MARK: - Moves

    @Test func aMovePlaysAndItsAnswerIsShown() async throws {
        let visit = try await sitDown()
        await transport.route(path(visit, "action"), try answer("drawn", version: 6))
        visit.store.selection = [.card(.draw)]
        #expect(await visit.store.send(.draw))
        #expect(visit.store.table.version == 6 && visit.store.selection.isEmpty)
        #expect(!visit.store.isSending && told.isEmpty)
        #expect(visit.session.tableID == visit.store.table.id)
        await visit.store.close()
    }

    /// web: "after a flip the only card that can move is the one just revealed"
    @Test func theCardJustTurnedOverIsSelected() async throws {
        let visit = try await sitDown()
        await transport.route(
            path(visit, "action"),
            try answer("revealed", version: 6) { $0["viewer"] = 0 })
        #expect(await visit.store.send(.flip(index: 2)))
        #expect(visit.store.selection == [.card(.hand(player: visit.store.table.viewer, index: 2))])
        await visit.store.close()
    }

    /// The table moved on while the answer was on its way.
    @Test func anAnswerAlreadyOutOfDateSelectsNothing() async throws {
        let visit = try await sitDown()
        await transport.route(
            path(visit, "action"), try answer("revealed", version: 6) { $0["viewer"] = 0 })
        await transport.hold(path(visit, "action"))
        let move = Task { await visit.store.send(.flip(index: 2)) }
        #expect(await eventually { await transport.isHolding })
        visit.socket.deliver(try referenceData("drawn") { $0["version"] = 7 })
        #expect(await eventually { visit.store.table.version == 7 })
        await transport.release()
        #expect(await move.value)
        #expect(visit.store.table.version == 7 && visit.store.selection.isEmpty)
        await visit.store.close()
    }

    @Test(arguments: [
        (FakeTransport.Answer.failure(.timedOut), "Can't reach Golf. Check your connection."),
        (.status(422, Data(#"{"detail":"That card is locked."}"#.utf8)), "That card is locked."),
        (.status(200, Data("{nope".utf8)), "The server could not complete the request."),
    ])
    func aFailedMoveSaysWhyAndIsNotRepeated(
        answer: FakeTransport.Answer, words: String
    ) async throws {
        let visit = try await sitDown()
        await transport.route(path(visit, "action"), answer)
        #expect(await !visit.store.send(.draw))
        #expect(told == [words])
        #expect(try await moves == ["draw"])
        #expect(!visit.store.isSending, "the player can try again")
        await visit.store.close()
    }

    /// The server knows why a move cannot be made, and the player is told.
    @Test func aMoveTheTableDoesNotOfferIsStillAnswered() async throws {
        let visit = try await sitDown()
        await transport.route(
            path(visit, "action"), .status(422, Data(#"{"detail":"Not now."}"#.utf8)))
        #expect(await !visit.store.send(.endTurn))
        #expect(told == ["Not now."])
        await visit.store.close()
    }

    /// Only the latest flip waits, and it goes out once the move before it has landed.
    @Test func aFlipTappedDuringAnotherMoveIsKept() async throws {
        let visit = try await sitDown()
        await transport.route(path(visit, "action"), try answer("choose", version: 6))
        await transport.hold(path(visit, "action"))
        let first = Task { await visit.store.send(.flip(index: 2)) }
        #expect(await eventually { await transport.isHolding })
        #expect(visit.store.isSending)
        #expect(await !visit.store.send(.discard), "anything else is turned away")
        #expect(await !visit.store.send(.flip(index: 3)))
        #expect(await !visit.store.send(.draw))
        await transport.release()
        #expect(await first.value)
        #expect(await eventually { (try? await self.moves) == ["flip", "draw"] })
        await visit.store.close()
    }

    @Test func aKeptFlipThatIsNoLongerLegalIsDropped() async throws {
        let visit = try await sitDown()
        await transport.route(path(visit, "action"), try answer("drawn", version: 6))
        await transport.hold(path(visit, "action"))
        let first = Task { await visit.store.send(.draw) }
        #expect(await eventually { await transport.isHolding })
        #expect(await !visit.store.send(.draw))
        await transport.release()
        #expect(await first.value)
        #expect(await eventually { !visit.store.isSending })
        #expect(try await moves == ["draw"])
        await visit.store.close()
    }

    // MARK: - The connection

    @Test func aNewPhaseClearsTheSelection() async throws {
        let visit = try await sitDown()
        visit.store.selection = [.card(.discard)]
        visit.socket.deliver(try referenceData("choose") { $0["version"] = 6 })
        #expect(await eventually { visit.store.table.version == 6 })
        #expect(visit.store.selection == [.card(.discard)], "the choice is still the same one")
        visit.socket.deliver(try referenceData("drawn") { $0["version"] = 7 })
        #expect(await eventually { visit.store.table.version == 7 })
        #expect(visit.store.selection.isEmpty)
        await visit.store.close()
    }

    @Test func aLostConnectionIsSaidOnce() async throws {
        let visit = try await sitDown()
        visit.socket.deliver(try referenceData("choose") { $0["version"] = 6 })
        #expect(await eventually { visit.store.connection == .live })
        visit.socket.close()
        #expect(await eventually { visit.store.connection == .reconnecting })
        #expect(told == ["Reconnecting to the table…"])
        await visit.store.close()
    }

    /// Dropped in the background, it just reconnects on the way back.
    @Test func aConnectionLostInTheBackgroundIsNotAnnounced() async throws {
        let visit = try await sitDown()
        visit.socket.deliver(try referenceData("choose") { $0["version"] = 6 })
        #expect(await eventually { visit.store.connection == .live })
        await visit.store.setActive(false)
        visit.socket.close()
        #expect(await eventually { visit.store.connection == .reconnecting })
        #expect(told.isEmpty)
        await visit.store.close()
    }

    @Test func aConnectionThatNeverOpenedIsNotAnnounced() async throws {
        let visit = try await sitDown()
        await transport.route(path(visit, "state"), try answer("choose", version: 5))
        visit.socket.close()
        #expect(await eventually { visit.store.connection == .reconnecting })
        #expect(told.isEmpty)
        await visit.store.close()
    }

    @Test func aSeatThatIsGoneIsGivenUp() async throws {
        let visit = try await sitDown()
        await transport.route(path(visit, "state"), .status(404))
        visit.socket.close()
        #expect(await eventually { visit.store.connection == .seatLost })
        #expect(visit.session.tableID == nil)
        await visit.store.close()
    }

    @Test func aNoticeOnSittingDownIsTold() async throws {
        let visit = try await sitDown { $0["resume_notice"] = "Your game was kept." }
        #expect(await eventually { !self.told.isEmpty })
        #expect(told == ["Your game was kept."])
        await visit.store.close()
    }

    // MARK: - Leaving

    @Test func leavingGivesUpTheSeat() async throws {
        let visit = try await sitDown()
        await transport.route(path(visit, "leave"), .status(200))
        #expect(await visit.store.leave())
        #expect(visit.session.tableID == nil)
    }

    @Test func aFailureToLeaveSaysWhyAndStays() async throws {
        let visit = try await sitDown()
        await transport.route(path(visit, "leave"), .failure(.timedOut))
        #expect(await !visit.store.leave())
        #expect(told == ["Can't reach Golf. Check your connection."])
        #expect(visit.session.tableID == visit.store.table.id)
        await visit.store.close()
    }

    /// The page went away before the server answered. The seat is given up all the same.
    @Test func leavingIsNotForgottenWhenThePageGoesFirst() async throws {
        let visit = try await sitDown()
        await transport.route(path(visit, "leave"), .status(200))
        await transport.hold(path(visit, "leave"))
        let leaving = Task { await visit.store.leave() }
        #expect(await eventually { await transport.isHolding })
        await visit.store.close()
        await transport.release()
        #expect(await leaving.value)
        #expect(visit.session.tableID == nil)
    }

    /// The answer is for a page the player is no longer on. A failure is still theirs to know.
    @Test(arguments: [true, false])
    func anAnswerAfterThePageIsGoneChangesNothing(succeeds: Bool) async throws {
        let visit = try await sitDown()
        await transport.route(
            path(visit, "action"),
            succeeds
                ? try answer("drawn", version: 6)
                : .status(422, Data(#"{"detail":"That card is locked."}"#.utf8)))
        await transport.hold(path(visit, "action"))
        let move = Task { await visit.store.send(.draw) }
        #expect(await eventually { await transport.isHolding })
        await visit.store.close()
        await transport.release()
        #expect(await move.value == succeeds)
        #expect(visit.store.table.version == 5)
        #expect(told == (succeeds ? [] : ["That card is locked."]))
    }

    @Test func emotesAndVoidOffersGoOut() async throws {
        let visit = try await sitDown()
        await transport.route(path(visit, "emote"), try answer("choose", version: 5))
        await transport.route(path(visit, "void-offer"), try answer("choose", version: 6))
        await transport.route(path(visit, "void-reply"), .failure(.timedOut))
        #expect(await visit.store.emote("wow"))
        #expect(await visit.store.offerVoid())
        #expect(visit.store.table.version == 6)
        #expect(await !visit.store.answerVoid(accept: false))
        #expect(told == ["Can't reach Golf. Check your connection."])
        await visit.store.close()
    }

    // MARK: - Taps and action buttons

    @Test func aTapThatPlaysSendsOneRequestAndEmptiesSelection() async throws {
        let visit = try await sitDown()
        await transport.route(path(visit, "action"), try answer("choose", version: 6))

        let first = visit.store.tap(.card(.discard), at: .milliseconds(100))
        #expect(first == nil)
        #expect(visit.store.selection == [.card(.discard)])

        let second = try #require(
            visit.store.tap(.card(.hand(player: 0, index: 3)), at: .milliseconds(600))
        )
        #expect(await second.value)
        #expect(visit.store.selection.isEmpty)
        let bodies = try await transport.bodies.map { try jsonObject($0) }
        #expect(bodies.count == 1)
        #expect(bodies[0]["action"] as? String == "swap")
        #expect(bodies[0]["index"] as? Int == 3)
        await visit.store.close()
    }

    @Test func aDoubleTapFlipsAndSelectsTheRevealedCard() async throws {
        let visit = try await sitDown()
        await transport.route(
            path(visit, "action"),
            try answer("revealed", version: 6) { $0["viewer"] = 0 }
        )

        let spot = TableSpot.card(.hand(player: 0, index: 2))
        #expect(visit.store.tap(spot, at: .milliseconds(100)) == nil)
        let flipTask = try #require(visit.store.tap(spot, at: .milliseconds(300)))
        #expect(await flipTask.value)
        #expect(visit.store.selection == [.card(.hand(player: 0, index: 2))])
        await visit.store.close()
    }

    @Test func aFlipTappedDuringAnotherMoveIsKeptViaTap() async throws {
        let visit = try await sitDown()
        await transport.route(path(visit, "action"), try answer("choose", version: 6))
        await transport.hold(path(visit, "action"))

        let first = Task { await visit.store.send(.flip(index: 2)) }
        #expect(await eventually { await transport.isHolding })

        let drawSpot = TableSpot.card(.draw)
        #expect(visit.store.tap(drawSpot, at: .milliseconds(100)) == nil)
        let queued = try #require(visit.store.tap(drawSpot, at: .milliseconds(250)))
        #expect(await !queued.value)

        await transport.release()
        #expect(await first.value)
        #expect(await eventually { (try? await self.moves) == ["flip", "draw"] })
        await visit.store.close()
    }

    @Test func pressActionSendsOrReturnsNil() async throws {
        let visit = try await sitDown()
        await transport.route(path(visit, "action"), try answer("drawn", version: 6))

        #expect(visit.store.press(.swap) == nil)
        let drawTask = try #require(visit.store.press(.draw))
        #expect(await drawTask.value)
        #expect(try await moves == ["draw"])
        await visit.store.close()
    }

    @Test func leavingATableThatIsAlreadyGoneGivesUpTheSeat() async throws {
        let visit = try await sitDown()
        await transport.route(
            path(visit, "leave"),
            .status(404, Data(#"{"detail":"Table not found."}"#.utf8))
        )
        #expect(await visit.store.leave())
        #expect(visit.session.tableID == nil)
        #expect(told == ["Table not found."])
    }

    @Test func twoSynchronousPressesSendOneMove() async throws {
        let visit = try await sitDown()
        await transport.route(path(visit, "action"), try answer("drawn", version: 6))

        let first = try #require(visit.store.press(.draw))
        let second = visit.store.press(.draw)
        #expect(second == nil)
        #expect(await first.value)
        #expect(try await moves == ["draw"])
        await visit.store.close()
    }
}
