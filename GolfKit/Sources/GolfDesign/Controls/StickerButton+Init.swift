import Foundation

// M0 Task 13 — `StickerButton`'s four initializers, split out of
// `StickerButton.swift` to keep both files within the lint budgets (DESIGN
// §14.6; the repo's file_length 400 / type_body_length 250 walls — the same
// reason Task 5 split `RoughEdge`). The view's paint and press machinery stay
// in `StickerButton.swift`; the inits live here as an extension, setting the
// struct's internal stored properties.

extension StickerButton {
    /// Creates a plain `.btn` — the plan's interface (Task 13).
    ///
    /// - Parameters:
    ///   - title: the button's label.
    ///   - systemImage: a leading sticker icon's name (an icons.json key),
    ///     drawn at 24 px untilted; pass `systemImageTilt: -6` for the
    ///     design's button glyphs (ui.js:299's `tilted()` default).
    ///   - action: what the button does.
    public init(_ title: String, systemImage: String? = nil, action: @escaping () -> Void) {
        self.init(btn: title, systemImage: systemImage, action: action)
    }

    /// Creates a `.btn` with the full content table (B §5.3): `[tilted icon]
    /// Label[.sub] [mirrored twin] [.badge]`.
    ///
    /// - Parameters:
    ///   - title: the label — Seurat 700 2.4 rem in `--ct` (style.css:1201).
    ///   - systemImage: the leading sticker icon's name, 24 px by default.
    ///   - systemImageSize: the leading icon's Figma px size.
    ///   - systemImageTilt: the leading icon's static tilt, degrees — nil
    ///     untilted; the web's button glyphs ride `tilted()`'s −6 (ui.js:299).
    ///   - systemImageMirrored: whether the leading icon is a mirrored twin.
    ///   - trailingIcon: the mirrored twin icon after the label (B §5.3).
    ///   - trailingIconSize: the twin's Figma px size.
    ///   - trailingIconTilt: the twin's static tilt, degrees.
    ///   - trailingIconMirrored: whether the twin is mirrored — true by
    ///     default (B §5.3's "[mirrored twin icon]").
    ///   - subtitle: the `.sub` second line (style.css:1268-1273).
    ///   - badge: the `.badge` count bubble's text (style.css:1274-1289).
    ///   - disabled: the web's `:disabled` — inert, muted
    ///     (saturate 0.35, opacity 0.65 — style.css:1225-1227).
    ///   - pressState: what drives the pressed visual.
    ///   - actionKey: what the control does — the redraw rule's identity;
    ///     the title by default.
    ///   - accessibilityLabel: the VoiceOver label; the title by default.
    ///   - action: what the button does.
    public init(
        btn title: String,
        systemImage: String? = nil,
        systemImageSize: Double = 24,
        systemImageTilt: Double? = nil,
        systemImageMirrored: Bool = false,
        trailingIcon: String? = nil,
        trailingIconSize: Double = 24,
        trailingIconTilt: Double? = nil,
        trailingIconMirrored: Bool = true,
        subtitle: String? = nil,
        badge: String? = nil,
        disabled: Bool = false,
        pressState: PressState = .automatic,
        actionKey: AnyHashable? = nil,
        accessibilityLabel: String? = nil,
        action: @escaping () -> Void
    ) {
        self.variant = .btn
        self.title = title
        self.leadingIcon = systemImage
        self.leadingIconSize = systemImageSize
        self.leadingIconTilt = systemImageTilt
        self.leadingIconMirrored = systemImageMirrored
        self.trailingIcon = trailingIcon
        self.trailingIconSize = trailingIconSize
        self.trailingIconTilt = trailingIconTilt
        self.trailingIconMirrored = trailingIconMirrored
        self.subtitle = subtitle
        self.badge = badge
        self.disabled = disabled
        self.pressState = pressState
        self.actionKey = actionKey ?? AnyHashable(title)
        self.accessibilityLabel = accessibilityLabel ?? title
        self.action = action
    }

    /// Creates a `.close-btn` — the stacked sticker button (Back, Close,
    /// Refresh, Copy, Quit, Leave; B §5.3; app.js:824-826): the icon sticker
    /// over its label, no box.
    ///
    /// - Parameters:
    ///   - title: the label — Seurat 700 1.6 rem in `--ct` (style.css:5619-5621).
    ///   - icon: the sticker icon's name — Back rides
    ///     `arrowshape.backward.fill` at 40 (app.js:825).
    ///   - iconSize: the icon's Figma px size — 40 for Back, 30 for Refresh
    ///     and the invite rows (app.js:832, 1391).
    ///   - disabled: inert, muted (style.css:1225-1227's mute).
    ///   - pressState: what drives the pressed visual.
    ///   - actionKey: what the control does; the title by default.
    ///   - action: what the button does.
    public init(
        closeBtn title: String,
        icon: String,
        iconSize: Double = 40,
        disabled: Bool = false,
        pressState: PressState = .automatic,
        actionKey: AnyHashable? = nil,
        action: @escaping () -> Void
    ) {
        self.variant = .closeBtn
        self.title = title
        self.leadingIcon = icon
        self.leadingIconSize = iconSize
        self.leadingIconTilt = nil
        self.leadingIconMirrored = false
        self.trailingIcon = nil
        self.trailingIconSize = 24
        self.trailingIconTilt = nil
        self.trailingIconMirrored = false
        self.subtitle = nil
        self.badge = nil
        self.disabled = disabled
        self.pressState = pressState
        self.actionKey = actionKey ?? AnyHashable(title)
        self.accessibilityLabel = title
        self.action = action
    }

    /// Creates an `.icon-btn` — the icon alone in its 5.9 × 6.5 rem box
    /// (style.css:975-985): the Settings gear (app.js:786).
    ///
    /// - Parameters:
    ///   - iconName: the sticker icon's name — the gear at 44 (app.js:786).
    ///   - label: the VoiceOver label — the web's `aria-label="Settings"`
    ///     (app.js:786; DESIGN §12: every control has a label).
    ///   - iconSize: the icon's Figma px size — 44 for the gear.
    ///   - disabled: inert, muted (style.css:1225-1227's mute).
    ///   - pressState: what drives the pressed visual.
    ///   - actionKey: what the control does; the label by default.
    ///   - action: what the button does.
    public init(
        iconBtn iconName: String,
        label: String,
        iconSize: Double = 44,
        disabled: Bool = false,
        pressState: PressState = .automatic,
        actionKey: AnyHashable? = nil,
        action: @escaping () -> Void
    ) {
        self.variant = .iconBtn
        self.title = label
        self.leadingIcon = iconName
        self.leadingIconSize = iconSize
        self.leadingIconTilt = nil
        self.leadingIconMirrored = false
        self.trailingIcon = nil
        self.trailingIconSize = 24
        self.trailingIconTilt = nil
        self.trailingIconMirrored = false
        self.subtitle = nil
        self.badge = nil
        self.disabled = disabled
        self.pressState = pressState
        self.actionKey = actionKey ?? AnyHashable(label)
        self.accessibilityLabel = label
        self.action = action
    }
}
