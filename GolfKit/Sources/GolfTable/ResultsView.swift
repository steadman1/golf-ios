import GolfCore
import GolfDesign
import SwiftUI

/// Post-game results overlay (C1 §10.2–§10.5).
public struct ResultsView: View {
    private let words: ResultWords
    private let isBusy: Bool
    private let onMain: () -> Void
    private let onQuit: () -> Void
    private let onView: () -> Void

    @Environment(\.theme) private var theme
    @Environment(\.palette) private var palette
    @Environment(\.unit) private var unit

    public init(
        words: ResultWords,
        isBusy: Bool,
        onMain: @escaping () -> Void,
        onQuit: @escaping () -> Void,
        onView: @escaping () -> Void
    ) {
        self.words = words
        self.isBusy = isBusy
        self.onMain = onMain
        self.onQuit = onQuit
        self.onView = onView
    }

    public var body: some View {
        ZStack {
            theme.scrim
                .ignoresSafeArea()
                .onTapGesture {
                    if words.closedMessage == nil {
                        onView()
                    }
                }

            if let closedMessage = words.closedMessage {
                closedCard(message: closedMessage)
            } else {
                resultsCard
            }
        }
        .zIndex(86)
        .accessibilityAddTraits(.isModal)
    }

    private func closedCard(message: String) -> some View {
        let cardPalette = Palette.player(2, in: theme)
        return VStack(spacing: Unit.rem(1.2, unit: unit)) {
            Text(words.title)
                .font(Typography.seurat(size: Unit.rem(2.4, unit: unit)))
                .foregroundStyle(cardPalette.ct)
                .multilineTextAlignment(.center)
            Text(message)
                .font(Typography.seurat(size: Unit.rem(1.5, unit: unit)))
                .foregroundStyle(cardPalette.ct)
                .multilineTextAlignment(.center)
            StickerButton(btn: "Back to menu", action: onQuit)
                .golfPalette(palette)
                .accessibilityIdentifier("results.quit")
        }
        .padding(Unit.rem(1.8, unit: unit))
        .frame(maxWidth: Unit.rem(36.0, unit: unit))
        .background(
            RoundedRectangle(cornerRadius: Unit.rem(2.4, unit: unit))
                .fill(cardPalette.c2)
                .overlay(
                    RoundedRectangle(cornerRadius: Unit.rem(2.4, unit: unit))
                        .stroke(cardPalette.c, lineWidth: Unit.rem(0.4, unit: unit))
                )
        )
        .padding(.horizontal, Unit.rem(1.6, unit: unit))
        .golfPalette(cardPalette)
    }

    private var resultsCard: some View {
        let fwPalette = Palette.fw(in: theme)
        return VStack(spacing: Unit.rem(1.2, unit: unit)) {
            VStack(spacing: Unit.rem(0.4, unit: unit)) {
                StickerText(
                    words.big,
                    idle: false,
                    fontSizeRem: 4.8,
                    useRoundedFont: true,
                    strokeWidthRem: 1.0,
                    fill: moodFill,
                    strokeColor: theme.paper
                )
                Text(words.small)
                    .font(Typography.seurat(size: Unit.rem(1.6, unit: unit)))
                    .foregroundStyle(theme.paper)
                    .multilineTextAlignment(.center)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(words.title)

            VStack(spacing: Unit.rem(1.2, unit: unit)) {
                Text(words.match)
                    .font(Typography.seurat(size: Unit.rem(1.4, unit: unit)))
                    .foregroundStyle(fwPalette.ct)
                    .multilineTextAlignment(.center)

                tilesRow(fwPalette: fwPalette)
                actionsRow(fwPalette: fwPalette)
            }
            .padding(.vertical, Unit.rem(1.6, unit: unit))
            .padding(.horizontal, Unit.rem(1.4, unit: unit))
            .background(
                RoundedRectangle(cornerRadius: Unit.rem(2.4, unit: unit))
                    .fill(fwPalette.c2)
                    .overlay(
                        RoundedRectangle(cornerRadius: Unit.rem(2.4, unit: unit))
                            .stroke(fwPalette.c, lineWidth: Unit.rem(0.4, unit: unit))
                    )
            )
            .golfPalette(fwPalette)
        }
        .frame(maxWidth: Unit.rem(44.0, unit: unit))
        .padding(.horizontal, Unit.rem(1.2, unit: unit))
    }

    private func tilesRow(fwPalette: Palette) -> some View {
        HStack(alignment: .top, spacing: Unit.rem(0.8, unit: unit)) {
            ForEach(words.tiles) { tile in
                let seatPalette = Palette.seat(tile.id % 8, in: theme)
                VStack(spacing: Unit.rem(0.3, unit: unit)) {
                    HStack(alignment: .firstTextBaseline, spacing: Unit.rem(0.3, unit: unit)) {
                        if tile.isWinner {
                            StickerIcon(
                                "trophy.fill",
                                size: 22,
                                idle: false,
                                fill: theme.p3,
                                stroke: theme.paper
                            )
                        }
                        Text(tile.points)
                            .font(Typography.rounded(size: Unit.rem(3.4, unit: unit), weight: .bold))
                            .foregroundStyle(seatPalette.c)
                        Text("pts")
                            .font(Typography.rounded(size: Unit.rem(1.4, unit: unit), weight: .bold))
                            .foregroundStyle(seatPalette.c)
                    }
                    Text(tile.name)
                        .font(Typography.seurat(size: Unit.rem(1.4, unit: unit)))
                        .foregroundStyle(fwPalette.ct)
                        .lineLimit(1)
                    if let series = tile.series {
                        Text(series)
                            .font(Typography.seurat(size: Unit.rem(1.3, unit: unit)))
                            .foregroundStyle(fwPalette.ct.opacity(0.85))
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func actionsRow(fwPalette: Palette) -> some View {
        HStack(spacing: Unit.rem(1.0, unit: unit)) {
            StickerButton(
                closeBtn: "Quit",
                icon: "rectangle.portrait.and.arrow.right",
                iconSize: 30,
                action: onQuit
            )
            .golfPalette(fwPalette)
            .accessibilityIdentifier("results.quit")

            switch words.main {
            case .play(let label, let symbol, _):
                StickerButton(
                    btn: label,
                    systemImage: symbol,
                    systemImageSize: 30,
                    systemImageTilt: -6,
                    disabled: isBusy,
                    action: onMain
                )
                .golfPalette(palette)
                .accessibilityIdentifier("results.next")
            case .waiting(let label, let symbol):
                StickerButton(
                    btn: label,
                    systemImage: symbol,
                    systemImageSize: 30,
                    systemImageTilt: -6,
                    disabled: true,
                    action: {}
                )
                .golfPalette(palette)
                .accessibilityIdentifier("results.next")
            case .none:
                EmptyView()
            }

            StickerButton(
                closeBtn: "View",
                icon: "binoculars.fill",
                iconSize: 30,
                action: onView
            )
            .golfPalette(fwPalette)
            .accessibilityLabel("View the board")
            .accessibilityIdentifier("results.view")
        }
    }

    private var moodFill: Color {
        switch words.mood {
        case .win: theme.p3
        case .lose: theme.p4
        case .draw: theme.fw
        }
    }
}
