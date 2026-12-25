import Foundation
import GolfCore
import GolfTestSupport
import Testing

/// What a snapshot must have, what it may lack, and when it is safe to play from.
@Suite struct TableSnapshotTests {
    private func hands(_ sizes: Int...) -> [[[String: Any]]] {
        sizes.map { Array(repeating: ["visible": false, "card": NSNull()], count: $0) }
    }

    // MARK: - Decoding

    @Test func theOpeningBelongsToBothSeats() throws {
        let table: TableSnapshot = try reference("seatOne")
        let game = try #require(table.game)
        #expect(table.viewer == 1 && game.decisionPlayer == 0)
        #expect(game.legal.flip == Array(0...5))
        #expect(game.players[1][4].card == nil)
        let waiting: TableSnapshot = try reference("waitingForOpening")
        #expect(waiting.game?.legal.flip == [])
    }

    @Test func aFlipShowsThatCardAndNoOther() throws {
        let table: TableSnapshot = try reference("practiceFlip")
        let hand = try #require(table.game?.players[0])
        #expect(hand[4].visible && hand[4].card != nil)
        for index in hand.indices where index != 4 {
            #expect(!hand[index].visible && hand[index].card == nil)
        }
    }

    @Test func occupiedSeatsAreNotHands() throws {
        let practice: TableSnapshot = try reference("practice")
        #expect(practice.info.players == 1 && practice.game?.players.count == 2)
    }

    @Test(arguments: ["id", "version", "viewer", "status"])
    func aTableWithoutItsEssentialsIsRefused(key: String) {
        #expect(throws: DecodingError.self) {
            try reference("practice", as: TableSnapshot.self) { $0[key] = nil }
        }
    }

    @Test func anEmptyIDIsRefused() {
        #expect(throws: DecodingError.self) {
            try reference("practice", as: TableSnapshot.self) { $0["id"] = "" }
        }
    }

    @Test func aMalformedSlotIsRefused() {
        #expect(throws: DecodingError.self) {
            try reference("practice", as: TableSnapshot.self) { table in
                table.change("game") { $0["players"] = [[["visible": "no"]]] }
            }
        }
    }

    @Test func whatANewerServerAddsIsIgnored() throws {
        let table = try reference("practice", as: TableSnapshot.self) { table in
            table["new_field"] = ["nested": 1]
            table["first"] = "tallest"
            table["ltm"] = "sudden_death"
            table.change("game") { $0["new_field"] = true }
        }
        #expect(table.info.first == .unknown("tallest"))
        #expect(table.info.limitedMode == .unknown("sudden_death"))
        #expect(table.acceptsMoves)
    }

    @Test func theSessionDecodes() throws {
        let session: Session = try reference("guest")
        #expect(session.username == "Player" && session.avatar == "club")
        #expect(session.tableID == nil && session.account == nil && session.patch == "1.7.0")
        #expect(session.limitedModes.isEmpty)
    }

    @Test func aModeStillToComeIsInTheSession() throws {
        let session = try reference("guest", as: Session.self) {
            $0["ltm_windows"] = [
                "fog": [
                    "open": false, "opens_in": 60.5, "closes_in": 9, "days": 7, "released": true,
                ]
            ]
        }
        let window = try #require(session.limitedModes[LimitedMode.fogOfWar.wireName])
        #expect(!window.open && window.released && window.opensIn == 60.5 && window.days == 7)
    }

    @Test func cardRefsKeepTheServersForm() throws {
        let refs: [CardRef] = [.hand(player: 2, index: 4), .draw, .discard]
        let data = try JSONEncoder().encode(refs)
        #expect(String(decoding: data, as: UTF8.self) == #"[[2,4],["draw",null],["discard",null]]"#)
        #expect(try JSONDecoder().decode([CardRef].self, from: data) == refs)
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(CardRef.self, from: Data(#"["sleeve",null]"#.utf8))
        }
    }

    @Test func aSpectatorsEmoteKeepsItsSender() throws {
        let json = """
            {"id":"wow","player":"spectator:3","sequence":2,"remaining_ms":900,"seat":1,"name":"Ada"}
            """
        let emote = try JSONDecoder().decode(EmoteEvent.self, from: Data(json.utf8))
        #expect(emote.sender == .spectator(3) && emote.seat == 1 && emote.name == "Ada")
    }

    @Test func aWireNameGoesBothWays() throws {
        for (name, phase) in Phase.byName {
            #expect(phase.wireName == name && Phase(wireName: name) == phase)
        }
        let data = try JSONEncoder().encode([Phase.guessTrade, .unknown("quantum")])
        #expect(String(decoding: data, as: UTF8.self) == #"["guess_trade","quantum"]"#)
        #expect(Phase.unknown("a") != .unknown("b"))
    }

    // MARK: - Safe to play from

    @Test func aWaitingTableIsFineWithoutAGame() throws {
        let table: TableSnapshot = try reference("waiting")
        #expect(table.game == nil && table.isPlayable && !table.acceptsMoves)
    }

    @Test func aGameInPlayTakesMoves() throws {
        let table: TableSnapshot = try reference("practice")
        #expect(table.isPlayable && table.acceptsMoves)
    }

    @Test(arguments: ["closed", "result"])
    func aGameThatIsOverTakesNone(name: String) throws {
        let table: TableSnapshot = try reference(name)
        #expect(table.isPlayable && !table.acceptsMoves)
    }

    @Test func aGameThisBuildCannotShowTakesNone() throws {
        let broken: [(inout [String: Any]) -> Void] = [
            { table in table.change("game") { $0["players"] = hands(5, 6) } },
            { table in table.change("game") { $0["players"] = hands(6) } },
            { table in table.change("game") { $0["phase"] = "quantum" } },
            { table in table["viewer"] = 7 },
        ]
        for change in broken {
            let table = try reference("practice", as: TableSnapshot.self, changing: change)
            #expect(!table.isPlayable && !table.acceptsMoves)
        }
    }

    // MARK: - The reference file

    @Test func theReferenceFileGivesNothingAway() throws {
        #expect(SecretScanner.scan(try referenceDocument()) == SecretScanner.Findings())
    }

    @Test func theScannerFindsWhatItIsFor() {
        let secrets: [String: Any] = ["cookie": "a", "nested": ["access_token": "b", "safe": 1]]
        #expect(
            SecretScanner.scan(secrets).secretKeyPaths == ["$.cookie", "$.nested.access_token"])
        let leak: [String: Any] = ["players": [["visible": false, "card": ["rank": 9]]]]
        #expect(SecretScanner.scan(leak).hiddenCardLeaks == ["$.players[0].card"])
    }
}
