import SwiftUI

struct SeasonAveragesView: View {
    let seasonStats: PlayerSeasonStats?
    let shots: [Shot]?
    let playerPhotoURL: String?
    let playerName: String?
    var awards: [SeasonAward] = []
    let availableSeasons: [Int]
    @Binding var selectedSeason: Int
    @State private var showingAllAverages = false

    /// Parse "DAL, LAL" into ["DAL", "LAL"]
    private var teams: [String] {
        guard let abbr = seasonStats?.teamAbbr else { return [] }
        return abbr.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) }
    }

    var body: some View {
        VStack(spacing: 12) {
            header

            statsCard
        }
    }

    /// The season card. Only the chevron carries the menu: a full-width label
    /// would anchor the dropdown to the card's leading edge and animate the
    /// whole row on press.
    private var header: some View {
        HStack(spacing: 8) {
            Image("NBALogo")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 22, height: 22)

            Text("\(formatSeason(selectedSeason)) Season")
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundColor(.white)

            Spacer()

            Menu {
                ForEach(availableSeasons.sorted(by: >), id: \.self) { season in
                    Button(formatSeason(season)) {
                        selectedSeason = season
                    }
                }
            } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.gray)
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .cellSurface(cornerRadius: 12)
    }

    /// Matches the season picker's own label format, e.g. "2024-25".
    private func formatSeason(_ season: Int) -> String {
        let startYear = season / 10
        return "\(startYear)-\(String(startYear + 1).suffix(2))"
    }

    private var statsCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Team logo(s) in the top-left, expand control in the top-right
            HStack(alignment: .top) {
                HStack(spacing: 0) {
                    ForEach(Array(teams.enumerated()), id: \.offset) { index, team in
                        if index > 0 {
                            Image(systemName: "arrow.right")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(.white.opacity(0.4))
                                .padding(.horizontal, 6)
                        }

                        Image("\(team)Logo")
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 28, height: 28)

                        Text(team)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.gray)
                            .padding(.leading, 4)
                    }
                }

                Spacer()

                Button(action: {
                    showingAllAverages = true
                }) {
                    Image(systemName: "chevron.up")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.gray)
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PlainButtonStyle())
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 6)

            if let stats = seasonStats {
                HStack(spacing: 20) {
                    SeasonAvgStat(value: stats.pts, label: "PPG")
                    SeasonAvgStat(value: stats.reb, label: "RPG")
                    SeasonAvgStat(value: stats.ast, label: "APG")
                    SeasonAvgStat(value: stats.stl, label: "SPG")
                    SeasonAvgStat(value: stats.blk, label: "BPG")
                }
                .padding(.horizontal, 16)

                // Full-width divider, darker than the card rather than
                // lighter, matching the app's other cells
                Rectangle()
                    .fill(Color.black.opacity(0.22))
                    .frame(height: 1)

                HStack {
                    Text("Games Played")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(.gray)

                    Spacer()

                    Text("\(stats.gp)")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white)
                }
                .padding(.horizontal, 16)

                HStack {
                    Text("Games Started")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(.gray)

                    Spacer()

                    Text("\(stats.gs)")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, (awards.isEmpty && stats.avg6manRating == nil) ? 16 : 0)

                if let rating = stats.avg6manRating {
                    HStack {
                        Text("Avg 6man Rating")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundColor(.gray)

                        Spacer()

                        Text(String(format: "%.2f", rating))
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, awards.isEmpty ? 16 : 0)
                }

                // Accolades — only when the season produced awards. Baseline
                // alignment keeps the label level with the first award even
                // when the list runs to several lines.
                if !awards.isEmpty {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Accolades")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundColor(.gray)

                        Spacer(minLength: 12)

                        VStack(alignment: .trailing, spacing: 4) {
                            ForEach(Array(awards.enumerated()), id: \.offset) { _, award in
                                Text(award.awardTitle)
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundColor(.gray)
                                    .multilineTextAlignment(.trailing)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)
                }
            } else {
                Text("No stats available")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(.gray)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)
            }
        }
        .cellSurface(cornerRadius: 12)
        .sheet(isPresented: $showingAllAverages) {
            AllAveragesView(seasonStats: seasonStats, shots: shots, playerPhotoURL: playerPhotoURL, playerName: playerName)
        }
    }
}

struct SeasonAvgStat: View {
    let value: Double
    let label: String

    var body: some View {
        VStack(spacing: 4) {
            Text(String(format: "%.1f", value))
                .font(.system(size: 20, weight: .medium))
                .foregroundColor(.white.opacity(0.85))

            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(.gray)
        }
        .frame(maxWidth: .infinity)
    }
}

struct AllAveragesView: View {
    let seasonStats: PlayerSeasonStats?
    let shots: [Shot]?
    let playerPhotoURL: String?
    let playerName: String?
    @Environment(\.dismiss) private var dismiss

    private var teams: [String] {
        guard let abbr = seasonStats?.teamAbbr else { return [] }
        return abbr.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) }
    }

    private var seasonLabel: String {
        guard let season = seasonStats?.season else { return "" }
        let next = (season + 1) % 100
        return "\(season)-\(String(format: "%02d", next))"
    }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 0) {
                    VStack(spacing: 0) {
                        HStack {
                            Spacer()
                            Button("Done") { dismiss() }
                                .foregroundColor(.white)
                                .font(.system(size: 16, weight: .semibold))
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 20)
                        .padding(.bottom, 8)

                        VStack(spacing: 12) {
                            if let urlString = playerPhotoURL, let url = URL(string: urlString) {
                                AsyncImage(url: url) { image in
                                    image.resizable().aspectRatio(contentMode: .fill)
                                } placeholder: {
                                    Circle().fill(Color.gray.opacity(0.3))
                                }
                                .frame(width: 80, height: 80)
                                .clipShape(Circle())
                            } else {
                                Circle()
                                    .fill(Color.gray.opacity(0.3))
                                    .frame(width: 80, height: 80)
                            }

                            if let name = playerName {
                                Text(name)
                                    .font(.system(size: 22, weight: .semibold))
                                    .foregroundColor(.white)
                            }

                            HStack(spacing: 8) {
                                HStack(spacing: 4) {
                                    ForEach(Array(teams.enumerated()), id: \.offset) { index, team in
                                        if index > 0 {
                                            Image(systemName: "arrow.right")
                                                .font(.system(size: 9, weight: .semibold))
                                                .foregroundColor(.white.opacity(0.4))
                                                .padding(.horizontal, 2)
                                        }
                                        Image("\(team)Logo")
                                            .resizable()
                                            .aspectRatio(contentMode: .fit)
                                            .frame(width: 22, height: 22)
                                    }
                                }

                                Text("•")
                                    .foregroundColor(.gray)
                                    .font(.system(size: 11))

                                Text(seasonLabel)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(.white)

                                Text("Season Averages")
                                    .font(.system(size: 13, weight: .regular))
                                    .foregroundColor(.white.opacity(0.6))
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, 16)

                        if let stats = seasonStats {
                            let grid = mainStatRows(stats)
                            let rows = (grid.count + 3) / 4
                            VStack(spacing: 10) {
                                ForEach(0..<rows, id: \.self) { row in
                                    HStack(spacing: 10) {
                                        ForEach(0..<4) { col in
                                            let index = row * 4 + col
                                            if index < grid.count {
                                                let stat = grid[index]
                                                VStack(spacing: 6) {
                                                    Text(stat.value)
                                                        .font(.system(size: 20, weight: .bold))
                                                        .foregroundColor(.white)
                                                    Text(stat.label)
                                                        .font(.system(size: 11, weight: .medium))
                                                        .foregroundColor(.gray)
                                                        .textCase(.uppercase)
                                                        .lineLimit(1)
                                                        .minimumScaleFactor(0.8)
                                                }
                                                .frame(maxWidth: .infinity)
                                                .padding(.vertical, 14)
                                                .background(Color.white.opacity(0.08))
                                                .cornerRadius(10)
                                            } else {
                                                Color.clear.frame(maxWidth: .infinity)
                                            }
                                        }
                                    }
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 16)
                        } else {
                            Text("No stats available")
                                .font(.system(size: 16, weight: .medium))
                                .foregroundColor(.gray)
                                .padding(.vertical, 40)
                        }

                        if let shots = shots, !shots.isEmpty {
                            Divider()
                                .background(Color.gray.opacity(0.2))
                                .padding(.horizontal, 16)

                            VStack(alignment: .leading, spacing: 12) {
                                Text("Shot Chart")
                                    .font(.system(size: 18, weight: .semibold))
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity, alignment: .leading)

                                ShotChartView(shots: shots)
                                    .frame(maxWidth: .infinity, alignment: .center)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                        }
                    }
                    .cellSurface(cornerRadius: 12)

                    Spacer(minLength: 100)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
            }
            .background(Color.black.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarHidden(true)
        }
    }

    private func mainStatRows(_ stats: PlayerSeasonStats) -> [(label: String, value: String)] {
        [
            ("min",  String(format: "%.1f", stats.min)),
            ("pts",  String(format: "%.1f", stats.pts)),
            ("reb",  String(format: "%.1f", stats.reb)),
            ("ast",  String(format: "%.1f", stats.ast)),
            ("stl",  String(format: "%.1f", stats.stl)),
            ("blk",  String(format: "%.1f", stats.blk)),
            ("to",   String(format: "%.1f", stats.turnover)),
            ("pf",   String(format: "%.1f", stats.pf)),
            ("fg%",  formatPct(stats.fgPct)),
            ("3p%",  formatPct(stats.fg3Pct)),
            ("ft%",  formatPct(stats.ftPct)),
            ("gp",   "\(stats.gp)"),
            ("6man", format6man(stats.avg6manRating))
        ]
    }

    private func format6man(_ value: Double?) -> String {
        guard let v = value else { return "—" }
        return String(format: "%.2f", v)
    }

    private func formatPct(_ value: Double?) -> String {
        guard let v = value else { return "—" }
        return String(format: "%.1f", v * 100)
    }
}
