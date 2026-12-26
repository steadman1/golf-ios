import GolfCore
import GolfDesign
import SwiftUI

/// The callout pill showing what to do next (C1 §8.2).
struct PromptView: View {
    let prompt: TablePrompt
    let seat: Int
    let layout: TableLayout

    @Environment(\.theme) private var theme
    @Environment(\.unit) private var unit

    var body: some View {
        if let place = layout.placement(of: .prompt(prompt.side)) {
            let seatPalette = Palette.seat(seat % 8, in: theme)
            Text(prompt.text)
                .font(Typography.seurat(size: Unit.rem(1.4, unit: unit)))
                .foregroundStyle(theme.paper)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .padding(.vertical, Unit.rem(0.5, unit: unit))
                .padding(.horizontal, Unit.rem(1.2, unit: unit))
                .background(
                    RoundedRectangle(cornerRadius: Unit.rem(1.6, unit: unit))
                        .fill(seatPalette.c)
                )
                .frame(maxWidth: Unit.rem(38.0, unit: unit))
                .accessibilityIdentifier("prompt")
                .accessibilityLabel(prompt.text)
                .position(place.center)
                .zIndex(place.z)
                .allowsHitTesting(false)
        }
    }
}
