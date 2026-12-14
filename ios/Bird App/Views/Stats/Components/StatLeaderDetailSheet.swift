import SwiftUI

struct StatLeaderDetailSheet: View {
    @ObservedObject var viewModel: StatsViewModel
    /// Hands a player's id to whoever presented this sheet, so the profile is
    /// pushed on that stack rather than inside the sheet.
    let onSelectProfile: (Int64) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        // No NavigationView: the custom header stands in for the system bar,
        // and nothing is pushed from here — a profile is pushed by whoever
        // presented this sheet.
        ZStack {
            // The sheet itself is the cell — full bleed, so it takes the
            // system's rounded top corners like the box score sheet.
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

    /// Centered title with the close button overlaid on the trailing edge,
    /// so the title stays centered on the card regardless of button width.
    private var header: some View {
        ZStack {
            // Same style as the app's other cell headers, a step larger.
            Text(viewModel.selectedStat?.displayName ?? "Stat Leaders")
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
            if viewModel.isLoadingDetails {
                ProgressView("Loading leaders...")
                    .progressViewStyle(CircularProgressViewStyle())
                    .padding()
            } else if let errorMessage = viewModel.detailsErrorMessage {
                VStack(spacing: 16) {
                    Text("Error loading leaders")
                        .font(.headline)
                        .foregroundColor(.red)

                    Text(errorMessage)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 20)
                }
                .padding()
            } else if viewModel.detailedLeaders.isEmpty {
                Text("No leaders available")
                    .foregroundColor(.secondary)
                    .padding()
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(Array(viewModel.detailedLeaders.enumerated()), id: \.element.id) { index, leader in
                            Button {
                                onSelectProfile(Int64(leader.playerID))
                                dismiss()
                            } label: {
                                DetailLeaderRow(leader: leader, rank: index + 1, isLast: index == viewModel.detailedLeaders.count - 1)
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

struct DetailLeaderRow: View {
    let leader: StatLeader
    let rank: Int
    var isLast: Bool = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Text("\(rank)")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.primary)
                    .frame(width: 28, alignment: .center)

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

                VStack(alignment: .leading, spacing: 2) {
                    Text(leader.fullName)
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
