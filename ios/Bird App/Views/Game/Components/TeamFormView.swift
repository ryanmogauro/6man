import SwiftUI

struct TeamFormView: View {
    let lastFiveGames: LastFiveGamesData
    let awayTeamAbbr: String
    let homeTeamAbbr: String
    
    var body: some View {
        VStack(spacing: 0) {
            Text("Team form")
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 12)

            // two columns – away (left) + home (right)
            HStack(alignment: .top, spacing: 40) {
                column(for: lastFiveGames.awayTeam,
                       perspective: awayTeamAbbr,
                       side: .left)
                
                column(for: lastFiveGames.homeTeam,
                       perspective: homeTeamAbbr,
                       side: .right)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
        }
        .frame(maxWidth: .infinity)
        .cellSurface(cornerRadius: 12)
    }
    
    // helper so the two columns share one code path
    @ViewBuilder
    private func column(for games: [GameResult],
                        perspective team: String,
                        side: ColumnSide) -> some View {
        VStack(spacing: 10) {
            ForEach(games.prefix(5).reversed(), id: \.gameId) { game in
                OpponentGameRow(game: game,
                                teamAbbr: team,
                                side: side)
            }
        }
        .frame(maxWidth: .infinity,
               alignment: side == .left ? .leading : .trailing)
    }
}

enum ColumnSide { case left, right }

struct OpponentGameRow: View {
    let game: GameResult
    let teamAbbr: String    // the club whose perspective we’re showing
    let side: ColumnSide    // to mirror the layout

    private let logoSize: CGFloat = 24
    
    private var isTeamHome: Bool { game.homeTeamAbbr == teamAbbr }
    private var opponentAbbr: String { isTeamHome ? game.awayTeamAbbr
                                                  : game.homeTeamAbbr }
    private var prefixText: String { isTeamHome ? "vs" : "@" }
    
    private var teamScore: Int { isTeamHome ? game.homeScore : game.awayScore }
    private var oppScore : Int { isTeamHome ? game.awayScore : game.homeScore }
    
    private var underlineColor: Color {
        if teamScore > oppScore { return Color(red: 0.25, green: 0.75, blue: 0.45) } // win
        if teamScore < oppScore { return Color(red: 0.85, green: 0.35, blue: 0.35) } // loss
        return .gray // draw
    }
    
    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            if side == .left {
                opponentLogo
                prefixView
            } else {
                prefixView
                opponentLogo
            }
        }
    }
    
    private var prefixView: some View {
        Text(prefixText)
            .font(.system(size: 13, weight: .medium))
            .foregroundColor(.secondary)
            .frame(width: 22, height: logoSize,
                   alignment: side == .left ? .leading : .trailing)
    }
    
    private var opponentLogo: some View {
        VStack(spacing: 4) {
            Image(opponentAbbr + "Logo")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: logoSize, height: logoSize)

            Rectangle()
                .fill(underlineColor)
                .frame(width: logoSize - 4, height: 2.5)
                .cornerRadius(1.25)
        }
    }
}

// MARK: - Preview

#if DEBUG
struct TeamFormView_Previews: PreviewProvider {
    static var previews: some View {
        TeamFormView(
            lastFiveGames: sampleLastFiveGames,
            awayTeamAbbr: "MIL",
            homeTeamAbbr: "IND"
        )
        .preferredColorScheme(.dark)
        .previewLayout(.sizeThatFits)
    }
    
    static var sampleLastFiveGames: LastFiveGamesData {
        LastFiveGamesData(
            awayTeam: [
                GameResult(
                    gameDate: "2025-04-29T00:00:00Z",
                    gameId: 42400135,
                    homeScore: 119,
                    awayScore: 118,
                    homeTeamAbbr: "IND",
                    awayTeamAbbr: "MIL"
                ),
                GameResult(
                    gameDate: "2025-04-27T00:00:00Z",
                    gameId: 42400134,
                    homeScore: 103,
                    awayScore: 129,
                    homeTeamAbbr: "MIL",
                    awayTeamAbbr: "IND"
                ),
                GameResult(
                    gameDate: "2025-04-25T00:00:00Z",
                    gameId: 42400133,
                    homeScore: 109,
                    awayScore: 94,
                    homeTeamAbbr: "IND",
                    awayTeamAbbr: "MIL"
                ),
                GameResult(
                    gameDate: "2025-04-23T00:00:00Z",
                    gameId: 42400132,
                    homeScore: 112,
                    awayScore: 97,
                    homeTeamAbbr: "MIL",
                    awayTeamAbbr: "IND"
                ),
                GameResult(
                    gameDate: "2025-04-21T00:00:00Z",
                    gameId: 42400131,
                    homeScore: 105,
                    awayScore: 105,
                    homeTeamAbbr: "IND",
                    awayTeamAbbr: "MIL"
                )
            ],
            homeTeam: [
                GameResult(
                    gameDate: "2025-04-29T00:00:00Z",
                    gameId: 42400145,
                    homeScore: 119,
                    awayScore: 118,
                    homeTeamAbbr: "IND",
                    awayTeamAbbr: "BOS"
                ),
                GameResult(
                    gameDate: "2025-04-27T00:00:00Z",
                    gameId: 42400144,
                    homeScore: 103,
                    awayScore: 95,
                    homeTeamAbbr: "IND",
                    awayTeamAbbr: "PHI"
                ),
                GameResult(
                    gameDate: "2025-04-25T00:00:00Z",
                    gameId: 42400143,
                    homeScore: 109,
                    awayScore: 112,
                    homeTeamAbbr: "MIA",
                    awayTeamAbbr: "IND"
                ),
                GameResult(
                    gameDate: "2025-04-23T00:00:00Z",
                    gameId: 42400142,
                    homeScore: 97,
                    awayScore: 97,
                    homeTeamAbbr: "IND",
                    awayTeamAbbr: "CLE"
                ),
                GameResult(
                    gameDate: "2025-04-21T00:00:00Z",
                    gameId: 42400141,
                    homeScore: 110,
                    awayScore: 105,
                    homeTeamAbbr: "CHI",
                    awayTeamAbbr: "IND"
                )
            ]
        )
    }
}
#endif
