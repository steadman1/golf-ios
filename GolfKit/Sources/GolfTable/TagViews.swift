import GolfCore
import GolfDesign
import SwiftUI

/// Renders the rules bars, score tags, and the Table menu gear button (C1 §1.4, §1.10).
struct TagViews: View {
    let table: TableSnapshot
    let game: GameState
    let opponent: Int
    let layout: TableLayout
    let topInset: CGFloat
    let homeBar: CGFloat
    let onOpenMenu: () -> Void

    @Environment(\.theme) private var theme
    @Environment(\.unit) private var unit

    var body: some View {
        ZStack {
            rulesBar(side: .theirs, seat: opponent)
            rulesBar(side: .mine, seat: table.viewer)
            scoreTag(side: .theirs, seat: opponent)
            scoreTag(side: .mine, seat: table.viewer)
            menuButton
        }
    }

    @ViewBuilder
    private func rulesBar(side: TableSide, seat: Int) -> some View {
        if let place = layout.placement(of: .rules(side)) {
            let seatPalette = Palette.seat(seat % 8, in: theme)
            let count = table.info.rules.enabled.count
            let topRound = side == .mine ? Unit.rem(2.4, unit: unit) : 0
            let bottomRound = side == .theirs ? Unit.rem(2.4, unit: unit) : 0
            let innerTop = side == .mine ? Unit.rem(1.6, unit: unit) : 0
            let innerBottom = side == .theirs ? Unit.rem(1.6, unit: unit) : 0
            let framePad = Unit.rem(0.8, unit: unit)

            ZStack(alignment: side == .theirs ? .bottom : .top) {
                UnevenRoundedRectangle(
                    topLeadingRadius: topRound,
                    bottomLeadingRadius: bottomRound,
                    bottomTrailingRadius: bottomRound,
                    topTrailingRadius: topRound
                )
                .fill(seatPalette.c)

                UnevenRoundedRectangle(
                    topLeadingRadius: innerTop,
                    bottomLeadingRadius: innerBottom,
                    bottomTrailingRadius: innerBottom,
                    topTrailingRadius: innerTop
                )
                .fill(seatPalette.c2)
                .overlay(alignment: .leading) {
                    VStack(alignment: .leading, spacing: Unit.rem(0.1, unit: unit)) {
                        Text("Rules")
                            .font(Typography.seurat(size: Unit.rem(1.6, unit: unit)))
                            .foregroundStyle(seatPalette.ct)
                        Text("\(count)")
                            .font(Typography.seurat(size: Unit.rem(1.6, unit: unit)))
                            .foregroundStyle(seatPalette.ct)
                    }
                    .padding(.horizontal, Unit.rem(1.2, unit: unit))
                    .padding(.bottom, side == .mine ? homeBar : 0)
                }
                .padding(.horizontal, framePad)
                .padding(.top, side == .theirs ? topInset : framePad)
                .padding(.bottom, side == .theirs ? framePad : 0)
            }
            .frame(width: place.size.width, height: place.size.height)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Rules, \(count)")
            .position(place.center)
        }
    }

    @ViewBuilder
    private func scoreTag(side: TableSide, seat: Int) -> some View {
        if let place = layout.placement(of: .score(side)) {
            let seatPalette = Palette.seat(seat % 8, in: theme)
            let name =
                table.info.names.indices.contains(seat)
                ? table.info.names[seat]
                : "Player \(seat + 1)"
            let scoreValue =
                game.effectTotals.indices.contains(seat)
                ? game.effectTotals[seat]
                : nil
            let scoreText = scoreValue.map(String.init) ?? "–"
            let turnText = turnLabel(side: side, seat: seat)
            let topRound = side == .mine ? Unit.rem(2.4, unit: unit) : 0
            let bottomRound = side == .theirs ? Unit.rem(2.4, unit: unit) : 0
            let innerTop = side == .mine ? Unit.rem(1.6, unit: unit) : 0
            let innerBottom = side == .theirs ? Unit.rem(1.6, unit: unit) : 0
            let framePad = Unit.rem(0.8, unit: unit)
            let bandHeight = Unit.rem(2.6, unit: unit)

            ZStack(alignment: side == .theirs ? .bottom : .top) {
                UnevenRoundedRectangle(
                    topLeadingRadius: topRound,
                    bottomLeadingRadius: bottomRound,
                    bottomTrailingRadius: bottomRound,
                    topTrailingRadius: topRound
                )
                .fill(seatPalette.c)

                UnevenRoundedRectangle(
                    topLeadingRadius: innerTop,
                    bottomLeadingRadius: innerBottom,
                    bottomTrailingRadius: innerBottom,
                    topTrailingRadius: innerTop
                )
                .fill(seatPalette.c2)
                .overlay {
                    VStack(spacing: Unit.rem(0.4, unit: unit)) {
                        Text(name)
                            .font(Typography.seurat(size: Unit.rem(1.5, unit: unit)))
                            .foregroundStyle(seatPalette.ct)
                            .lineLimit(2)
                            .minimumScaleFactor(0.75)
                            .multilineTextAlignment(.center)
                        Text(scoreText)
                            .font(
                                Typography.rounded(
                                    size: Unit.rem(scoreText.count >= 3 ? 3.2 : 4.0, unit: unit),
                                    weight: .bold
                                )
                            )
                            .foregroundStyle(seatPalette.c)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Text("pts")
                            .font(Typography.rounded(size: Unit.rem(1.6, unit: unit), weight: .bold))
                            .foregroundStyle(seatPalette.c)
                    }
                    .padding(.horizontal, Unit.rem(0.5, unit: unit))
                    .padding(.bottom, side == .mine ? homeBar : 0)
                }
                .padding(.horizontal, framePad)
                .padding(.top, side == .theirs ? topInset : bandHeight)
                .padding(.bottom, side == .theirs ? bandHeight : 0)

                if let turnText {
                    Text(turnText)
                        .font(Typography.rounded(size: Unit.rem(1.1, unit: unit), weight: .heavy))
                        .textCase(.uppercase)
                        .foregroundStyle(theme.paper)
                        .frame(height: bandHeight)
                }
            }
            .frame(width: place.size.width, height: place.size.height)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(name), \(scoreText) points")
            .position(place.center)
        }
    }

    @ViewBuilder
    private var menuButton: some View {
        if let sideCol = layout.placement(of: .sideColumn(.mine)),
            let score = layout.placement(of: .score(.mine))
        {
            let scoreTop = score.center.y - score.size.height / 2
            let colTop = sideCol.center.y - sideCol.size.height / 2
            let offset = min(
                Unit.rem(3.5, unit: unit),
                max(Unit.rem(2.0, unit: unit), (scoreTop - colTop) / 2)
            )
            let centerY = colTop + offset

            StickerButton(iconBtn: "gear", label: "Table menu", iconSize: 44, action: onOpenMenu)
                .accessibilityIdentifier("table.menu")
                .position(x: sideCol.center.x, y: centerY)
        }
    }

    private func turnLabel(side: TableSide, seat: Int) -> String? {
        guard table.status == .playing, game.phase != .over else { return nil }
        if game.decisionPlayer == seat {
            return side == .mine ? "Your turn" : "Their turn"
        }
        if game.nextUp == seat {
            return "Up next"
        }
        return nil
    }
}
