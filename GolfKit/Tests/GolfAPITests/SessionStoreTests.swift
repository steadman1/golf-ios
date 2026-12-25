import Foundation
import GolfAPI
import GolfCore
import GolfTestSupport
import Testing

/// What a device remembers, kept in memory.
@MainActor final class FakeStorage: DeviceStorage {
    var values: [String: String]
    init(_ values: [String: String] = [:]) { self.values = values }
    func string(forKey key: String) -> String? { values[key] }
    func set(_ value: String, forKey key: String) { values[key] = value }
}

/// Who the player is. web: app.js:5756-5778
@MainActor @Suite struct SessionStoreTests {
    private let transport = FakeTransport()

    private func store(_ remembered: [String: String] = [:]) throws -> SessionStore {
        SessionStore(
            client: LiveAPIClient(environment: try environment(), transport: transport),
            storage: FakeStorage(remembered))
    }

    private func answer(_ change: (inout [String: Any]) -> Void = { _ in }) async throws {
        await transport.route(
            "api/session", .status(200, try capturedAnswerData("session", changing: change)))
        await transport.route("api/avatars", .status(200, try capturedAnswerData("avatars")))
    }

    @Test func aNewDeviceTakesTheServersName() async throws {
        try await answer()
        let store = try store()
        try await store.open()
        #expect(store.player == Identity(username: "Player", avatar: "club"))
    }

    @Test func thisDevicesNameAndAvatarAreKept() async throws {
        try await answer()
        let store = try store(["golf-name": "Ada", "golf-avatar": "tree"])
        try await store.open()
        #expect(store.player == Identity(username: "Ada", avatar: "tree"))
    }

    @Test func anAccountsNameWins() async throws {
        try await answer { $0["account"] = ["display_name": "Countess"] }
        let store = try store(["golf-name": "Ada"])
        try await store.open()
        #expect(store.player.username == "Countess")
    }

    @Test(arguments: ["golfbot", "no-such-avatar"])
    func anAvatarThatCannotBeChosenIsNotWorn(id: String) async throws {
        try await answer()
        let store = try store(["golf-avatar": id])
        try await store.open()
        #expect(store.player.avatar == "club")
    }

    @Test func changesAreRemembered() async throws {
        try await answer()
        let storage = FakeStorage()
        let client = LiveAPIClient(environment: try environment(), transport: transport)
        let store = SessionStore(client: client, storage: storage)
        try await store.open()
        try await store.rename(" Ada ")
        try await store.rename("  ")
        store.chooseAvatar("tree")
        #expect(store.player == Identity(username: "Ada", avatar: "tree"))
        #expect(storage.values == ["golf-name": "Ada", "golf-avatar": "tree"])
    }

    /// web: `saveProfile`, app.js:5500-5506
    @Test func anAccountsNameIsChangedOnTheServer() async throws {
        try await answer { $0["account"] = ["display_name": "Ada"] }
        let store = try store()
        try await store.open()
        await transport.route("api/name", .failure(.timedOut))
        await #expect(throws: APIError.unreachable(.timedOut)) {
            try await store.rename("Countess")
        }
        #expect(store.player.username == "Ada", "it is still what others see")
        await transport.route(
            "api/name",
            .status(200, try capturedAnswerData("session") { $0["username"] = "Countess" }))
        try await store.rename("Countess")
        #expect(store.player.username == "Countess")
    }

    @Test func theTableToGoBackToIsKnown() async throws {
        try await answer { $0["room_id"] = "table" }
        let store = try store()
        try await store.open()
        #expect(store.tableID == "table")
        store.stand(from: "another")
        #expect(store.tableID == "table")
        store.stand(from: "table")
        #expect(store.tableID == nil)
    }

    /// Coming back to the app asks again. No answer is no reason to lose the player's place.
    @Test func aFailedRefreshChangesNothing() async throws {
        try await answer { $0["room_id"] = "table" }
        let store = try store(["golf-name": "Ada"])
        try await store.open()
        await transport.route("api/session", .failure(.timedOut))
        await #expect(throws: APIError.unreachable(.timedOut)) { try await store.open() }
        #expect(store.tableID == "table" && store.player.username == "Ada")
        #expect(store.session != nil)
    }

    /// The answer was written before the player sat down.
    @Test func aLateRefreshDoesNotTakeThePlayerFromTheirTable() async throws {
        try await answer()
        let store = try store()
        try await store.open()
        await transport.hold("api/session")
        let refresh = Task { try await store.open() }
        #expect(await eventually { await transport.isHolding })
        store.sit(at: "table")
        await transport.release()
        try await refresh.value
        #expect(store.tableID == "table")
    }
}
