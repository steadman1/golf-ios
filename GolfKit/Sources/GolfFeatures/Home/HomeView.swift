import GolfAPI
import GolfCore
import GolfDesign
import SwiftUI

/// First-playable Home screen: Resume your table or Play Solo.
public struct HomeView: View {
    private let model: AppModel

    @Environment(\.unit) private var unit

    public init(model: AppModel) {
        self.model = model
    }

    public var body: some View {
        PageScaffold(title: "Golf", showsBack: false, showsSettings: false) {
            VStack(spacing: Unit.rem(1.6, unit: unit)) {
                if model.session.tableID != nil {
                    StickerButton(
                        btn: "Resume your table",
                        systemImage: "play.fill",
                        systemImageTilt: -6,
                        subtitle: "Pick up where you left off",
                        disabled: model.isOpening
                    ) {
                        Task { await model.resumeTable() }
                    }
                    .accessibilityIdentifier("home.resume")
                } else {
                    StickerButton(
                        btn: "Play Solo",
                        systemImage: "person.fill",
                        systemImageTilt: -6,
                        disabled: model.isOpening
                    ) {
                        Task { await model.playSolo() }
                    }
                    .accessibilityIdentifier("home.playSolo")
                }
            }
        }
    }
}
