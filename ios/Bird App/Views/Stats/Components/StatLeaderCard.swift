import SwiftUI

struct StatLeaderCard: View {
    let preview: StatPreview
    let onViewAll: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(preview.stat.displayName)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)

                Spacer()

                Button {
                    onViewAll()
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.white.opacity(0.5))
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 8)

            VStack(spacing: 0) {
                ForEach(Array(preview.leaders.enumerated()), id: \.element.id) { index, leader in
                    NavigationLink(destination: PlayerView(playerID: Int64(leader.playerID))) {
                        StatLeaderRow(leader: leader)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
            .padding(.bottom, 12)
        }
        .cellSurface(cornerRadius: 12)
    }
}
