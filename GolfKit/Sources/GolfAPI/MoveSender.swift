import GolfCore

/// Sends one move, and follows the web's rule for a table that moved on first.
public struct MoveSender: Sendable {
    /// web: `attempt < 2`, app.js:3889
    static let attempts = 3

    private let client: any APIClient

    public init(client: any APIClient) {
        self.client = client
    }

    /// Plays `move` at `table`.
    ///
    /// On a 409 nothing was played, so the table is read again and given to `refreshed`,
    /// to be shown. A flip or a draw that is still legal there is then sent again, up to
    /// three times in all. Any other move, and any other failure, goes back to the caller.
    ///
    /// - Returns: the table after the move.
    /// - Throws: the server's refusal, with the words to show the player.
    public func send(
        _ move: VersionedMove, at table: TableSnapshot,
        refreshed: @Sendable (TableSnapshot) async -> Void
    ) async throws -> TableSnapshot {
        var next = move
        var attempt = 1
        while true {
            do {
                return try await client.send(.action(next, at: table.id))
            } catch let refusal as APIError where refusal.isConflict {
                // The refusal is what the player hears about, not a failure to look again.
                guard let latest = try? await client.send(.state(table.id)) else { throw refusal }
                await refreshed(latest)
                guard attempt < Self.attempts, move.move.survivesTableChange,
                    let again = MoveDeriver(table: latest).versioned(move.move)
                else { throw refusal }
                next = again
                attempt += 1
            }
        }
    }
}
