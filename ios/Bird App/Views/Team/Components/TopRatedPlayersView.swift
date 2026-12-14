//  A team's best players this season by average 6man rating.
import SwiftUI

struct TopRatedPlayersView: View {
    let players: [TeamTopPlayer]
    let teamAbbr: String
    /// Nil for the season in progress, which is what this cell shows.
    var season: Int? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Top Rated")
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundColor(.white)
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 12)

            ForEach(Array(players.enumerated()), id: \.element.id) { index, player in
                if index > 0 {
                    CellDivider()
                }
                PlayerRow(player: player, teamAbbr: teamAbbr, season: season)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cellSurface(cornerRadius: 12)
    }
}

// MARK: - Row

private struct PlayerRow: View {
    let player: TeamTopPlayer
    let teamAbbr: String
    let season: Int?

    private let photoSize: CGFloat = 38

    private var photoURL: URL? {
        URL(string: "https://cdn.nba.com/headshots/nba/latest/1040x760/\(player.playerID).png")
    }

    var body: some View {
        NavigationLink {
            PlayerView(playerID: player.playerID)
        } label: {
            HStack(spacing: 12) {
                headshot

                VStack(alignment: .leading, spacing: 4) {
                    Text(player.fullName)
                        .font(.system(size: 15, weight: .medium, design: .rounded))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)

                    Text(averagesLine)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.gray)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .monospacedDigit()
                }

                Spacer(minLength: 8)

                PlayerRatingPill(
                    rating: player.avgSixManRating,
                    teamAbbr: teamAbbr,
                    season: season,
                    fontSize: 12
                )
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
    }

    private var headshot: some View {
        AsyncImage(url: photoURL) { phase in
            switch phase {
            case .success(let image):
                image.resizable().aspectRatio(contentMode: .fill)
            case .failure, .empty:
                Image("DefaultPlayerPhoto").resizable().aspectRatio(contentMode: .fill)
            @unknown default:
                Image("DefaultPlayerPhoto").resizable().aspectRatio(contentMode: .fill)
            }
        }
        .frame(width: photoSize, height: photoSize)
        .background(Color.white.opacity(0.06))
        .clipShape(Circle())
    }

    /// The averages, then how many games they cover. The game count is here
    /// because the server applies no minimum: five strong games can top this
    /// list, and the number is what tells a reader that.
    private var averagesLine: String {
        let games = player.gamesPlayed == 1 ? "1 GP" : "\(player.gamesPlayed) GP"
        return [
            String(format: "%.1f PPG", player.ppg),
            String(format: "%.1f APG", player.apg),
            String(format: "%.1f RPG", player.rpg),
            games
        ].joined(separator: "  ·  ")
    }
}

// MARK: - Preview

#Preview {
    TopRatedPlayersView(
        players: [
            TeamTopPlayer(playerID: 1629636, fullName: "Darius Garland",
                          gamesPlayed: 21, avgSixManRating: 7.03,
                          ppg: 19.9, apg: 6.7, rpg: 2.1),
            TeamTopPlayer(playerID: 201572, fullName: "Brook Lopez",
                          gamesPlayed: 21, avgSixManRating: 6.72,
                          ppg: 14.7, apg: 1.8, rpg: 5.4),
            TeamTopPlayer(playerID: 1627742, fullName: "Brandon Ingram",
                          gamesPlayed: 5, avgSixManRating: 6.54,
                          ppg: 15, apg: 4.8, rpg: 6)
        ],
        teamAbbr: "CLE"
    )
    .padding(8)
    .background(Color.black)
}
