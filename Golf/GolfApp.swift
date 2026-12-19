import GolfDesign
import GolfFeatures
import SwiftUI

/// The Golf app entry point (DESIGN §6.6): a thin shell over the GolfKit
/// feature graph — `GolfApp`, AppDelegate (APNs), CompositionRoot and the
/// deep-link entry land here in later milestones.
@main
struct GolfApp: App {
    init() {
        // Register the bundled Seurat face before the first render (B §3.1;
        // O1: Debug/internal only until licensed). The web waits for its
        // fonts before its first page (web: style.css:1-5); natively this one
        // idempotent call covers it — the OTF lives in GolfDesign's resource
        // bundle, so there is no UIAppFonts entry (no second copy of the
        // font; see Golf/Info.plist).
        FontRegistration.registerFonts()
    }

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
