import Foundation
import GolfCore
import Observation

/// What this device remembers between launches, by the web's own keys (E §1.1).
@MainActor public protocol DeviceStorage {
    func string(forKey key: String) -> String?
    func set(_ value: String, forKey key: String)
}

/// Who the player is, and the table they have a seat at.
@MainActor @Observable public final class SessionStore {
    /// `nil` until the server has answered once.
    public private(set) var session: Session?
    /// The name and avatar the player goes by.
    public private(set) var player = Identity(username: "Player", avatar: "club")
    public private(set) var avatars: [Avatar] = []
    /// The table the player has a seat at, whether or not it is on screen.
    public private(set) var tableID: String?
    /// The table last opened in this run of the app, and the one last left. The server may
    /// name either as a new match for a while (see `PresenceStore`).
    private(set) var openedTableID: String?
    private(set) var leftTableID: String?

    private let client: any APIClient
    private let storage: any DeviceStorage
    /// Counts the times the player sat down or stood up. An answer asked for before the
    /// last of them does not know of it.
    private var seatChanges = 0

    public init(client: any APIClient, storage: any DeviceStorage) {
        self.client = client
        self.storage = storage
    }

    /// Starts the session, or brings it up to date when the app comes back. When it fails,
    /// everything stays as it was.
    public func open() async throws {
        let asked = seatChanges
        async let session = client.send(.session)
        async let catalog = client.send(.avatars)
        let (fresh, avatars) = try await (session, catalog.avatars)
        self.avatars = avatars
        self.session = fresh
        if asked == seatChanges { tableID = fresh.tableID }
        if let name = fresh.account?.displayName { storage.set(name, forKey: Key.name) }
        let worn = storage.string(forKey: Key.avatar)
        player = Identity(
            username: storage.string(forKey: Key.name) ?? fresh.username,
            avatar: avatars.first { $0.id == worn && $0.isSelectable }?.id ?? fresh.avatar)
    }

    /// Changes the player's name: an account's on the server, a guest's on this device, from
    /// where the next presence update takes it. An empty name is not saved. web:
    /// `saveProfile`, app.js:5490
    public func rename(_ name: String) async throws {
        var name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        if session?.account != nil {
            let asked = Identity(username: name, avatar: player.avatar)
            name = try await client.send(.rename(to: asked)).username
        }
        take(name: name)
    }

    /// The name this player goes by now, whoever changed it.
    func take(name: String) {
        storage.set(name, forKey: Key.name)
        player = Identity(username: name, avatar: player.avatar)
    }

    public func chooseAvatar(_ id: String) {
        storage.set(id, forKey: Key.avatar)
        player = Identity(username: player.username, avatar: id)
    }

    public func sit(at tableID: String) {
        seatChanges += 1
        self.tableID = tableID
        openedTableID = tableID
    }

    /// The player has no seat at this table any more. They may have one at another by now.
    public func stand(from tableID: String) {
        leftTableID = tableID
        guard self.tableID == tableID else { return }
        seatChanges += 1
        self.tableID = nil
    }

    private enum Key {
        static let name = "golf-name"
        static let avatar = "golf-avatar"
    }
}
