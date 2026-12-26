import GolfCore
import GolfDesign
import SwiftUI

/// Renders the six cards of one hand (either `.mine` or `.theirs`).
struct HandView: View {
    let side: TableSide
    let seat: Int
    let slots: [Slot]
    let table: TableSnapshot
    let layout: TableLayout
    let selection: [TableSpot]
    let targets: [TableSpot: Destination]
    let deriver: MoveDeriver
    let onTap: (TableSpot) -> Void
    let onDirectMove: (Move) -> Void

    var body: some View {
        ForEach(0..<min(slots.count, TableSnapshot.handSize), id: \.self) { index in
            if let place = layout.placement(of: .slot(side, index)) {
                let slot = slots[index]
                let spot = TableSpot.card(.hand(player: seat, index: index))
                let isSelected = selection.contains(spot)
                let destination = targets[spot]
                let cardFace = displayedFace(for: slot)
                let isPeeked = !slot.fog && !slot.visible && slot.peeked != nil
                let isLocked = !slot.fog && slot.locked
                let isBurned = !slot.fog && slot.burned
                let identifier = side == .mine ? "card.mine.\(index)" : "card.theirs.\(index)"

                CardView(
                    face: cardFace,
                    isSelected: isSelected,
                    isTarget: destination != nil,
                    isLocked: isLocked,
                    isBurned: isBurned,
                    isPeeked: isPeeked,
                    targetLabel: destination?.label
                )
                .frame(width: place.size.width, height: place.size.height)
                .contentShape(Rectangle())
                .onTapGesture { onTap(spot) }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(CardNames.label(for: spot, in: table))
                .accessibilityIdentifier(identifier)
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
            }
        }
    }

    private func displayedFace(for slot: Slot) -> Card? {
        if slot.fog || slot.burned {
            return nil
        }
        if slot.visible {
            return slot.card
        }
        return slot.peeked
    }
}

struct CardAccessibilityActions: ViewModifier {
    let spot: TableSpot
    let table: TableSnapshot
    let deriver: MoveDeriver
    let onDirectMove: (Move) -> Void

    func body(content: Content) -> some View {
        let flipMove = deriver.flip(at: spot)
        let destinations = deriver.destinations(from: spot)
        content.accessibilityActions {
            if let flipMove {
                Button("Flip") {
                    onDirectMove(flipMove)
                }
            }
            ForEach(Array(destinations.enumerated()), id: \.offset) { _, dest in
                let targetName = CardNames.label(for: dest.spot, in: table)
                Button("\(dest.label), \(targetName)") {
                    onDirectMove(dest.move)
                }
            }
        }
    }
}
