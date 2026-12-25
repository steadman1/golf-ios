import GolfCore
import GolfDesign
import SwiftUI

/// Renders the go-fish pile, held card, discard pile, and their labels.
struct PileViews: View {
    let game: GameState
    let table: TableSnapshot
    let layout: TableLayout
    let selection: [TableSpot]
    let targets: [TableSpot: Destination]
    let deriver: MoveDeriver
    let onTap: (TableSpot) -> Void
    let onDirectMove: (Move) -> Void

    @Environment(\.theme) private var theme
    @Environment(\.unit) private var unit

    var body: some View {
        ZStack {
            labels
            underCard
            drawCard
            heldCard
            discardCard
        }
    }

    @ViewBuilder
    private var labels: some View {
        if let drawLabel = layout.placement(of: .drawLabel) {
            Text("go-fish pile (\(game.drawCount))")
                .font(Typography.seurat(size: Unit.rem(1.6, unit: unit)))
                .foregroundStyle(theme.accent)
                .lineLimit(1)
                .position(drawLabel.center)
        }
        if let discardLabel = layout.placement(of: .discardLabel) {
            Text("discards")
                .font(Typography.seurat(size: Unit.rem(1.6, unit: unit)))
                .foregroundStyle(theme.accent)
                .lineLimit(1)
                .position(discardLabel.center)
        }
    }

    @ViewBuilder
    private var underCard: some View {
        if game.drawCount > 1, let place = layout.placement(of: .under) {
            CardView(face: nil, isSelected: false, isTarget: false)
                .frame(width: place.size.width, height: place.size.height)
                .rotationEffect(.degrees(place.rotation))
                .position(place.center)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder
    private var drawCard: some View {
        if game.drawCount > 0, let place = layout.placement(of: .draw) {
            let spot = TableSpot.card(.draw)
            let isSelected = selection.contains(spot)
            let destination = targets[spot]
            let tapSpot: TableSpot = game.held != nil ? .held : spot

            CardView(
                face: nil,
                isSelected: isSelected,
                isTarget: destination != nil,
                targetLabel: destination?.label
            )
            .frame(width: place.size.width, height: place.size.height)
            .contentShape(Rectangle())
            .onTapGesture { onTap(tapSpot) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(CardNames.label(for: spot, in: table))
            .accessibilityIdentifier("pile.draw")
            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
            .modifier(
                CardAccessibilityActions(
                    spot: spot,
                    table: table,
                    deriver: deriver,
                    onDirectMove: onDirectMove
                )
            )
            .rotationEffect(.degrees(place.rotation))
            .position(place.center)
            .zIndex(place.z)
        }
    }

    @ViewBuilder
    private var heldCard: some View {
        if let held = game.held, let place = layout.placement(of: .held) {
            let isSelected = selection.contains(.held)
            let destination = targets[.held]

            CardView(
                face: held,
                isSelected: isSelected,
                isTarget: destination != nil,
                targetLabel: destination?.label
            )
            .frame(width: place.size.width, height: place.size.height)
            .contentShape(Rectangle())
            .onTapGesture { onTap(.held) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(CardNames.label(for: .held, in: table))
            .accessibilityIdentifier("held")
            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
            .modifier(
                CardAccessibilityActions(
                    spot: .held,
                    table: table,
                    deriver: deriver,
                    onDirectMove: onDirectMove
                )
            )
            .rotationEffect(.degrees(place.rotation))
            .position(place.center)
            .zIndex(place.z)
        }
    }

    @ViewBuilder
    private var discardCard: some View {
        if let place = layout.placement(of: .discard) {
            let spot = TableSpot.card(.discard)
            let isSelected = selection.contains(spot)
            let destination = targets[spot]

            Group {
                if let discard = game.discard {
                    CardView(
                        face: discard,
                        isSelected: isSelected,
                        isTarget: destination != nil,
                        isLocked: game.discardLocked,
                        targetLabel: destination?.label
                    )
                } else {
                    CardView(
                        face: nil,
                        isSelected: false,
                        isTarget: destination != nil,
                        isBurned: true,
                        targetLabel: destination?.label
                    )
                }
            }
            .frame(width: place.size.width, height: place.size.height)
            .contentShape(Rectangle())
            .onTapGesture {
                if game.discard != nil || destination != nil {
                    onTap(spot)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(CardNames.label(for: spot, in: table))
            .accessibilityIdentifier("pile.discard")
            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
            .modifier(
                CardAccessibilityActions(
                    spot: spot,
                    table: table,
                    deriver: deriver,
                    onDirectMove: onDirectMove
                )
            )
            .rotationEffect(.degrees(place.rotation))
            .position(place.center)
            .zIndex(place.z)
        }
    }
}
