/// The one-line prompt shown at the table (C1 §8.1).
public struct TablePrompt: Equatable, Sendable {
    public let text: String
    public let side: TableSide

    public init(text: String, side: TableSide) {
        self.text = text
        self.side = side
    }

    public init?(table: TableSnapshot) {
        if table.status == .closed {
            self.text =
                table.spectator
                ? "Table closed · waiting for their next game…"
                : "Table closed"
            self.side = .mine
            return
        }
        guard table.status == .playing, let game = table.game else {
            return nil
        }

        let finalPrefix = game.finalTurn ? "Final turn · " : ""

        if table.spectator {
            self = Self.spectatorPrompt(table: table, game: game, finalPrefix: finalPrefix)
            return
        }
        if game.phase == .setup {
            self = Self.setupPrompt(table: table, game: game)
            return
        }
        if game.decisionPlayer != table.viewer {
            self = Self.otherPlayerPrompt(table: table, game: game, finalPrefix: finalPrefix)
            return
        }
        self = Self.myTurnPrompt(game: game, finalPrefix: finalPrefix)
    }

    private static func seatName(_ seat: Int, in table: TableSnapshot) -> String {
        if table.info.names.indices.contains(seat), !table.info.names[seat].isEmpty {
            return table.info.names[seat]
        }
        return "Player \(seat + 1)"
    }

    private static func spectatorPrompt(
        table: TableSnapshot,
        game: GameState,
        finalPrefix: String
    ) -> TablePrompt {
        if game.phase == .setup {
            return TablePrompt(text: "Opening flips…", side: .theirs)
        }
        let player = game.decisionPlayer
        let side: TableSide = player == table.viewer ? .mine : .theirs
        return TablePrompt(
            text: "\(finalPrefix)\(seatName(player, in: table))'s turn",
            side: side
        )
    }

    private static func setupPrompt(table: TableSnapshot, game: GameState) -> TablePrompt {
        guard !game.legal.flip.isEmpty else {
            return TablePrompt(text: "Waiting for opening flips…", side: .theirs)
        }
        let visibleCount =
            game.players.indices.contains(table.viewer)
            ? game.players[table.viewer].filter(\.visible).count
            : 0
        let remaining = max(0, 2 - visibleCount)
        let cardsWord = remaining == 1 ? "one more card" : "two cards"
        return TablePrompt(text: "Double-tap \(cardsWord) to flip", side: .mine)
    }

    private static func otherPlayerPrompt(
        table: TableSnapshot,
        game: GameState,
        finalPrefix: String
    ) -> TablePrompt {
        let actor = seatName(game.decisionPlayer, in: table)
        let guessSide: TableSide = game.current == table.viewer ? .mine : .theirs
        if game.phase == .guess {
            let whose =
                game.current == table.viewer
                ? "your"
                : "\(seatName(game.current, in: table))'s"
            return TablePrompt(
                text: "\(finalPrefix)\(actor) is guessing \(whose) card…",
                side: guessSide
            )
        }
        if game.phase == .guessTrade {
            return TablePrompt(
                text: "\(finalPrefix)\(actor) guessed right! Trading cards…",
                side: guessSide
            )
        }
        if let abilityText = otherAbilityText(game: game, actor: actor, finalPrefix: finalPrefix) {
            return TablePrompt(text: abilityText, side: .theirs)
        }
        return TablePrompt(text: "\(finalPrefix)\(actor)'s turn", side: .theirs)
    }

    private static func otherAbilityText(
        game: GameState,
        actor: String,
        finalPrefix: String
    ) -> String? {
        guard let ability = game.ability else { return nil }
        switch ability.kind {
        case .socialism:
            return "\(finalPrefix)\(actor) is swapping a card (Socialism)…"
        case .peek:
            return "\(finalPrefix)\(actor) is peeking at a card…"
        case .lock:
            return "\(finalPrefix)\(actor) is locking a card…"
        case .burn:
            return "\(finalPrefix)\(actor) is burning a card…"
        default:
            return nil
        }
    }

    private static func myTurnPrompt(game: GameState, finalPrefix: String) -> TablePrompt {
        let text: String
        switch game.phase {
        case .revealed:
            text = "\(finalPrefix)Swap it, draw, or end turn"
        case .drawn:
            text = "\(finalPrefix)Place your card or discard it"
        case .drawnRevealed:
            text = "\(finalPrefix)Swap with the flipped card or discard"
        case .bonus:
            text = "\(finalPrefix)Bonus swap! Drag any two cards together"
        case .guess:
            text = "\(finalPrefix)Guess the hidden card"
        case .guessTrade:
            text = "\(finalPrefix)Correct! Trade the highlighted cards"
        case .arrange:
            text = "\(finalPrefix)Arrange your four of a kind"
        case .socialism:
            text = "\(finalPrefix)Socialism! Swap a card with theirs"
        case .peek:
            let left = game.ability?.left ?? 1
            let suffix = left > 1 ? " (\(left) left)" : ""
            text = "\(finalPrefix)Tap a face-down card to peek\(suffix)"
        case .lock:
            text = "\(finalPrefix)Tap any card to lock it in place"
        case .burn:
            text = "\(finalPrefix)Tap any card in a hand to burn it"
        default:
            text = "\(finalPrefix)Your turn"
        }
        return TablePrompt(text: text, side: .mine)
    }
}
