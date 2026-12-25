/// The five action buttons at the table (C1 §8.3, C2 §1.6).
public enum TableAction: String, CaseIterable, Sendable {
    case flip
    case swap
    case draw
    case discard
    case endTurn

    public var label: String {
        switch self {
        case .flip: "Flip"
        case .swap: "Swap"
        case .draw: "Draw"
        case .discard: "Discard"
        case .endTurn: "End Turn"
        }
    }

    public var symbol: String {
        switch self {
        case .flip: "rectangle.portrait.rotate"
        case .swap: "rectangle.2.swap"
        case .draw: "figure.fishing"
        case .discard: "trash.fill"
        case .endTurn: "flag.pattern.checkered"
        }
    }
}
