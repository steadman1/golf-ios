import GolfCore
import GolfDesign
import SwiftUI

/// Draws one card slot face up, face down, burned, locked, or peeked (C1 §2.2–§2.10).
public struct CardView: View {
    private let face: Card?
    private let isSelected: Bool
    private let isTarget: Bool
    private let isLocked: Bool
    private let isBurned: Bool
    private let isPeeked: Bool
    private let targetLabel: String?

    @Environment(\.theme) private var theme
    @Environment(\.palette) private var palette
    @Environment(\.unit) private var unit

    public init(face: Card?, isSelected: Bool, isTarget: Bool) {
        self.face = face
        self.isSelected = isSelected
        self.isTarget = isTarget
        self.isLocked = false
        self.isBurned = false
        self.isPeeked = false
        self.targetLabel = nil
    }

    init(
        face: Card?,
        isSelected: Bool,
        isTarget: Bool,
        isLocked: Bool = false,
        isBurned: Bool = false,
        isPeeked: Bool = false,
        targetLabel: String? = nil
    ) {
        self.face = face
        self.isSelected = isSelected
        self.isTarget = isTarget
        self.isLocked = isLocked
        self.isBurned = isBurned
        self.isPeeked = isPeeked
        self.targetLabel = targetLabel
    }

    public var body: some View {
        let radius = Unit.rem(1.6, unit: unit)
        ZStack {
            cardContent(radius: radius)
            selectionAndTargetOverlays(radius: radius)
            if isLocked {
                StickerIcon(
                    "lock.fill",
                    size: 30,
                    idle: false,
                    fill: theme.black,
                    stroke: theme.paper
                )
            }
            if isPeeked {
                VStack {
                    HStack {
                        StickerIcon(
                            "eye.fill",
                            size: 22,
                            idle: false,
                            fill: theme.fw,
                            stroke: theme.paper
                        )
                        .offset(x: -Unit.rem(0.9, unit: unit), y: -Unit.rem(0.9, unit: unit))
                        Spacer(minLength: 0)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
    }

    @ViewBuilder
    private func cardContent(radius: CGFloat) -> some View {
        if isBurned {
            if !isTarget {
                RoundedRectangle(cornerRadius: Unit.rem(1.2, unit: unit))
                    .stroke(
                        theme.onBg2.opacity(0.7),
                        style: StrokeStyle(
                            lineWidth: Unit.rem(0.35, unit: unit),
                            dash: [Unit.rem(0.8, unit: unit), Unit.rem(0.6, unit: unit)]
                        )
                    )
            }
        } else if let face {
            faceView(face, radius: radius)
                .opacity(isPeeked ? 0.72 : 1)
        } else {
            Image(CardArt.back(theme: theme.id.rawValue), bundle: .main)
                .resizable()
                .clipShape(RoundedRectangle(cornerRadius: radius))
                .background(
                    RoundedRectangle(cornerRadius: radius)
                        .fill(theme.fw)
                )
        }
    }

    private func faceView(_ card: Card, radius: CGFloat) -> some View {
        let inkColor = card.suit.isRed ? theme.red : theme.black
        let suitSymbol = Self.suitSymbol(card.suit)
        let isUnderlined = card.label == "6" || card.label == "9"

        return ZStack {
            RoundedRectangle(cornerRadius: radius)
                .fill(theme.paper)
            Image(CardArt.face(of: card.suit, theme: theme.id.rawValue), bundle: .main)
                .resizable()
                .clipShape(RoundedRectangle(cornerRadius: radius))

            VStack {
                HStack {
                    corner(
                        label: card.label,
                        suitSymbol: suitSymbol,
                        color: inkColor,
                        underlined: isUnderlined
                    )
                    .rotationEffect(.degrees(1.4))
                    Spacer(minLength: 0)
                }
                Spacer(minLength: 0)
                HStack {
                    Spacer(minLength: 0)
                    corner(
                        label: card.label,
                        suitSymbol: suitSymbol,
                        color: inkColor,
                        underlined: isUnderlined
                    )
                    .rotationEffect(.degrees(181.4))
                }
            }
            .padding(.vertical, Unit.rem(1.1, unit: unit))
            .padding(.horizontal, Unit.rem(0.7, unit: unit))
        }
    }

    private func corner(
        label: String,
        suitSymbol: String,
        color: Color,
        underlined: Bool
    ) -> some View {
        VStack(spacing: Unit.rem(0.35, unit: unit)) {
            Text(label)
                .font(Typography.rounded(size: Unit.rem(1.94, unit: unit), weight: .bold))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if underlined {
                RoundedRectangle(cornerRadius: Unit.rem(0.1, unit: unit))
                    .fill(color)
                    .frame(width: Unit.rem(1.4, unit: unit), height: Unit.rem(0.18, unit: unit))
            }
            StickerIcon(
                suitSymbol,
                size: 15.5,
                flat: true,
                ink: true,
                idle: false,
                fill: color
            )
        }
        .frame(width: Unit.rem(2.2, unit: unit))
    }

    @ViewBuilder
    private func selectionAndTargetOverlays(radius: CGFloat) -> some View {
        if isSelected {
            RoundedRectangle(cornerRadius: Unit.rem(2.0, unit: unit))
                .stroke(
                    palette.c,
                    style: StrokeStyle(
                        lineWidth: Unit.rem(0.4, unit: unit),
                        dash: [Unit.rem(0.9, unit: unit), Unit.rem(0.6, unit: unit)]
                    )
                )
                .padding(-Unit.rem(0.4, unit: unit))
        }
        if isTarget {
            ZStack {
                RoundedRectangle(cornerRadius: Unit.rem(2.2, unit: unit))
                    .fill(palette.c.opacity(0.14))
                    .overlay(
                        RoundedRectangle(cornerRadius: Unit.rem(2.2, unit: unit))
                            .stroke(
                                palette.c,
                                style: StrokeStyle(
                                    lineWidth: Unit.rem(0.4, unit: unit),
                                    dash: [Unit.rem(0.9, unit: unit), Unit.rem(0.6, unit: unit)]
                                )
                            )
                    )
                    .padding(-Unit.rem(0.5, unit: unit))

                if let targetLabel, !targetLabel.isEmpty {
                    Text(targetLabel)
                        .font(Typography.seurat(size: Unit.rem(1.2, unit: unit)))
                        .foregroundStyle(theme.paper)
                        .multilineTextAlignment(.center)
                        .padding(.vertical, Unit.rem(0.25, unit: unit))
                        .padding(.horizontal, Unit.rem(0.7, unit: unit))
                        .background(
                            Capsule().fill(palette.c)
                        )
                }
            }
        }
    }

    private static func suitSymbol(_ suit: Suit) -> String {
        switch suit {
        case .spades: "suit.spade.fill"
        case .hearts: "suit.heart.fill"
        case .diamonds: "suit.diamond.fill"
        case .clubs: "suit.club.fill"
        case .unknown: "suit.spade.fill"
        }
    }
}
