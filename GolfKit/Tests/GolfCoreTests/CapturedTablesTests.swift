import Foundation
import GolfTestSupport
import Testing

@testable import GolfCore

/// The models against real snapshots of every kind of table (DESIGN §15.2).
@Suite struct CapturedTablesTests {
    private func tables(_ kind: String) throws -> [TableSnapshot] {
        try CapturedTable.all(kind).map { captured in
            try JSONDecoder().decode(TableSnapshot.self, from: captured.data)
        }
    }

    @Test(arguments: CapturedTable.kinds)
    func everySnapshotDecodesAndCanBeShown(kind: String) throws {
        let tables = try tables(kind)
        #expect(!tables.isEmpty)
        for (index, table) in tables.enumerated() {
            #expect(table.isPlayable, "\(kind)[\(index)]")
            #expect(table.status.unknownName == nil, "\(kind)[\(index)]")
        }
    }

    @Test func everyPhaseWasCaptured() throws {
        let phases = try CapturedTable.kinds.flatMap { try tables($0) }.compactMap(\.game?.phase)
        #expect(Set(phases) == Set(Phase.byName.values))
    }

    /// A key the server adds shows up here the next time the snapshots are captured.
    @Test func noKeyTheServerSendsIsOverlooked() throws {
        var (table, game) = (Set<String>(), Set<String>())
        for captured in try CapturedTable.kinds.flatMap(CapturedTable.all) {
            let object = try jsonObject(captured.data)
            table.formUnion(object.keys)
            game.formUnion((object["game"] as? [String: Any] ?? [:]).keys)
        }
        let known = Set(TableInfo.CodingKeys.allCases.map(\.rawValue))
            .union(TableSnapshot.CodingKeys.allCases.map(\.rawValue))
        #expect(table.subtracting(known) == [])
        #expect(game.subtracting(GameState.CodingKeys.allCases.map(\.rawValue)) == [])
    }

    @Test func noSnapshotGivesAwayASecretOrAHiddenCard() throws {
        for captured in try CapturedTable.kinds.flatMap(CapturedTable.all) {
            let findings = SecretScanner.scan(try jsonObject(captured.data))
            #expect(findings == SecretScanner.Findings(), "\(captured)")
        }
    }

    // MARK: - The limited-time modes

    @Test func fogOfWarHidesTheOtherHandUntilTheReveal() throws {
        let tables = try tables("fog")
        let fogged = tables.filter { $0.game?.fog == true }
        #expect(!fogged.isEmpty)
        for table in fogged {
            let game = try #require(table.game)
            let other = 1 - table.viewer
            #expect(table.info.limitedMode == .fogOfWar)
            #expect(game.players[other].allSatisfy { $0.fog && !$0.visible && $0.card == nil })
            #expect(game.players[table.viewer].allSatisfy { !$0.fog })
            #expect(game.scores[other] == nil && game.scores[table.viewer] != nil)
            #expect(game.effectTotals[other] == nil && game.baseScores[other] == nil)
            if game.heldHidden { #expect(game.held == nil && game.current == other) }
        }
        #expect(fogged.contains { $0.game?.heldHidden == true })

        let revealed = tables.filter { $0.game?.phase == .over }
        #expect(!revealed.isEmpty)
        #expect(
            revealed.allSatisfy { $0.game?.fog == false && $0.game?.scores.contains(nil) == false })
    }

    @Test func ruleBonanzaPlaysEveryRule() throws {
        for table in try tables("bonanza") {
            #expect(table.info.limitedMode == .ruleBonanza)
            #expect(table.info.quick && !table.info.houseRules && !table.info.rated)
            #expect(table.info.rules.enabled.count == 22)
        }
    }

    /// Only one half of Royal pairs can be drafted, which the server says in words among
    /// the switches.
    @Test func ruleDraftNamesTheRoyalPairInPlay() throws {
        let halves = try tables("rule-draft").compactMap(\.info.rules.royalOnly)
        #expect(!halves.isEmpty)
        #expect(Set(halves).isSubset(of: ["J", "Q"]))
    }
}

/// ``MoveDeriver`` against the same snapshots: it must offer everything the server allows.
@Suite struct CapturedMovesTests {
    private func moves(in legal: LegalMoves) -> [Move] {
        var moves = legal.flip.map { Move.flip(index: $0) }
        moves += legal.swap.map { Move.swap(index: $0) }
        moves += legal.pick.map(Move.pick)
        moves += legal.arrange.map { Move.arrange(columns: $0) }
        if legal.trade.count == 2 {
            moves += legal.trade[0].flatMap { mine in
                legal.trade[1].map { Move.exchange(mine, $0) }
            }
        }
        if legal.draw { moves.append(.draw) }
        if legal.discard { moves.append(.discard) }
        if legal.endTurn { moves.append(.endTurn) }
        if legal.guess { moves.append(.guess(rank: 7, save: false)) }
        if legal.keepLayout { moves.append(.arrange(columns: nil)) }
        return moves
    }

    @Test(arguments: CapturedTable.kinds)
    func everyLegalMoveIsOffered(kind: String) throws {
        for captured in try CapturedTable.all(kind) {
            let table = try JSONDecoder().decode(TableSnapshot.self, from: captured.data)
            guard let game = table.game, table.draft?.done != false else { continue }
            let deriver = MoveDeriver(table: table)
            for move in moves(in: game.legal) {
                #expect(deriver.versioned(move)?.version == table.version, "\(captured): \(move)")
            }
            if !table.acceptsMoves {
                #expect(!deriver.allows(.draw) && !deriver.allows(.flip(index: 0)), "\(captured)")
            }
        }
    }

    @Test func aDraftComesBeforeTheCards() throws {
        let drafting = try CapturedTable.all("rule-draft")
            .map { try JSONDecoder().decode(TableSnapshot.self, from: $0.data) }
            .filter { $0.draft?.done == false }
        #expect(!drafting.isEmpty)
        for table in drafting {
            let deriver = MoveDeriver(table: table)
            #expect(!deriver.allows(.flip(index: 0)))
            #expect(!deriver.allows(.draftPick(rule: "no_such_rule")))
            for rule in table.draft?.pair ?? [] { #expect(deriver.allows(.draftPick(rule: rule))) }
        }
    }

    @Test func aBonusSwapTakesAnyTwoCardsThatCanMove() throws {
        for kind in ["house", "fog", "every-rule", "bonanza", "many", "daily-puzzle", "pass-play"] {
            for captured in try CapturedTable.all(kind) {
                let table = try JSONDecoder().decode(TableSnapshot.self, from: captured.data)
                guard let game = table.game, game.legal.bonus else { continue }
                let deriver = MoveDeriver(table: table)
                let movable = game.tableRefs.filter { ref in
                    guard let slot = game.slot(at: ref) else {
                        return ref == .draw || !game.discardLocked
                    }
                    return !slot.locked && !slot.burned
                }
                #expect(movable.count > 2)
                for ref in movable.dropFirst() {
                    #expect(deriver.allows(.exchange(movable[0], ref)), "\(captured): \(ref)")
                }
                #expect(!deriver.allows(.exchange(movable[0], movable[0])))
                #expect(!deriver.allows(.exchange(movable[0], .hand(player: 9, index: 0))))
            }
        }
    }
}
