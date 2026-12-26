import GolfCore
import GolfDesign
import SwiftUI

/// Side action buttons beside the go-fish and discard piles (C1 §1.9, §8.3).
struct ActionButtons: View {
    let deriver: MoveDeriver
    let selection: [TableSpot]
    let isSending: Bool
    let layout: TableLayout
    let onPress: (TableAction) -> Void

    @Environment(\.theme) private var theme
    @Environment(\.palette) private var palette
    @Environment(\.unit) private var unit

    private static let leftActions: [TableAction] = [.flip, .draw]
    private static let rightActions: [TableAction] = [.swap, .discard, .endTurn]

    var body: some View {
        ZStack {
            if let left = layout.placement(of: .leftActions) {
                actionColumn(Self.leftActions)
                    .position(left.center)
                    .zIndex(left.z)
            }
            if let right = layout.placement(of: .rightActions) {
                actionColumn(Self.rightActions)
                    .position(right.center)
                    .zIndex(right.z)
            }
        }
    }

    @ViewBuilder
    private func actionColumn(_ actions: [TableAction]) -> some View {
        let visible =
            isSending
            ? []
            : actions.filter { deriver.move(for: $0, selection: selection) != nil }

        if !visible.isEmpty {
            VStack(spacing: Unit.rem(0.4, unit: unit)) {
                ForEach(visible, id: \.self) { action in
                    Button {
                        onPress(action)
                    } label: {
                        VStack(spacing: Unit.rem(0.2, unit: unit)) {
                            StickerIcon(
                                action.symbol,
                                size: 24,
                                sw: 3.4,
                                idle: false,
                                fill: palette.c,
                                stroke: theme.paper
                            )
                            Text(action.label)
                                .font(Typography.seurat(size: Unit.rem(1.3, unit: unit)))
                                .foregroundStyle(palette.ct)
                                .lineLimit(1)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(action.label)
                    .accessibilityIdentifier("action.\(action.rawValue)")
                }
            }
        }
    }
}
