import Foundation
import GolfCore
import GolfTestSupport
import Testing

/// `#expect` cannot call a mutating method, so the tests hold the store by reference.
private final class Store {
    private var store: RoomStore

    init(initial: TableSnapshot) { store = RoomStore(initial: initial) }

    var current: TableSnapshot { store.current }
    var pendingRequest: UUID? { store.pendingRequest }

    @discardableResult
    func accept(_ table: TableSnapshot, from source: SnapshotSource) -> Bool {
        store.accept(table, from: source)
    }
    func begin(_ move: VersionedMove) -> UUID? { store.begin(move) }
    func finish(_ request: UUID) { store.finish(request) }
}

/// Which snapshot wins, and the one move on its way.
@Suite struct RoomStoreTests {
    private func table(
        _ version: Int, name: String = "practice",
        _ change: (inout [String: Any]) -> Void = { _ in }
    ) throws -> TableSnapshot {
        try reference(name) { table in
            table["version"] = version
            change(&table)
        }
    }

    @Test func aLateAnswerDoesNotUndoWhatCameAfterIt() throws {
        let store = Store(initial: try table(12))
        #expect(store.accept(try table(13), from: .socket))
        #expect(store.accept(try table(14), from: .socket))
        #expect(!store.accept(try table(13), from: .http))
        #expect(!store.accept(try table(13), from: .socket))
        #expect(store.current.version == 14)
    }

    /// Emotes and connections change without a new version (A §3.3).
    @Test func aFrameOfTheSameVersionIsNews() throws {
        let store = Store(initial: try table(12))
        let live = try table(12) { table in
            table["connected"] = [true, true]
            table["emotes"] = [["id": "wow", "player": 1, "sequence": 1, "remaining_ms": 4000]]
        }
        #expect(store.accept(live, from: .socket))
        #expect(store.current.emotes.map(\.id) == ["wow"])
        // An answer on its way since before then has the older emotes and connections.
        #expect(!store.accept(try table(12), from: .http))
        #expect(store.current == live)
    }

    @Test func anotherTableOrSeatIsRefused() throws {
        let store = Store(initial: try table(12))
        #expect(!store.accept(try table(13) { $0["id"] = "other" }, from: .socket))
        #expect(!store.accept(try table(13) { $0["viewer"] = 1 }, from: .socket))
        #expect(!store.accept(try table(13) { $0["spectator"] = true }, from: .socket))
        #expect(store.current.version == 12)
    }

    @Test func aPassedDeviceFollowsTheTurn() throws {
        let store = Store(initial: try table(12) { $0["local"] = true })
        #expect(
            store.accept(try table(13) { ($0["local"], $0["viewer"]) = (true, 1) }, from: .http))
        #expect(store.current.viewer == 1)
    }

    @Test func oneMoveIsSentAtATime() throws {
        let store = Store(initial: try table(12))
        let move = VersionedMove(.flip(index: 4), version: 12)
        let first = try #require(store.begin(move))
        #expect(store.begin(move) == nil)
        // News of the same version does not mean the move has landed.
        #expect(store.accept(try table(12), from: .socket))
        #expect(store.begin(move) == nil)
        store.finish(first)
        #expect(store.begin(move) != nil)
    }

    @Test func aMoveDecidedOnAnOldTableIsNotSent() throws {
        let store = Store(initial: try table(12))
        store.accept(try table(14), from: .socket)
        #expect(store.begin(VersionedMove(.draw, version: 12)) == nil)
        #expect(store.begin(VersionedMove(.draw, version: 14)) != nil)
    }

    @Test func aRequestThatFinishesLateLeavesTheNextAlone() throws {
        let store = Store(initial: try table(12))
        let first = try #require(store.begin(VersionedMove(.draw, version: 12)))
        store.accept(try table(13), from: .socket)
        #expect(store.pendingRequest == nil)
        let second = try #require(store.begin(VersionedMove(.draw, version: 13)))
        store.finish(first)
        #expect(store.pendingRequest == second)
    }
}
