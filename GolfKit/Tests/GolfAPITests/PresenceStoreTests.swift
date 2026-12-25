import Foundation
import GolfAPI
import GolfCore
import GolfTestSupport
import Testing

/// What is going on around the player. web: `pollPresence`, app.js:1517-1583
@MainActor @Suite(.timeLimit(.minutes(1))) final class PresenceStoreTests {
    private let transport = FakeTransport()
    private let clock = ManualClock()
    private var told: [String] = []
    private var opened: [TableSnapshot] = []

    private func start(
        _ answer: String = "idle", _ change: (inout [String: Any]) -> Void = { _ in }
    ) async throws -> (store: PresenceStore, session: SessionStore) {
        await transport.route("api/session", .status(200, try capturedAnswerData("session")))
        await transport.route("api/avatars", .status(200, try capturedAnswerData("avatars")))
        try await present(answer, change)
        let client = LiveAPIClient(environment: try environment(), transport: transport)
        let session = SessionStore(client: client, storage: FakeStorage())
        try await session.open()
        let store = PresenceStore(
            client: client, session: session, clock: clock,
            notify: { [weak self] in self?.told.append($0) },
            openTable: { [weak self] in self?.opened.append($0) })
        return (store, session)
    }

    private func present(
        _ answer: String, _ change: (inout [String: Any]) -> Void = { _ in }
    ) async throws {
        await transport.route(
            "api/presence", .status(200, try capturedAnswerData(answer, changing: change)))
    }

    private func count(_ request: String) async -> Int {
        await transport.log.filter { $0 == request }.count
    }

    /// Moves the clock on in the store's own steps of half a second.
    private func pass(_ time: Duration) async {
        var left = time
        while left > .zero {
            #expect(await eventually { !clock.waits.isEmpty })
            clock.advance(by: .milliseconds(500))
            left -= .milliseconds(500)
            #expect(await eventually { !clock.waits.isEmpty })
        }
    }

    // MARK: - Asking

    @Test(arguments: [("idle", 5000), ("waiting", 1500), ("offered", 1500)])
    func theServerIsAskedAtTheWebsPace(answer: String, milliseconds: Int) async throws {
        let (store, _) = try await start(answer)
        store.setActive(true)
        #expect(await eventually { store.presence != nil })
        #expect(await count("POST api/presence") == 1)
        await pass(.milliseconds(milliseconds - 500))
        #expect(await count("POST api/presence") == 1)
        await pass(.milliseconds(500))
        #expect(await eventually { await self.count("POST api/presence") == 2 })
        store.setActive(false)
    }

    /// A tournament's next match, or a friend's answer, could come at any moment.
    @Test(arguments: ["tournament", "challenge"])
    func waitingOnOthersIsPressingToo(what: String) async throws {
        let (store, _) = try await start("idle") { answer in
            if what == "tournament" {
                answer["tournament"] = ["id": "cup", "name": "Cup", "status": "live"]
            } else {
                answer["challenges"] = [
                    "outgoing": [
                        "id": "one", "mode": "quick", "from": "Ada", "to": "Grace",
                        "avatar": "club", "expires_at": 1,
                    ]
                ]
            }
        }
        store.setActive(true)
        #expect(await eventually { store.presence != nil })
        await pass(.milliseconds(1500))
        #expect(await eventually { await self.count("POST api/presence") == 2 })
        store.setActive(false)
    }

    /// The system may have put the last question to sleep along with the app.
    @Test func comingBackAsksAtOnceWhateverWasOnItsWay() async throws {
        let (store, _) = try await start("waiting") {
            $0["queue"] = ["status": "waiting", "mode": "fog", "notice": "Old news."]
        }
        await transport.hold("api/presence")
        store.setActive(true)
        #expect(await eventually { await transport.isHolding })
        store.setActive(false)
        try await present("idle")
        store.setActive(true)
        #expect(await eventually { store.presence != nil })
        #expect(store.queue == .off(notice: nil))
        await transport.release()
        await store.poll()
        #expect(told.isEmpty, "the old answer is not wanted any more")
        store.setActive(false)
    }

    @Test func aStoreNobodyKeepsStopsAsking() async throws {
        weak var forgotten: PresenceStore?
        do {
            let (store, _) = try await start()
            store.setActive(true)
            #expect(await eventually { store.presence != nil && !clock.waits.isEmpty })
            forgotten = store
        }
        #expect(await eventually { forgotten == nil })
        clock.advance(by: .milliseconds(500))
        #expect(await eventually { clock.waits.isEmpty })
    }

    @Test func nothingIsAskedInTheBackground() async throws {
        let (store, _) = try await start()
        store.setActive(true)
        #expect(await eventually { store.presence != nil && !clock.waits.isEmpty })
        store.setActive(false)
        #expect(await eventually { clock.waits.isEmpty })
        #expect(await count("POST api/presence") == 1)
        store.setActive(true)
        #expect(await eventually { await self.count("POST api/presence") == 2 })
        store.setActive(false)
    }

    @Test func aFailedUpdateIsNotHidden() async throws {
        let (store, _) = try await start()
        await store.poll()
        #expect(store.problem == nil)
        await transport.route("api/presence", .failure(.notConnectedToInternet))
        await store.poll()
        #expect(store.problem == "You're offline.")
        #expect(store.presence != nil, "what was known is still shown")
        try await present("idle")
        await store.poll()
        #expect(store.problem == nil)
    }

    @Test func anAccountsNewNameFollowsThePlayer() async throws {
        let (store, session) = try await start { $0["username"] = "Countess" }
        await store.poll()
        #expect(session.player.username == "Player", "a guest's name is this device's to say")
        await transport.route(
            "api/session",
            .status(
                200, try capturedAnswerData("session") { $0["account"] = ["display_name": "Ada"] }))
        try await session.open()
        await store.poll()
        #expect(session.player.username == "Countess")
    }

    /// The update was written before the name was changed.
    @Test func aLateUpdateDoesNotUndoANewName() async throws {
        let (store, session) = try await start { $0["username"] = "Ada" }
        await transport.route(
            "api/session",
            .status(
                200, try capturedAnswerData("session") { $0["account"] = ["display_name": "Ada"] }))
        try await session.open()
        await transport.route(
            "api/name",
            .status(200, try capturedAnswerData("session") { $0["username"] = "Countess" }))
        await transport.hold("api/presence")
        let polling = Task { await store.poll() }
        #expect(await eventually { await transport.isHolding })
        try await session.rename("Countess")
        await transport.release()
        await polling.value
        #expect(session.player.username == "Countess")
    }

    @Test func noticesAreToldOnce() async throws {
        let (store, _) = try await start {
            $0["queue"] = ["status": "off", "notice": "Fog of War has ended."]
            $0["challenges"] = [
                "incoming": [], "outgoing": NSNull(), "notice": "Grace declined your challenge.",
            ]
        }
        await store.poll()
        try await present("idle")
        await store.poll()
        #expect(told == ["Grace declined your challenge.", "Fog of War has ended."])
    }

    // MARK: - The queues

    @Test func joiningShowsAtOnce() async throws {
        let (store, _) = try await start()
        await transport.route("api/queue/join", .status(200, try capturedAnswerData("joined")))
        #expect(await store.join(.fogOfWar))
        #expect(store.queue == .waiting(.fogOfWar, notice: nil))
        #expect(store.counts[.fogOfWar] == 1)
    }

    @Test func aRefusalToJoinSaysWhy() async throws {
        let (store, _) = try await start()
        let refusal = Data(#"{"detail":"Fog of War is not out right now."}"#.utf8)
        await transport.route("api/queue/join", .status(409, refusal))
        #expect(await !store.join(.fogOfWar))
        #expect(told == ["Fog of War is not out right now."])
        #expect(store.queue == .off(notice: nil))
    }

    @Test func leavingShowsBeforeTheServerAnswers() async throws {
        let (store, _) = try await start("waiting")
        await store.poll()
        await transport.route(
            "api/queue/leave", .status(200, Data(#"{"status":"off","counts":{}}"#.utf8)))
        await transport.hold("api/queue/leave")
        let leaving = Task { await store.leave() }
        #expect(await eventually { await transport.isHolding })
        #expect(store.queue == .off(notice: nil) && store.counts[.fogOfWar] == 0)
        await transport.release()
        #expect(await leaving.value)
    }

    /// Still in the queue after all: the server says how things stand.
    @Test func aFailureToLeaveIsSaid() async throws {
        let (store, _) = try await start("waiting")
        await store.poll()
        await transport.route("api/queue/leave", .failure(.timedOut))
        #expect(await !store.leave())
        #expect(store.queue == .waiting(.fogOfWar, notice: nil))
        #expect(told == ["Can't reach Golf. Check your connection."])
    }

    /// The update was written before the player joined.
    @Test func aLateUpdateDoesNotUndoJoining() async throws {
        let (store, _) = try await start()
        await transport.route("api/queue/join", .status(200, try capturedAnswerData("joined")))
        await transport.hold("api/presence")
        let polling = Task { await store.poll() }
        #expect(await eventually { await transport.isHolding })
        #expect(await store.join(.fogOfWar))
        await transport.release()
        await polling.value
        #expect(store.queue == .waiting(.fogOfWar, notice: nil))
        #expect(store.counts[.fogOfWar] == 1)
    }

    @Test func anOfferThatIsGoneIsSaidAndAskedAbout() async throws {
        let (store, _) = try await start("offered")
        await store.poll()
        guard case .offer(let offer) = store.queue else { throw ReferenceError.notFound("offer") }
        let refusal = Data(#"{"detail":"That queue offer is no longer available."}"#.utf8)
        await transport.route("api/queue/offers/\(offer.id)/respond", .status(404, refusal))
        try await present("idle")
        #expect(await !store.answer(accept: true))
        #expect(store.queue == .off(notice: nil))
        #expect(await !store.answer(accept: true))
        #expect(
            told == [
                "That queue offer is no longer available.",
                "That queue offer is no longer available.",
            ])
    }

    // MARK: - A match

    /// The session names the match's table as soon as there is one, and is asked again when
    /// the app comes back.
    @Test func aMatchTheSessionAlreadyKnowsOfStillOpens() async throws {
        let (store, session) = try await start("matched") {
            $0["queue"] = ["status": "matched", "room_id": "new"]
        }
        await transport.route(
            "api/session", .status(200, try capturedAnswerData("session") { $0["room_id"] = "new" })
        )
        try await session.open()
        #expect(session.tableID == "new")
        await transport.route(
            "api/queue/enter", .status(200, try referenceData("choose") { $0["id"] = "new" }))
        await store.poll()
        #expect(opened.count == 1)
    }

    /// Until the server has dealt with the player leaving, it still says they are matched.
    @Test func aMatchJustLeftIsNotOpenedAgain() async throws {
        let (store, session) = try await start("matched") {
            $0["queue"] = ["status": "matched", "room_id": "new"]
        }
        session.sit(at: "new")
        session.stand(from: "new")
        await store.poll()
        #expect(opened.isEmpty && told.isEmpty && store.problem == nil)
    }

    @Test func aMatchThatCannotBeOpenedIsSaidAndTriedAgain() async throws {
        let (store, _) = try await start("matched")
        await transport.route("api/queue/enter", .failure(.timedOut))
        await store.poll()
        #expect(told == ["Can't reach Golf. Check your connection."])
        #expect(store.problem == nil, "the update itself did come")
        await transport.route("api/queue/enter", .status(200, try referenceData("choose")))
        await store.poll()
        #expect(opened.count == 1)
    }

    @Test func aMatchOpensItsTableOnce() async throws {
        let (store, session) = try await start("matched") {
            $0["queue"] = ["status": "matched", "room_id": "new"]
        }
        await transport.route(
            "api/queue/enter",
            .status(
                200,
                try referenceData("choose") {
                    ($0["id"], $0["ltm"], $0["quick"]) = ("new", "fog", true)
                }))
        await store.poll()
        await store.poll()
        #expect(opened.count == 1 && session.tableID == opened.first?.id)
        #expect(
            told == ["Fog of War · your opponent's cards stay hidden until the game ends."])
    }

    @Test func acceptingAnOfferOpensTheTable() async throws {
        let (store, _) = try await start("offered")
        await store.poll()
        guard case .offer(let offer) = store.queue else { throw ReferenceError.notFound("offer") }
        await transport.route(
            "api/queue/offers/\(offer.id)/respond",
            .status(200, Data(#"{"status":"matched","room_id":"new"}"#.utf8)))
        await transport.route("api/queue/enter", .status(200, try referenceData("choose")))
        #expect(await store.answer(accept: true))
        #expect(opened.count == 1)
        #expect(store.queue == .off(notice: nil))
    }

    @Test(
        arguments: [
            (["ltm": "bonanza", "quick": true], "Rule Bonanza · every rule is in play."),
            (
                ["rule_draft": true, "quick": true],
                "Rule Draft · draft your rules before each game."
            ),
            (
                ["quick": true],
                "Quick Play · casual games, one after another. Leave whenever you like."
            ),
            (["rated": true], "Classic match · 5 games, lowest total score."),
        ] as [([String: any Sendable], String)])
    func everyMatchHasItsGreeting(fields: [String: any Sendable], words: String) throws {
        let table: TableSnapshot = try reference("choose") { table in
            for (key, value) in fields { table[key] = value }
        }
        #expect(table.info.matchGreeting == words)
    }
}
