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

        func seatName(_ seat: Int) -> String {
            if table.info.names.indices.contains(seat), !table.info.names[seat].isEmpty {
                return table.info.names[seat]
            }
            return "Player \(seat + 1)"
        }

        if table.spectator {
            if game.phase == .setup {
                self.text = "Opening flips…"
                self.side = .theirs
                return
            }
            let player = game.decisionPlayer
            self.text = "\(finalPrefix)\(seatName(player))'s turn"
            self.side = player == table.viewer ? .mine : .theirs
            return
        }

        if game.phase == .setup {
            if !game.legal.flip.isEmpty {
                let visibleCount =
                    game.players.indices.contains(table.viewer)
                    ? game.players[table.viewer].filter(\.visible).count
                    : 0
                let remaining = max(0, 2 - visibleCount)
                let cardsWord = remaining == 1 ? "one more card" : "two cards"
                self.text = "Double-tap \(cardsWord) to flip"
                self.side = .mine
            } else {
                self.text = "Waiting for opening flips…"
                self.side = .theirs
            }
            return
        }

        if game.decisionPlayer != table.viewer {
            let actor = seatName(game.decisionPlayer)
            switch game.phase {
            case .guess:
                let whose =
                    game.current == table.viewer ? "your" : "\(seatName(game.current))'s"
                self.text = "\(finalPrefix)\(actor) is guessing \(whose) card…"
                self.side = game.current == table.viewer ? .mine : .theirs
                return
            case .guessTrade:
                self.text = "\(finalPrefix)\(actor) guessed right! Trading cards…"
                self.side = game.current == table.viewer ? .mine : .theirs
                return
            default:
                break
            }

            if let ability = game.ability {
                switch ability.kind {
                case .socialism:
                    self.text = "\(finalPrefix)\(actor) is swapping a card (Socialism)…"
                    self.side = .theirs
                    return
                case .peek:
                    self.text = "\(finalPrefix)\(actor) is peeking at a card…"
                    self.side = .theirs
                    return
                case .lock:
                    self.text = "\(finalPrefix)\(actor) is locking a card…"
                    self.side = .theirs
                    return
                case .burn:
                    self.text = "\(finalPrefix)\(actor) is burning a card…"
                    self.side = .theirs
                    return
                default:
                    break
                }
            }

            self.text = "\(finalPrefix)\(actor)'s turn"
            self.side = .theirs
            return
        }

        self.side = .mine
        switch game.phase {
        case .choose:
            self.text = "\(finalPrefix)Your turn"
        case .revealed:
            self.text = "\(finalPrefix)Swap it, draw, or end turn"
        case .drawn:
            self.text = "\(finalPrefix)Place your card or discard it"
        case .drawnRevealed:
            self.text = "\(finalPrefix)Swap with the flipped card or discard"
        case .bonus:
            self.text = "\(finalPrefix)Bonus swap! Drag any two cards together"
        case .guess:
            self.text = "\(finalPrefix)Guess the hidden card"
        case .guessTrade:
            self.text = "\(finalPrefix)Correct! Trade the highlighted cards"
        case .arrange:
            self.text = "\(finalPrefix)Arrange your four of a kind"
        case .socialism:
            self.text = "\(finalPrefix)Socialism! Swap a card with theirs"
        case .peek:
            let left = game.ability?.left ?? 1
            let suffix = left > 1 ? " (\(left) left)" : ""
            self.text = "\(finalPrefix)Tap a face-down card to peek\(suffix)"
        case .lock:
            self.text = "\(finalPrefix)Tap any card to lock it in place"
        case .burn:
            self.text = "\(finalPrefix)Tap any card in a hand to burn it"
        default:
            self.text = "\(finalPrefix)Your turn"
        }
    }
}
