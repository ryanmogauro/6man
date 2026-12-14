import SwiftUI

// MARK: - The main LastFiveGamesView
struct LastFiveGamesView: View {
    let games: [LastFiveGame]

    var body: some View {
        // Only show if there are actually games
        if !games.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                Text("Last 5 Games")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)
                    .padding(.horizontal, 16)
                    .padding(.top, 16)
                    .padding(.bottom, 8)

                ForEach(Array(games.enumerated()), id: \.offset) { index, game in
                    LastFiveGameRowView(game: game, isLast: index == games.count - 1)
                }
            }
            .cellSurface(cornerRadius: 12)
        }
    }
}

// MARK: - Last Five Game Row View
struct LastFiveGameRowView: View {
    let game: LastFiveGame
    let isLast: Bool

    /// The @/vs marker and the abbreviation take the logo's height so the
    /// three read as one line.
    private let logoSize: CGFloat = 24

    var body: some View {
        VStack(spacing: 6) {
            HStack {
                Text(formatDate(game.gameDate))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.white.opacity(0.5))

                Spacer()
            }

            HStack(spacing: 4) {
                Text(game.isHomeTeam ? "vs" : "@")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.white.opacity(0.4))
                    .frame(width: 16, height: logoSize, alignment: .leading)

                Image(game.opponentAbbr + "Logo")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: logoSize, height: logoSize)

                // Opponent abbreviation, in the same grey as the stat labels
                Text(game.opponentAbbr)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.gray)
                    .frame(height: logoSize)

                Spacer(minLength: 8)

                HStack(spacing: 4) {
                    // A DNP has no minutes rather than zero
                    StatColumn(value: game.min.map { "\($0)" } ?? "-", label: "MIN", width: 42)
                    StatColumn(value: "\(game.pts)", label: "PTS", width: 42)
                    StatColumn(value: "\(game.reb)", label: "REB", width: 42)
                    StatColumn(value: "\(game.ast)", label: "AST", width: 42)

                    VStack(spacing: 4) {
                        if let plusMinus = game.plusMinus {
                            Text("\(plusMinus >= 0 ? "+" : "")\(plusMinus)")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundColor(plusMinus >= 0 ? .green : .red)
                        } else {
                            Text("-")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundColor(.gray)
                        }

                        Text("+/-")
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.5))
                    }
                    .frame(width: 42)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
        .overlay(
            Rectangle()
                .fill(Color.black.opacity(0.22))
                .frame(height: isLast ? 0 : 1),
            alignment: .bottom
        )
    }

    private func formatDate(_ dateString: String) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ssZ"
        formatter.locale = Locale(identifier: "en_US_POSIX")

        if let date = formatter.date(from: dateString) {
            let displayFormatter = DateFormatter()
            displayFormatter.dateFormat = "MM/dd/yyyy"
            return displayFormatter.string(from: date)
        }

        return dateString
    }
}

// MARK: - Stat Column
struct StatColumn: View {
    let value: String
    let label: String
    let width: CGFloat

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(.white)

            Text(label)
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(0.5))
        }
        .frame(width: width, alignment: .center)
    }
}

// MARK: - Preview
#if DEBUG
struct LastFiveGamesView_Previews: PreviewProvider {
    static let sampleGames: [LastFiveGame] = [
        LastFiveGame(
            gameDate: "2025-09-28",
            opponentAbbr: "LAL",
            isHomeTeam: false,
            min: 32,
            pts: 24,
            reb: 5,
            ast: 7,
            plusMinus: 5
        ),
        LastFiveGame(
            gameDate: "2025-09-26",
            opponentAbbr: "BOS",
            isHomeTeam: true,
            min: 34,
            pts: 29,
            reb: 6,
            ast: 5,
            plusMinus: 12
        ),
        LastFiveGame(
            gameDate: "2025-09-24",
            opponentAbbr: "MIA",
            isHomeTeam: false,
            min: 29,
            pts: 18,
            reb: 3,
            ast: 9,
            plusMinus: 2
        ),
        LastFiveGame(
            gameDate: "2025-09-22",
            opponentAbbr: "PHI",
            isHomeTeam: true,
            min: 36,
            pts: 31,
            reb: 7,
            ast: 4,
            plusMinus: -3
        ),
        LastFiveGame(
            gameDate: "2025-09-20",
            opponentAbbr: "GSW",
            isHomeTeam: false,
            min: 38,
            pts: 27,
            reb: 8,
            ast: 11,
            plusMinus: 6
        )
    ]
    
    static var previews: some View {
        Group {
            LastFiveGamesView(games: sampleGames)
                .preferredColorScheme(.dark)
                .previewLayout(.sizeThatFits)
                .padding()
            
            LastFiveGamesView(games: sampleGames)
                .preferredColorScheme(.light)
                .previewLayout(.sizeThatFits)
                .padding()
        }
    }
}
#endif
