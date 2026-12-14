import SwiftUI

struct UpcomingGameContentView: View {
    let detail: GameDetailResponse
    let homeTeamAbbr: String
    let awayTeamAbbr: String
    let homeTeamName: String
    let awayTeamName: String
    var gameDescription: String? = nil
    var season: Int? = nil

    var body: some View {
        LazyVStack(spacing: 16) {
            // Pregame Odds - Most important for upcoming games
            if let odds = detail.pregame_odds {
                PregameOddsView(
                    odds: odds,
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
            
            if let standings = detail.standings{
                GameTeamStandingsView(
                    homeTeamStandings: standings.home_team_standings,
                    awayTeamStandings: standings.away_team_standings,
                    homeTeamName: homeTeamName,
                    awayTeamName: awayTeamName,
                    homeTeamLogo: TeamAssets.logoName(abbreviation: homeTeamAbbr, season: season),
                    awayTeamLogo: TeamAssets.logoName(abbreviation: awayTeamAbbr, season: season))
            }
            
            if let teamLastFive = detail.last_five_games{
                TeamFormView(
                    lastFiveGames: teamLastFive,
                    awayTeamAbbr: awayTeamAbbr,
                    homeTeamAbbr: homeTeamAbbr
                )
            }

            Spacer(minLength: 100)
        }
    }
}
