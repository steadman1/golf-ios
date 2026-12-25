/// Keeps the newest snapshot of one table for one viewer, whatever order they come in.
public struct RoomStore: Sendable {
    public private(set) var current: TableSnapshot

    public init(initial: TableSnapshot) {
        current = initial
    }

    /// Takes a snapshot unless it is older than the one held. Returns whether it was taken.
    ///
    /// One of the same version is taken: an emote, a watcher or a player's connection
    /// changes without a new version (A §3.3). web: `accept`, app.js:3578
    @discardableResult
    public mutating func accept(_ snapshot: TableSnapshot) -> Bool {
        guard snapshot.id == current.id, snapshot.spectator == current.spectator,
            snapshot.version >= current.version
        else { return false }
        // On a passed-round device the viewer follows the turn. Anywhere else a
        // different seat means this is somebody else's view.
        guard snapshot.viewer == current.viewer || snapshot.local else { return false }
        current = snapshot
        return true
    }
}
