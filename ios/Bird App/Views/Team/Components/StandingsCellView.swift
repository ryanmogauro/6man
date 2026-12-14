import SwiftUI

struct StandingsCellView: View {
    let standings: [TeamStandings]
    /// Abbreviation of the team whose page this is — its row is highlighted.
    let abbr: String

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                Image("NBALogo")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 18, height: 18)
                Text("Conference Standings")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)
                Spacer()
            }
            .padding(.top, 14)
            .padding(.bottom, 8)
            .padding(.horizontal, 16)

            // Column labels — trailing-aligned over the stat columns
            HStack(spacing: 0) {
                Spacer()
                Text("G").statHeader
                Text("W").statHeader
                Text("L").statHeader
                Text("L10").statHeader
                Text("GB").statHeader
            }
            .padding(.horizontal, 12)
            .padding(.top, 8)
            .padding(.bottom, 12)

            if showsRule(above: 0) {
                rule
            }

            VStack(spacing: 0) {
                ForEach(Array(standings.enumerated()), id: \.element.id) { index, team in
                    teamRow(team)

                    if index < standings.count - 1, showsRule(above: index + 1) {
                        rule
                    }
                }
            }
        }
        .cellSurface(cornerRadius: 12)
    }
    
    /// Row index of the team in context, if it's among those shown.
    private var highlightedIndex: Int? {
        standings.firstIndex { $0.abbreviation == abbr }
    }

    /// Drawn only when neither row it separates is highlighted. Index 0 is the divider under the column labels.
    private func showsRule(above index: Int) -> Bool {
        guard let highlighted = highlightedIndex else { return true }
        return highlighted != index && highlighted != index - 1
    }

    private var rule: some View { CellDivider() }

    private func teamRow(_ team: TeamStandings) -> some View {
        let isContextTeam = team.abbreviation == abbr

        return HStack(spacing: 8) {
            Text("\(team.conferenceRank)")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.white.opacity(0.9))
                .frame(width: 28, alignment: .center)

            HStack(spacing: 8) {
                Image("\(team.abbreviation)Logo")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 20, height: 20)

                Text(team.nickname)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }

            Spacer()

            HStack(spacing: 0) {
                Text("\(team.wins + team.losses)").statValue
                Text("\(team.wins)").statValue
                Text("\(team.losses)").statValue
                Text(formatL10(team.l10)).statValue
                Text(formatGB(team.gamesBack)).statValue
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color.white.opacity(isContextTeam ? 0.07 : 0))
    }

    private func formatGB(_ gb: Double?) -> String {
        if gb == nil || gb == 0 { return "-" }
        return String(format: "%.1f", gb!)
    }
    private func formatL10(_ l10: String?) -> String {
        guard let l10 = l10, !l10.isEmpty else { return "-" }
        return l10
    }
}

extension Text {
    var statHeader: some View {
        self.font(.system(size: 12, weight: .semibold))
            .foregroundColor(.white.opacity(0.5))
            .frame(width: 35, alignment: .center)
    }
    var statValue: some View {
        self.font(.system(size: 13, weight: .medium))
            .foregroundColor(.white.opacity(0.9))
            .frame(width: 35, alignment: .center)
    }
}
