import SwiftUI

struct TopPerformancesView: View {
    let performances: [TopPerformance]
    let onSelect: (TopPerformance) -> Void

    private var ranked: [TopPerformance] { Array(performances.prefix(10)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Top Performances")
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundColor(.white)
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 8)

            LazyVStack(spacing: 0) {
                ForEach(Array(ranked.enumerated()), id: \.element.id) { index, performance in
                    TopPerformanceRow(
                        performance: performance,
                        rank: index + 1,
                        isLast: index == ranked.count - 1
                    ) {
                        onSelect(performance)
                    }
                }
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 16)
        }
        .cellSurface(cornerRadius: 12)
    }
}

private struct TopPerformanceRow: View {
    let performance: TopPerformance
    let rank: Int
    let isLast: Bool
    let onTap: () -> Void

    private let logoSize: CGFloat = 20

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 6) {
                header
                statRow
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 12)
            .padding(.trailing, 16)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
            .overlay(
                Rectangle()
                    .fill(Color.white.opacity(0.05))
                    .frame(height: isLast ? 0 : 0.5),
                alignment: .bottom
            )
        }
        .buttonStyle(PlainButtonStyle())
    }

    // MARK: - Sub-views

    private var header: some View {
        HStack(spacing: 6) {
            Text("\(rank)")
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundColor(.gray)

            Spacer(minLength: 8)

            Text(GameDate.shortDisplay(performance.gameDate))
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundColor(.gray)
                .lineLimit(1)
        }
    }

    private var statRow: some View {
        HStack(alignment: .center, spacing: 12) {
            matchup
                .padding(.leading, 4)

            Spacer(minLength: 6)

            // 8 rather than the seasons row's 12: the matchup block is rigid
            // where that row's team name can shrink, so the gaps are what give
            // five columns and two crests room on a 375pt screen.
            HStack(spacing: 8) {
                GameRowStatPill(value: "\(performance.min)", label: "MIN")
                GameRowStatPill(value: "\(performance.pts)", label: "PTS")
                GameRowStatPill(value: "\(performance.ast)", label: "AST")
                GameRowStatPill(value: "\(performance.reb)", label: "REB")
                ratingColumn
            }
        }
        .frame(minHeight: 44)
        .overlay(alignment: .trailing) { winLossAccent }
    }

    private var ratingColumn: some View {
        VStack(spacing: 3) {
            PlayerRatingPill(
                rating: performance.sixManRating,
                fontSize: 12,
                usesTeamColor: false
            )

            Text("6MAN")
                .font(.system(size: 9, weight: .semibold))
                .foregroundColor(.gray)
                .lineLimit(1)
        }
        .frame(minWidth: 30)
    }

    /// Away at home, both crests in the era they were worn, with the final
    /// score under them.
    private var matchup: some View {
        VStack(spacing: 4) {
            HStack(spacing: 5) {
                TeamLogo(
                    abbreviation: performance.awayTeamAbbr,
                    season: performance.season,
                    size: logoSize
                )

                Text("@")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundColor(.gray.opacity(0.8))

                TeamLogo(
                    abbreviation: performance.homeTeamAbbr,
                    season: performance.season,
                    size: logoSize
                )
            }

            finalScore
        }
    }

    /// The final score, in the crests' own order so each number sits under the
    /// team that put it up. Winner in medium against the loser's light, which
    /// is how the season game rows weigh a score; the row's own result stays
    /// the accent on the trailing edge.
    @ViewBuilder
    private var finalScore: some View {
        if let away = performance.awayTeamScore,
           let home = performance.homeTeamScore {
            let awayWon = away > home

            (Text("\(away)")
                .font(.system(size: 12, weight: awayWon ? .medium : .light))
             + Text("-")
                .font(.system(size: 12, weight: .light))
             + Text("\(home)")
                .font(.system(size: 12, weight: awayWon ? .light : .medium)))
                .foregroundColor(.gray)
                .lineLimit(1)
                .fixedSize()
        }
    }

    @ViewBuilder
    private var winLossAccent: some View {
        if let wl = performance.wl {
            UnevenRoundedRectangle(
                topLeadingRadius: 2.5,
                bottomLeadingRadius: 2.5,
                bottomTrailingRadius: 0,
                topTrailingRadius: 0,
                style: .continuous
            )
            .fill(wl == "W" ? Color.green : Color.red)
            .frame(width: 2.5, height: 28)
            .offset(x: 16)
        }
    }
}

#if DEBUG
struct TopPerformancesView_Previews: PreviewProvider {
    static func sample(
        gameId: Int64,
        date: String,
        opponent: String,
        pts: Int,
        reb: Int,
        ast: Int,
        wl: String?,
        rating: Double,
        homeScore: Int? = nil,
        awayScore: Int? = nil
    ) -> TopPerformance {
        TopPerformance(
            gameId: gameId,
            gameDate: date,
            homeTeamAbbr: "LAL",
            awayTeamAbbr: opponent,
            homeTeamScore: homeScore,
            awayTeamScore: awayScore,
            pts: pts,
            ast: ast,
            reb: reb,
            stl: 3,
            blk: 1,
            performanceScore: 93,
            min: 42,
            fgm: 28,
            fga: 46,
            fgPct: 0.609,
            fg3m: 7,
            fg3a: 13,
            fg3Pct: 0.538,
            ftm: 18,
            fta: 20,
            ftPct: 0.9,
            oreb: 2,
            dreb: 4,
            tov: 3,
            pf: 1,
            wl: wl,
            starter: true,
            sixManRating: rating
        )
    }

    static let samplePerformances: [TopPerformance] = [
        sample(gameId: 20500591, date: "2006-01-22T00:00:00Z", opponent: "TOR",
               pts: 81, reb: 6, ast: 2, wl: "W", rating: 10.0,
               homeScore: 122, awayScore: 104),
        sample(gameId: 20501001, date: "2006-03-16T00:00:00Z", opponent: "SEA",
               pts: 62, reb: 7, ast: 4, wl: "W", rating: 9.4,
               homeScore: 112, awayScore: 90),
        sample(gameId: 20800123, date: "2009-02-02T00:00:00Z", opponent: "NYK",
               pts: 61, reb: 5, ast: 3, wl: "L", rating: 9.1,
               homeScore: 118, awayScore: 126),
        // No recorded result, so no score line either.
        sample(gameId: 21500456, date: "2016-04-13T00:00:00Z", opponent: "UTA",
               pts: 60, reb: 4, ast: 4, wl: nil, rating: 8.8)
    ]

    static var previews: some View {
        ScrollView {
            TopPerformancesView(performances: samplePerformances) { _ in }
                .padding(8)
        }
        .background(Color("BackgroundColor"))
        .preferredColorScheme(.dark)
    }
}
#endif
