import Foundation

/// Where a room snapshot came from. Live (socket) frames carry the freshest
/// presence; HTTP responses are authoritative for gameplay versions but may lag
/// behind live frames.
public enum SnapshotSource: Sendable {
    case socket
    case http
}

/// Reconciles the HTTP and live views of one room for one viewer.
///
/// The store accepts a snapshot only when it is a newer gameplay version in the
/// active room and connection generation. At an equal version a live frame merges
/// presence without emitting another gameplay transition, while a late HTTP
/// payload is discarded so live metadata wins. Pending request identity (a UUID)
/// is kept separate from the gameplay version: reconciliation replaces a pending
/// request, and a late completion never clears a newer one.
public struct RoomStore {
    /// The currently accepted snapshot.
    public private(set) var current: RoomSnapshot
    /// The connection generation this store belongs to. Snapshots carrying any
    /// other generation are stale and ignored.
    public private(set) var generation: Int
    /// The room this store tracks. A different room requires a brand-new store.
    public private(set) var roomID: String
    /// The viewer seat this store tracks. Another viewer cannot update it.
    public private(set) var viewer: Int?
    /// The in-flight move submission, if any. Only one at a time. Cleared by a
    /// matching completion or by reconciliation replacing it.
    public private(set) var pendingRequest: UUID?

    public init(initial: RoomSnapshot, generation: Int) {
        self.current = initial
        self.generation = generation
        self.roomID = initial.id
        self.viewer = initial.viewer
        self.pendingRequest = nil
    }

    /// Accepts a snapshot when it is a newer gameplay version in the active room
    /// and generation.
    ///
    /// Returns `true` only for a newer gameplay version. At an equal version a
    /// live (`.socket`) frame merges presence and still returns `false` (no
    /// gameplay transition), while a late (`.http`) payload is refused. Older
    /// versions, stale generations, other rooms and other viewers are refused.
    @discardableResult
    public mutating func accept(_ snapshot: RoomSnapshot, from source: SnapshotSource, generation: Int) -> Bool {
        // An old connection generation can never advance this store.
        guard generation == self.generation else { return false }
        // A new room gets a new store; this one refuses a different room.
        guard snapshot.id == self.roomID else { return false }
        // Another viewer cannot update this store.
        guard snapshot.viewer == self.viewer else { return false }

        if snapshot.version > self.current.version {
            self.current = snapshot
            // Reconciliation replaces any pending request and clears the stale
            // selection made against the previous version.
            self.pendingRequest = nil
            return true
        }

        if snapshot.version == self.current.version {
            if source == .socket {
                // Merge live presence at equal versions without emitting another
                // gameplay transition. The pending request is left untouched: the
                // gameplay version has not moved.
                self.current = snapshot
            }
            // Equal versions never report a gameplay transition, and a late HTTP
            // payload never overwrites live metadata.
            return false
        }

        // An older version is stale; the store never goes backwards.
        return false
    }

    /// Begins a move submission and returns its identity, or `nil` when a request
    /// is already pending (one submission at a time) or the move was observed at
    /// a stale version.
    public mutating func begin(_ move: Move) -> UUID? {
        guard pendingRequest == nil else { return nil }
        // A move prepared against an older version must be re-observed, never
        // replayed against the current board.
        guard move.version == current.version else { return nil }
        let id = UUID()
        pendingRequest = id
        return id
    }

    /// Completes a request. A late completion whose identity does not match the
    /// current pending request never clears a newer pending request.
    public mutating func finish(_ request: UUID) {
        guard pendingRequest == request else { return }
        pendingRequest = nil
    }
}