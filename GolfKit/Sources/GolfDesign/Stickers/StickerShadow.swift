import CoreGraphics
import Foundation

/// The hard shadow's offset (B §4.5): a port of the web's `shadowVars`
/// (ui.js:290-296). Light always comes from the top-left, so every sticker's
/// shadow falls down and to the right on screen; a tilted or mirrored sticker
/// counter-transforms the offset so the shadow keeps pointing that way after
/// the wrapper's transform.
///
/// The web returns the offsets as `--shx`/`--shy` custom properties in rem
/// (3 decimals); this returns the same numbers as a `CGSize` in rem — the
/// view layer converts with `Unit.rem(_:unit:)`.
public enum StickerShadow: Sendable {
    /// The shadow's default reach, rem — `reach = 0.3` (ui.js:292).
    public static let defaultReachRem: Double = 0.3

    /// The shadow offset for a sticker tilted `degrees` and mirrored.
    ///
    /// ```
    /// angle = degrees · π / 180;  reach = 0.3 rem
    /// x = reach · (cos(angle) + sin(angle))
    /// y = reach · (cos(angle) − sin(angle))
    /// → (--shx: mirrored ? −x : x, --shy: y)
    /// ```
    ///
    /// - Parameters:
    ///   - degrees: the sticker's static tilt, degrees (the tilt the
    ///     wrapper applies — for a mirrored twin the caller passes the
    ///     compensated angle, `mirrored ? −tilt : tilt`, ui.js:301).
    ///   - mirrored: whether the sticker is horizontally flipped; the shadow
    ///     offset's x component flips with it (ui.js:294).
    ///   - reachRem: the shadow's reach in rem (0.3 everywhere in the web;
    ///     the parameter exists for the hand-set variants B §4.5 lists).
    /// - Returns: the offset in rem — `width` is `--shx`, `height` is
    ///   `--shy`.
    /// web: ui.js:290-296 (shadowVars)
    public static func offset(
        degrees: Double = 0,
        mirrored: Bool = false,
        reachRem: Double = defaultReachRem
    ) -> CGSize {
        let angle = degrees * Double.pi / 180
        let x = reachRem * (cos(angle) + sin(angle))
        let y = reachRem * (cos(angle) - sin(angle))
        return CGSize(width: mirrored ? -x : x, height: y)
    }
}
