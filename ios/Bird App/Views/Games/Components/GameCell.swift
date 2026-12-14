import Foundation
import SwiftUI

/// A single game, as its own liquid-glass card.
///
/// Teams are stacked (away over home) on the left and the right column adapts
/// to the game's state, so the card stays narrow instead of spreading both
/// teams across the full width.
struct GameCell: View {
    let game: GameGeneral

    // When true, the cell briefly flashes to signal a live score update.
    // Driven by GamesViewModel.recentlyUpdatedIDs.
    let isRecentlyUpdated: Bool

    // Internal animation state — driven by onChange of isRecentlyUpdated.
    @State private var flashOpacity: Double = 0

    init(game: GameGeneral, isRecentlyUpdated: Bool = false) {
        self.game = game
        self.isRecentlyUpdated = isRecentlyUpdated
    }

    // MARK: - State

    private var isUpcomingOrScheduled: Bool { GameStatus.isUpcoming(game.status) }
    private var isLive: Bool { GameStatus.isLive(game.status) }
    private var isFinal: Bool { GameStatus.isFinal(game.status) }

    /// Nil until both scores exist, so an in-progress tie dims neither side.
    private var awayIsWinning: Bool? {
        guard let away = game.awayScore, let home = game.homeScore, away != home else { return nil }
        return away > home
    }

    // MARK: - Layout

    private let cardShape = RoundedRectangle(cornerRadius: 18, style: .continuous)
    private let statusWidth: CGFloat = 66

    /// Matches `cellSurface()`'s shape so the flash overlay lines up with
    /// the card's corners.

    /// Anything that isn't a plain regular-season game gets a corner label —
    /// playoff series, in-season tournament, and so on.
    private var descriptionLabel: String? {
        guard let text = game.description?.trimmingCharacters(in: .whitespacesAndNewlines),
              !text.isEmpty,
              text.caseInsensitiveCompare("Regular Season") != .orderedSame
        else { return nil }
        return text
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Sits above the row rather than in an overlay: the teams and the
            // status column both span the cell's full height, so a floating
            // corner label would land on top of them.
            if let descriptionLabel {
                Text(descriptionLabel)
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundColor(.gray)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            HStack(spacing: 10) {
                VStack(spacing: 10) {
                    teamRow(
                        teamID: game.awayTeamId,
                        abbr: game.awayTeamAbbr,
                        nickname: game.awayTeamNickname,
                        record: game.awayTeamRecord,
                        score: game.awayScore,
                        isWinner: awayIsWinning == true
                    )

                    teamRow(
                        teamID: game.homeTeamId,
                        abbr: game.homeTeamAbbr,
                        nickname: game.homeTeamNickname,
                        record: game.homeTeamRecord,
                        score: game.homeScore,
                        isWinner: awayIsWinning == false
                    )
                }

                // Hairline keeps the status column reading as its own field.
                Rectangle()
                    .fill(Color.white.opacity(0.12))
                    .frame(width: 0.5, height: 38)

                statusColumn
                    .frame(width: statusWidth)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cellSurface()
        // Flash sits above the surface so the tint actually reads against it.
        .overlay(
            cardShape
                .fill(Color.white.opacity(flashOpacity))
                .allowsHitTesting(false)
        )
        .onChange(of: isRecentlyUpdated) { _, updated in
            guard updated else { return }
            // A lift rather than a blink: enough to catch the eye on the row
            // that changed, faint enough to ignore on a busy slate.
            withAnimation(.easeIn(duration: 0.12)) {
                flashOpacity = 0.06
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                withAnimation(.easeOut(duration: 0.7)) {
                    flashOpacity = 0
                }
            }
        }
    }

    // MARK: - Team row

    private func teamRow(
        teamID: Int64,
        abbr: String,
        nickname: String,
        record: String?,
        score: Int16?,
        isWinner: Bool
    ) -> some View {
        // Only a finished game dims the loser; a live game keeps both bright.
        let dimmed = isFinal && !isWinner

        return HStack(spacing: 8) {
            TeamLogo(teamID: teamID, season: game.seasonId / 10, size: 20)

            Text(TeamAssets.nickname(teamID: teamID, season: game.seasonId / 10) ?? nickname)
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(dimmed ? .white.opacity(0.5) : .white)
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            Spacer(minLength: 6)

            if isUpcomingOrScheduled {
                // No score yet, so the column carries the record instead.
                Text(record ?? "")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.gray)
                    .monospacedDigit()
            } else {
                Text(score.map(String.init) ?? "–")
                    .font(.system(size: 16, weight: isFinal && isWinner ? .bold : .semibold, design: .rounded))
                    .foregroundColor(dimmed ? .white.opacity(0.5) : .white)
                    .monospacedDigit()
            }
        }
        .frame(height: 26)
    }

    /// When a game that hasn't started tips off, in the viewer's own zone.
    ///
    /// `game_date` is the source, so the time follows whoever is reading it
    /// rather than staying on Eastern. Rows that carry only a calendar day
    /// fall back to `clock`, the server's own Eastern string, which is what
    /// this column showed before and is still all some seasons have.
    private var upcomingTimeLabel: String? {
        GameDate.upcomingTimeLabel(gameDate: game.gameDate, clock: game.clock)
    }

    // MARK: - Status column

    @ViewBuilder
    private var statusColumn: some View {
        VStack(spacing: 3) {
            if isLive {
                HStack(spacing: 4) {
                    Circle()
                        .fill(Color.white)
                        .frame(width: 5, height: 5)

                    Text(game.clock?.isEmpty == false ? game.clock! : "Live")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                }
                networkLabel
            } else if isFinal {
                // "Final", or the server's overtime variant.
                Text(GameStatus.finalLabel(for: game.status))
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.9))

                // Playoff series standing, when the server sends one.
                if let series = game.seriesScoreText, !series.isEmpty {
                    Text(series)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(.gray)
                        .multilineTextAlignment(.center)
                }
            } else {
                if let tipOff = upcomingTimeLabel {
                    Text(tipOff)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundColor(.white)
                }
                networkLabel
            }
        }
        .lineLimit(2)
        .minimumScaleFactor(0.7)
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private var networkLabel: some View {
        if let network = game.network, !network.isEmpty {
            Text(network)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(.gray)
        }
    }
}

// MARK: - Previews

#if DEBUG
private extension GameGeneral {
    /// Builds a game for previews without spelling out all twenty fields.
    static func preview(
        status: String,
        clock: String?,
        gameDate: String = "2025-01-10",
        network: String? = nil,
        awayAbbr: String,
        awayNickname: String,
        awayScore: Int16? = nil,
        awayRecord: String? = nil,
        homeAbbr: String,
        homeNickname: String,
        homeScore: Int16? = nil,
        homeRecord: String? = nil,
        description: String? = nil,
        seriesScoreText: String? = nil
    ) -> GameGeneral {
        GameGeneral(
            id: Int64.random(in: 1...1_000_000),
            seasonId: 22024,
            seasonType: 2,
            gameDate: gameDate,
            homeTeamId: 1,
            awayTeamId: 2,
            homeScore: homeScore,
            awayScore: awayScore,
            status: status,
            network: network,
            clock: clock,
            updatedAt: "2025-01-10T02:00:00Z",
            homeTeamAbbr: homeAbbr,
            awayTeamAbbr: awayAbbr,
            homeTeamNickname: homeNickname,
            awayTeamNickname: awayNickname,
            homeTeamRecord: homeRecord,
            awayTeamRecord: awayRecord,
            description: description,
            seriesScoreText: seriesScoreText
        )
    }
}

private struct GameCellPreviewStage<Content: View>: View {
    let content: Content

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            content.padding(.horizontal, 8)
        }
        .preferredColorScheme(.dark)
    }
}

struct GameCell_Previews: PreviewProvider {
    /// A row carrying a real tip-off: the cell renders it in the device's zone,
    /// so this reads 7:30 PM Eastern, 4:30 PM Pacific, and so on.
    static let upcoming = GameGeneral.preview(
        status: "Upcoming",
        clock: nil,
        gameDate: "2025-01-11T00:30:00Z",
        network: "ESPN",
        awayAbbr: "GSW", awayNickname: "Warriors", awayRecord: "24-18",
        homeAbbr: "LAL", homeNickname: "Lakers", homeRecord: "22-20"
    )

    /// A row with only a calendar day, which is how 2026-27 is stored today.
    /// There is no tip-off to localize, so the cell falls back to `clock`.
    static let upcomingDateOnly = GameGeneral.preview(
        status: "Upcoming",
        clock: "7:30pm",
        gameDate: "2025-01-11T05:00:00Z",
        network: "ESPN",
        awayAbbr: "GSW", awayNickname: "Warriors", awayRecord: "24-18",
        homeAbbr: "LAL", homeNickname: "Lakers", homeRecord: "22-20"
    )

    static let live = GameGeneral.preview(
        status: "Live",
        clock: "Q3 4:21",
        network: "TNT",
        awayAbbr: "BOS", awayNickname: "Celtics", awayScore: 78,
        homeAbbr: "MIA", homeNickname: "Heat", homeScore: 74
    )

    static let final = GameGeneral.preview(
        status: "Final",
        clock: nil,
        awayAbbr: "DAL", awayNickname: "Mavericks", awayScore: 88,
        homeAbbr: "BOS", homeNickname: "Celtics", homeScore: 106,
        description: "Regular Season"
    )

    static let finalSeries = GameGeneral.preview(
        status: "Final",
        clock: nil,
        awayAbbr: "IND", awayNickname: "Pacers", awayScore: 114,
        homeAbbr: "NYK", homeNickname: "Knicks", homeScore: 109,
        description: "East Conf Finals - Game 1",
        seriesScoreText: "IND leads 1-0"
    )

    static let upcomingPlayoff = GameGeneral.preview(
        status: "Upcoming",
        clock: "8:00pm",
        network: "ESPN",
        awayAbbr: "OKC", awayNickname: "Thunder", awayRecord: "58-24",
        homeAbbr: "DEN", homeNickname: "Nuggets", homeRecord: "54-28",
        description: "West Semifinals - Game 4",
        seriesScoreText: "Series tied 1-1"
    )

    /// Longest nickname in the league, against the narrowest layout.
    static let longName = GameGeneral.preview(
        status: "Upcoming",
        clock: "10:00pm",
        network: "NBA TV",
        awayAbbr: "MIN", awayNickname: "Timberwolves", awayRecord: "30-12",
        homeAbbr: "POR", homeNickname: "Trail Blazers", homeRecord: "18-24"
    )

    static var previews: some View {
        Group {
            GameCellPreviewStage(content: GameCell(game: upcoming))
                .previewDisplayName("Upcoming")

            GameCellPreviewStage(content: GameCell(game: upcomingDateOnly))
                .previewDisplayName("Upcoming — date only")

            GameCellPreviewStage(content: GameCell(game: live))
                .previewDisplayName("Live")

            GameCellPreviewStage(content: GameCell(game: final))
                .previewDisplayName("Final")

            GameCellPreviewStage(content: GameCell(game: finalSeries))
                .previewDisplayName("Final — playoff series")

            GameCellPreviewStage(content: GameCell(game: longName))
                .previewDisplayName("Long nicknames")

            GameCellPreviewStage(content: GameCell(game: upcomingPlayoff))
                .previewDisplayName("Upcoming — playoff")

            GameCellPreviewStage(
                content: VStack(spacing: 10) {
                    GameCell(game: upcoming)
                    GameCell(game: live)
                    GameCell(game: final)
                    GameCell(game: finalSeries)
                    GameCell(game: longName)
                }
            )
            .previewDisplayName("All states")
        }
        .previewLayout(.sizeThatFits)
    }
}
#endif
