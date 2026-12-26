import Foundation
import GolfCore
import Testing

@Suite struct TableLayoutTests {
    private let phone = TableLayout(
        size: CGSize(width: 402, height: 874),
        insets: SafeInsets(top: 0, bottom: 0),
        drawCount: 40
    )

    @Test func myFirstCardLiesWhereTheWebPutsIt() throws {
        // u = min(402/402, 874/880) = 0.99318; board 40.2 rem = 399.26 pt, so it starts at 1.37 pt.
        let slot = try #require(phone.placement(of: .slot(.mine, 0)))
        #expect(abs(slot.center.x - (1.37 + 15.745 * 9.9318)) < 0.1)
        #expect(slot.rotation == -0.6)
        #expect(abs(slot.size.width - 8.822 * 9.9318) < 0.01)
    }

    @Test func theFreeHeightIsSharedAboveAndBelowThePiles() throws {
        let theirHand = try #require(phone.placement(of: .hand(.theirs)))
        let drawLabel = try #require(phone.placement(of: .drawLabel))
        let drawCard = try #require(phone.placement(of: .draw))
        let mySide = try #require(phone.placement(of: .sideColumn(.mine)))

        let theirBottom = theirHand.center.y + theirHand.size.height / 2
        let pilesTop = drawLabel.center.y - drawLabel.size.height / 2
        let pilesBottom = drawCard.center.y + (8.95 * 10 * phone.unit) / 2
        let bottomTop = mySide.center.y - mySide.size.height / 2

        let gapAbove = pilesTop - theirBottom
        let gapBelow = bottomTop - pilesBottom
        #expect(gapAbove > 0)
        #expect(abs(gapAbove - gapBelow) < 0.1)
    }

    @Test func theHomeBarOnlyCountsPastTwoRem() throws {
        let lowInset = TableLayout(
            size: CGSize(width: 402, height: 874),
            insets: SafeInsets(top: 0, bottom: 19),
            drawCount: 40
        )
        let highInset = TableLayout(
            size: CGSize(width: 402, height: 874),
            insets: SafeInsets(top: 0, bottom: 34),
            drawCount: 40
        )
        let baseRules = try #require(phone.placement(of: .rules(.mine)))
        let lowRules = try #require(lowInset.placement(of: .rules(.mine)))
        let highRules = try #require(highInset.placement(of: .rules(.mine)))

        #expect(abs(lowRules.size.height - baseRules.size.height) < 0.01)
        let expectedExtra = 34.0 - 2.0 * 10.0 * highInset.unit
        #expect(abs((highRules.size.height - baseRules.size.height) - expectedExtra) < 0.05)
    }

    @Test func theDiscardsStepLeftAsTheCountLosesADigit() throws {
        let threeDigits = TableLayout(
            size: CGSize(width: 402, height: 874),
            insets: SafeInsets(top: 0, bottom: 0),
            drawCount: 100
        )
        let twoDigits = TableLayout(
            size: CGSize(width: 402, height: 874),
            insets: SafeInsets(top: 0, bottom: 0),
            drawCount: 99
        )
        let oneDigit = TableLayout(
            size: CGSize(width: 402, height: 874),
            insets: SafeInsets(top: 0, bottom: 0),
            drawCount: 9
        )

        let x3 = try #require(threeDigits.placement(of: .discard)).center.x
        let x2 = try #require(twoDigits.placement(of: .discard)).center.x
        let x1 = try #require(oneDigit.placement(of: .discard)).center.x

        #expect(x3 > x2)
        #expect(x2 > x1)
        #expect(abs((x3 - x2) - (21.31 - 20.79) * 10 * phone.unit) < 0.05)
        #expect(abs((x2 - x1) - (20.79 - 20.30) * 10 * phone.unit) < 0.05)
    }

    @Test(arguments: [
        (375.0, 667.0),
        (402.0, 874.0),
        (440.0, 956.0),
        (820.0, 1180.0),
    ])
    func nothingOverlapsOrLeavesTheScreen(width: Double, height: Double) throws {
        let layout = TableLayout(
            size: CGSize(width: width, height: height),
            insets: SafeInsets(top: 0, bottom: 0),
            drawCount: 40
        )
        let screen = CGRect(x: 0, y: 0, width: width, height: height)

        func bounds(of placement: Placement) -> CGRect {
            let radians = abs(placement.rotation) * .pi / 180
            let boundW =
                placement.size.width * cos(radians) + placement.size.height * sin(radians)
            let boundH =
                placement.size.width * sin(radians) + placement.size.height * cos(radians)
            return CGRect(
                x: placement.center.x - boundW / 2,
                y: placement.center.y - boundH / 2,
                width: boundW,
                height: boundH
            )
        }

        let parts: [TablePart] =
            (0..<6).map { .slot(.mine, $0) }
            + (0..<6).map { .slot(.theirs, $0) }
            + [
                .draw, .held, .discard,
                .rules(.mine), .rules(.theirs),
                .score(.mine), .score(.theirs),
            ]
        for part in parts {
            let rect = bounds(of: try #require(layout.placement(of: part)))
            #expect(rect.minX >= screen.minX - 0.5)
            #expect(rect.minY >= screen.minY - 0.5)
            #expect(rect.maxX <= screen.maxX + 0.5)
            #expect(rect.maxY <= screen.maxY + 0.5)
        }

        let theirHandRect = bounds(of: try #require(layout.placement(of: .hand(.theirs))))
        let myHandRect = bounds(of: try #require(layout.placement(of: .hand(.mine))))
        let drawRect = bounds(of: try #require(layout.placement(of: .draw)))
        let discardRect = bounds(of: try #require(layout.placement(of: .discard)))
        let theirPromptRect = bounds(of: try #require(layout.placement(of: .prompt(.theirs))))
        let myPromptRect = bounds(of: try #require(layout.placement(of: .prompt(.mine))))

        #expect(!theirHandRect.intersects(drawRect))
        #expect(!theirHandRect.intersects(discardRect))
        #expect(!myHandRect.intersects(drawRect))
        #expect(!myHandRect.intersects(discardRect))
        #expect(!theirHandRect.intersects(myHandRect))
        #expect(theirPromptRect.minX >= screen.minX - 0.5)
        #expect(theirPromptRect.maxX <= screen.maxX + 0.5)
        #expect(!theirPromptRect.intersects(theirHandRect))
        #expect(myPromptRect.minX >= screen.minX - 0.5)
        #expect(myPromptRect.maxX <= screen.maxX + 0.5)
    }

    @Test func aPointFindsTheTopmostCard() throws {
        let draw = try #require(phone.placement(of: .draw))
        let held = try #require(phone.placement(of: .held))
        let mySlot = try #require(phone.placement(of: .slot(.mine, 2)))
        let theirSlot = try #require(phone.placement(of: .slot(.theirs, 4)))

        #expect(phone.spot(at: held.center, viewer: 0, opponent: 1, isHolding: true) == .held)
        #expect(phone.spot(at: draw.center, viewer: 0, opponent: 1, isHolding: true) == .held)
        #expect(
            phone.spot(at: draw.center, viewer: 0, opponent: 1, isHolding: false)
                == .card(.draw)
        )
        #expect(
            phone.spot(at: mySlot.center, viewer: 1, opponent: 0, isHolding: false)
                == .card(.hand(player: 1, index: 2))
        )
        #expect(
            phone.spot(at: theirSlot.center, viewer: 1, opponent: 0, isHolding: false)
                == .card(.hand(player: 0, index: 4))
        )

        // Between two horizontally adjacent cards (gap is 0.8 rem).
        let slot0 = try #require(phone.placement(of: .slot(.mine, 0)))
        let slot1 = try #require(phone.placement(of: .slot(.mine, 1)))
        let midpoint = CGPoint(x: (slot0.center.x + slot1.center.x) / 2, y: slot0.center.y)
        #expect(phone.spot(at: midpoint, viewer: 0, opponent: 1, isHolding: false) == nil)
    }
}
