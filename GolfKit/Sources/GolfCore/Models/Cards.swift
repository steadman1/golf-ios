/// A card's face (A §4.4). Two decks can hold the same card, and nothing in the
/// JSON tells the two apart.
public struct Card: Codable, Hashable, Sendable {
    /// 1 (ace) to 13 (king).
    public let rank: Int
    /// The rank as printed: `A`, `2`…`10`, `J`, `Q`, `K`.
    public let label: String
    public let suit: Suit
    /// The card's own points, before any rule: an ace 1, a two −2, a king 0.
    public let points: Int

    public init(rank: Int, label: String, suit: Suit, points: Int) {
        self.rank = rank
        self.label = label
        self.suit = suit
        self.points = points
    }
}

/// One of the six places in a hand.
///
/// A place's face is never guessed at: what the server does not send is `nil`.
public struct Slot: Decodable, Equatable, Sendable {
    public let visible: Bool
    /// The card, when it is face up.
    public let card: Card?
    /// The empty place a burned card left. There is no card back to draw.
    public let burned: Bool
    /// Locked in place by Interlocking 10s: it cannot be moved again this game.
    public let locked: Bool
    /// The face of a face-down card this viewer has peeked at.
    public let peeked: Card?
    /// Fog of War: another player's place, which says nothing about itself, not
    /// even whether its card is face up, locked or burned.
    public let fog: Bool

    enum CodingKeys: String, CodingKey {
        case visible, card, burned, locked, peeked, fog
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        visible = try values.decode(Bool.self, forKey: .visible)
        card = try values.decodeIfPresent(Card.self, forKey: .card)
        burned = try values.decode(.burned, or: false)
        locked = try values.decode(.locked, or: false)
        peeked = try values.decodeIfPresent(Card.self, forKey: .peeked)
        fog = try values.decode(.fog, or: false)
    }
}

/// A card's place on the table, as moves and highlights name it. On the wire it
/// is a pair: `[seat, index]`, `["draw", null]` or `["discard", null]`.
public enum CardRef: Hashable, Sendable, Codable {
    case hand(player: Int, index: Int)
    case draw
    case discard

    public init(from decoder: any Decoder) throws {
        var pair = try decoder.unkeyedContainer()
        if let player = try? pair.decode(Int.self) {
            self = .hand(player: player, index: try pair.decode(Int.self))
            return
        }
        switch try pair.decode(String.self) {
        case "draw": self = .draw
        case "discard": self = .discard
        case let pile:
            throw DecodingError.dataCorruptedError(
                in: pair, debugDescription: "No such pile: \(pile)")
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var pair = encoder.unkeyedContainer()
        switch self {
        case .hand(let player, let index):
            try pair.encode(player)
            try pair.encode(index)
        case .draw:
            try pair.encode("draw")
            try pair.encodeNil()
        case .discard:
            try pair.encode("discard")
            try pair.encodeNil()
        }
    }
}

extension KeyedDecodingContainer {
    /// The value, or `fallback` when the server left the key out or sent null.
    /// A value of the wrong type still throws.
    func decode<T: Decodable>(_ key: Key, or fallback: T) throws -> T {
        try decodeIfPresent(T.self, forKey: key) ?? fallback
    }

    /// The elements this build can read. A newer kind of one is left out, and does not
    /// take the rest of the answer with it (DESIGN §6.1).
    func decodeReadable<T: Decodable>(_ key: Key) throws -> [T] {
        try decodeIfPresent([Readable<T>].self, forKey: key)?.compactMap(\.value) ?? []
    }
}

private struct Readable<Value: Decodable>: Decodable {
    let value: Value?
    init(from decoder: any Decoder) throws { value = try? Value(from: decoder) }
}
