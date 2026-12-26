import Foundation
import GolfCore
import GolfTestSupport
import Testing

@Suite struct CardArtTests {
    private static let themes = ["golf", "pool", "poker", "night", "focus"]
    private static let suits: [Suit] = [.spades, .hearts, .diamonds, .clubs]

    @Test func backsMatchC1Section24() {
        #expect(CardArt.back(theme: "golf") == "card-back")
        #expect(CardArt.back(theme: "pool") == "card-back")
        #expect(CardArt.back(theme: "poker") == "card-back-poker")
        #expect(CardArt.back(theme: "night") == "card-back-night")
        #expect(CardArt.back(theme: "focus") == "card-back-focus")
    }

    @Test func facesMatchC1Section24() {
        #expect(CardArt.face(of: .spades, theme: "golf") == "card-face-black")
        #expect(CardArt.face(of: .clubs, theme: "pool") == "card-face-black")
        #expect(CardArt.face(of: .hearts, theme: "golf") == "card-face-red")
        #expect(CardArt.face(of: .diamonds, theme: "pool") == "card-face-red")

        #expect(CardArt.face(of: .spades, theme: "poker") == "card-face-black-dark")
        #expect(CardArt.face(of: .hearts, theme: "focus") == "card-face-red-dark")

        #expect(CardArt.face(of: .clubs, theme: "night") == "card-face-black-night")
        #expect(CardArt.face(of: .diamonds, theme: "night") == "card-face-red-night")
    }

    @Test func everyAssetNameExistsInCardsCatalog() throws {
        let cardsDir = try repositoryRoot().appendingPathComponent("Golf/Assets.xcassets/Cards")
        let fm = FileManager.default
        for theme in Self.themes {
            let backPath = cardsDir.appendingPathComponent("\(CardArt.back(theme: theme)).imageset")
            #expect(fm.fileExists(atPath: backPath.path), "Missing \(backPath.lastPathComponent)")
            for suit in Self.suits {
                let faceName = CardArt.face(of: suit, theme: theme)
                let facePath = cardsDir.appendingPathComponent("\(faceName).imageset")
                #expect(
                    fm.fileExists(atPath: facePath.path),
                    "Missing \(facePath.lastPathComponent)"
                )
            }
        }
    }
}
