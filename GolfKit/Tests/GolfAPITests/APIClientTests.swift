import Foundation
import GolfCore
import GolfTestSupport
import Testing

@testable import GolfAPI

#if canImport(FoundationNetworking)
    import FoundationNetworking
#endif

private let ada = Identity(username: "Ada", avatar: "cat")

@Suite struct APIEnvironmentTests {
    @Test(arguments: [
        ("https://golf.test", "https://golf.test/api/session", "wss://golf.test/ws/a_B-9"),
        ("https://golf.test/", "https://golf.test/api/session", "wss://golf.test/ws/a_B-9"),
        (golfTest, "https://golf.test/golf/api/session", "wss://golf.test/golf/ws/a_B-9"),
        (
            "http://127.0.0.1:8000/golf", "http://127.0.0.1:8000/golf/api/session",
            "ws://127.0.0.1:8000/golf/ws/a_B-9"
        ),
    ])
    func addressesKeepTheHostPortAndBasePath(base: String, page: String, socket: String) throws {
        let environment = try environment(base)
        #expect(try environment.url(["api", "session"]).absoluteString == page)
        #expect(try environment.socketURL(tableID: "a_B-9").absoluteString == socket)
    }

    @Test(arguments: ["golf.test", "ftp://golf.test/", "https:///golf/"])
    func anAddressThatIsNotAServerIsRefused(base: String) {
        #expect(throws: APIError.invalidAddress) { try environment(base) }
    }

    /// An id is one segment of a path, whatever is in it.
    @Test func anIDNeverLeadsToAnotherRoute() throws {
        let environment = try environment()
        for id in ["", ".", ".."] {
            #expect(throws: APIError.invalidAddress) { try environment.socketURL(tableID: id) }
        }
        for (id, segment) in [
            ("a/../b", "a%2F..%2Fb"), ("a%2Fb", "a%252Fb"), ("a?b#c", "a%3Fb%23c"),
            ("a\\b", "a%5Cb"),
        ] {
            let url = try environment.socketURL(tableID: id)
            #expect(url.absoluteString == "wss://golf.test/golf/ws/\(segment)")
        }
    }
}

@Suite struct APIClientTests {
    private let transport = FakeTransport()

    private func client() throws -> LiveAPIClient {
        LiveAPIClient(environment: try environment(), transport: transport)
    }

    // MARK: - Requests

    @Test func theSessionIsAPlainGet() async throws {
        await transport.script(.status(200, try referenceData("guest")))
        let session = try await client().send(Endpoint<Session>.session)
        #expect(session.username == "Player")
        #expect(await transport.log == ["GET api/session"])
    }

    @Test func practiceSendsTheIdentityAndNoLimit() async throws {
        await transport.script(.status(200, try referenceData("practice")))
        _ = try await client().send(.practice(as: ada))
        #expect(await transport.log == ["POST api/solo"])
        let body = try jsonObject(try #require(await transport.bodies.first))
        #expect(body["username"] as? String == "Ada" && body["avatar"] as? String == "cat")
        #expect(body["practice"] as? Bool == true && body["house_rules"] as? Bool == true)
        #expect(body["best_of"] is NSNull, "left out, the server would put its own number in")
        let type = await transport.requests.first?.value(forHTTPHeaderField: "Content-Type")
        #expect(type == "application/json")
    }

    @Test func aHostedTableSendsItsRulesAndNoPracticeFlag() async throws {
        await transport.script(.status(200, try referenceData("waiting")))
        var settings = TableSettings()
        settings.rules = ["v3", "beggars"]
        settings.gameType = .many
        _ = try await client().send(.host(settings, as: ada))
        let body = try jsonObject(try #require(await transport.bodies.first))
        #expect(body["rules"] as? [String: Bool] == ["v3": true, "beggars": true])
        #expect(body["house_rules"] as? Bool == false && body["game_type"] as? String == "many")
        #expect(body["practice"] == nil, "the server refuses a field it does not know")
    }

    @Test(arguments: [
        (QueueMode.ranked, "ranked"), (.quickPlay, "quick"), (.ruleDraft, "draft"),
        (.ruleBonanza, "bonanza"), (.fogOfWar, "fog"),
    ])
    func eachQueueHasItsMode(mode: QueueMode, name: String) async throws {
        await transport.script(.status(200, Data(#"{"status":"waiting","mode":"\#(name)"}"#.utf8)))
        let status = try await client().send(.joinQueue(mode, as: ada)).status
        #expect(status == .waiting(mode, notice: nil))
        let body = try jsonObject(try #require(await transport.bodies.first))
        #expect(body as? [String: String] == ["username": "Ada", "avatar": "cat", "mode": name])
    }

    @Test func theQueueTellsOfAnOfferAndAMatch() async throws {
        let offer = """
            {"status":"offer","id":"o1","opponent":"Grace","mode":"fog","accepted":false,
             "expires_at":5.5,"lobby":{"name":"Fog of War"}}
            """
        await transport.script(
            .status(200, Data(offer.utf8)),
            .status(200, Data(#"{"status":"matched","room_id":"r1"}"#.utf8)),
            .status(200, Data(#"{"status":"off","notice":"Fog of War has ended."}"#.utf8)))
        let client = try client()
        guard case .offer(let found) = try await client.send(.joinQueue(.fogOfWar, as: ada)).status
        else {
            Issue.record("expected an offer")
            return
        }
        #expect(found.opponent == "Grace" && found.mode == .fogOfWar && !found.accepted)
        let answered = try await client.send(.answerOffer(found.id, accept: true, as: ada)).status
        #expect(answered == .matched(tableID: "r1"))
        #expect(try await client.send(.leaveQueue).status == .off(notice: "Fog of War has ended."))
        #expect(await transport.log[1] == "POST api/queue/offers/o1/respond")
    }

    // MARK: - Refusals

    @Test func aRefusalKeepsTheServersWords() async throws {
        let client = try client()
        for (status, detail) in [
            (403, "It is not your decision."),
            (409, "The table changed. Please try your action again."),
            (422, "Choose a face-down card to flip."),
            (503, "The queue is full. Try again shortly."),
        ] {
            await transport.script(.status(status, Data(#"{"detail":"\#(detail)"}"#.utf8)))
            await #expect(throws: APIError.http(status: status, detail: detail)) {
                try await client.send(.state("t1"))
            }
        }
    }

    @Test func aRefusalWithoutASentenceGetsTheWebsOwn() async throws {
        let client = try client()
        await transport.script(.status(422, Data(#"{"detail":[{"msg":"bad"}]}"#.utf8)))
        await #expect(
            throws: APIError.http(status: 422, detail: "Check the form fields and try again.")
        ) { try await client.send(.state("t1")) }
        await transport.script(.status(502, Data("<html>".utf8)))
        await #expect(
            throws: APIError.http(status: 502, detail: "The server could not complete the request.")
        ) { try await client.send(.state("t1")) }
    }

    /// Nothing the player asked for may fail without a word. web: offline.js:36-40
    @Test(arguments: [
        (APIError.http(status: 409, detail: "This table is full."), "This table is full."),
        (.unreachable(.notConnectedToInternet), "You're offline."),
        (.unreachable(.timedOut), "Can't reach Golf. Check your connection."),
        (.unreadable, "The server could not complete the request."),
        (.redirected, "The server could not complete the request."),
        (.invalidAddress, "The server could not complete the request."),
    ])
    func everyFailureHasWordsForThePlayer(error: APIError, words: String) {
        #expect(error.message == words)
    }

    @Test func aRedirectIsNotFollowed() async throws {
        await transport.script(.status(302))
        let client = try client()
        await #expect(throws: APIError.redirected) { try await client.send(.state("t1")) }
        #expect(await transport.requests.count == 1)
    }

    // MARK: - Sending again

    private var draw: Endpoint<TableSnapshot> {
        .action(VersionedMove(.draw, version: 5), at: "t1")
    }

    @Test func aLostSessionIsOpenedAgainOnce() async throws {
        await transport.script(
            .status(401), .status(200, try referenceData("guest")),
            .status(200, try referenceData("drawn")))
        #expect(try await client().send(draw).game?.phase == .drawn)
        let action = "POST api/lobbies/t1/action"
        #expect(await transport.log == [action, "GET api/session", action])
    }

    @Test func aSessionLostTwiceIsAFailure() async throws {
        await transport.script(.status(401), .status(200, try referenceData("guest")), .status(401))
        let client = try client()
        await #expect(throws: APIError.self) { try await client.send(draw) }
        #expect(await transport.requests.count == 3)
    }

    /// The move may have been played. Sending it again could play a second one.
    @Test func aMoveWithNoAnswerIsNeverSentAgain() async throws {
        let client = try client()
        await transport.script(.failure(.timedOut), .status(200, try referenceData("drawn")))
        await #expect(throws: APIError.unreachable(.timedOut)) { try await client.send(draw) }
        #expect(await transport.requests.count == 1)

        await transport.script(
            .status(200, Data("{nope".utf8)), .status(200, try referenceData("drawn")))
        await #expect(throws: APIError.unreadable) { try await client.send(draw) }
        #expect(await transport.requests.count == 2)
    }
}

/// The 409 rule, as the web has it (app.js:3866-3903, board.js:3885-3907).
@Suite struct MoveSenderTests {
    private let transport = FakeTransport()
    private let conflict = FakeTransport.Answer.status(
        409, Data(#"{"detail":"The table changed. Please try your action again."}"#.utf8))

    /// Sends a move from the reference game's `choose` table, at version 5.
    private func send(_ move: Move, seen: Locked<[Int]> = Locked([])) async throws -> TableSnapshot
    {
        let client = LiveAPIClient(environment: try environment(), transport: transport)
        return try await MoveSender(client: client).send(
            VersionedMove(move, version: 5), at: try reference("choose")
        ) { table in seen.withLock { $0.append(table.version) } }
    }

    private func choose(version: Int) throws -> FakeTransport.Answer {
        .status(200, try referenceData("choose") { $0["version"] = version })
    }

    private func sentVersions() async throws -> [Int] {
        try await transport.bodies.compactMap { try jsonObject($0)["version"] as? Int }
    }

    @Test func aFlipIsSentAgainAtTheNewVersion() async throws {
        let seen = Locked([Int]())
        await transport.script(
            conflict, try choose(version: 6), conflict, try choose(version: 7),
            .status(200, try referenceData("revealed")))
        #expect(try await send(.flip(index: 2), seen: seen).game?.phase == .revealed)
        #expect(try await sentVersions() == [5, 6, 7])
        #expect(seen.withLock { $0 } == [6, 7])
    }

    @Test func threeTriesAreEnough() async throws {
        await transport.script(
            conflict, try choose(version: 6), conflict, try choose(version: 7), conflict,
            try choose(version: 8), .status(200, try referenceData("drawn")))
        await #expect(throws: APIError.self) { try await send(.draw) }
        #expect(try await sentVersions() == [5, 6, 7])
    }

    @Test func aFlipNoLongerLegalIsNotSentAgain() async throws {
        await transport.script(conflict, .status(200, try referenceData("kept")))
        await #expect(throws: APIError.self) { try await send(.flip(index: 2)) }
        #expect(try await sentVersions() == [5])
    }

    /// The card given up might be a different choice now.
    @Test func aSwapGoesBackToThePlayer() async throws {
        let seen = Locked([Int]())
        await transport.script(conflict, try choose(version: 6))
        await #expect(
            throws: APIError.http(
                status: 409, detail: "The table changed. Please try your action again.")
        ) { try await send(.swap(index: 1), seen: seen) }
        #expect(try await sentVersions() == [5])
        #expect(seen.withLock { $0 } == [6], "the player still sees the table as it is now")
    }

    @Test func aFlipWithNoAnswerIsNotSentAgain() async throws {
        await transport.script(.failure(.timedOut))
        await #expect(throws: APIError.unreachable(.timedOut)) { try await send(.flip(index: 2)) }
        #expect(await transport.requests.count == 1)
    }
}

@Suite struct URLSessionTransportTests {
    /// Every redirect is declined, the same server's included.
    @Test func redirectsAreDeclinedBeforeTheyAreFollowed() async throws {
        let source = try environment().url(["api", "solo"])
        let session = URLSession(configuration: .ephemeral)
        defer { session.invalidateAndCancel() }
        let task = session.dataTask(with: source)  // Never started.
        for location in ["https://other.test/", "http://golf.test/golf/", "/collect"] {
            let response = try #require(
                HTTPURLResponse(
                    url: source, statusCode: 307, httpVersion: nil,
                    headerFields: ["Location": location]))
            let target = try #require(URL(string: location, relativeTo: source))
            let followed: URLRequest? = await withCheckedContinuation { decision in
                RedirectGuard().urlSession(
                    session, task: task, willPerformHTTPRedirection: response,
                    newRequest: URLRequest(url: target)
                ) { decision.resume(returning: $0) }
            }
            #expect(followed == nil, "\(location)")
        }
    }

    @Test func thePlayersCookiesAreUsed() throws {
        let configuration = URLSessionConfiguration.ephemeral
        let transport = URLSessionTransport(configuration: configuration)
        #expect(transport.session.delegate is RedirectGuard)
        #expect(
            transport.session.configuration.httpCookieStorage === configuration.httpCookieStorage)
    }
}
