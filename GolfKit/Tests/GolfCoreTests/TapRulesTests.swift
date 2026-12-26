import Foundation
import GolfCore
import GolfTestSupport
import Testing

@Suite struct TapRulesTests {
    @Test func twoQuickTapsTurnACardOver() throws {
        let rules = TapRules(table: try reference("choose"))
        let spot = TableSpot.card(.hand(player: 0, index: 3))
        #expect(
            rules.tap(spot, selection: [], isSecond: true, isBusy: false)
                == .flip(.flip(index: 3))
        )
    }

    @Test func twoQuickTapsOnThePileDraw() throws {
        let rules = TapRules(table: try reference("choose"))
        #expect(
            rules.tap(.card(.draw), selection: [], isSecond: true, isBusy: false)
                == .flip(.draw)
        )
    }

    @Test func onAnotherPlayersTurnACardOnlyGives() throws {
        let table: TableSnapshot = try reference("choose") { doc in
            doc.change("game") { $0["decision_player"] = 1 }
        }
        let rules = TapRules(table: table)
        #expect(
            rules.tap(.card(.hand(player: 0, index: 2)), selection: [], isSecond: false, isBusy: false)
                == .nudge
        )
    }

    @Test func anAbilityIsUsedAtOnce() throws {
        let decoder = JSONDecoder()
        var foundPick = false
        for capture in try CapturedTable.all("locks") {
            let table = try decoder.decode(TableSnapshot.self, from: capture.data)
            guard table.acceptsMoves, let game = table.game, !game.legal.pick.isEmpty else {
                continue
            }
            let rules = TapRules(table: table)
            let legalRef = game.legal.pick[0]
            #expect(
                rules.tap(.card(legalRef), selection: [], isSecond: false, isBusy: false)
                    == .pick(.pick(legalRef))
            )
            #expect(
                rules.tap(.card(.draw), selection: [], isSecond: false, isBusy: false)
                    == .nudge
            )
            #expect(
                rules.tap(.card(legalRef), selection: [], isSecond: false, isBusy: true)
                    == .nudge
            )
            foundPick = true
            break
        }
        #expect(foundPick)
    }

    @Test func theCardJustTurnedOverStaysPicked() throws {
        let table: TableSnapshot = try reference("revealed")
        let viewer = table.viewer
        let pinned = TableSpot.card(.hand(player: viewer, index: 2))
        let rules = TapRules(table: table)

        #expect(
            rules.tap(.card(.discard), selection: [pinned], isSecond: false, isBusy: false)
                == .play(.swap(index: 2))
        )
        #expect(
            rules.tap(.card(.hand(player: viewer, index: 0)), selection: [pinned], isSecond: false, isBusy: false)
                == .select([pinned])
        )
        #expect(
            rules.tap(pinned, selection: [pinned], isSecond: false, isBusy: false)
                == .select([pinned])
        )
    }

    @Test func aSecondCardReceivesTheFirst() throws {
        let rules = TapRules(table: try reference("drawn"))
        #expect(
            rules.tap(
                .card(.hand(player: 0, index: 4)),
                selection: [.held],
                isSecond: false,
                isBusy: false
            ) == .play(.swap(index: 4))
        )
    }

    @Test func eitherCardMayComeFirst() throws {
        let rules = TapRules(table: try reference("choose"))
        let card4 = TableSpot.card(.hand(player: 0, index: 4))
        #expect(
            rules.tap(card4, selection: [.card(.discard)], isSecond: false, isBusy: false)
                == .play(.swap(index: 4))
        )
        #expect(
            rules.tap(.card(.discard), selection: [card4], isSecond: false, isBusy: false)
                == .play(.swap(index: 4))
        )
    }

    @Test func tappingAgainPutsItBack() throws {
        let rules = TapRules(table: try reference("choose"))
        let card4 = TableSpot.card(.hand(player: 0, index: 4))
        #expect(
            rules.tap(card4, selection: [card4], isSecond: false, isBusy: false)
                == .select([])
        )
    }

    @Test func whileAMoveIsOnItsWayATapOnlySelects() throws {
        let rules = TapRules(table: try reference("drawn"))
        let card4 = TableSpot.card(.hand(player: 0, index: 4))
        #expect(
            rules.tap(card4, selection: [.held], isSecond: false, isBusy: true)
                == .select([card4])
        )
    }

    @Test func nothingHappensWithoutAGame() throws {
        let noGame: TableSnapshot = try reference("choose") { $0["game"] = NSNull() }
        let voided: TableSnapshot = try reference("choose") {
            $0["void_offer"] = ["by": 1, "expires_at": 1.0]
        }
        let roundOver: TableSnapshot = try reference("choose") { $0["status"] = "round_over" }

        for table in [noGame, voided, roundOver] {
            let rules = TapRules(table: table)
            #expect(
                rules.tap(.card(.draw), selection: [], isSecond: false, isBusy: false)
                    == .nothing
            )
        }
    }

    @Test func tapMemoryRecognizesDoubleTapWithin400Ms() {
        var memory = TapMemory()
        let spot = TableSpot.card(.hand(player: 0, index: 1))
        let first = memory.isSecond(spot, at: .milliseconds(1000))
        let second = memory.isSecond(spot, at: .milliseconds(1400))
        let third = memory.isSecond(spot, at: .milliseconds(1500))
        let slow = memory.isSecond(spot, at: .milliseconds(1901))
        memory.forget()
        let afterForget = memory.isSecond(spot, at: .milliseconds(2000))
        #expect(!first)
        #expect(second)
        #expect(!third)
        #expect(!slow)
        #expect(!afterForget)
    }
}
