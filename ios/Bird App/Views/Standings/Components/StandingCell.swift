import SwiftUI

struct StandingCell: View {
    let standing: Standing
    let rank: Int
    /// Season start year, so an old standings page shows the logo and name the
    /// team actually wore. nil means the current era.
    let season: Int?
    let filter: StandingsFilter
    let isLastInSection: Bool

    var body: some View {
        HStack(spacing: 8) {
            Text("\(rank)")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.white.opacity(0.9))
                .frame(width: 28, alignment: .center)

            HStack(spacing: 8) {
                TeamLogo(teamID: standing.teamId, season: season, size: 20)

                Text(TeamAssets.nickname(teamID: standing.teamId, season: season) ?? standing.nickname)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }

            Spacer()

            statsView
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 14)
        // No fill: the section card's surface shows through instead.
        .overlay(
            Rectangle()
                .fill(Color.white.opacity(0.05))
                .frame(height: isLastInSection ? 0 : 0.5),
            alignment: .bottom
        )
    }

    @ViewBuilder
    private var statsView: some View {
        HStack(spacing: 0) {
            // Common stats for all filters: W, L, L10
            statColumn(value: "\(standing.wins)", width: 28)
            statColumn(value: "\(standing.losses)", width: 28)
            statColumn(value: standing.lastTen ?? "-", width: 36)

            switch filter {
            case .league:
                statColumn(value: standing.homeRecord ?? "-", width: 46)
                statColumn(value: standing.roadRecord ?? "-", width: 46)

            case .conference:
                statColumn(value: standing.conferenceRecord ?? "-", width: 46)
                statColumn(value: ((standing.conferenceGamesBack?.isEmpty ?? true) ? "-" : standing.conferenceGamesBack) ?? " ", width: 36)

            case .division:
                statColumn(value: standing.divisionRecord ?? "-", width: 46)
                statColumn(value: ((standing.divisionGamesBack?.isEmpty ?? true) ? "-" : standing.divisionGamesBack) ?? " ", width: 36)
            }
        }
    }

    private func statColumn(value: String, width: CGFloat) -> some View {
        Text(value)
            .font(.system(size: 13, weight: .medium))
            .foregroundColor(.white.opacity(0.9))
            .frame(width: width, alignment: .center)
    }
}

struct StandingsTableHeader: View {
    let filter: StandingsFilter

    var body: some View {
        HStack(spacing: 8) {
            Text("#")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.white.opacity(0.5))
                .frame(width: 28, alignment: .center)

            Text("Team")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.white.opacity(0.5))
                .padding(.leading, 8)

            Spacer()

            statsHeaders
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        // No fill: the column labels sit on the card's surface, so the whole
        // cell reads as one continuous pane.
    }

    @ViewBuilder
    private var statsHeaders: some View {
        HStack(spacing: 0) {
            headerColumn(text: "W", width: 28)
            headerColumn(text: "L", width: 28)
            headerColumn(text: "L10", width: 36)

            switch filter {
            case .league:
                headerColumn(text: "HOME", width: 46)
                headerColumn(text: "AWAY", width: 46)

            case .conference:
                headerColumn(text: "CONF", width: 46)
                headerColumn(text: "GB", width: 36)

            case .division:
                headerColumn(text: "DIV", width: 46)
                headerColumn(text: "GB", width: 36)
            }
        }
    }

    private func headerColumn(text: String, width: CGFloat) -> some View {
        Text(text)
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(.white.opacity(0.5))
            .frame(width: width, alignment: .center)
    }
}
