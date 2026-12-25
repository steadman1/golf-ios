import Foundation

/// Where a snapshot came from.
public enum SnapshotSource: Sendable {
    case socket
    case http
}

/// Keeps the newest snapshot of one table for one viewer, whatever order they come
/// in, and the one move that may be on its way.
public struct RoomStore: Sendable {
    public private(set) var current: TableSnapshot
    /// The move being sent, if any.
    public private(set) var pendingRequest: UUID?

    public init(initial: TableSnapshot) {
        current = initial
    }

    /// Takes a snapshot unless it is out of date. Returns whether it was taken.
    ///
    /// A socket frame of the same version is news: an emote, a watcher or a player's
    /// connection changed (A §3.3). An HTTP answer of the same version is not, since a
    /// frame sent after it may already be here.
    @discardableResult
    public mutating func accept(_ snapshot: TableSnapshot, from source: SnapshotSource) -> Bool {
        guard snapshot.id == current.id, snapshot.spectator == current.spectator else {
            return false
        }
        // On a passed-round device the viewer follows the turn. Anywhere else a
        // different seat means this is somebody else's view.
        guard snapshot.viewer == current.viewer || snapshot.local else { return false }
        if snapshot.version > current.version {
            pendingRequest = nil
        } else if snapshot.version < current.version || source == .http {
            return false
        }
        current = snapshot
        return true
    }

    /// Starts sending a move, or returns `nil` when one is on its way already or the
    /// move was decided on an older version.
    public mutating func begin(_ move: VersionedMove) -> UUID? {
        guard pendingRequest == nil, move.version == current.version else { return nil }
        let id = UUID()
        pendingRequest = id
        return id
    }

    /// Ends a request. One that finishes late never clears the request after it.
    public mutating func finish(_ request: UUID) {
        guard pendingRequest == request else { return }
        pendingRequest = nil
    }
}
