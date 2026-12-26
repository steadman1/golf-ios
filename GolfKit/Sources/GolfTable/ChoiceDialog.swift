import GolfCore
import GolfDesign
import SwiftUI

/// Modal dialogs for Beggars rank guesses and Fantastic 4 column choices (C1 §10.8, C2 §1.8).
struct ChoiceDialog: View {
    let choice: TableChoice
    let isBusy: Bool
    let onGuess: (Int, Bool) async -> Bool
    let onArrange: ([Int]?) -> Void

    @State private var saveChoice = false
    @Environment(\.theme) private var theme
    @Environment(\.unit) private var unit

    private static let rankLabels = [
        "A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K",
    ]

    private static let columnOptions: [(pair: [Int], label: String, id: String)] = [
        ([0, 1], "Columns 1 + 2", "choice.columns.0-1"),
        ([0, 2], "Columns 1 + 3", "choice.columns.0-2"),
        ([1, 2], "Columns 2 + 3", "choice.columns.1-2"),
    ]

    var body: some View {
        let modalPalette = Palette.player(4, in: theme)
        ZStack {
            theme.scrim
                .ignoresSafeArea()

            VStack(spacing: Unit.rem(1.2, unit: unit)) {
                switch choice {
                case .guess(let row, let column):
                    guessContent(row: row, column: column, modalPalette: modalPalette)
                case .arrange(let pairs):
                    arrangeContent(pairs: pairs)
                }
            }
            .padding(Unit.rem(1.6, unit: unit))
            .frame(maxWidth: Unit.rem(37.0, unit: unit))
            .background(
                RoundedRectangle(cornerRadius: Unit.rem(2.4, unit: unit))
                    .fill(modalPalette.c2)
                    .overlay(
                        RoundedRectangle(cornerRadius: Unit.rem(2.4, unit: unit))
                            .stroke(modalPalette.c, lineWidth: Unit.rem(0.4, unit: unit))
                    )
            )
            .padding(.horizontal, Unit.rem(1.6, unit: unit))
            .golfPalette(modalPalette)
        }
        .zIndex(100)
        .accessibilityAddTraits(.isModal)
    }

    @ViewBuilder
    private func guessContent(row: Int, column: Int, modalPalette: Palette) -> some View {
        Text("Beggars Will be Choosers")
            .font(Typography.seurat(size: Unit.rem(2.2, unit: unit)))
            .foregroundStyle(modalPalette.ct)
            .multilineTextAlignment(.center)

        Text("Guess the hidden card in row \(row), column \(column).")
            .font(Typography.seurat(size: Unit.rem(1.5, unit: unit)))
            .foregroundStyle(modalPalette.ct)
            .multilineTextAlignment(.center)

        let columns = Array(
            repeating: GridItem(.flexible(), spacing: Unit.rem(0.6, unit: unit)),
            count: 5
        )
        LazyVGrid(columns: columns, spacing: Unit.rem(0.6, unit: unit)) {
            ForEach(Array(Self.rankLabels.enumerated()), id: \.offset) { index, label in
                let rank = index + 1
                Button {
                    let shouldSave = saveChoice
                    Task {
                        let accepted = await onGuess(rank, shouldSave)
                        if accepted {
                            saveChoice = false
                        }
                    }
                } label: {
                    StickerText(
                        label,
                        idle: false,
                        fontSizeRem: 3.4,
                        useRoundedFont: true,
                        strokeWidthRem: 0.7,
                        fill: modalPalette.c,
                        strokeColor: theme.paper
                    )
                    .frame(maxWidth: .infinity, minHeight: Unit.rem(5.0, unit: unit))
                }
                .buttonStyle(.plain)
                .disabled(isBusy)
                .accessibilityLabel("Guess \(label)")
                .accessibilityIdentifier("choice.rank.\(rank)")
            }
        }

        Button {
            saveChoice.toggle()
        } label: {
            HStack(spacing: Unit.rem(0.8, unit: unit)) {
                StickerIcon(
                    "checkmark.circle.fill",
                    size: 24,
                    idle: false,
                    tilt: -6,
                    fill: modalPalette.c,
                    stroke: theme.paper
                )
                Text("Save choice and don't show again")
                    .font(Typography.seurat(size: Unit.rem(1.4, unit: unit)))
                    .foregroundStyle(modalPalette.ct)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Text(saveChoice ? "On" : "Off")
                    .font(Typography.seurat(size: Unit.rem(1.3, unit: unit)))
                    .foregroundStyle(theme.paper)
                    .padding(.vertical, Unit.rem(0.3, unit: unit))
                    .padding(.horizontal, Unit.rem(0.8, unit: unit))
                    .background(
                        Capsule().fill(modalPalette.c.opacity(saveChoice ? 1 : 0.45))
                    )
            }
            .padding(Unit.rem(0.9, unit: unit))
            .background(
                RoundedRectangle(cornerRadius: Unit.rem(1.6, unit: unit))
                    .fill(modalPalette.c2)
                    .overlay(
                        RoundedRectangle(cornerRadius: Unit.rem(1.6, unit: unit))
                            .stroke(modalPalette.c, lineWidth: Unit.rem(0.3, unit: unit))
                    )
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Save choice and don't show again")
        .accessibilityValue(saveChoice ? "On" : "Off")
        .accessibilityIdentifier("choice.save")

        Text(
            saveChoice
                ? "The rank you pick now is guessed for you for the rest of this game."
                : "Just for this game."
        )
        .font(Typography.seurat(size: Unit.rem(1.3, unit: unit)))
        .foregroundStyle(modalPalette.ct.opacity(0.85))
        .multilineTextAlignment(.center)
    }

    @ViewBuilder
    private func arrangeContent(pairs: [[Int]]) -> some View {
        let modalPalette = Palette.player(4, in: theme)
        Text("Fantastic 4")
            .font(Typography.seurat(size: Unit.rem(2.2, unit: unit)))
            .foregroundStyle(modalPalette.ct)
            .multilineTextAlignment(.center)

        Text(
            "Choose two columns for the four matching cards, or keep your layout."
                + " Hidden cards stay hidden."
        )
        .font(Typography.seurat(size: Unit.rem(1.5, unit: unit)))
        .foregroundStyle(modalPalette.ct)
        .multilineTextAlignment(.center)

        VStack(spacing: Unit.rem(0.6, unit: unit)) {
            ForEach(Self.columnOptions, id: \.id) { option in
                let isEnabled = pairs.contains(option.pair) && !isBusy
                StickerButton(btn: option.label, disabled: !isEnabled) {
                    onArrange(option.pair)
                }
                .accessibilityIdentifier(option.id)
            }
        }

        StickerButton(btn: "Keep layout", disabled: isBusy) {
            onArrange(nil)
        }
        .golfPalette(.fw(in: theme))
        .accessibilityIdentifier("choice.keepLayout")
    }
}
