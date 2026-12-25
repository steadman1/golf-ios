/// Every sentence and button state of the post-game results (C1 §10.1–§10.5).
public struct ResultWords: Equatable, Sendable {
    public enum Mood: Equatable, Sendable {
        case win
        case lose
        case draw
    }

    public enum Main: Equatable, Sendable {
        case play(label: String, symbol: String, move: Move)
        case waiting(label: String, symbol: String)
        case none
    }

    public struct Tile: Equatable, Sendable, Identifiable {
        public let id: Int
        public let name: String
        public let points: String
        public let series: String?
        public let isWinner: Bool
        public let isMe: Bool

        public init(
            id: Int,
            name: String,
            points: String,
            series: String?,
            isWinner: Bool,
            isMe: Bool
        ) {
            self.id = id
            self.name = name
            self.points = points
            self.series = series
            self.isWinner = isWinner
            self.isMe = isMe
        }
    }

    public let mood: Mood
    public let title: String
    public let big: String
    public let small: String
    public let match: String
    public let tiles: [Tile]
    public let main: Main
    public let closedMessage: String?

    public init?(table: TableSnapshot) {
        guard table.status == .roundOver || table.status == .finished || table.status == .closed
        else { return nil }

        let viewer = (table.spectator || table.local) ? -1 : table.viewer
        let result = table.history.last
        let left = table.status == .closed && table.seriesComplete && !table.history.isEmpty
        let finished = table.status == .finished || left
        let closed = table.status == .closed && !left
        let between = table.status == .roundOver
        let isSeries = table.info.names.count > 2 || table.info.bestOf != 1
        let verdict = finished ? table.champion : result?.winner

        func seatName(_ seat: Int?) -> String {
            guard let seat, table.info.names.indices.contains(seat),
                !table.info.names[seat].isEmpty
            else { return "Player" }
            return table.info.names[seat]
        }

        if closed {
            self.closedMessage = table.message
            self.title = table.info.quick ? "Lobby closed" : "Table closed"
        } else {
            self.closedMessage = nil
            if finished {
                if let champion = table.champion {
                    self.title =
                        champion == viewer
                        ? "You win the series!"
                        : "\(seatName(champion)) wins the series"
                } else {
                    self.title = "Series drawn"
                }
            } else if let winner = result?.winner {
                self.title =
                    winner == viewer
                    ? "You win this game!"
                    : "\(seatName(winner)) wins this game"
            } else {
                self.title = "Game drawn"
            }
        }

        if viewer == -1 {
            self.mood = .draw
            if verdict == nil {
                self.big = "Draw"
            } else if finished {
                self.big = "Series Over"
            } else {
                self.big = "Game Over"
            }
            self.small = self.title
        } else if let verdict {
            if verdict == viewer {
                self.mood = .win
                self.big = "You Win!"
                self.small = finished ? "The series is yours" : "Lowest score this game"
            } else {
                self.mood = .lose
                self.big = "You Lose"
                self.small = self.title
            }
        } else {
            self.mood = .draw
            self.big = "Draw"
            self.small = finished ? "The series is tied" : "Nobody takes this game"
        }

        self.match = Self.matchLine(table: table, finished: finished)
        self.tiles = Self.buildTiles(
            table: table,
            result: result,
            viewer: viewer,
            verdict: verdict,
            isSeries: isSeries
        )
        self.main = Self.mainButton(
            table: table,
            finished: finished,
            between: between,
            left: left
        )
    }

    private static func games(_ count: Int) -> String {
        "\(count) game\(count == 1 ? "" : "s")"
    }

    private static func matchLine(table: TableSnapshot, finished: Bool) -> String {
        let played = table.history.count
        guard let bestOf = table.info.bestOf else {
            if table.info.ruleDraft {
                return "Rule Draft · \(games(played)) played"
            }
            if table.info.quick {
                return "Quick Play · \(games(played)) played"
            }
            return "Play until you leave · \(games(played)) played"
        }
        if bestOf == 1 {
            return "Single game"
        }
        if finished {
            if table.info.seriesMode == .points {
                return "Lowest total over \(bestOf) games · Match over"
            }
            return "Best of \(bestOf) · Match over"
        }
        if table.info.seriesMode == .points {
            return "Lowest total over \(bestOf) games · \(games(max(bestOf - played, 0))) left"
        }
        let target = bestOf / 2 + 1
        let maxWins = table.wins.max() ?? 0
        let fewest = max(target - maxWins, 1)
        let sumRemaining = table.wins.reduce(0) { $0 + max(target - 1 - $1, 0) }
        let most = max(sumRemaining + 1, fewest)
        let range = fewest == most ? games(most) : "\(fewest)–\(most) games"
        return "Best of \(bestOf) · \(range) left"
    }

    private static func buildTiles(
        table: TableSnapshot,
        result: GameResult?,
        viewer: Int,
        verdict: Int?,
        isSeries: Bool
    ) -> [Tile] {
        let scored: [(score: Int, tile: Tile)] = table.info.names.indices.map { seat in
            let score: Int? =
                if let scores = result?.scores, scores.indices.contains(seat) {
                    scores[seat]
                } else {
                    nil
                }
            let points = score.map(String.init) ?? "–"
            let seriesText: String? =
                if isSeries {
                    if table.info.seriesMode == .points {
                        "\(table.points.indices.contains(seat) ? table.points[seat] : 0) total"
                    } else {
                        {
                            let count = table.wins.indices.contains(seat) ? table.wins[seat] : 0
                            return "\(count) \(count == 1 ? "win" : "wins")"
                        }()
                    }
                } else {
                    nil
                }
            let tile = Tile(
                id: seat,
                name: table.info.names[seat],
                points: points,
                series: seriesText,
                isWinner: verdict == seat,
                isMe: viewer == seat
            )
            return (score ?? Int.max, tile)
        }
        return scored.sorted { lhs, rhs in
            if lhs.score != rhs.score {
                return lhs.score < rhs.score
            }
            return lhs.tile.id < rhs.tile.id
        }.map(\.tile)
    }

    private static func mainButton(
        table: TableSnapshot,
        finished: Bool,
        between: Bool,
        left: Bool
    ) -> Main {
        let toTournament = table.info.tournament != nil && (finished || table.spectator)
        if toTournament {
            return .none
        }
        if table.spectator {
            return .waiting(label: "Watching…", symbol: "binoculars.fill")
        }
        if table.local {
            if between {
                return .play(
                    label: "Next game",
                    symbol: "checkmark.circle.fill",
                    move: .nextRound
                )
            }
            return .play(label: "Play again", symbol: "arrow.clockwise", move: .rematch)
        }
        if between {
            let viewerReady =
                table.ready.indices.contains(table.viewer) && table.ready[table.viewer]
            if viewerReady {
                return .waiting(label: "Waiting…", symbol: "hourglass")
            }
            if table.info.solo {
                return .play(label: "Play Again", symbol: "arrow.clockwise", move: .nextRound)
            }
            if table.info.quick || table.info.ruleDraft {
                let otherReady = table.ready.enumerated().contains { index, isReady in
                    index != table.viewer && isReady
                }
                if otherReady {
                    return .play(
                        label: "Accept\nrematch",
                        symbol: "checkmark.circle.fill",
                        move: .nextRound
                    )
                }
                return .play(label: "Rematch", symbol: "arrow.clockwise", move: .nextRound)
            }
            return .play(label: "Ready", symbol: "checkmark.circle.fill", move: .nextRound)
        }
        if left {
            return .waiting(
                label: table.info.solo ? "Play again" : "Rematch",
                symbol: "arrow.clockwise"
            )
        }
        if table.info.rated {
            if table.info.rematchVotes.contains(table.viewer) {
                return .waiting(label: "Waiting…", symbol: "hourglass")
            }
            if !table.info.rematchVotes.isEmpty {
                return .play(
                    label: "Accept\nrematch",
                    symbol: "checkmark.circle.fill",
                    move: .rematch
                )
            }
        }
        return .play(
            label: table.info.solo ? "Play again" : "Rematch",
            symbol: "arrow.clockwise",
            move: .rematch
        )
    }
}
