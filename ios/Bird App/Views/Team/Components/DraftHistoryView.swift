import SwiftUI

// MARK: - Draft Pick Row View

struct DraftPickRowView: View {
    let draftPick: TeamDraftPick
    @State private var isNavigating = false

    var body: some View {
        ZStack {
            // Hidden NavigationLink - only if player_id exists
            if let playerID = draftPick.playerID {
                NavigationLink(
                    destination: PlayerView(playerID: playerID),
                    isActive: $isNavigating
                ) {
                    EmptyView()
                }
                .opacity(0)
            }

            HStack(spacing: 12) {
                PlayerPhotoView(
                    playerID: draftPick.playerID,
                    name: draftPick.playerName
                )

                VStack(alignment: .leading, spacing: 4) {
                    Text(draftPick.playerName)
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundColor(.white)
                        .lineLimit(1)

                    Text("Rd \(draftPick.roundNumber) · Pick \(draftPick.overallPick)")
                        .font(.system(size: 12, weight: .regular))
                        .foregroundColor(.secondary)
                }

                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
            .onTapGesture {
                if draftPick.playerID != nil {
                    isNavigating = true
                }
            }
        }
    }
}

// MARK: - Draft History Cell View

struct DraftHistoryCellView: View {
    let draftPicks: [TeamDraftPick]

    /// Full-width divider, darker than the card rather than lighter, so rows
    /// read as cut apart instead of outlined.
    private var rule: some View {
        Rectangle()
            .fill(Color.black.opacity(0.22))
            .frame(height: 1)
    }

    private var groupedByYear: [(year: String, picks: [TeamDraftPick])] {
        let sortedPicks = draftPicks.sorted { pick1, pick2 in
            if pick1.season != pick2.season {
                return pick1.season > pick2.season
            }
            return pick1.overallPick < pick2.overallPick
        }

        var groups: [(String, [TeamDraftPick])] = []
        var currentYear: String?
        var currentPicks: [TeamDraftPick] = []

        for pick in sortedPicks {
            if pick.season != currentYear {
                if let year = currentYear {
                    groups.append((year, currentPicks))
                }
                currentYear = pick.season
                currentPicks = [pick]
            } else {
                currentPicks.append(pick)
            }
        }

        if let year = currentYear {
            groups.append((year, currentPicks))
        }

        return groups
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Draft History")
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 12)

            if draftPicks.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "basketball")
                        .font(.system(size: 32))
                        .foregroundColor(.secondary)

                    Text("No draft picks")
                        .font(.system(size: 16))
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 32)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(groupedByYear.enumerated()), id: \.offset) { groupIndex, group in
                        Text(group.year)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(.gray)
                            .padding(.horizontal, 16)
                            .padding(.top, groupIndex == 0 ? 0 : 12)
                            .padding(.bottom, 8)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        // A divider under every pick, including each year's
                        // last, so the line also closes off the year group.
                        // Nothing sits above the first pick — the year
                        // header does.
                        ForEach(Array(group.picks.enumerated()), id: \.offset) { _, pick in
                            DraftPickRowView(draftPick: pick)
                            rule
                        }
                    }
                }
                .padding(.bottom, 12)
            }
        }
        .cellSurface()
    }
}

// MARK: - Preview

#Preview {
    let sampleDraftPicks = [
        TeamDraftPick(playerID: 203507, playerName: "Giannis Antetokounmpo", roundNumber: 1, overallPick: 15, season: "2013"),
        TeamDraftPick(playerID: 1628368, playerName: "Thon Maker", roundNumber: 1, overallPick: 10, season: "2016"),
        TeamDraftPick(playerID: nil, playerName: "Unknown Player", roundNumber: 2, overallPick: 45, season: "2015"),
    ]

    VStack {
        DraftHistoryCellView(draftPicks: sampleDraftPicks)
            .padding()

        Spacer()
    }
    .background(Color.black)
}
