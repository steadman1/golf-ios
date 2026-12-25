/// Who this device is to the server (`GET /api/session`, A §10.1). Accounts, saved
/// preferences and the rest of it come with the milestones that show them.
public struct Session: Decodable, Equatable, Sendable {
    public let username: String
    public let avatar: String
    /// The table to go back to.
    public let roomID: String?
    public let account: JSONValue?
    public let patch: String?
    /// When each limited-time mode is out, by its key. Never judged by a date in the app.
    public let limitedModes: [String: ModeWindow]

    enum CodingKeys: String, CodingKey {
        case username, avatar, account, patch
        case roomID = "room_id"
        case limitedModes = "ltm_windows"
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        username = try values.decode(String.self, forKey: .username)
        avatar = try values.decode(String.self, forKey: .avatar)
        roomID = try values.decodeIfPresent(String.self, forKey: .roomID)
        account = try values.decodeIfPresent(JSONValue.self, forKey: .account)
        patch = try values.decodeIfPresent(String.self, forKey: .patch)
        limitedModes = try values.decode(.limitedModes, or: [:])
    }
}

/// When a limited-time mode can be played.
public struct ModeWindow: Decodable, Equatable, Sendable {
    public let open: Bool
    /// Seconds from when this was sent.
    public let opensIn: Double
    public let closesIn: Double
    public let days: Int
    /// `false` for a mode that has not been announced: the app shows no sign of it.
    public let released: Bool

    enum CodingKeys: String, CodingKey {
        case open, days, released
        case opensIn = "opens_in"
        case closesIn = "closes_in"
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        open = try values.decode(Bool.self, forKey: .open)
        opensIn = try values.decode(.opensIn, or: 0)
        closesIn = try values.decode(.closesIn, or: 0)
        days = try values.decode(.days, or: 0)
        released = try values.decode(.released, or: true)
    }
}
