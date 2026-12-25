/// Accessibility names for cards and spots on the table (C1 §2.8).
public enum CardNames {
    public static func name(of card: Card) -> String {
        let rankWord =
            switch card.label {
            case "A": "Ace"
            case "J": "Jack"
            case "Q": "Queen"
            case "K": "King"
            default: card.label
            }
        let suitWord =
            switch card.suit {
            case .spades: "spades"
            case .hearts: "hearts"
            case .diamonds: "diamonds"
            case .clubs: "clubs"
            case .unknown(let raw): raw
            }
        return "\(rankWord) of \(suitWord)"
    }

    public static func label(for spot: TableSpot, in table: TableSnapshot) -> String {
        switch spot {
        case .card(.draw):
            return "Go-fish pile"
        case .card(.discard):
            if let discard = table.game?.discard {
                return "Discard pile, \(name(of: discard))"
            }
            return "Discard pile, empty"
        case .held:
            if let held = table.game?.held {
                return "Drawn card, \(name(of: held))"
            }
            return "Drawn card, none"
        case .card(.hand(let seat, let index)):
            let owner: String
            if seat == table.viewer {
                owner = "Your"
            } else if table.info.names.indices.contains(seat), !table.info.names[seat].isEmpty {
                owner = "\(table.info.names[seat])'s"
            } else {
                owner = "Player \(seat + 1)'s"
            }
            let slot = table.game?.slot(at: .hand(player: seat, index: index))
            let what: String
            if slot?.burned == true {
                what = "empty place (a card was burned)"
            } else if let peeked = slot?.peeked {
                what = "face-down card you peeked at, \(name(of: peeked))"
            } else if slot?.visible == true, let card = slot?.card {
                what = name(of: card)
            } else {
                what = "face-down card"
            }
            let row = index / 3 + 1
            let column = index % 3 + 1
            let locked = slot?.locked == true ? ", locked" : ""
            return "\(owner) \(what), row \(row), column \(column)\(locked)"
        }
    }
}
