import Foundation
import GolfAPI
import GolfCore
import GolfDesign
import SwiftUI

/// The live game table driven by a ``TableStore``.
public struct TableView: View {
    private let store: TableStore
    private let onLeave: () -> Void

    @State private var sawPlay = false
    @State private var showResults = false
    @State private var resultsHidden = false
    @Environment(\.sheetPresenter) private var sheetPresenter
    @Environment(\.theme) private var theme

    public init(store: TableStore, onLeave: @escaping () -> Void) {
        self.store = store
        self.onLeave = onLeave
    }

    public var body: some View {
        GeometryReader { safeProxy in
            GeometryReader { fullProxy in
                let tableUnit = Unit.table(
                    width: fullProxy.size.width,
                    height: fullProxy.size.height
                )
                let showingResultsModal =
                    showResults && !resultsHidden && ResultWords(table: store.table) != nil
                ZStack {
                    TableBoardView(
                        table: store.table,
                        selection: store.selection,
                        isSending: store.isSending,
                        requiresUpdate: store.connection == .updateRequired,
                        safeInsets: SafeInsets(
                            top: Double(safeProxy.safeAreaInsets.top),
                            bottom: Double(safeProxy.safeAreaInsets.bottom)
                        ),
                        onTap: { spot in
                            let uptime = Duration.seconds(ProcessInfo.processInfo.systemUptime)
                            store.tap(spot, at: uptime)
                        },
                        onPress: { action in
                            store.press(action)
                        },
                        onDirectMove: { move in
                            Task { await store.send(move) }
                        },
                        onGuess: { rank, save in
                            await store.send(.guess(rank: rank, save: save))
                        },
                        onArrange: { columns in
                            Task { await store.send(.arrange(columns: columns)) }
                        },
                        onOpenMenu: openTableMenu,
                        onLeave: onLeave
                    )
                    .accessibilityHidden(showingResultsModal)

                    resultsOverlay
                }
                .golfUnit(tableUnit)
            }
            .ignoresSafeArea()
        }
        .onAppear {
            if store.table.status == .playing {
                sawPlay = true
            } else if ResultWords(table: store.table) != nil {
                showResults = true
            }
        }
        .task(id: store.table.status) {
            if store.table.status == .playing {
                sawPlay = true
                showResults = false
                resultsHidden = false
            } else if ResultWords(table: store.table) != nil {
                if sawPlay, store.table.status != .closed {
                    try? await Task.sleep(for: .milliseconds(750))
                    guard !Task.isCancelled, store.table.status != .playing else { return }
                }
                showResults = true
            }
        }
    }

    @ViewBuilder
    private var resultsOverlay: some View {
        if showResults, let words = ResultWords(table: store.table) {
            let myPalette = Palette.seat(store.table.viewer % 8, in: theme)
            if resultsHidden {
                VStack {
                    Spacer()
                    StickerButton(
                        btn: "Results",
                        systemImage: "chevron.up",
                        systemImageSize: 16
                    ) {
                        resultsHidden = false
                    }
                    .golfPalette(myPalette)
                    .accessibilityIdentifier("results.show")
                    Spacer()
                }
                .zIndex(86)
            } else {
                ResultsView(
                    words: words,
                    isBusy: store.isSending,
                    onMain: {
                        if case .play(_, _, let move) = words.main {
                            Task { await store.send(move) }
                        }
                    },
                    onQuit: onLeave,
                    onView: {
                        resultsHidden = true
                    }
                )
                .golfPalette(myPalette)
            }
        }
    }

    private func openTableMenu() {
        let subtitle = store.table.info.name.isEmpty ? "Solo table" : store.table.info.name
        let presenter = sheetPresenter
        let leave = onLeave
        presenter?.present(
            AnySheetRoute(id: "table-menu", title: "Table menu") {
                TableMenuSheetContent(subtitle: subtitle) {
                    presenter?.dismiss()
                    leave()
                }
            }
        )
    }
}

private struct TableMenuSheetContent: View {
    let subtitle: String
    let onLeave: () -> Void

    @Environment(\.theme) private var theme
    @Environment(\.unit) private var unit

    var body: some View {
        VStack(alignment: .leading, spacing: Unit.rem(1.2, unit: unit)) {
            Text(subtitle)
                .font(Typography.seurat(size: Unit.rem(1.5, unit: unit)))
                .foregroundStyle(theme.onBg2)
            StickerButton(
                btn: "Leave table",
                systemImage: "rectangle.portrait.and.arrow.right",
                systemImageTilt: -6,
                action: onLeave
            )
            .golfPalette(.player(2, in: theme))
            .accessibilityIdentifier("table.leave")
        }
    }
}

/// Pure, snapshot-driven table renderer (also exercised directly by `TableRenderTests`).
public struct TableBoardView: View {
    private let table: TableSnapshot
    private let selection: [TableSpot]
    private let isSending: Bool
    private let requiresUpdate: Bool
    private let safeInsets: SafeInsets?
    private let onTap: (TableSpot) -> Void
    private let onPress: (TableAction) -> Void
    private let onDirectMove: (Move) -> Void
    private let onGuess: (Int, Bool) async -> Bool
    private let onArrange: ([Int]?) -> Void
    private let onOpenMenu: () -> Void
    private let onLeave: () -> Void

    @Environment(\.theme) private var theme

    public init(
        table: TableSnapshot,
        selection: [TableSpot] = [],
        isSending: Bool = false,
        requiresUpdate: Bool = false,
        safeInsets: SafeInsets? = nil,
        onTap: @escaping (TableSpot) -> Void = { _ in },
        onPress: @escaping (TableAction) -> Void = { _ in },
        onDirectMove: @escaping (Move) -> Void = { _ in },
        onGuess: @escaping (Int, Bool) async -> Bool = { _, _ in false },
        onArrange: @escaping ([Int]?) -> Void = { _ in },
        onOpenMenu: @escaping () -> Void = {},
        onLeave: @escaping () -> Void = {}
    ) {
        self.table = table
        self.selection = selection
        self.isSending = isSending
        self.requiresUpdate = requiresUpdate
        self.safeInsets = safeInsets
        self.onTap = onTap
        self.onPress = onPress
        self.onDirectMove = onDirectMove
        self.onGuess = onGuess
        self.onArrange = onArrange
        self.onOpenMenu = onOpenMenu
        self.onLeave = onLeave
    }

    public var body: some View {
        GeometryReader { safeProxy in
            GeometryReader { fullProxy in
                let topInset = safeInsets?.top ?? Double(safeProxy.safeAreaInsets.top)
                let bottomInset = safeInsets?.bottom ?? Double(safeProxy.safeAreaInsets.bottom)
                let drawCount = table.game?.drawCount ?? 0
                let layout = TableLayout(
                    size: fullProxy.size,
                    insets: SafeInsets(top: topInset, bottom: bottomInset),
                    drawCount: drawCount
                )
                let myPalette = Palette.seat(table.viewer % 8, in: theme)

                ZStack {
                    Backdrop(theme: theme)
                    let homeBar = max(
                        0,
                        CGFloat(bottomInset) - Unit.rem(2, unit: layout.unit)
                    )
                    if let game = table.game {
                        boardContent(
                            game: game,
                            layout: layout,
                            topInset: CGFloat(topInset),
                            homeBar: homeBar
                        )
                    } else {
                        waitingView(unit: layout.unit)
                    }
                    if requiresUpdate {
                        updateOverlay(unit: layout.unit)
                    }
                }
                .frame(width: fullProxy.size.width, height: fullProxy.size.height)
                .golfUnit(layout.unit)
                .golfPalette(myPalette)
            }
            .ignoresSafeArea()
        }
    }

    @ViewBuilder
    private func boardContent(
        game: GameState,
        layout: TableLayout,
        topInset: CGFloat,
        homeBar: CGFloat
    ) -> some View {
        let opponent = opponentSeat(in: game)
        let deriver = MoveDeriver(table: table)
        let targets = destinationMap(deriver: deriver)
        let mySlots = game.players.indices.contains(table.viewer) ? game.players[table.viewer] : []
        let theirSlots = game.players.indices.contains(opponent) ? game.players[opponent] : []
        let activeChoice = deriver.choice
        let hasBlockingModal = activeChoice != nil || requiresUpdate

        ZStack {
            Group {
                TagViews(
                    table: table,
                    game: game,
                    opponent: opponent,
                    layout: layout,
                    topInset: topInset,
                    homeBar: homeBar,
                    onOpenMenu: onOpenMenu
                )
                HandView(
                    side: .theirs,
                    seat: opponent,
                    slots: theirSlots,
                    table: table,
                    layout: layout,
                    selection: selection,
                    targets: targets,
                    deriver: deriver,
                    onTap: onTap,
                    onDirectMove: onDirectMove
                )
                HandView(
                    side: .mine,
                    seat: table.viewer,
                    slots: mySlots,
                    table: table,
                    layout: layout,
                    selection: selection,
                    targets: targets,
                    deriver: deriver,
                    onTap: onTap,
                    onDirectMove: onDirectMove
                )
                PileViews(
                    game: game,
                    table: table,
                    layout: layout,
                    selection: selection,
                    targets: targets,
                    deriver: deriver,
                    onTap: onTap,
                    onDirectMove: onDirectMove
                )
                ActionButtons(
                    deriver: deriver,
                    selection: selection,
                    isSending: isSending,
                    layout: layout,
                    onPress: onPress
                )
                if let prompt = TablePrompt(table: table) {
                    let promptSeat = prompt.side == .mine ? table.viewer : game.decisionPlayer
                    PromptView(prompt: prompt, seat: promptSeat, layout: layout)
                }
            }
            .accessibilityHidden(hasBlockingModal)

            if let choice = activeChoice {
                ChoiceDialog(
                    choice: choice,
                    isBusy: isSending,
                    onGuess: onGuess,
                    onArrange: onArrange
                )
            }
        }
    }

    private func waitingView(unit: Double) -> some View {
        let panelPalette = Palette.fw(in: theme)
        let title = table.info.name.isEmpty ? "Golf" : table.info.name
        let detail = table.message.isEmpty ? "Waiting for players…" : table.message
        return VStack(spacing: Unit.rem(1.0, unit: unit)) {
            Text(title)
                .font(Typography.seurat(size: Unit.rem(2.2, unit: unit)))
                .foregroundStyle(panelPalette.ct)
            Text(detail)
                .font(Typography.seurat(size: Unit.rem(1.5, unit: unit)))
                .foregroundStyle(panelPalette.ct)
                .multilineTextAlignment(.center)
        }
        .padding(Unit.rem(1.8, unit: unit))
        .frame(maxWidth: Unit.rem(34.0, unit: unit))
        .background(
            RoundedRectangle(cornerRadius: Unit.rem(2.4, unit: unit))
                .fill(panelPalette.c2)
                .overlay(
                    RoundedRectangle(cornerRadius: Unit.rem(2.4, unit: unit))
                        .stroke(panelPalette.c, lineWidth: Unit.rem(0.4, unit: unit))
                )
        )
        .padding(.horizontal, Unit.rem(1.6, unit: unit))
    }

    private func updateOverlay(unit: Double) -> some View {
        let panelPalette = Palette.fw(in: theme)
        return ZStack {
            theme.scrim
                .ignoresSafeArea()
            VStack(spacing: Unit.rem(1.4, unit: unit)) {
                Text("This table needs a newer version of Golf.")
                    .font(Typography.seurat(size: Unit.rem(1.8, unit: unit)))
                    .foregroundStyle(panelPalette.ct)
                    .multilineTextAlignment(.center)
                StickerButton(btn: "Leave table", action: onLeave)
                    .golfPalette(.player(2, in: theme))
                    .accessibilityIdentifier("table.leave")
            }
            .padding(Unit.rem(2.0, unit: unit))
            .frame(maxWidth: Unit.rem(34.0, unit: unit))
            .background(
                RoundedRectangle(cornerRadius: Unit.rem(2.4, unit: unit))
                    .fill(panelPalette.c2)
                    .overlay(
                        RoundedRectangle(cornerRadius: Unit.rem(2.4, unit: unit))
                            .stroke(panelPalette.c, lineWidth: Unit.rem(0.4, unit: unit))
                    )
            )
            .padding(.horizontal, Unit.rem(1.6, unit: unit))
        }
        .zIndex(100)
        .accessibilityAddTraits(.isModal)
    }

    private func opponentSeat(in game: GameState) -> Int {
        if game.current != table.viewer, game.players.indices.contains(game.current) {
            return game.current
        }
        if let index = game.turnOrder.firstIndex(of: table.viewer), game.turnOrder.count > 1 {
            return game.turnOrder[(index + 1) % game.turnOrder.count]
        }
        return game.players.count > 1 ? (table.viewer + 1) % game.players.count : 0
    }

    private func destinationMap(deriver: MoveDeriver) -> [TableSpot: Destination] {
        guard selection.count == 1 else { return [:] }
        var map: [TableSpot: Destination] = [:]
        for dest in deriver.destinations(from: selection[0]) {
            map[dest.spot] = dest
        }
        return map
    }
}
