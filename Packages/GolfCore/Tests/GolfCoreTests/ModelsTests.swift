import XCTest
import GolfCore

/// Builds a placeholder `players` payload with the given hand sizes. Slots are
/// invisible with no card — enough structure for the safety checks without
/// depending on the fixture's nested JSON shape.
private func placeholderPlayers(hands: [Int]) -> [[[String: Any]]] {
    let slot: [String: Any] = ["visible": false, "card": NSNull()]
    return hands.map { hand in (0..<hand).map { _ in slot } }
}

final class ModelsTests: XCTestCase {
    // MARK: - Fixture integrity

    func testFixtureMatchesRepositorySourceByteForByte() throws {
        let fixtureData = try fixtureData()
        let sourceURL = try XCTUnwrap(
            referenceSourceURL(),
            "Could not locate docs/superpowers/reference/golfbot-4dd1b2b.json above the test sources"
        )
        let sourceData = try Data(contentsOf: sourceURL)
        XCTAssertEqual(fixtureData, sourceData, "The copied fixture must match the repository source byte for byte")
    }

    private func referenceSourceURL() -> URL? {
        var dir = URL(fileURLWithPath: #filePath)
        for _ in 0..<8 {
            dir = dir.deletingLastPathComponent()
            let candidate = dir.appendingPathComponent("docs/superpowers/reference/golfbot-4dd1b2b.json")
            if FileManager.default.fileExists(atPath: candidate.path) {
                return candidate
            }
        }
        return nil
    }

    // MARK: - Waiting rooms and setup

    func testSetupBelongsToBothSeats() throws {
        let room = try fixture("seatOne", as: RoomSnapshot.self)
        let game = try XCTUnwrap(room.game)
        XCTAssertEqual(room.viewer, 1)
        XCTAssertEqual(game.decisionPlayer, 0)
        XCTAssertEqual(game.legal.flip, Array(0...5))
        XCTAssertNil(game.players[1][4].card)
        let waiting = try fixture("waitingForOpening", as: RoomSnapshot.self)
        XCTAssertEqual(waiting.game?.legal.flip, [])
    }

    func testWaitingRoomHasNoGameAndNeedsNoHands() throws {
        let room = try fixture("waiting", as: RoomSnapshot.self)
        XCTAssertNil(room.game)
        XCTAssertTrue(room.isStateSafe)
        XCTAssertFalse(room.needsRefresh)
        XCTAssertFalse(room.canAcceptInput)
    }

    func testSetupHasLegalFlipsZeroThroughFive() throws {
        let room = try fixture("practice", as: RoomSnapshot.self)
        let game = try XCTUnwrap(room.game)
        XCTAssertEqual(game.legal.flip, Array(0...5))
    }

    func testFirstFlipRevealsSlotFourAndLeavesOthersHidden() throws {
        let room = try fixture("practiceFlip", as: RoomSnapshot.self)
        let game = try XCTUnwrap(room.game)
        let hand = game.players[0]
        let revealed = try XCTUnwrap(hand[4].card)
        XCTAssertTrue(hand[4].visible)
        XCTAssertGreaterThan(revealed.rank, 0)
        for index in hand.indices where index != 4 {
            XCTAssertFalse(hand[index].visible)
            XCTAssertNil(hand[index].card, "Hidden slots must not expose a card identity")
        }
    }

    func testRoomPlayersCountStaysDistinctFromGameHands() throws {
        let room = try fixture("practice", as: RoomSnapshot.self)
        XCTAssertEqual(room.players, 1)
        XCTAssertEqual(room.game?.players.count, 2)
        let seated = try fixture("seatOne", as: RoomSnapshot.self)
        XCTAssertEqual(seated.players, 2)
        XCTAssertEqual(seated.game?.players.count, 2)
    }

    func testGuestSessionDecodes() throws {
        let session = try fixture("guest", as: Session.self)
        XCTAssertEqual(session.username, "Player")
        XCTAssertEqual(session.avatar, "club")
        XCTAssertNil(session.roomID)
        XCTAssertNil(session.account)
        XCTAssertEqual(session.patch, "1.7.0")
    }

    // MARK: - Required room identity and version

    func testMissingVersionFailsDecoding() throws {
        var object = try fixtureObject("practice")
        object.removeValue(forKey: "version")
        XCTAssertThrowsError(try decodeFixture(object, as: RoomSnapshot.self))
    }

    func testMissingRoomIDFailsDecoding() throws {
        var object = try fixtureObject("practice")
        object.removeValue(forKey: "id")
        XCTAssertThrowsError(try decodeFixture(object, as: RoomSnapshot.self))
    }

    func testEmptyRoomIDFailsDecoding() throws {
        var object = try fixtureObject("practice")
        object["id"] = ""
        XCTAssertThrowsError(try decodeFixture(object, as: RoomSnapshot.self))
    }

    // MARK: - Malformed payloads

    func testMalformedSlotPayloadFailsDecoding() throws {
        var object = try fixtureObject("practice")
        var game = object["game"] as? [String: Any]
        var hand = placeholderPlayers(hands: [6])[0]
        hand[0]["visible"] = "not-a-bool"
        game?["players"] = [hand, hand]
        object["game"] = game
        XCTAssertThrowsError(try decodeFixture(object, as: RoomSnapshot.self))
    }

    func testWrongHandSizeDisablesInputAndOffersRefresh() throws {
        var object = try fixtureObject("practice")
        var game = object["game"] as? [String: Any]
        game?["players"] = placeholderPlayers(hands: [5, 6])
        object["game"] = game
        let room = try decodeFixture(object, as: RoomSnapshot.self)
        XCTAssertFalse(room.canAcceptInput)
        XCTAssertTrue(room.needsRefresh)
    }

    func testWrongHandCountDisablesInputAndOffersRefresh() throws {
        var object = try fixtureObject("practice")
        var game = object["game"] as? [String: Any]
        game?["players"] = placeholderPlayers(hands: [6])
        object["game"] = game
        let room = try decodeFixture(object, as: RoomSnapshot.self)
        XCTAssertFalse(room.canAcceptInput)
        XCTAssertTrue(room.needsRefresh)
    }

    func testInvalidViewerDisablesInputAndOffersRefresh() throws {
        var object = try fixtureObject("practice")
        object["viewer"] = 7
        let room = try decodeFixture(object, as: RoomSnapshot.self)
        XCTAssertFalse(room.canAcceptInput)
        XCTAssertTrue(room.needsRefresh)
    }

    func testMissingViewerInPlayingSnapshotDisablesInputAndOffersRefresh() throws {
        var object = try fixtureObject("practice")
        object.removeValue(forKey: "viewer")
        let room = try decodeFixture(object, as: RoomSnapshot.self)
        XCTAssertFalse(room.canAcceptInput)
        XCTAssertTrue(room.needsRefresh)
    }

    func testUnknownPhaseDisablesInputAndOffersRefresh() throws {
        var object = try fixtureObject("practice")
        var game = object["game"] as? [String: Any]
        game?["phase"] = "quantum"
        object["game"] = game
        let room = try decodeFixture(object, as: RoomSnapshot.self)
        XCTAssertFalse(room.canAcceptInput)
        XCTAssertTrue(room.needsRefresh)
    }

    func testAdditiveFieldsAreIgnored() throws {
        var object = try fixtureObject("practice")
        object["future_field"] = ["nested": 1]
        object["brand_new"] = "value"
        var game = object["game"] as? [String: Any]
        game?["future_game_field"] = true
        object["game"] = game
        let room = try decodeFixture(object, as: RoomSnapshot.self)
        XCTAssertEqual(room.id, "solo-demo")
        XCTAssertTrue(room.canAcceptInput)
    }

    // MARK: - Input suppression and refresh indication

    func testValidPlayingSnapshotAcceptsInput() throws {
        let room = try fixture("practice", as: RoomSnapshot.self)
        XCTAssertTrue(room.isStateSafe)
        XCTAssertFalse(room.needsRefresh)
        XCTAssertTrue(room.canAcceptInput)
    }

    func testClosedRoomDisablesInputWithoutOfferingRefresh() throws {
        let room = try fixture("closed", as: RoomSnapshot.self)
        XCTAssertFalse(room.canAcceptInput)
        XCTAssertFalse(room.needsRefresh)
    }

    func testRoundOverDisablesInput() throws {
        let room = try fixture("result", as: RoomSnapshot.self)
        XCTAssertFalse(room.canAcceptInput)
    }

    // MARK: - Secret scanning

    func testReferenceFixtureCarriesNoSecretsOrHiddenCardLeaks() throws {
        let document = try fixtureDocument()
        let findings = SecretScanner.scan(document)
        XCTAssertEqual(findings.secretKeyPaths, [], "Fixture keys carry credentials: \(findings.secretKeyPaths)")
        XCTAssertEqual(findings.hiddenCardLeaks, [], "Hidden slots expose cards: \(findings.hiddenCardLeaks)")
    }

    func testSecretScannerRejectsSyntheticSecrets() {
        let poisoned: [String: Any] = [
            "id": "r1",
            "version": 1,
            "cookie": "session=abc",
            "nested": ["access_token": "tok", "safe_value": 1],
        ]
        let findings = SecretScanner.scan(poisoned)
        XCTAssertFalse(findings.secretKeyPaths.isEmpty)
    }

    func testSecretScannerRejectsHiddenSlotIdentity() {
        let poisoned: [String: Any] = [
            "players": [["visible": false, "card": ["rank": 9, "label": "9", "suit": "D", "points": 9]]],
        ]
        let findings = SecretScanner.scan(poisoned)
        XCTAssertFalse(findings.hiddenCardLeaks.isEmpty)
    }
}