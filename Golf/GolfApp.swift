import GolfAPI
import GolfCore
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
            if ProcessInfo.processInfo.arguments.contains(where: { $0.hasPrefix("-gallery") })
                || ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
                || ProcessInfo.processInfo.environment["SNAPSHOT_TESTING_RECORD"] != nil
                || NSClassFromString("XCTestCase") != nil
            {
                GalleryRootView()
            } else {
                LiveAppRootView()
            }
        }
    }
}

@MainActor
private struct LiveAppRootView: View {
    @State private var sheetPresenter = SheetPresenter()
    @State private var toastCenter: ToastCenter
    @State private var model: AppModel?
    private let configError: String?
    private let reduceMotion: Bool

    init() {
        let arguments = ProcessInfo.processInfo.arguments
        reduceMotion = arguments.contains("-reduce-motion")
        let toast = ToastCenter()
        _toastCenter = State(initialValue: toast)
        do {
            let config = try AppConfiguration(
                info: Bundle.main.infoDictionary ?? [:],
                arguments: arguments
            )
            let sessionConfig = URLSessionConfiguration.default
            sessionConfig.timeoutIntervalForRequest = 15
            sessionConfig.timeoutIntervalForResource = 30
            let transport = URLSessionTransport(configuration: sessionConfig)
            let client = LiveAPIClient(environment: config.environment, transport: transport)
            let appModel = AppModel(
                environment: config.environment,
                client: client,
                sockets: transport,
                storage: DefaultsStorage(),
                notify: { message in
                    toast.show(message)
                }
            )
            _model = State(initialValue: appModel)
            configError = nil
        } catch {
            _model = State(initialValue: nil)
            configError = (error as? APIError ?? .invalidAddress).message
        }
    }

    var body: some View {
        Group {
            if let model {
                RootView(model: model)
                    .golfTheme(.golf)
                    .golfSheetPresenter(sheetPresenter)
                    .golfToastCenter(toastCenter)
                    .modifier(ForceReduceMotion(active: reduceMotion))
            } else {
                ZStack {
                    Backdrop(theme: .golf)
                    Text(configError ?? APIError.invalidAddress.message)
                        .font(Typography.seurat(size: Unit.rem(1.8)))
                        .foregroundStyle(Theme.golf.onBg)
                        .multilineTextAlignment(.center)
                }
                .golfTheme(.golf)
            }
        }
    }
}

/// M0's foundation surface (Task 10 step 4): the component gallery, themed by
/// the `-theme <golf|poker|night|pool|focus>` launch argument and optionally
/// frozen by `-reduce-motion`. `-gallery-page` swaps the sticker gallery for
/// the full-screen page scaffold (M0 Task 13; DESIGN §14.15). `-gallery-sheet`
/// and `-gallery-toast` raise the sheet and the toast on launch (M0 Task 14),
/// for their verification shots. The real Home pager with its five tabs lands
/// in M4; until then the window is the gallery the sticker work is verified
/// on.
private struct GalleryRootView: View {
    /// M0 Task 14: the app-root overlay owners (DESIGN §5.3). `@State` keeps
    /// one instance across the view's re-inits; the hosts read them from the
    /// environment and draw nothing until something is presented or raised.
    @State private var sheetPresenter = SheetPresenter()
    @State private var toastCenter = ToastCenter()

    private let theme: Theme
    private let reduceMotion: Bool
    private let showsPage: Bool
    private let showsSheet: Bool
    private let showsToast: Bool

    init() {
        let arguments = ProcessInfo.processInfo.arguments
        theme = Self.launchTheme(arguments)
        reduceMotion = arguments.contains("-reduce-motion")
        showsPage = arguments.contains("-gallery-page")
        showsSheet = arguments.contains("-gallery-sheet")
        showsToast = arguments.contains("-gallery-toast")
    }

    var body: some View {
        // The root reads the screen's width for the page unit (`--u`, B §1.1)
        // — the sheet's content and the toast pill read it from the
        // environment — then layers the gallery with the overlay hosts above
        // it: the sheet, then the toast (toasts draw above sheets, DESIGN
        // §8.6; style.css:5881's z-index 200 over the shade's 100).
        GeometryReader { proxy in
            ZStack {
                Group {
                    if showsPage {
                        PageScaffoldGallery()
                    } else {
                        ComponentGallery()
                    }
                }
                SheetHost()
                ToastHost()
            }
            .golfTheme(theme)
            .golfUnit(Unit.page(width: proxy.size.width))
            .golfSheetPresenter(sheetPresenter)
            .golfToastCenter(toastCenter)
            .modifier(ForceReduceMotion(active: reduceMotion))
            .onAppear {
                if showsSheet {
                    sheetPresenter.present(ComponentGallery.demoSheet)
                }
                if showsToast {
                    toastCenter.show(ComponentGallery.demoToastMessage)
                }
            }
        }
    }

    /// `-theme`'s value picks the theme; anything unrecognised (or no flag)
    /// draws Original, the theme every install starts on (ui.js:375-383).
    private static func launchTheme(_ arguments: [String]) -> Theme {
        guard let index = arguments.firstIndex(of: "-theme"), index + 1 < arguments.count
        else { return .golf }
        switch arguments[index + 1] {
        case "poker": return .poker
        case "night": return .night
        case "pool": return .pool
        case "focus": return .focus
        default: return .golf
        }
    }
}

/// `-reduce-motion` freezes the idle drift for verification (B §7.5). This
/// SDK exposes `accessibilityReduceMotion` as get-only; the underscored key is
/// the settable environment backing the public getter reads — the same seam
/// `IdleDriftModifier` gates on. Applied only when the flag is present, so the
/// system setting stands otherwise.
private struct ForceReduceMotion: ViewModifier {
    let active: Bool

    func body(content: Content) -> some View {
        if active {
            content.environment(\._accessibilityReduceMotion, true)
        } else {
            content
        }
    }
}

/// M0 Task 13 — the page scaffold verified full-screen (DESIGN §14.15;
/// B §5.2): the web's page head — Back at the bar's left, the gear at its
/// right, the arched title with its subtitle centered underneath
/// (app.js:793-798's `pageHead`) — over the `.page` column on the theme's
/// backdrop, with sticker buttons as the page's content. Run with
/// `-theme <...> -gallery-page` (and `-reduce-motion` to freeze the title's
/// idle drift for a stable shot).
private struct PageScaffoldGallery: View {
    var body: some View {
        PageScaffold(title: "Flags", subtitle: "Earn them all") {
            VStack(alignment: .leading, spacing: 16) {
                StickerButton(btn: "Accept", systemImage: "bolt.fill", systemImageTilt: -6) {}
                StickerButton(
                    btn: "How to play", systemImage: "list.bullet.clipboard.fill",
                    systemImageTilt: -6
                ) {}
                StickerButton(closeBtn: "Refresh", icon: "arrow.clockwise", iconSize: 30) {}
            }
        }
    }
}
