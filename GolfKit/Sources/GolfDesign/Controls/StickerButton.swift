import GolfCore
import SwiftUI

// M0 Task 13 — the core sticker controls (B §4.12, §5.2–5.3; DESIGN §8.6).
// Three web components share one press implementation:
//
// - `.btn` (style.css:1189-1230): the boxed sticker button — 0.4 rem border
//   in `--c` (the dark themes' quiet 30/70 mix toward `--c2`,
//   style.css:488-490), 2.4 rem radius, `--c2` fill, `--ct` text at Seurat
//   700 2.4 rem, 0.8 rem gap, 7.2 rem min-height, 1 rem padding; the tilted
//   icon, the subtitle line, the mirrored twin and the count badge per
//   B §5.3's content table.
// - `.close-btn` (style.css:5613-5631): the stacked sticker button — icon
//   sticker over its label (Seurat 700 1.6 rem in `--ct`, 0.5 rem gap), no
//   box. Back, Close, Refresh, Copy, Quit, Leave.
// - `.icon-btn` (style.css:975-994): the icon alone in a 5.9 × 6.5 rem box —
//   the Settings gear: `--paper` fill, `--ink` outline softened toward the
//   paper on the dark themes (style.css:986-988).
//
// Every one of them activates through `PressRule` (DESIGN §8.6; ui.js:497-555)
// and plays the `tap` haptic (DESIGN §11.5) — one implementation, in
// `StickerPress`, so a finger sliding across buttons never fires them and a
// control redrawn under the finger still counts when its replacement does the
// same thing. The four initializers live in `StickerButton+Init.swift` (the
// lint budgets — DESIGN §14.6).

/// What drives a sticker button's pressed visual.
public enum PressState: Sendable, Equatable {
    /// The press gesture drives it — the shipping behavior (DESIGN §8.6).
    case automatic
    /// The pressed look is forced — the gallery's verification shot
    /// (DESIGN §14.15: the gallery shows "the interesting states").
    case pressed
}

/// A sticker control — the web's three button components as one view, each
/// painting per its component's table (B §5.2–5.3) and activating through the
/// shared press rule (`PressRule`; DESIGN §8.6) with the `tap` haptic
/// (DESIGN §11.5).
public struct StickerButton: View {
    // MARK: - The variant

    /// Which of the web's three sticker-button components this is.
    enum Variant: Sendable, Equatable {
        /// `.btn` — the boxed sticker button (style.css:1189-1230).
        case btn
        /// `.close-btn` — the stacked icon-over-label button (style.css:5613-5631).
        case closeBtn
        /// `.icon-btn` — the icon alone (style.css:975-994).
        case iconBtn
    }

    // MARK: - Stored properties

    let variant: Variant
    let title: String
    /// The leading sticker icon — `.btn`'s tilted icon, `.close-btn`'s and
    /// `.icon-btn`'s only icon (B §5.2–5.3); nil for a plain `.btn`.
    let leadingIcon: String?
    let leadingIconSize: Double
    let leadingIconTilt: Double?
    let leadingIconMirrored: Bool
    /// `.btn`'s mirrored twin icon after the label (B §5.3).
    let trailingIcon: String?
    let trailingIconSize: Double
    let trailingIconTilt: Double?
    let trailingIconMirrored: Bool
    /// `.btn .sub` — the second line under the label (style.css:1268-1273).
    let subtitle: String?
    /// `.btn .badge` — the count bubble (style.css:1274-1289).
    let badge: String?
    let disabled: Bool
    let pressState: PressState
    /// What the control does — the `data-*` attributes' native counterpart
    /// (ui.js:500-501's `controlDoes`); the redraw rule compares it. The
    /// title is the default: a control whose title changed does something
    /// else.
    let actionKey: AnyHashable
    /// The VoiceOver label — the web's `aria-label`s (app.js:786, 825); the
    /// title doubles as it for the text buttons.
    let accessibilityLabel: String
    let action: () -> Void

    /// The control's identity — the web's control object (ui.js:497-498).
    /// Fresh per init: a control redrawn under the finger gets a new one,
    /// which is exactly when the redraw rule (ui.js:505-506) applies.
    private let controlID = UUID()

    @Environment(\.theme) private var theme
    @Environment(\.palette) private var palette
    @Environment(\.unit) private var unit

    // MARK: - Body

    public var body: some View {
        variantContent.modifier(pressModifier)
    }

    /// The shared press machinery — the one implementation every sticker
    /// control activates through (DESIGN §8.6).
    private var pressModifier: some ViewModifier {
        StickerPress(
            pressScale: pressScale,
            pressInDuration: pressInDuration,
            releaseDuration: releaseDuration,
            disabled: disabled,
            forcedPressed: pressState == .pressed,
            controlID: controlID,
            actionKey: actionKey,
            accessibilityLabel: accessibilityLabel,
            action: action
        )
    }

    /// B §4.12's press scales: `.btn` 0.96, `.close-btn` 0.88, `.icon-btn` 0.9.
    private var pressScale: CGFloat {
        switch variant {
        case .btn:
            return StickerPressMetrics.btnPressScale
        case .closeBtn:
            return StickerPressMetrics.closeBtnPressScale
        case .iconBtn:
            return StickerPressMetrics.iconBtnPressScale
        }
    }

    /// `.btn`'s press-in is 0.08 s (style.css:1222-1224), its release 0.28 s
    /// (style.css:1206-1209); the stacked buttons ride one 0.25 s spring both
    /// ways (style.css:5630, 993).
    private var pressInDuration: Double {
        variant == .btn
            ? StickerPressMetrics.btnPressInDuration : StickerPressMetrics.stickerDuration
    }

    private var releaseDuration: Double {
        variant == .btn
            ? StickerPressMetrics.btnReleaseDuration : StickerPressMetrics.stickerDuration
    }

    @ViewBuilder
    private var variantContent: some View {
        switch variant {
        case .btn:
            btnContent
        case .closeBtn:
            closeBtnContent
        case .iconBtn:
            iconBtnContent
        }
    }

    /// `.btn`'s frame (B §5.3's table): the content row in a 0.4 rem-border,
    /// 2.4 rem-radius `--c2` box, 7.2 rem tall at least, with the badge
    /// riding its top-right corner.
    private var btnContent: some View {
        HStack(spacing: Unit.rem(0.8, unit: unit)) {
            if let leadingIcon, showsBtnLeadingIcon {
                StickerIcon(
                    leadingIcon, size: leadingIconSize, tilt: leadingIconTilt,
                    mirrored: leadingIconMirrored, fill: palette.c2, stroke: palette.c)
            }
            labelColumn
            if let trailingIcon, showsBtnTrailingIcon {
                StickerIcon(
                    trailingIcon, size: trailingIconSize, tilt: trailingIconTilt,
                    mirrored: trailingIconMirrored, fill: palette.c2, stroke: palette.c)
            }
        }
        // The web's box-sizing: border-box sits the 0.4 rem border OUTSIDE the
        // 1 rem padding (style.css:604, 1197-1198): 1.4 rem from the outer
        // edge to the content, so a full 1.0 rem of fill shows inside the
        // border rather than the 0.6 rem an inward strokeBorder would leave.
        .padding(Unit.rem(1.4, unit: unit))
        .frame(minHeight: Unit.rem(7.2, unit: unit))
        .background {
            RoundedRectangle(cornerRadius: Unit.rem(2.4, unit: unit))
                .fill(palette.c2)
                .overlay {
                    RoundedRectangle(cornerRadius: Unit.rem(2.4, unit: unit))
                        .strokeBorder(borderColor, lineWidth: Unit.rem(0.4, unit: unit))
                }
        }
        .overlay(alignment: .topTrailing) {
            if let badge {
                badgeBubble(badge)
            }
        }
    }

    /// Focus keeps only the icons that do something (style.css:6952-6957):
    /// "every .btn already says what it is in words, so the picture beside
    /// them goes" — a `.btn`'s tilted (decorative) icon is dropped there. An
    /// untilted `.btn` icon stays; Back and the table's own actions keep
    /// theirs because they are `.close-btn`/`.icon-btn`, not `.btn`.
    private var showsBtnLeadingIcon: Bool {
        !(theme.id == .focus && leadingIconTilt != nil)
    }

    private var showsBtnTrailingIcon: Bool {
        !(theme.id == .focus && trailingIconTilt != nil)
    }

    /// The label and its `.sub` line (style.css:1201, 1268-1273).
    private var labelColumn: some View {
        VStack(spacing: 0) {
            Text(title)
                .font(Typography.seurat(size: Unit.rem(2.4, unit: unit)))
                .foregroundStyle(palette.ct)
            if let subtitle {
                Text(subtitle)
                    .font(Typography.seurat(size: Unit.rem(1.6, unit: unit)))
                    .foregroundStyle(palette.c)
                    .padding(.top, Unit.rem(0.8, unit: unit))
            }
        }
    }

    /// `.close-btn`'s stack: the icon sticker over its label (style.css:5613-5623).
    private var closeBtnContent: some View {
        VStack(spacing: Unit.rem(0.5, unit: unit)) {
            if let leadingIcon {
                StickerIcon(
                    leadingIcon, size: leadingIconSize, fill: palette.c2, stroke: palette.c)
            }
            Text(title)
                .font(Typography.seurat(size: Unit.rem(1.6, unit: unit)))
                .foregroundStyle(palette.ct)
        }
    }

    /// `.icon-btn`'s box: the icon centered in 5.9 × 6.5 rem
    /// (style.css:975-985; app.js:786's gear).
    private var iconBtnContent: some View {
        Group {
            if let leadingIcon {
                StickerIcon(
                    leadingIcon, size: leadingIconSize, fill: theme.paper, stroke: gearStroke)
            }
        }
        .frame(width: Unit.rem(5.9, unit: unit), height: Unit.rem(6.5, unit: unit))
    }

    /// `.btn .badge` — the count bubble in the button's own colors: `--c`
    /// background, `--c2` number, 0.2 rem hard shadow (style.css:1274-1289).
    private func badgeBubble(_ text: String) -> some View {
        Text(text)
            .font(Typography.seurat(size: Unit.rem(1.6, unit: unit)))
            .foregroundStyle(palette.c2)
            .padding(.horizontal, Unit.rem(0.7, unit: unit))
            .frame(minWidth: Unit.rem(2.8, unit: unit), minHeight: Unit.rem(2.8, unit: unit))
            .background {
                Capsule()
                    .fill(palette.c)
                    .shadow(
                        color: theme.shadow, radius: 0,
                        x: Unit.rem(0.2, unit: unit), y: Unit.rem(0.2, unit: unit))
            }
            .offset(x: Unit.rem(0.6, unit: unit), y: -Unit.rem(1, unit: unit))
    }

    /// The border: `--c` on the light themes, the dark themes' quiet
    /// `color-mix(in srgb, var(--c) 30%, var(--c2))` (style.css:488-490;
    /// B §2.5).
    private var borderColor: Color {
        if theme.isDarkTheme {
            return Color.mix(palette.c, palette.c2, 0.30)
        }
        return palette.c
    }

    /// The gear's outline: `--ink`, softened toward the paper on the dark
    /// themes (style.css:986-988; B §5.2).
    private var gearStroke: Color {
        if theme.isDarkTheme {
            return Color.mix(theme.ink, theme.paper, 0.50)
        }
        return theme.ink
    }
}

// MARK: - Previews

#Preview("StickerButton · iPhone · golf") {
    VStack(spacing: 18) {
        StickerButton(btn: "Accept", systemImage: "bolt.fill", systemImageTilt: -6) {}
        StickerButton(btn: "Accept", systemImage: "sparkles", subtitle: "Ranked", badge: "3") {}
        StickerButton(btn: "Accept", disabled: true) {}
        StickerButton(closeBtn: "Back", icon: "arrowshape.backward.fill") {}
        StickerButton(iconBtn: "gear", label: "Settings") {}
        StickerButton(btn: "Pressed", pressState: .pressed) {}
    }
    .golfTheme(.golf)
    .padding(Unit.rem(2))
    .frame(width: 393, height: 852)
    .background(Theme.golf.bg)
}

#Preview("StickerButton · iPad · poker") {
    HStack(spacing: 24) {
        StickerButton(btn: "Accept", systemImage: "bolt.fill", systemImageTilt: -6) {}
        StickerButton(btn: "On to Split 2!", systemImage: "figure.golf", subtitle: "Night Golf") {}
        StickerButton(closeBtn: "Refresh", icon: "arrow.clockwise", iconSize: 30) {}
        StickerButton(iconBtn: "gear", label: "Settings") {}
    }
    .golfTheme(.poker)
    .padding(Unit.rem(2))
    .frame(width: 820, height: 400)
    .background(Theme.poker.bg)
}

#Preview("StickerButton · reduce motion · night") {
    VStack(spacing: 18) {
        StickerButton(btn: "Accept", systemImage: "bolt.fill", systemImageTilt: -6) {}
        StickerButton(iconBtn: "gear", label: "Settings") {}
    }
    .golfTheme(.night)
    .environment(\._accessibilityReduceMotion, true)
    .padding(Unit.rem(2))
    .frame(width: 393, height: 852)
    .background(Theme.night.bg)
}

#Preview("StickerButton · focus") {
    VStack(spacing: 18) {
        StickerButton("Accept", systemImage: "bolt.fill") {}
        StickerButton(btn: "Accept", disabled: true) {}
    }
    .golfTheme(.focus)
    .padding(Unit.rem(2))
    .frame(width: 393, height: 852)
    .background(Theme.focus.bg)
}
