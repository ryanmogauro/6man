import SwiftUI

struct TopSeasonsView: View {
    let seasons: [TopSeason]
    @State private var isExpanded = false

    private var displayedSeasons: [TopSeason] {
        isExpanded ? seasons : Array(seasons.prefix(3))
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Seasons")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 8)

            HStack(spacing: 0) {
                Spacer(minLength: 4)

                HStack(spacing: TopSeasonCard.statSpacing) {
                    ForEach(TopSeasonCard.statLabels, id: \.self) { label in
                        Text(label)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.gray)
                            .frame(width: TopSeasonCard.statWidth)
                    }
                }
                .padding(.trailing, TopSeasonCard.statTrailingInset)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 4)

            VStack(spacing: 0) {
                ForEach(displayedSeasons.indices, id: \.self) { index in
                    let season = displayedSeasons[index]
                    TopSeasonCard(
                        season: season,
                        isLast: index == displayedSeasons.count - 1
                    )
                    .padding(.horizontal, 16)
                    .id("\(season.id)-\(isExpanded)")
                }

                if seasons.count > 3 {
                    Button {
                        isExpanded.toggle()
                    } label: {
                        HStack(spacing: 4) {
                            Text(isExpanded ? "Less" : "More")
                                .font(.system(size: 12, weight: .medium, design: .rounded))
                            Image(systemName: "chevron.down")
                                .font(.system(size: 9, weight: .semibold))
                                .rotationEffect(.degrees(isExpanded ? 180 : 0))
                        }
                        .foregroundColor(.gray)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
            .padding(.bottom, 8)
        }
        .cellSurface(cornerRadius: 12)
    }
}

struct TopSeasonCard: View {
    let season: TopSeason
    let isLast: Bool

    /// Shared with the header row so labels sit over their values.
    static let statWidth: CGFloat = 42
    static let statSpacing: CGFloat = 4
    /// Shifts the whole value block left off the card's edge.
    static let statTrailingInset: CGFloat = -6
    static let statLabels = ["GP", "PPG", "REB", "AST"]

    /// "DAL, LAL" → ["DAL", "LAL"] for seasons split across teams.
    private var teams: [String] {
        season.teamAbbreviation
            .components(separatedBy: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            // Team logo over abbreviation, arrows between mid-season moves
            HStack(spacing: 4) {
                ForEach(Array(teams.enumerated()), id: \.offset) { index, team in
                    if index > 0 {
                        Image(systemName: "arrow.right")
                            .font(.system(size: 8, weight: .semibold))
                            .foregroundColor(.white.opacity(0.4))
                    }

                    VStack(spacing: 2) {
                        Image(team + "Logo")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 28, height: 28)

                        Text(team)
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.6))
                    }
                }
            }

            Text(season.seasonDisplayName)
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(0.85))
                .fixedSize()

            Spacer(minLength: 4)

            // Values only — the labels live in the card's header row
            HStack(spacing: Self.statSpacing) {
                statValue("\(season.gp)")
                statValue(String(format: "%.1f", season.ppg))
                statValue(String(format: "%.1f", season.rpg))
                statValue(String(format: "%.1f", season.apg))
            }
            .padding(.trailing, Self.statTrailingInset)
        }
        // Trimmed to offset the taller logo, so the row height is unchanged
        .padding(.vertical, 8)
        .overlay(alignment: .bottom) {
            if !isLast {
                Rectangle()
                    .fill(Color.black.opacity(0.22))
                    .frame(height: 1)
            }
        }
    }

    /// Matches the value styling of the season tab's game row pills.
    private func statValue(_ text: String) -> some View {
        Text(text)
            .font(.custom("SFProRounded-Medium", size: 15))
            .fontWeight(.bold)
            .foregroundColor(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(width: Self.statWidth)
    }
}

#if DEBUG
struct TopSeasonsView_Previews: PreviewProvider {
    static let sampleSeasons: [TopSeason] = [
        TopSeason(
            playerId: 977,
            seasonId: 20050,
            teamAbbreviation: "LAL",
            playerAge: 27,
            gp: 80,
            gs: 80,
            mpg: 41.0,
            fgPct: 0.45,
            fg3Pct: 0.347,
            ftPct: 0.85,
            orpg: 0.9,
            drpg: 4.4,
            rpg: 5.3,
            apg: 4.5,
            spg: 1.8,
            bpg: 0.4,
            topg: 3.1,
            pfpg: 2.9,
            ppg: 35.4,
            fantasyPpg: 47.43
        )
    ]
    
    static var previews: some View {
        TopSeasonsView(seasons: sampleSeasons)
            .preferredColorScheme(.dark)
            .padding()
    }
}
#endif
