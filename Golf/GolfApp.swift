import GolfFeatures
import SwiftUI

/// The Golf app entry point (DESIGN §6.6): a thin shell over the GolfKit
/// feature graph — `GolfApp`, AppDelegate (APNs), CompositionRoot and the
/// deep-link entry land here in later milestones.
@main
struct GolfApp: App {
    var body: some Scene {
        WindowGroup {
            ScaffoldHomeView()
        }
    }
}

/// M0 Task 1 placeholder home: the real Home pager with its five tabs lands
/// in M4. Until then the window shows the feature module's compile marker,
/// which also proves the app's `GolfKit` dependency is wired.
private struct ScaffoldHomeView: View {
    var body: some View {
        Text(GolfFeaturesScaffold.moduleName)
    }
}
