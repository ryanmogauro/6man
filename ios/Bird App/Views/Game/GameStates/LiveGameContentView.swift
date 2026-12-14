import SwiftUI

struct LiveGameContentView: View {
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

    var body: some View {
        LazyVStack(spacing: 16) {
            if let scorebox = detail.scorebox{
                GameScoreBoxView(
                    scoreLine: scorebox,
                    awayLogo: TeamAssets.logoName(abbreviation: awayTeamAbbr, season: season),
                    homeLogo: TeamAssets.logoName(abbreviation: homeTeamAbbr, season: season),
                    awayAbbr: awayTeamAbbr,
                    homeAbbr: homeTeamAbbr,
                    status: detail.status
                )
                .frame(height: 110)
                .cellSurface(cornerRadius: 12)
            }
            

            if let home_game_logs = detail.home_team_player_logs,
               let away_game_logs = detail.away_team_player_logs{
                GameBoxScoreView(
                    homePlayers: home_game_logs,
                    awayPlayers: away_game_logs,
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

            if detail.live_odds != nil || detail.pregame_odds != nil {
                LiveOddsView(
                    liveOdds: detail.live_odds,
                    pregameOdds: detail.pregame_odds,
                    homeTeamAbbr: homeTeamAbbr,
                    awayTeamAbbr: awayTeamAbbr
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

            Spacer(minLength: 100)
        }
    }
}
