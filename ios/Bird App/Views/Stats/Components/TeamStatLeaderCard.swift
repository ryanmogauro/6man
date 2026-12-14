import SwiftUI

struct TeamStatLeaderCard: View {
    let preview: TeamStatPreview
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
                ForEach(preview.leaders) { leader in
                    NavigationLink(destination: TeamView(teamID: Int64(leader.teamID))) {
                        TeamStatLeaderRow(leader: leader)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
            .padding(.bottom, 12)
        }
        .cellSurface(cornerRadius: 12)
    }
}

struct TeamStatLeaderRow: View {
    let leader: TeamStatLeader

    private let statColumnWidth: CGFloat = 52

    var body: some View {
        HStack(spacing: 12) {
            Image(leader.teamAbbr + "Logo")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 24, height: 24)

            Text(leader.teamName)
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundColor(.primary)
                .lineLimit(1)

            Spacer(minLength: 0)

            Text(leader.value)
                .font(.system(size: 15, weight: .regular))
                .frame(minWidth: statColumnWidth, alignment: .trailing)
                .opacity(leader.rank == 1 ? 0 : 1)
                .overlay(alignment: .trailing) {
                    if leader.rank == 1 {
                        Text(leader.value)
                            .font(.system(size: 15, weight: .regular))
                            .foregroundColor(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(
                                Capsule()
                                    .fill(Color(leader.teamAbbr + "Color"))
                            )
                            .offset(x: 3)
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
}
