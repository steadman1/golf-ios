import Foundation
import GolfCore
import GolfTestSupport
import Testing

/// `#expect` cannot call a mutating method, so the tests hold the store by reference.
private final class Store {
    private var store: RoomStore

    init(initial: TableSnapshot) { store = RoomStore(initial: initial) }

    var current: TableSnapshot { store.current }

    @discardableResult
    func accept(_ table: TableSnapshot) -> Bool { store.accept(table) }
}

/// Which snapshot wins.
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
        #expect(store.accept(try table(13)))
        #expect(store.accept(try table(14)))
        #expect(!store.accept(try table(13)))
        #expect(!store.accept(try table(13)))
        #expect(store.current.version == 14)
    }

    /// Emotes and connections change without a new version (A §3.3). web: app.js:3578
    @Test func onlyAnOlderTableIsRefused() throws {
        let store = Store(initial: try table(12))
        let same = try table(12) { table in
            table["connected"] = [true, true]
            table["emotes"] = [["id": "wow", "player": 1, "sequence": 1, "remaining_ms": 4000]]
        }
        #expect(store.accept(same))
        #expect(store.current == same)
        #expect(!store.accept(try table(11)))
    }

    @Test func anotherTableOrSeatIsRefused() throws {
        let store = Store(initial: try table(12))
        #expect(!store.accept(try table(13) { $0["id"] = "other" }))
        #expect(!store.accept(try table(13) { $0["viewer"] = 1 }))
        #expect(!store.accept(try table(13) { $0["spectator"] = true }))
        #expect(store.current.version == 12)
    }

    @Test func aPassedDeviceFollowsTheTurn() throws {
        let store = Store(initial: try table(12) { $0["local"] = true })
        #expect(
            store.accept(try table(13) { ($0["local"], $0["viewer"]) = (true, 1) }))
        #expect(store.current.viewer == 1)
    }
}
