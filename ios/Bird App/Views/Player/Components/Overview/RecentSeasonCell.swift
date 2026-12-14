import SwiftUI

struct RecentSeasonCell: View {
    let recentSeason: RecentSeason
    let onSeasonTap: () -> Void

    private var seasonString: String {
        let seasonIdString = String(recentSeason.seasonId)
        guard seasonIdString.count == 5 else { return "Season" }

        let yearString = String(seasonIdString.prefix(4))
        guard let year = Int(yearString) else { return "Season" }

        let nextYear = String(year + 1).suffix(2)
        return "\(year)-\(nextYear) Regular Season"
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image("NBALogo")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 20, height: 20)
                    .padding(.leading, 2)

                Text(seasonString)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.9)

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white.opacity(0.4))
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 10)
            .contentShape(Rectangle())
            .onTapGesture {
                onSeasonTap()
            }

            Spacer().frame(height: 16)

            HStack(spacing: 4) {
                RecentSeasonStatItem(label: "Games", value: formatStat(recentSeason.gamesPlayed))
                RecentSeasonStatItem(label: "PPG", value: formatStat(recentSeason.pointsPerGame))
                RecentSeasonStatItem(label: "APG", value: formatStat(recentSeason.assistsPerGame))
                RecentSeasonStatItem(label: "RPG", value: formatStat(recentSeason.reboundsPerGame))
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 18)
        }
        .cellSurface(cornerRadius: 12)
    }

    private func formatStat<T>(_ value: T?) -> String {
        if let intValue = value as? Int {
            return "\(intValue)"
        } else if let doubleValue = value as? Double {
            return String(format: "%.1f", doubleValue)
        }
        return "-"
    }
}

private struct RecentSeasonStatItem: View {
    let label: String
    let value: String

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 16, weight: .medium))
                .foregroundColor(.white)

            Text(label)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(0.5))
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Preview
struct RecentSeasonCell_Previews: PreviewProvider {
    static var previews: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 16) {
                RecentSeasonCell(
                    recentSeason: RecentSeason(
                        seasonId: 20240,
                        gamesPlayed: 70,
                        pointsPerGame: 24.4,
                        assistsPerGame: 8.2,
                        reboundsPerGame: 7.8
                    ),
                    onSeasonTap: { print("Season tapped") }
                )
                .padding(.horizontal)
            }
        }
    }
}
