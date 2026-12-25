/// Asset catalogue names for card faces and backs (C1 §2.4).
public enum CardArt {
    public static func back(theme: String) -> String {
        switch theme {
        case "night": "card-back-night"
        case "poker": "card-back-poker"
        case "focus": "card-back-focus"
        default: "card-back"
        }
    }

    public static func face(of suit: Suit, theme: String) -> String {
        let color = suit.isRed ? "red" : "black"
        switch theme {
        case "poker", "focus":
            return "card-face-\(color)-dark"
        case "night":
            return "card-face-\(color)-night"
        default:
            return "card-face-\(color)"
        }
    }
}
