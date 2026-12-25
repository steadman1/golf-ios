/// A server value from a list the server may add to (DESIGN §6.1). A name this
/// build does not know decodes to `unknown`, so a newer server never makes a
/// whole table unreadable.
///
/// Not `RawRepresentable`: that brings an `==` which compares raw values, and finding
/// the name of a case is itself a comparison.
public protocol WireEnum: Codable, Hashable, Sendable {
    /// Every known case by its name on the wire.
    static var byName: [String: Self] { get }
    static func unknown(_ name: String) -> Self
    /// The wire name when this is an `unknown` case.
    var unknownName: String? { get }
}

extension WireEnum {
    public init(wireName: String) {
        self = Self.byName[wireName] ?? .unknown(wireName)
    }

    public var wireName: String {
        unknownName ?? Self.byName.first { $0.value == self }?.key ?? ""
    }

    public init(from decoder: any Decoder) throws {
        self.init(wireName: try decoder.singleValueContainer().decode(String.self))
    }

    public func encode(to encoder: any Encoder) throws {
        var value = encoder.singleValueContainer()
        try value.encode(wireName)
    }
}

/// Where a game stands (A §5.5).
public enum Phase: WireEnum {
    case setup, choose, revealed, drawn, drawnRevealed
    case bonus, guess, guessTrade, arrange
    case socialism, peek, lock, burn
    case over
    case unknown(String)

    public static let byName: [String: Phase] = [
        "setup": .setup, "choose": .choose, "revealed": .revealed, "drawn": .drawn,
        "drawn_revealed": .drawnRevealed, "bonus": .bonus, "guess": .guess,
        "guess_trade": .guessTrade, "arrange": .arrange, "socialism": .socialism,
        "peek": .peek, "lock": .lock, "burn": .burn, "over": .over,
    ]
    public var unknownName: String? { if case .unknown(let name) = self { name } else { nil } }
}

/// Where a table stands (A §5.1).
public enum TableStatus: WireEnum {
    case waiting, playing, roundOver, finished, closed
    case unknown(String)

    public static let byName: [String: TableStatus] = [
        "waiting": .waiting, "playing": .playing, "round_over": .roundOver,
        "finished": .finished, "closed": .closed,
    ]
    public var unknownName: String? { if case .unknown(let name) = self { name } else { nil } }
}

public enum GameType: WireEnum {
    case oneOnOne, many
    case unknown(String)

    public static let byName: [String: GameType] = ["1v1": .oneOnOne, "many": .many]
    public var unknownName: String? { if case .unknown(let name) = self { name } else { nil } }
}

public enum SeriesMode: WireEnum {
    case wins, points
    case unknown(String)

    public static let byName: [String: SeriesMode] = ["wins": .wins, "points": .points]
    public var unknownName: String? { if case .unknown(let name) = self { name } else { nil } }
}

/// Who has the first turn of each game (A §5.2).
public enum StartPolicy: WireEnum {
    case host, guest, alternate, random, winner, loser
    case unknown(String)

    public static let byName: [String: StartPolicy] = [
        "host": .host, "guest": .guest, "alternate": .alternate,
        "random": .random, "winner": .winner, "loser": .loser,
    ]
    public var unknownName: String? { if case .unknown(let name) = self { name } else { nil } }
}

/// The limited-time modes queued for as Quick Play is (`limited_modes.py`).
/// Rule Draft is not one of these: it has a flag of its own, `rule_draft`.
public enum LimitedMode: WireEnum {
    case ruleBonanza, fogOfWar
    case unknown(String)

    public static let byName: [String: LimitedMode] = ["bonanza": .ruleBonanza, "fog": .fogOfWar]
    public var unknownName: String? { if case .unknown(let name) = self { name } else { nil } }
}

public enum Suit: WireEnum {
    case spades, hearts, diamonds, clubs
    case unknown(String)

    public static let byName: [String: Suit] = [
        "S": .spades, "H": .hearts, "D": .diamonds, "C": .clubs,
    ]
    public var unknownName: String? { if case .unknown(let name) = self { name } else { nil } }

    public var isRed: Bool { self == .hearts || self == .diamonds }
}
