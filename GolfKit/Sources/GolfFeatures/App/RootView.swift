import GolfAPI
import GolfCore
import GolfDesign
import GolfTable
import SwiftUI

/// The app's root view: launch state, active route, and overlay hosts.
public struct RootView: View {
    private let model: AppModel

    @State private var showSlowLaunch = false
    @Environment(\.theme) private var theme
    @Environment(\.scenePhase) private var scenePhase

    public init(model: AppModel) {
        self.model = model
    }

    public var body: some View {
        GeometryReader { proxy in
            let pageUnit = Unit.page(width: proxy.size.width)
            ZStack {
                content(unit: pageUnit)
                SheetHost()
                ToastHost()
            }
            .golfUnit(pageUnit)
            .golfPalette(.context(in: theme))
        }
        .task {
            await model.start()
        }
        .task(id: model.launch) {
            showSlowLaunch = false
            guard model.launch == .connecting else { return }
            try? await Task.sleep(for: .milliseconds(800))
            if !Task.isCancelled, model.launch == .connecting {
                showSlowLaunch = true
            }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                Task { await model.setActive(true) }
            case .background:
                Task { await model.setActive(false) }
            case .inactive:
                break
            @unknown default:
                break
            }
        }
    }

    @ViewBuilder
    private func content(unit: Double) -> some View {
        switch model.launch {
        case .connecting:
            ZStack {
                Backdrop(theme: theme)
                if showSlowLaunch {
                    Text("Shuffling the table…")
                        .font(Typography.seurat(size: Unit.rem(1.8, unit: unit)))
                        .foregroundStyle(theme.onBg)
                }
            }
        case .failed(let message):
            ZStack {
                Backdrop(theme: theme)
                VStack(spacing: Unit.rem(1.8, unit: unit)) {
                    Text(message)
                        .font(Typography.seurat(size: Unit.rem(1.8, unit: unit)))
                        .foregroundStyle(theme.onBg)
                        .multilineTextAlignment(.center)
                    StickerButton(btn: "Try again") {
                        Task { await model.start() }
                    }
                    .accessibilityIdentifier("launch.retry")
                }
                .padding(.horizontal, Unit.rem(2.4, unit: unit))
                .frame(maxWidth: Unit.rem(40.0, unit: unit))
            }
        case .ready:
            switch model.router.route {
            case .home:
                HomeView(model: model)
            case .table:
                if let store = model.table {
                    TableView(store: store) {
                        Task { await model.leaveTable() }
                    }
                } else {
                    HomeView(model: model)
                }
            }
        }
    }
}
