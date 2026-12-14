import SwiftUI

struct TeamStatLeaderDetailSheet: View {
    @ObservedObject var viewModel: StatsViewModel
    let onSelectTeam: (Int64) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Color("CellBackground")
                .ignoresSafeArea()

            VStack(spacing: 0) {
                header

                Rectangle()
                    .fill(Color.white.opacity(0.05))
                    .frame(height: 0.5)

                content
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
    }

    // MARK: - Header

    private var header: some View {
        ZStack {
            Text(viewModel.selectedTeamStat?.displayName ?? "Team Stats")
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 56)

            HStack {
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.white.opacity(0.6))
                        .frame(width: 28, height: 28)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
            }
            .padding(.trailing, 12)
        }
        .padding(.top, 16)
        .padding(.bottom, 12)
    }

    // MARK: - Content

    @ViewBuilder
    private var content: some View {
        VStack(spacing: 0) {
            if viewModel.isLoadingTeamDetails {
                ProgressView("Loading teams...")
                    .progressViewStyle(CircularProgressViewStyle())
                    .padding()
            } else if let errorMessage = viewModel.teamDetailsErrorMessage {
                VStack(spacing: 16) {
                    Text("Error loading teams")
                        .font(.headline)
                        .foregroundColor(.red)

                    Text(errorMessage)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 20)
                }
                .padding()
            } else if viewModel.detailedTeamLeaders.isEmpty {
                Text("No teams available")
                    .foregroundColor(.secondary)
                    .padding()
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(Array(viewModel.detailedTeamLeaders.enumerated()), id: \.element.id) { index, leader in
                            Button {
                                onSelectTeam(Int64(leader.teamID))
                                dismiss()
                            } label: {
                                DetailTeamLeaderRow(
                                    leader: leader,
                                    rank: index + 1,
                                    isLast: index == viewModel.detailedTeamLeaders.count - 1
                                )
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }
                    .padding(.bottom, 8)
                }
            }
        }
    }
}

struct DetailTeamLeaderRow: View {
    let leader: TeamStatLeader
    let rank: Int
    var isLast: Bool = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Text("\(rank)")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.primary)
                    .frame(width: 28, alignment: .center)

                Image(leader.teamAbbr + "Logo")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 32, height: 32)

                VStack(alignment: .leading, spacing: 2) {
                    Text(leader.teamName)
                        .font(.system(size: 15, weight: .medium, design: .rounded))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)

                    if let gp = leader.gamesPlayed {
                        Text("GP: \(gp)")
                            .font(.system(size: 12, weight: .regular))
                            .foregroundColor(.secondary)
                    }
                }

                Spacer()

                Text(leader.value)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(.white.opacity(0.9))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
        .overlay(
            Rectangle()
                .fill(Color.white.opacity(0.05))
                .frame(height: isLast ? 0 : 0.5),
            alignment: .bottom
        )
    }
}
