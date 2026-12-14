import SwiftUI

struct StatLeaderRow: View {
    let leader: StatLeader

    // give yourself room for the longest figure you expect
    private let statColumnWidth: CGFloat = 44

    var body: some View {
        HStack(spacing: 12) {
            playerAvatar

            Text(leader.fullName)
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundColor(.primary)
                .lineLimit(1)

            Spacer(minLength: 0)

            /* ──────────  STAT COLUMN  ────────── */

            // 1.  Layout text (normally invisible on the first row)
            Text(leader.value)
                .font(.system(size: 15, weight: .regular))
                .frame(minWidth: statColumnWidth,  // keeps column width identical
                       alignment: .trailing)
                .opacity(leader.rank == 1 ? 0 : 1) // hide when the chip is used

                // 2.  Visual layer drawn *on top* but excluded from layout
                .overlay(alignment: .trailing) {
                    if leader.rank == 1, let team = leader.teamAbbr {
                        Text(leader.value)
                            .font(.system(size: 15, weight: .regular))
                            .foregroundColor(.white)
                            .padding(.horizontal, 6)   // tighter chip
                            .padding(.vertical, 2)
                            .background(
                                Capsule()
                                    .fill(Color(team + "Color"))
                            )
                            .offset(x: 3)              // nudge 3 pts right
                    } else {
                        Text(leader.value)
                            .font(.system(size: 15, weight: .regular))
                            .foregroundColor(.primary)
                    }
                }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    // MARK: - Sub-views ----------------------------------------------------

    private var playerAvatar: some View {
        ZStack(alignment: .bottomTrailing) {
            AsyncImage(url: URL(string:
                    "https://cdn.nba.com/headshots/nba/latest/1040x760/\(leader.playerID).png")) { phase in
                switch phase {
                case .success(let image):
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 30, height: 30)
                        .clipShape(Circle())

                case .failure, .empty:
                    Image("DefaultPlayerPhoto")
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 30, height: 30)
                        .clipShape(Circle())

                @unknown default:
                    EmptyView()
                }
            }

            if let team = leader.teamAbbr {
                Image(team + "Logo")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 18, height: 18)
                    .offset(x: 4, y: 4)
            }
        }
    }
}
