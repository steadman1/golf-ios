import Foundation

#if canImport(CoreGraphics)
    import CoreGraphics
#endif

/// Which hand on screen; not a seat.
public enum TableSide: Hashable, Sendable {
    case mine
    case theirs
}

/// Something on the table that can be tapped. The drawn card is not a `CardRef`:
/// no move names it.
public enum TableSpot: Hashable, Sendable {
    case card(CardRef)
    case held
}

/// A region or card slot on the phone table.
public enum TablePart: Hashable, Sendable {
    case slot(TableSide, Int)
    case under
    case draw
    case held
    case discard
    case hand(TableSide)
    case rules(TableSide)
    case score(TableSide)
    case sideColumn(TableSide)
    case drawLabel
    case discardLabel
    case leftActions
    case rightActions
    case prompt(TableSide)
}

/// In points, from the screen's top left. `rotation` is clockwise degrees.
public struct Placement: Equatable, Sendable {
    public let center: CGPoint
    public let size: CGSize
    public let rotation: Double
    public let z: Double

    public init(center: CGPoint, size: CGSize, rotation: Double = 0, z: Double = 0) {
        self.center = center
        self.size = size
        self.rotation = rotation
        self.z = z
    }
}

/// Top and bottom safe-area insets in points.
public struct SafeInsets: Equatable, Sendable {
    public let top: Double
    public let bottom: Double

    public init(top: Double, bottom: Double) {
        self.top = top
        self.bottom = bottom
    }
}

/// Phone table layout in points, ported from C1 §1.2–§1.9.
public struct TableLayout: Equatable, Sendable {
    public let unit: Double

    private let size: CGSize
    private let insets: SafeInsets
    private let drawCount: Int

    private static let boardWidthRem: Double = 40.2
    private static let handWidthRem: Double = 28.066
    private static let handHeightRem: Double = 25.4
    private static let sideWidthRem: Double = 9.734
    private static let slotWidthRem: Double = 8.822
    private static let slotHeightRem: Double = 12.3
    private static let slotStepXRem: Double = 9.622
    private static let slotStepYRem: Double = 13.1
    private static let gapRem: Double = 0.8
    private static let rulesHeightRem: Double = 6.88 + 0.8
    private static let scoreHeightRem: Double = 10.71 + 2.6
    private static let topBlockHeightRem: Double = 33.88
    private static let pilesLabelHeightRem: Double = 1.2
    private static let pilesAreaWidthRem: Double = 12.39
    private static let pilesAreaHeightRem: Double = 8.95
    private static let pilesBlockHeightRem: Double = 10.95
    private static let bottomBlockHeightRem: Double = 34.93
    private static let drawAreaLeftRem: Double = 6.31
    private static let leftActionsCenterXRem: Double = 2.66
    private static let rightActionsOutRem: Double = 3.2
    private static let actionsWidthRem: Double = 5.0
    private static let promptHeightRem: Double = 3.0

    private static let myTilts: [Double] = [-0.6, 0.6, -0.4, -0.8, -0.4, 0.5]
    private static let theirTilts: [Double] = [-0.4, 0.6, -0.4, -0.8, -0.4, 0.5]

    public init(size: CGSize, insets: SafeInsets, drawCount: Int) {
        self.size = size
        self.insets = insets
        self.drawCount = drawCount
        self.unit = Unit.table(width: size.width, height: size.height)
    }

    public func placement(of part: TablePart) -> Placement? {
        switch part {
        case .slot(let side, let index):
            return slotPlacement(side: side, index: index)
        case .under:
            return Placement(
                center: drawAreaCenter,
                size: slotSize,
                rotation: 97,
                z: 0
            )
        case .draw:
            return Placement(
                center: drawAreaCenter,
                size: slotSize,
                rotation: 84,
                z: 1
            )
        case .held:
            return Placement(
                center: CGPoint(
                    x: drawAreaCenter.x - rem(0.389),
                    y: drawAreaCenter.y - rem(0.45)
                ),
                size: slotSize,
                rotation: 88,
                z: 2
            )
        case .discard:
            return Placement(
                center: discardAreaCenter,
                size: slotSize,
                rotation: 90.6,
                z: 1
            )
        case .hand(let side):
            return handPlacement(side: side)
        case .rules(let side):
            return rulesPlacement(side: side)
        case .score(let side):
            return scorePlacement(side: side)
        case .sideColumn(let side):
            return sideColumnPlacement(side: side)
        case .drawLabel:
            return Placement(
                center: CGPoint(x: drawAreaCenter.x, y: pilesTop + rem(Self.pilesLabelHeightRem) / 2),
                size: CGSize(width: rem(Self.pilesAreaWidthRem), height: rem(Self.pilesLabelHeightRem)),
                rotation: 0,
                z: 0
            )
        case .discardLabel:
            return Placement(
                center: CGPoint(
                    x: discardAreaCenter.x,
                    y: pilesTop + rem(Self.pilesLabelHeightRem) / 2
                ),
                size: CGSize(width: rem(Self.pilesAreaWidthRem), height: rem(Self.pilesLabelHeightRem)),
                rotation: 0,
                z: 0
            )
        case .leftActions:
            return Placement(
                center: CGPoint(x: boardLeft + rem(Self.leftActionsCenterXRem), y: pilesAreaCenterY),
                size: CGSize(width: rem(Self.actionsWidthRem), height: rem(Self.pilesAreaHeightRem)),
                rotation: 0,
                z: 5
            )
        case .rightActions:
            let rightEdge = boardLeft + rem(discardAreaLeftRem + Self.pilesAreaWidthRem)
            return Placement(
                center: CGPoint(x: rightEdge + rem(Self.rightActionsOutRem), y: pilesAreaCenterY),
                size: CGSize(width: rem(Self.actionsWidthRem), height: rem(Self.pilesAreaHeightRem)),
                rotation: 0,
                z: 5
            )
        case .prompt(let side):
            return promptPlacement(side: side)
        }
    }

    /// The card under a point, topmost first. `.draw` also covers the held card.
    public func spot(
        at point: CGPoint,
        viewer: Int,
        opponent: Int,
        isHolding: Bool
    ) -> TableSpot? {
        var candidates: [(part: TablePart, spot: TableSpot)] = []
        if isHolding {
            candidates.append((.held, .held))
            candidates.append((.draw, .held))
        } else {
            candidates.append((.draw, .card(.draw)))
        }
        candidates.append((.discard, .card(.discard)))
        for index in 0..<6 {
            candidates.append((.slot(.mine, index), .card(.hand(player: viewer, index: index))))
        }
        for index in 0..<6 {
            candidates.append(
                (.slot(.theirs, index), .card(.hand(player: opponent, index: index)))
            )
        }

        let ordered = candidates.compactMap { entry -> (Placement, TableSpot)? in
            guard let place = placement(of: entry.part) else { return nil }
            return (place, entry.spot)
        }.sorted { lhs, rhs in
            lhs.0.z > rhs.0.z
        }

        for (place, spot) in ordered {
            if contains(point, in: place) {
                return spot
            }
        }
        return nil
    }
}

extension TableLayout {
    // MARK: - Layout geometry

    private func rem(_ value: Double) -> Double {
        Double(Unit.rem(value, unit: unit))
    }

    private var boardLeft: Double {
        (Double(size.width) - rem(Self.boardWidthRem)) / 2
    }

    private var homeBar: Double {
        max(0, insets.bottom - rem(2))
    }

    private var topBlockHeight: Double {
        rem(Self.topBlockHeightRem) + insets.top
    }

    private var pilesBlockHeight: Double {
        rem(Self.pilesBlockHeightRem)
    }

    private var bottomBlockHeight: Double {
        rem(Self.bottomBlockHeightRem) + homeBar
    }

    private var freeHeight: Double {
        max(0, Double(size.height) - topBlockHeight - pilesBlockHeight - bottomBlockHeight)
    }

    private var pilesTop: Double {
        topBlockHeight + freeHeight / 2
    }

    private var pilesAreaCenterY: Double {
        pilesTop + rem(Self.pilesLabelHeightRem + Self.gapRem) + rem(Self.pilesAreaHeightRem) / 2
    }

    private var bottomTop: Double {
        pilesTop + pilesBlockHeight + freeHeight / 2
    }

    private var bottomBottom: Double {
        bottomTop + bottomBlockHeight
    }

    private var slotSize: CGSize {
        CGSize(width: rem(Self.slotWidthRem), height: rem(Self.slotHeightRem))
    }

    private var discardAreaLeftRem: Double {
        if drawCount >= 100 {
            return 21.31
        }
        if drawCount >= 10 {
            return 20.79
        }
        return 20.30
    }

    private var drawAreaCenter: CGPoint {
        CGPoint(
            x: boardLeft + rem(Self.drawAreaLeftRem + Self.pilesAreaWidthRem / 2),
            y: pilesAreaCenterY
        )
    }

    private var discardAreaCenter: CGPoint {
        CGPoint(
            x: boardLeft + rem(discardAreaLeftRem + Self.pilesAreaWidthRem / 2),
            y: pilesAreaCenterY
        )
    }

    private func handOrigin(side: TableSide) -> CGPoint {
        switch side {
        case .theirs:
            let rulesBottom = rem(Self.rulesHeightRem) + insets.top
            return CGPoint(
                x: boardLeft + rem(0.8),
                y: rulesBottom + rem(Self.gapRem)
            )
        case .mine:
            let rulesTop = bottomBottom - (rem(Self.rulesHeightRem) + homeBar)
            return CGPoint(
                x: boardLeft + rem(11.334),
                y: rulesTop - rem(Self.gapRem) - rem(Self.handHeightRem)
            )
        }
    }

    private func handPlacement(side: TableSide) -> Placement {
        let origin = handOrigin(side: side)
        let width = rem(Self.handWidthRem)
        let height = rem(Self.handHeightRem)
        return Placement(
            center: CGPoint(x: origin.x + width / 2, y: origin.y + height / 2),
            size: CGSize(width: width, height: height),
            rotation: 0,
            z: 0
        )
    }

    private func slotPlacement(side: TableSide, index: Int) -> Placement? {
        guard (0..<6).contains(index) else { return nil }
        let origin = handOrigin(side: side)
        let column = index % 3
        let row = index / 3
        let centerX = origin.x + rem(Double(column) * Self.slotStepXRem + Self.slotWidthRem / 2)
        let centerY = origin.y + rem(Double(row) * Self.slotStepYRem + Self.slotHeightRem / 2)
        let tilt = side == .mine ? Self.myTilts[index] : Self.theirTilts[index]
        return Placement(
            center: CGPoint(x: centerX, y: centerY),
            size: slotSize,
            rotation: tilt,
            z: 0
        )
    }

    private func rulesPlacement(side: TableSide) -> Placement {
        let width = rem(Self.handWidthRem)
        switch side {
        case .theirs:
            let height = rem(Self.rulesHeightRem) + insets.top
            return Placement(
                center: CGPoint(x: boardLeft + rem(0.8) + width / 2, y: height / 2),
                size: CGSize(width: width, height: height),
                rotation: 0,
                z: 0
            )
        case .mine:
            let height = rem(Self.rulesHeightRem) + homeBar
            return Placement(
                center: CGPoint(
                    x: boardLeft + rem(11.334) + width / 2,
                    y: bottomBottom - height / 2
                ),
                size: CGSize(width: width, height: height),
                rotation: 0,
                z: 0
            )
        }
    }

    private func scorePlacement(side: TableSide) -> Placement {
        let width = rem(Self.sideWidthRem)
        switch side {
        case .theirs:
            let height = rem(Self.scoreHeightRem) + insets.top
            return Placement(
                center: CGPoint(x: boardLeft + rem(29.666) + width / 2, y: height / 2),
                size: CGSize(width: width, height: height),
                rotation: 0,
                z: 0
            )
        case .mine:
            let height = rem(Self.scoreHeightRem) + homeBar
            return Placement(
                center: CGPoint(
                    x: boardLeft + rem(0.8) + width / 2,
                    y: bottomBottom - height / 2
                ),
                size: CGSize(width: width, height: height),
                rotation: 0,
                z: 0
            )
        }
    }

    private func sideColumnPlacement(side: TableSide) -> Placement {
        let width = rem(Self.sideWidthRem)
        switch side {
        case .theirs:
            return Placement(
                center: CGPoint(x: boardLeft + rem(29.666) + width / 2, y: topBlockHeight / 2),
                size: CGSize(width: width, height: topBlockHeight),
                rotation: 0,
                z: 0
            )
        case .mine:
            return Placement(
                center: CGPoint(
                    x: boardLeft + rem(0.8) + width / 2,
                    y: bottomTop + bottomBlockHeight / 2
                ),
                size: CGSize(width: width, height: bottomBlockHeight),
                rotation: 0,
                z: 0
            )
        }
    }

    private func promptPlacement(side: TableSide) -> Placement {
        switch side {
        case .mine:
            let pilesBottom = pilesTop + pilesBlockHeight
            let myHandTop = handOrigin(side: .mine).y
            let centerY = (pilesBottom + myHandTop) / 2
            return Placement(
                center: CGPoint(
                    x: boardLeft + rem(Self.boardWidthRem) / 2,
                    y: centerY
                ),
                size: CGSize(width: rem(38.6), height: rem(Self.promptHeightRem)),
                rotation: 0,
                z: 10
            )
        case .theirs:
            let theirScoreBottom = rem(Self.scoreHeightRem) + insets.top
            let centerY = theirScoreBottom + rem(Self.gapRem) + rem(Self.promptHeightRem) / 2
            return Placement(
                center: CGPoint(
                    x: boardLeft + rem(29.666 + Self.sideWidthRem / 2),
                    y: centerY
                ),
                size: CGSize(width: rem(Self.sideWidthRem), height: rem(Self.promptHeightRem)),
                rotation: 0,
                z: 10
            )
        }
    }

    private func contains(_ point: CGPoint, in placement: Placement) -> Bool {
        let dx = Double(point.x - placement.center.x)
        let dy = Double(point.y - placement.center.y)
        let radians = -placement.rotation * .pi / 180
        let cosAngle = cos(radians)
        let sinAngle = sin(radians)
        let localX = dx * cosAngle - dy * sinAngle
        let localY = dx * sinAngle + dy * cosAngle
        return abs(localX) <= Double(placement.size.width) / 2
            && abs(localY) <= Double(placement.size.height) / 2
    }
}
