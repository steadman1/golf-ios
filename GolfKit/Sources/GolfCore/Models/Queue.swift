/// The queues a player can wait in, one at a time (A §7.3).
public enum QueueMode: WireEnum {
    case ranked, quickPlay, ruleDraft, ruleBonanza, fogOfWar
    case unknown(String)

    public static let byName: [String: QueueMode] = [
        "ranked": .ranked, "quick": .quickPlay, "draft": .ruleDraft,
        "bonanza": .ruleBonanza, "fog": .fogOfWar,
    ]
    public var unknownName: String? { if case .unknown(let name) = self { name } else { nil } }
}

/// Where the player stands in the queues (A §7.4).
public enum QueueStatus: Decodable, Equatable, Sendable {
    /// `notice` says, once, why they are no longer waiting.
    case off(notice: String?)
    case waiting(QueueMode, notice: String?)
    case offer(QueueOffer)
    case matched(tableID: String)

    enum CodingKeys: String, CodingKey {
        case status, notice, mode
        case tableID = "room_id"
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let notice = try values.decodeIfPresent(String.self, forKey: .notice)
        switch try values.decode(String.self, forKey: .status) {
        case "off": self = .off(notice: notice)
        case "waiting":
            self = .waiting(try values.decode(QueueMode.self, forKey: .mode), notice: notice)
        case "offer": self = .offer(try QueueOffer(from: decoder))
        case "matched": self = .matched(tableID: try values.decode(String.self, forKey: .tableID))
        case let status:
            throw DecodingError.dataCorruptedError(
                forKey: .status, in: values, debugDescription: "No such queue status: \(status)")
        }
    }
}

/// An opponent found. Both players have a minute to accept.
public struct QueueOffer: Decodable, Equatable, Sendable, Identifiable {
    public let id: String
    public let opponent: String
    public let mode: QueueMode
    /// Whether this player has accepted.
    public let accepted: Bool
    /// By the server's clock, in seconds since 1970.
    public let expiresAt: Double

    enum CodingKeys: String, CodingKey {
        case id, opponent, mode, accepted
        case expiresAt = "expires_at"
    }
}
