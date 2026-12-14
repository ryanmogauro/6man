import SwiftUI

struct GameTeamStandingsView: View {
    let homeTeamStandings: GameTeamStandings
    let awayTeamStandings: GameTeamStandings
    let homeTeamName: String
    let awayTeamName: String
    let homeTeamLogo: String
    let awayTeamLogo: String
    
    private var headerTitle: String {
        if homeTeamStandings.conference == awayTeamStandings.conference {
            let conference = homeTeamStandings.conference == "East" ? "Eastern" : "Western"
            return "\(conference) Conference Standings"
        } else {
            return "Standings"
        }
    }
    
    private var sameConference: Bool {
        homeTeamStandings.conference == awayTeamStandings.conference
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                Image("NBALogo")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 18, height: 18)
                Text(headerTitle)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)
                Spacer()
            }
            .padding(.top, 14)
            .padding(.bottom, 8)
            .padding(.horizontal, 16)

            HStack(spacing: 0) {
                Spacer()
                Text("W").statHeader
                Text("L").statHeader
                Text("L10").statHeader
                Text("GB").statHeader
            }
            .padding(.horizontal, 12)
            .padding(.top, sameConference ? 4 : 0)
            .padding(.bottom, 12)

            CellDivider()

            VStack(spacing: 0) {
                if sameConference {
                    // Same conference - sort by playoff rank (lower is better)
                    let (firstTeam, secondTeam) = sortTeamsByRank()

                    StandingsRow(
                        rank: firstTeam.rank,
                        teamLogo: firstTeam.logo,
                        teamName: firstTeam.name,
                        wins: firstTeam.wins,
                        losses: firstTeam.losses,
                        lastTen: firstTeam.lastTen,
                        gamesBack: firstTeam.gamesBack
                    )

                    CellDivider()

                    StandingsRow(
                        rank: secondTeam.rank,
                        teamLogo: secondTeam.logo,
                        teamName: secondTeam.name,
                        wins: secondTeam.wins,
                        losses: secondTeam.losses,
                        lastTen: secondTeam.lastTen,
                        gamesBack: secondTeam.gamesBack
                    )
                } else {
                    let (firstTeam, secondTeam) = sortTeamsByConference()
                    
                    ConferenceSection(
                        conference: firstTeam.conference,
                        rank: firstTeam.rank,
                        teamLogo: firstTeam.logo,
                        teamName: firstTeam.name,
                        wins: firstTeam.wins,
                        losses: firstTeam.losses,
                        lastTen: firstTeam.lastTen,
                        gamesBack: firstTeam.gamesBack
                    )

                    CellDivider()

                    ConferenceSection(
                        conference: secondTeam.conference,
                        rank: secondTeam.rank,
                        teamLogo: secondTeam.logo,
                        teamName: secondTeam.name,
                        wins: secondTeam.wins,
                        losses: secondTeam.losses,
                        lastTen: secondTeam.lastTen,
                        gamesBack: secondTeam.gamesBack
                    )
                }
            }
            .padding(.bottom, 4)
        }
        .cellSurface(cornerRadius: 12)
    }
    
    private func sortTeamsByRank() -> (
        first: (rank: Int, logo: String, name: String, wins: Int, losses: Int, lastTen: String, gamesBack: String),
        second: (rank: Int, logo: String, name: String, wins: Int, losses: Int, lastTen: String, gamesBack: String)
    ) {
        let awayTeam = (
            rank: awayTeamStandings.playoffRank,
            logo: awayTeamLogo,
            name: awayTeamName,
            wins: awayTeamStandings.wins,
            losses: awayTeamStandings.losses,
            lastTen: awayTeamStandings.lastTen,
            gamesBack: awayTeamStandings.conferenceGamesBack
        )

        let homeTeam = (
            rank: homeTeamStandings.playoffRank,
            logo: homeTeamLogo,
            name: homeTeamName,
            wins: homeTeamStandings.wins,
            losses: homeTeamStandings.losses,
            lastTen: homeTeamStandings.lastTen,
            gamesBack: homeTeamStandings.conferenceGamesBack
        )

        // Show team with better (lower) playoff rank first
        if awayTeamStandings.playoffRank < homeTeamStandings.playoffRank {
            return (awayTeam, homeTeam)
        } else {
            return (homeTeam, awayTeam)
        }
    }

    private func sortTeamsByConference() -> (
        first: (conference: String, rank: Int, logo: String, name: String, wins: Int, losses: Int, lastTen: String, gamesBack: String),
        second: (conference: String, rank: Int, logo: String, name: String, wins: Int, losses: Int, lastTen: String, gamesBack: String)
    ) {
        let awayTeam = (
            conference: awayTeamStandings.conference,
            rank: awayTeamStandings.playoffRank,
            logo: awayTeamLogo,
            name: awayTeamName,
            wins: awayTeamStandings.wins,
            losses: awayTeamStandings.losses,
            lastTen: awayTeamStandings.lastTen,
            gamesBack: awayTeamStandings.conferenceGamesBack
        )

        let homeTeam = (
            conference: homeTeamStandings.conference,
            rank: homeTeamStandings.playoffRank,
            logo: homeTeamLogo,
            name: homeTeamName,
            wins: homeTeamStandings.wins,
            losses: homeTeamStandings.losses,
            lastTen: homeTeamStandings.lastTen,
            gamesBack: homeTeamStandings.conferenceGamesBack
        )

        if awayTeamStandings.conference == "East" {
            return (awayTeam, homeTeam)
        } else {
            return (homeTeam, awayTeam)
        }
    }
}

struct StandingsRow: View {
    let rank: Int
    let teamLogo: String
    let teamName: String
    let wins: Int
    let losses: Int
    let lastTen: String
    let gamesBack: String
    
    var body: some View {
        HStack(spacing: 8) {
            Text("\(rank)")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.white.opacity(0.9))
                .frame(width: 28, alignment: .center)

            HStack(spacing: 8) {
                Image(teamLogo)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 20, height: 20)

                Text(teamName)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }

            Spacer()

            HStack(spacing: 0) {
                Text("\(wins)").statValue
                Text("\(losses)").statValue
                Text(lastTen).statValue
                Text(gamesBack).statValue
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }
}

struct ConferenceSection: View {
    let conference: String
    let rank: Int
    let teamLogo: String
    let teamName: String
    let wins: Int
    let losses: Int
    let lastTen: String
    let gamesBack: String
    
    private var conferenceLabel: String {
        conference == "East" ? "Eastern Conference" : "Western Conference"
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(conferenceLabel)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.white.opacity(0.5))
                .padding(.leading, 12)
                .padding(.top, 10)
            
            StandingsRow(
                rank: rank,
                teamLogo: teamLogo,
                teamName: teamName,
                wins: wins,
                losses: losses,
                lastTen: lastTen,
                gamesBack: gamesBack
            )
        }
    }
}

// MARK: - Preview
struct GameTeamStandingsView_Previews: PreviewProvider {
    static var previews: some View {
        VStack(spacing: 20) {
            GameTeamStandingsView(
                homeTeamStandings: GameTeamStandings(
                    conference: "East",
                    playoffRank: 15,
                    wins: 18,
                    losses: 64,
                    lastTen: "2-8",
                    conferenceGamesBack: "46.0"
                ),
                awayTeamStandings: GameTeamStandings(
                    conference: "East",
                    playoffRank: 2,
                    wins: 61,
                    losses: 21,
                    lastTen: "8-2",
                    conferenceGamesBack: "3.0"
                ),
                homeTeamName: "Bobcats",
                awayTeamName: "Heat",
                homeTeamLogo: "CHALogo",
                awayTeamLogo: "MIALogo"
            )
            .padding()
            
            GameTeamStandingsView(
                homeTeamStandings: GameTeamStandings(
                    conference: "West",
                    playoffRank: 1,
                    wins: 67,
                    losses: 15,
                    lastTen: "10-0",
                    conferenceGamesBack: "0.0"
                ),
                awayTeamStandings: GameTeamStandings(
                    conference: "East",
                    playoffRank: 2,
                    wins: 61,
                    losses: 21,
                    lastTen: "8-2",
                    conferenceGamesBack: "3.0"
                ),
                homeTeamName: "Warriors",
                awayTeamName: "Celtics",
                homeTeamLogo: "GSWLogo",
                awayTeamLogo: "BOSLogo"
            )
            .padding()
        }
        .background(Color.black)
        .previewLayout(.sizeThatFits)
    }
}
