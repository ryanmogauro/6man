import SwiftUI

// MARK: - Franchise Leader Row View

struct FranchiseLeaderRowView: View {
    let leader: FranchiseLeader

    var body: some View {
        HStack(spacing: 12) {
            AsyncImage(url: URL(string: "https://cdn.nba.com/headshots/nba/latest/1040x760/\(leader.playerID).png")) { phase in
                switch phase {
                case .success(let image):
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 40, height: 40)
                        .clipShape(Circle())
                case .failure, .empty:
                    Image("DefaultPlayerPhoto")
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 40, height: 40)
                        .clipShape(Circle())
                @unknown default:
                    EmptyView()
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(leader.playerName)
                    .font(.system(size: 15, weight: .medium, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            Spacer()

            Text(formatStatTotal(leader.statTotal))
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(.white.opacity(0.9))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private func formatStatTotal(_ total: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return formatter.string(from: NSNumber(value: total)) ?? "\(total)"
    }
}

// MARK: - Franchise Leaders Cell View

struct FranchiseLeadersCellView: View {
    let franchiseLeaders: [FranchiseLeader]

    /// Full-width divider, darker than the card rather than lighter, so rows
    /// read as cut apart instead of outlined.
    private var rule: some View {
        Rectangle()
            .fill(Color.black.opacity(0.22))
            .frame(height: 1)
    }

    private var groupedLeaders: [(category: String, leaders: [FranchiseLeader])] {
        var groups: [(String, [FranchiseLeader])] = []

        let categoryOrder = ["pts", "reb", "ast", "stl", "blk", "fg3m"]
        let categoryNames: [String: String] = [
            "pts": "Points",
            "reb": "Rebounds",
            "ast": "Assists",
            "stl": "Steals",
            "blk": "Blocks",
            "fg3m": "Three-Pointers Made"
        ]

        for category in categoryOrder {
            let leadersInCategory = franchiseLeaders.filter { $0.statCategory == category }
                .sorted { $0.statTotal > $1.statTotal }

            if !leadersInCategory.isEmpty {
                let displayName = categoryNames[category] ?? category.capitalized
                groups.append((displayName, leadersInCategory))
            }
        }

        // Add any remaining categories not in the predefined order
        let handledCategories = Set(categoryOrder)
        let remainingCategories = Set(franchiseLeaders.map { $0.statCategory }).subtracting(handledCategories)

        for category in remainingCategories.sorted() {
            let leadersInCategory = franchiseLeaders.filter { $0.statCategory == category }
                .sorted { $0.statTotal > $1.statTotal }

            if !leadersInCategory.isEmpty {
                groups.append((category.capitalized, leadersInCategory))
            }
        }

        return groups
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Franchise Leaders")
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 12)

            if franchiseLeaders.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "trophy")
                        .font(.system(size: 32))
                        .foregroundColor(.secondary)

                    Text("No franchise leaders available")
                        .font(.system(size: 16))
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 32)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(groupedLeaders.enumerated()), id: \.offset) { groupIndex, group in
                        Text(group.category)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(.gray)
                            .padding(.horizontal, 16)
                            .padding(.top, groupIndex == 0 ? 0 : 12)
                            .padding(.bottom, 8)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        ForEach(Array(group.leaders.enumerated()), id: \.offset) { leaderIndex, leader in
                            NavigationLink(destination: PlayerView(playerID: leader.playerID)) {
                                FranchiseLeaderRowView(leader: leader)
                            }
                            .buttonStyle(PlainButtonStyle())

                            // Lines by default — after every row, including
                            // across categories; only the last row in the
                            // card goes without one.
                            if !(groupIndex == groupedLeaders.count - 1
                                 && leaderIndex == group.leaders.count - 1) {
                                rule
                            }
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
    let sampleLeaders = [
        FranchiseLeader(statCategory: "pts", playerID: 76970, playerName: "John Havlicek", statTotal: 26395),
        FranchiseLeader(statCategory: "pts", playerID: 77162, playerName: "Paul Pierce", statTotal: 24021),
        FranchiseLeader(statCategory: "reb", playerID: 76880, playerName: "Bill Russell", statTotal: 21620),
        FranchiseLeader(statCategory: "ast", playerID: 433, playerName: "Bob Cousy", statTotal: 6945)
    ]

    VStack {
        FranchiseLeadersCellView(franchiseLeaders: sampleLeaders)
            .padding()

        Spacer()
    }
    .background(Color.black)
}
