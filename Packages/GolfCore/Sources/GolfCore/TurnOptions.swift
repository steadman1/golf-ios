import Foundation

/// A decision the viewer wants to make, expressed without any room state. The
/// UI layer — taps, drags and accessibility actions — all send the same intent;
/// ``TurnOptions`` turns it into a versioned ``Move`` only when the server has
/// marked that action legal for the viewer.
///
/// B1 is portable: this mapper is pure and server-driven. The client never
/// computes legality and never infers a result from the visible cards.
public enum TurnIntent: Equatable, Sendable {
    /// Reveal a face-down slot during the opening (setup).
    case flip(Int)
    /// Draw the top discard after the opening flip.
    case draw
    /// Swap a card into a slot. The server chooses the held card if one exists,
    /// so the intent carries only the destination index.
    case swap(Int)
    /// Discard the held card.
    case discard
    /// End the turn.
    case endTurn
}

/// Maps a viewer's ``TurnIntent`` to an exact, versioned ``Move`` using only the
/// server-provided `legal` flags and arrays for the current snapshot.
///
/// The server remains the only rules engine. `TurnOptions` never invents a
/// target: a move is produced only when the snapshot's status, house version,
/// rule flags, mandatory decisions, phase and deciding seat all agree with the
/// server's `legal` data. Anything unexpected — an unsupported rule set, a
/// different house version or an unknown mandatory decision — yields `nil` so
/// the UI can stop play and offer an update (B2 presents that state).
public struct TurnOptions: Equatable, Sendable {
    /// The house rules version this build supports (standard two-seat House 14).
    public static let supportedHouseVersion = 14

    /// The nine rule keys this build enables, captured from the reference
    /// `waiting.rules`. A room whose enabled flags differ stops play.
    public static let supportedRules: Set<String> = [
        "royal_pairs", "angel_numbers", "king_queen", "v10", "ripped_five",
        "roman_fives", "poisoned_card", "suited_rows", "all_in_color",
    ]

    public let room: RoomSnapshot

    public init(room: RoomSnapshot) {
        self.room = room
    }

    /// Returns the versioned move for `intent`, or `nil` when the server has not
    /// marked that action legal for the viewer in a supported room.
    public func move(for intent: TurnIntent) -> Move? {
        guard let game = room.game else { return nil }
        // A malformed snapshot (unknown phase, wrong seat count or invalid
        // viewer) must never offer a move; the board requires a refresh instead.
        guard room.isStateSafe else { return nil }
        guard room.status == "playing" else { return nil }
        guard room.houseVersion == Self.supportedHouseVersion else { return nil }
        guard Self.supportedRules == Self.enabledRules(in: room.rules) else { return nil }
        guard !hasUnknownMandatoryDecision(game.legal, phase: game.phase) else { return nil }

        let version = room.version

        // During setup only the legal opening flips are allowed; the deciding
        // seat has not begun acting yet.
        if game.phase == "setup" {
            guard case .flip(let index) = intent else { return nil }
            guard game.legal.flip.contains(index) else { return nil }
            return .flip(index: index, version: version)
        }

        // After setup only the deciding seat may act.
        guard let viewer = room.viewer, viewer == game.decisionPlayer else { return nil }

        switch intent {
        case .flip(let index):
            guard game.legal.flip.contains(index) else { return nil }
            return .flip(index: index, version: version)
        case .draw:
            guard game.legal.draw else { return nil }
            return .draw(version: version)
        case .swap(let index):
            guard game.legal.swap.contains(index) else { return nil }
            return .swap(index: index, version: version)
        case .discard:
            guard game.legal.discard else { return nil }
            return .discard(version: version)
        case .endTurn:
            guard game.legal.endTurn else { return nil }
            return .endTurn(version: version)
        }
    }

    /// The set of rule keys the room reports as enabled.
    private static func enabledRules(in rules: [String: Bool]?) -> Set<String> {
        Set((rules ?? [:]).compactMap { $0.value ? $0.key : nil })
    }

    /// True when the server is asking for a decision this build does not
    /// understand. Unknown mandatory choices and unsupported decision flags stop
    /// play instead of guessing; the mapper only produces flip, draw, swap,
    /// discard and end-turn. During setup, Practice offers optional rule
    /// changes alongside opening flips.
    private func hasUnknownMandatoryDecision(_ legal: LegalMoves, phase: String) -> Bool {
        !legal.pick.isEmpty || !legal.arrange.isEmpty || legal.trade.contains { !$0.isEmpty }
            || legal.guess || legal.bonus || legal.keepLayout || (legal.setRules && phase != "setup")
    }
}
