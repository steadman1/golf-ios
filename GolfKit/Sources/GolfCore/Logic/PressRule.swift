import Foundation

#if canImport(CoreGraphics)
    import CoreGraphics
#endif

/// The web's press rule, ported once (DESIGN §8.6; ui.js:497-555; E §4.2):
/// a control activates only when the press began and ended on it and
/// travelled ≤ 12 px, so a finger sliding across buttons never fires them
/// ("the haptic switches would otherwise toggle when a finger is dragged
/// across them" — ui.js:493-496). Since 1.7.0 the rule carries one
/// refinement: a control redrawn under the finger still counts when its
/// replacement does the same thing — a tap on Rematch counts though it became
/// Accept rematch in that instant — and is dropped when it does not
/// (ui.js:500-506's `controlDoes`/`pressedControl`).
///
/// The web's exact shape, line by line:
/// - ui.js:526 — a press whose finger travels `> 12` px is marked moved, and
///   once moved it stays moved for the life of the press.
/// - ui.js:505-506 — the click is blocked unless the began control and the
///   ended control are the same object, or the began control left the document
///   and the replacement does the same thing.
/// - ui.js:537-541 — a click with no press behind it (keyboard, scripted) is
///   never gated by this rule; `endedOn == nil` models the press ending on no
///   control at all (it slid off and released over nothing).
///
/// This is the one implementation every sticker control shares (DESIGN §8.6:
/// "Build that rule once, in the button style every sticker control shares,
/// along with the `tap` haptic") — `StickerButton`'s press gesture is its
/// only caller.
public struct PressRule: Sendable {
    /// The travel a press may have and still activate: 12 px. The web rejects
    /// only `> 12` (ui.js:526), so exactly 12 still counts.
    /// web: ui.js:526 (Math.hypot(...) > 12)
    public static let maxTravel: CGFloat = 12

    /// Whether a press activates its control.
    ///
    /// - Parameters:
    ///   - beganOn: the control's identity when the press began.
    ///   - endedOn: the control's identity when the press ended, or nil when
    ///     it ended on no control (it slid off and released over nothing).
    ///   - travel: the furthest the finger travelled during the press, px.
    ///   - actionBegan: what the began control does — its kind and its data
    ///     attributes' native counterpart (ui.js:500-501's `controlDoes`);
    ///     the sticker controls pass their action's identity.
    ///   - actionEnded: what the ended control does, when it is a different
    ///     control from the one the press began on.
    /// - Returns: true when the press activates — it stayed within the travel
    ///   limit, ended on a control, and either that control is the one the
    ///   press began on, or it is a redrawn replacement doing the same thing.
    ///
    /// web: ui.js:505-506 (pressedControl), 526 (the travel limit),
    /// 537-541 (the click gate)
    public static func accepts(
        beganOn: AnyHashable, endedOn: AnyHashable?, travel: CGFloat,
        actionBegan: AnyHashable, actionEnded: AnyHashable?
    ) -> Bool {
        // A press that travelled is never a tap — ui.js:537 checks `press.moved`
        // before anything else, so the limit binds even over a redrawn control.
        guard travel <= maxTravel else { return false }
        // The press ended on no control: there is nothing to match the began
        // control against — ui.js:505's `!!clicked` half.
        guard let endedOn else { return false }
        // The same control survived the press — ui.js:505's `pressed === clicked`
        // short-circuit, which does not consult what the control does.
        if beganOn == endedOn { return true }
        // The control was redrawn under the finger: it counts only while its
        // replacement does the same thing — ui.js:506's `controlDoes` equality
        // (the 1.7.0 Rematch → Accept rematch refinement).
        return actionBegan == actionEnded
    }
}
