import XCTest
import Foundation
import GolfCore

// MARK: - Test helpers

/// A copy of the setup (practice) fixture with the supplied gameplay version.
/// The fixture is a guaranteed test resource, so the helper does not throw.
private func snapshot(_ version: Int) -> RoomSnapshot {
    var object = try! fixtureObject("practice")
    object["version"] = version
    return try! decodeFixture(object, as: RoomSnapshot.self)
}

/// A setup-fixture copy seen from a different viewer seat.
private func viewerSnapshot(_ version: Int, viewer: Int) -> RoomSnapshot {
    var object = try! fixtureObject("practice")
    object["version"] = version
    object["viewer"] = viewer
    return try! decodeFixture(object, as: RoomSnapshot.self)
}

/// A setup-fixture copy belonging to a different room.
private func roomSnapshot(_ roomID: String, version: Int) -> RoomSnapshot {
    var object = try! fixtureObject("practice")
    object["id"] = roomID
    object["version"] = version
    return try! decodeFixture(object, as: RoomSnapshot.self)
}

// MARK: - Tests

final class RoomStoreTests: XCTestCase {

    // MARK: Version reconciliation (the plan's trace)

    func testLateHTTPDoesNotUndoBotMove() {
        var store = RoomStore(initial: snapshot(12), generation: 1)
        XCTAssertTrue(store.accept(snapshot(13), from: .socket, generation: 1))
        XCTAssertTrue(store.accept(snapshot(14), from: .socket, generation: 1))
        XCTAssertFalse(store.accept(snapshot(13), from: .http, generation: 1))
        XCTAssertEqual(store.current.version, 14)
    }

    func testStaleGenerationIsRejected() {
        var store = RoomStore(initial: snapshot(12), generation: 1)
        XCTAssertFalse(store.accept(snapshot(13), from: .socket, generation: 2))
        XCTAssertEqual(store.current.version, 12)
        XCTAssertFalse(store.accept(snapshot(13), from: .http, generation: 0))
        XCTAssertEqual(store.current.version, 12)
    }

    func testNewRoomWithLowerVersionIsRejected() {
        var store = RoomStore(initial: snapshot(12), generation: 1)
        // A different room is a different store; this store refuses it even at a
        // lower version rather than adopting it.
        XCTAssertFalse(store.accept(roomSnapshot("other-room", version: 5), from: .socket, generation: 1))
        XCTAssertEqual(store.current.id, "solo-demo")
        XCTAssertEqual(store.current.version, 12)
    }

    func testEqualLiveFrameOnlyChangesPresence() throws {
        let base = try fixture("practice", as: RoomSnapshot.self)
        var object = try fixtureObject("practiceFlip")
        object["version"] = base.version
        let live = try decodeFixture(object, as: RoomSnapshot.self)
        XCTAssertNotEqual(live.game, base.game)
        XCTAssertEqual(base.connected, [false, true])

        var store = RoomStore(initial: base, generation: 1)
        let id = try XCTUnwrap(store.begin(.flip(index: 4, version: base.version)))
        XCTAssertFalse(store.accept(live, from: .socket, generation: 1))
        XCTAssertEqual(store.current.game, base.game)
        XCTAssertEqual(store.current.connected, [true, true])
        XCTAssertEqual(store.pendingRequest, id)
        XCTAssertFalse(store.accept(base, from: .http, generation: 1))
        XCTAssertEqual(store.current.connected, [true, true])
        XCTAssertEqual(store.pendingRequest, id)

        let newer = try fixture("practiceFlip", as: RoomSnapshot.self)
        XCTAssertTrue(store.accept(newer, from: .http, generation: 1))
        XCTAssertEqual(store.current, newer)
        XCTAssertNil(store.pendingRequest)
    }

    func testMissingOrMalformedLivePresenceDoesNotEraseKnownSeats() throws {
        let base = try fixture("practice", as: RoomSnapshot.self)
        var store = RoomStore(initial: base, generation: 1)
        var object = try fixtureObject("practice")
        for seats: Any? in [nil, NSNull(), [true], [true, true, true], ["yes", "no"]] {
            object["connected"] = seats
            let live = try decodeFixture(object, as: RoomSnapshot.self)
            XCTAssertFalse(store.accept(live, from: .socket, generation: 1))
            XCTAssertEqual(store.current.connected, [false, true])
        }
    }

    func testPresenceRequiresMatchingRoomViewerGenerationAndVersion() {
        let base = snapshot(12)
        var store = RoomStore(initial: base, generation: 1)
        for (room, viewer, version, generation) in [
            ("another-room", 0, 12, 1), (base.id, 1, 12, 1),
            (base.id, 0, 12, 0), (base.id, 0, 11, 1),
        ] {
            let live = RoomSnapshot(id: room, version: version, viewer: viewer, connected: [true, true])
            XCTAssertFalse(store.accept(live, from: .socket, generation: generation))
            XCTAssertEqual(store.current, base)
        }
    }

    func testAnotherViewerCannotUpdateStore() {
        var store = RoomStore(initial: snapshot(12), generation: 1)
        XCTAssertEqual(store.current.viewer, 0)
        XCTAssertFalse(store.accept(viewerSnapshot(13, viewer: 1), from: .socket, generation: 1))
        XCTAssertEqual(store.current.version, 12)
        XCTAssertEqual(store.current.viewer, 0)
    }

    // MARK: Pending submission identity

    func testOneSubmissionAtATime() {
        var store = RoomStore(initial: snapshot(12), generation: 1)
        let first = store.begin(.flip(index: 4, version: 12))
        XCTAssertNotNil(first)
        XCTAssertEqual(store.pendingRequest, first)
        // A second tap while the move is pending is blocked.
        XCTAssertNil(store.begin(.flip(index: 5, version: 12)))
        // Completing the pending request re-enables submission.
        store.finish(first!)
        XCTAssertNil(store.pendingRequest)
        let second = store.begin(.flip(index: 5, version: 12))
        XCTAssertNotNil(second)
        XCTAssertNotEqual(first, second)
    }

    func testLateCompletionDoesNotClearNewerPending() {
        var store = RoomStore(initial: snapshot(12), generation: 1)
        let first = store.begin(.flip(index: 4, version: 12))
        XCTAssertNotNil(first)
        // Reconciliation replaces the pending request, allowing a newer one.
        XCTAssertTrue(store.accept(snapshot(13), from: .http, generation: 1))
        XCTAssertNil(store.pendingRequest)
        let second = store.begin(.flip(index: 5, version: 13))
        XCTAssertNotNil(second)
        XCTAssertNotEqual(first, second)
        // A late completion of the older request must not clear the newer one.
        store.finish(first!)
        XCTAssertEqual(store.pendingRequest, second)
        // Completing the newer request does clear it.
        store.finish(second!)
        XCTAssertNil(store.pendingRequest)
    }

    func testStoreStaysGatedUntilReconciliation() {
        var store = RoomStore(initial: snapshot(12), generation: 1)
        let pending = store.begin(.flip(index: 4, version: 12))
        XCTAssertNotNil(pending)
        // While the request is in flight (e.g. a conflict or timeout that has not
        // been reconciled), the store stays gated.
        XCTAssertNil(store.begin(.flip(index: 5, version: 12)))
        // Reconciliation with a newer version clears the gate.
        XCTAssertTrue(store.accept(snapshot(13), from: .http, generation: 1))
        XCTAssertNil(store.pendingRequest)
        XCTAssertNotNil(store.begin(.flip(index: 5, version: 13)))
    }

    func testVersionChangeClearsPendingSelection() {
        var store = RoomStore(initial: snapshot(12), generation: 1)
        let pending = store.begin(.flip(index: 4, version: 12))
        XCTAssertNotNil(pending)
        // Accepting a newer gameplay version clears the stale selection/pending.
        XCTAssertTrue(store.accept(snapshot(14), from: .socket, generation: 1))
        XCTAssertNil(store.pendingRequest)
        XCTAssertEqual(store.current.version, 14)
    }

    func testStaleMoveVersionIsRejected() {
        var store = RoomStore(initial: snapshot(12), generation: 1)
        XCTAssertTrue(store.accept(snapshot(14), from: .socket, generation: 1))
        // A move observed at version 12 is stale once version 14 is accepted.
        XCTAssertNil(store.begin(.flip(index: 4, version: 12)))
        XCTAssertNil(store.pendingRequest)
        // The move must carry the version the viewer is currently acting on.
        XCTAssertNotNil(store.begin(.flip(index: 4, version: 14)))
    }

    func testReplacingRoomResetsStoreAndGeneration() {
        // A new room gets a brand-new store; the old store refuses the new room.
        var old = RoomStore(initial: snapshot(12), generation: 1)
        XCTAssertFalse(old.accept(roomSnapshot("solo-demo-2", version: 1), from: .socket, generation: 1))
        var fresh = RoomStore(initial: roomSnapshot("solo-demo-2", version: 1), generation: 2)
        XCTAssertEqual(fresh.current.id, "solo-demo-2")
        XCTAssertEqual(fresh.generation, 2)
        // The fresh store accepts its own generation.
        XCTAssertTrue(fresh.accept(roomSnapshot("solo-demo-2", version: 2), from: .socket, generation: 2))
        // The old generation's snapshots are rejected by the fresh store.
        XCTAssertFalse(fresh.accept(snapshot(13), from: .socket, generation: 1))
    }
}
