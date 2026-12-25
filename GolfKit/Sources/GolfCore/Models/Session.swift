/// Who this device is to the server (`GET /api/session`, A §10.1). Saved preferences and
/// what sign-in needs come with the milestones that use them.
public struct Session: Decodable, Equatable, Sendable {
    public let username: String
    public let avatar: String
    /// The table to go back to.
    public let tableID: String?
    /// `nil` for a guest.
    public let account: Account?
    public let patch: String?
    /// When Puzzle Rush, Rule Draft and each limited-time mode (by its key) are out. Never
    /// judged by a date in the app.
    public let raceWindow: ModeWindow?
    public let draftWindow: ModeWindow?
    public let limitedModes: [String: ModeWindow]

    enum CodingKeys: String, CodingKey {
        case username, avatar, account, patch
        case tableID = "room_id"
        case raceWindow = "race_window"
        case draftWindow = "draft_window"
        case limitedModes = "ltm_windows"
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        username = try values.decode(String.self, forKey: .username)
        avatar = try values.decode(String.self, forKey: .avatar)
        tableID = try values.decodeIfPresent(String.self, forKey: .tableID)
        account = try values.decodeIfPresent(Account.self, forKey: .account)
        patch = try values.decodeIfPresent(String.self, forKey: .patch)
        raceWindow = try values.decodeIfPresent(ModeWindow.self, forKey: .raceWindow)
        draftWindow = try values.decodeIfPresent(ModeWindow.self, forKey: .draftWindow)
        limitedModes = try values.decode(.limitedModes, or: [:])
    }
}

/// A signed-in player's names. Neither is there until they have chosen it.
public struct Account: Decodable, Equatable, Sendable {
    public let displayName: String?
    /// The name friends find them by.
    public let uniqueName: String?

    enum CodingKeys: String, CodingKey {
        case displayName = "display_name"
        case uniqueName = "unique_name"
    }

    public init(displayName: String?, uniqueName: String?) {
        self.displayName = displayName
        self.uniqueName = uniqueName
    }
}

/// The avatars there are, and the one everybody starts with (`GET /api/avatars`).
public struct AvatarCatalog: Decodable, Equatable, Sendable {
    public let initial: String
    public let avatars: [Avatar]

    enum CodingKeys: String, CodingKey {
        case avatars
        case initial = "default"
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        initial = try values.decode(String.self, forKey: .initial)
        avatars = try values.decodeReadable(.avatars)
    }
}

public struct Avatar: Decodable, Equatable, Sendable, Identifiable {
    public let id: String
    public let name: String
    /// An SF Symbol's name.
    public let icon: String
    /// `false` for the bots' own.
    public let isSelectable: Bool

    enum CodingKeys: String, CodingKey {
        case id, name, icon
        case isSelectable = "selectable"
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
