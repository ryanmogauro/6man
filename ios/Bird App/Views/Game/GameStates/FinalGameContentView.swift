import SwiftUI
import YouTubePlayerKit

struct FinalGameContentView: View {
    let detail: GameDetailResponse
    let homeTeamAbbr: String
    let awayTeamAbbr: String
    let homeTeamName: String
    let awayTeamName: String
    let gameId: Int
    let homeScore: Int
    let awayScore: Int
    var gameDescription: String? = nil
    var season: Int? = nil

    @Environment(\.openPlayerProfile) private var openPlayerProfile

    /// Set by a tap on the Top Rated Player cell; drives the box score player sheet.
    @State private var selectedTopRatedPlayer: PlayerLog?

    /// Highest-rated player across both benches, or nil if nobody was rated.
    private var playerOfTheGame: (player: PlayerLog, rating: Double)? {
        let logs = (detail.home_team_player_logs ?? []) + (detail.away_team_player_logs ?? [])
        return logs
            .compactMap { log in log.sixManRating.map { (player: log, rating: $0) } }
            .max { $0.rating < $1.rating }
    }

    var body: some View {
        LazyVStack(spacing: 16) {
            if let metadata = detail.metadata,
               let highlightLink = metadata.highlightLink,
               !highlightLink.isEmpty {
                GameHighlightsView(youtubeID: highlightLink)
            }

            
            if let scorebox = detail.scorebox{
                GameScoreBoxView(
                    scoreLine: scorebox,
                    awayLogo: TeamAssets.logoName(abbreviation: awayTeamAbbr, season: season),
                    homeLogo: TeamAssets.logoName(abbreviation: homeTeamAbbr, season: season),
                    awayAbbr: awayTeamAbbr,
                    homeAbbr: homeTeamAbbr,
                    status: detail.status
                )
                .frame(height: 120)
                .cellSurface(cornerRadius: 12)
            }

            // Player of the Game — only when the server sent a rating
            if let (player, rating) = playerOfTheGame {
                let isHome = player.team_id == detail.home_team_id
                PlayerOfTheGameView(
                    player: player,
                    rating: rating,
                    teamAbbr: isHome ? homeTeamAbbr : awayTeamAbbr,
                    teamName: isHome ? homeTeamName : awayTeamName,
                    season: season,
                    onTap: { selectedTopRatedPlayer = player }
                )
                .sheet(item: $selectedTopRatedPlayer) { selected in
                    BoxScorePlayerSheet(
                        player: selected,
                        gameId: gameId,
                        homeTeamAbbr: homeTeamAbbr,
                        awayTeamAbbr: awayTeamAbbr,
                        homeScore: homeScore,
                        awayScore: awayScore,
                        gameDate: detail.metadata?.dateString ?? "",
                        homeTeamId: detail.home_team_id,
                        awayTeamId: detail.away_team_id,
                        onSelectProfile: { playerID in
                            openPlayerProfile(playerID)
                            selectedTopRatedPlayer = nil
                        },
                        onDismiss: {
                            selectedTopRatedPlayer = nil
                        }
                    )
                }
            }

            if let away_game_logs = detail.home_team_player_logs,
               let home_game_logs = detail.away_team_player_logs{
                GameBoxScoreView(
                    homePlayers: away_game_logs,
                    awayPlayers: home_game_logs,
                    homeTeamName: homeTeamName,
                    awayTeamName: awayTeamName,
                    homeTeamColor: Color.team(homeTeamAbbr, season: season),
                    awayTeamColor: Color.team(awayTeamAbbr, season: season),
                    gameId: gameId,
                    homeTeamAbbr: homeTeamAbbr,
                    awayTeamAbbr: awayTeamAbbr,
                    homeScore: homeScore,
                    awayScore: awayScore,
                    gameDate: detail.metadata?.dateString ?? "",
                    homeTeamId: detail.home_team_id,
                    awayTeamId: detail.away_team_id,
                    season: season
                )
            }
            

            if let metadata = detail.metadata {
                GameMetadataView(metadata: metadata, gameDescription: gameDescription)
            }

            if let metadata = detail.metadata,
               let arenaName = metadata.arenaName,
               let city = metadata.city,
               let state = metadata.state {
                GameArenaCellView(
                    arenaName: arenaName,
                    city: city,
                    state: state,
                    address: metadata.address,
                    capacity: metadata.capacity,
                    yearOpened: metadata.yearOpened,
                    yearClosed: metadata.yearClosed,
                    attendance: metadata.attendance,
                    abbr: homeTeamAbbr
                )
            }

            if let odds = detail.pregame_odds {
                PregameOddsView(
                    odds: odds,
                    homeTeamAbbr: homeTeamAbbr,
                    awayTeamAbbr: awayTeamAbbr
                )
            }
            
            if let standings = detail.standings{
                GameTeamStandingsView(
                    homeTeamStandings: standings.home_team_standings,
                    awayTeamStandings: standings.away_team_standings,
                    homeTeamName: homeTeamName,
                    awayTeamName: awayTeamName,
                    homeTeamLogo: TeamAssets.logoName(abbreviation: homeTeamAbbr, season: season),
                    awayTeamLogo: TeamAssets.logoName(abbreviation: awayTeamAbbr, season: season))
            }

            Spacer(minLength: 100)
        }
    }
}
