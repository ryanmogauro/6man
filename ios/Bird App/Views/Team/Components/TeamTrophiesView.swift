import SwiftUI

/// FotMob-style "Trophies" card: one row per competition with the trophy
/// image, a "Last won" line when the team has won it, and the win count on
/// the trailing edge. Rows with wins expand (accolades-style) to list years.
struct TeamTrophiesCellView: View {
    let awards: [TeamAward]

    @State private var expandedTypes: Set<String> = []

    private var conferenceYears: [Int] { years(ofType: "Conference") }
    private var finalsYears: [Int] { years(ofType: "Finals") }
    private var cupYears: [Int] { years(ofType: "NBA Cup") }

    private func years(ofType type: String) -> [Int] {
        awards.filter { $0.award_type == type }
            .map(\.year_awarded)
            .sorted(by: >)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Trophies")
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundColor(.white)
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 4)

            trophyRow(
                type: "Finals",
                title: "NBA Finals Champions",
                asset: "Finals2022Logo",
                years: finalsYears,
                iconSize: 36
            )

            Rectangle()
                .fill(Color.white.opacity(0.05))
                .frame(height: 0.5)
                .padding(.leading, 68)

            trophyRow(
                type: "Conference",
                title: "Conference Champions",
                asset: "ConfFinalsTrophy",
                years: conferenceYears
            )

            // NBA Cup only appears once a team has actually won it.
            if !cupYears.isEmpty {
                Rectangle()
                    .fill(Color.white.opacity(0.05))
                    .frame(height: 0.5)
                    .padding(.leading, 68)

                trophyRow(
                    type: "NBA Cup",
                    title: "NBA Cup Champions",
                    asset: "NBACupTrophy",
                    years: cupYears
                )
            }
        }
        .padding(.bottom, 4)
        .cellSurface(cornerRadius: 12)
    }

    private func trophyRow(type: String, title: String, asset: String, years: [Int], iconSize: CGFloat = 40) -> some View {
        let count = years.count
        let isExpanded = expandedTypes.contains(type)

        return VStack(alignment: .leading, spacing: 0) {
            Button {
                guard count > 0 else { return }
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                    if isExpanded {
                        expandedTypes.remove(type)
                    } else {
                        expandedTypes.insert(type)
                    }
                }
            } label: {
                HStack(spacing: 12) {
                    // Image can render smaller than the fixed 40pt slot so
                    // both rows' text and dividers stay aligned.
                    Image(asset)
                        .resizable()
                        .scaledToFit()
                        .frame(width: iconSize, height: iconSize)
                        .frame(width: 40, height: 40)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.white)

                        if let lastWon = years.first {
                            Text("Last won \(String(lastWon))")
                                .font(.system(size: 12, weight: .regular))
                                .foregroundColor(.gray)
                        }
                    }

                    Spacer()

                    Text("\(count)")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundColor(count > 0 ? .white : .gray)

                    // Hidden (not removed) when there's nothing to expand,
                    // so the counts on both rows stay aligned.
                    Image(systemName: "chevron.down")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.gray.opacity(0.6))
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                        .opacity(count > 0 ? 1 : 0)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .contentShape(Rectangle())
            }
            .buttonStyle(PlainButtonStyle())

            if isExpanded, count > 0 {
                Text(years.map(String.init).joined(separator: ", "))
                    .font(.system(size: 14, weight: .regular))
                    .foregroundColor(.gray.opacity(0.8))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 12)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

// MARK: - Preview

#if DEBUG
struct TeamTrophiesCellView_Previews: PreviewProvider {
    static var previews: some View {
        VStack(spacing: 16) {
            TeamTrophiesCellView(awards: [
                TeamAward(id: 79, team_id: "1610612765", team_abbreviation: "DET", year_awarded: 2004, award_type: "Finals"),
                TeamAward(id: 78, team_id: "1610612765", team_abbreviation: "DET", year_awarded: 1990, award_type: "Finals"),
                TeamAward(id: 77, team_id: "1610612765", team_abbreviation: "DET", year_awarded: 1989, award_type: "Finals"),
                TeamAward(id: 191, team_id: "1610612765", team_abbreviation: "DET", year_awarded: 2005, award_type: "Conference"),
                TeamAward(id: 190, team_id: "1610612765", team_abbreviation: "DET", year_awarded: 2004, award_type: "Conference"),
                TeamAward(id: 503, team_id: "1610612765", team_abbreviation: "DET", year_awarded: 2026, award_type: "Division"),
            ])

            // Team with no trophies — both rows show a plain zero.
            TeamTrophiesCellView(awards: [])
        }
        .padding()
        .background(Color.black)
        .preferredColorScheme(.dark)
    }
}
#endif
