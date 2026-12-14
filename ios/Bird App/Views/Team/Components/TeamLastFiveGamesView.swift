import SwiftUI

struct TeamLastFiveGamesView: View {
    let games: [TeamGameLog]      // keep sending the full log
    let teamAbbr: String
    let onViewAllTapped: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Last 5 Games")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)

                Spacer()

                Button(action: onViewAllTapped) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.white.opacity(0.5))
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            
            TeamLastFiveStrip(games: games, teamAbbr: teamAbbr)
        }
        .cellSurface(cornerRadius: 12)
        .padding(.horizontal, 8)
    }
}

// MARK: - Compact "Team form" strip
struct TeamLastFiveStrip: View {
    let games: [TeamGameLog]         // most-recent first
    let teamAbbr: String

    private struct CompactGame: Identifiable {
        let id = UUID()
        let scoreText: String
        let dateText: String
        let resultColor: Color
        let opponentAbbr: String
        let game: TeamGameLog  // Keep full game data for navigation
    }

    /// "2026-03-05" → "3/5" — no leading zeros on either part.
    private static func formatDate(_ str: String) -> String {
        let parser = DateFormatter()
        parser.dateFormat = "yyyy-MM-dd"
        guard let date = parser.date(from: String(str.prefix(10))) else { return "" }

        let formatter = DateFormatter()
        formatter.dateFormat = "M/d"
        return formatter.string(from: date)
    }

    private var compact: [CompactGame] {
        games.prefix(5).map { g in
            let isHome = g.homeTeamAbbr == teamAbbr
            let teamScore = isHome ? g.homeScore : g.awayScore
            let oppScore  = isHome ? g.awayScore : g.homeScore

            let won   =  isHome ? g.homeScore > g.awayScore
                                : g.awayScore > g.homeScore
            let drew  = g.homeScore == g.awayScore

            let colour: Color = drew
                ? .gray.opacity(0.45)                     // draw
                : won ? Color(red:0.25, green:0.75, blue:0.45)  // win
                      : Color(red:0.85, green:0.35, blue:0.35)  // loss

            return CompactGame(
                scoreText: "\(teamScore)  –  \(oppScore)",
                dateText: Self.formatDate(g.gameDate),
                resultColor: colour,
                opponentAbbr: isHome ? g.awayTeamAbbr : g.homeTeamAbbr,
                game: g
            )
        }
    }
    
    var body: some View {
        HStack(spacing: 0) {
            ForEach(compact) { compactGame in
                NavigationLink {
                    GameDetailView(
                        gameID: compactGame.game.gameID,
                        homeTeamID: compactGame.game.homeTeamID,
                        awayTeamID: compactGame.game.awayTeamID,
                        status: "Final",
                        clock: nil,
                        network: nil,
                        homeScore: Int(compactGame.game.homeScore),
                        awayScore: Int(compactGame.game.awayScore),
                        homeTeamName: compactGame.game.homeTeamName,
                        awayTeamName: compactGame.game.awayTeamName,
                        homeTeamAbbr: compactGame.game.homeTeamAbbr,
                        awayTeamAbbr: compactGame.game.awayTeamAbbr,
                        homeTeamRecord: nil,
                        awayTeamRecord: nil
                    )
                } label: {
                    VStack(spacing: 8) {
                        // GAME DATE — same style as the schedule row dates
                        Text(compactGame.dateText)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.white.opacity(0.5))
                            .fixedSize()
                            .padding(.bottom, 4)

                        Image(compactGame.opponentAbbr + "Logo")
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 23, height: 23)

                        RoundedRectangle(cornerRadius: 1.25)
                            .fill(compactGame.resultColor)
                            .frame(width: 22, height: 2.5)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
        .padding(.horizontal, 8)
        // Extra room above so the dates clear the section header, less the 4pt
        // now sitting under each date, which keeps the cell the same height
        .padding(.top, 14)
        .padding(.bottom, 12)
    }
}
