import SwiftUI

struct SeasonGamesListView: View {
    let games: [PlayerSeasonGameLog]
    let playerId: Int64
    let season: String
    let playerPhotoURL: String?
    let playerName: String?
    let onGameDetailsTap: (Int64) -> Void

    @StateObject private var viewModel = GameDetailsViewModel()
    @State private var selectedGame: PlayerSeasonGameLog?
    @State private var showingGameDetails = false
    @State private var contentHeight: CGFloat = 0

    private var playoffGames: [PlayerSeasonGameLog] {
        games.filter { $0.seasonID % 10 == 1 }
            .sorted { $0.gameDate > $1.gameDate }
    }

    private var regularSeasonGames: [PlayerSeasonGameLog] {
        games.filter { $0.seasonID % 10 == 0 }
            .sorted { $0.gameDate > $1.gameDate }
    }

    @ViewBuilder
    private var gamesContent: some View {
        if games.isEmpty {
            HStack {
                Spacer()
                Text("No games found")
                    .font(.custom("SFProText-Medium", size: 14))
                    .foregroundColor(.gray)
                    .padding(.vertical, 32)
                Spacer()
            }
            .padding(.top, 16)
        } else {
            VStack(spacing: 0) {
                Text("Game Logs")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 16)

                if !playoffGames.isEmpty {
                    Text("Playoffs")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.gray.opacity(0.6))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 16)
                        .padding(.top, 16)
                        .padding(.bottom, 8)

                    ForEach(Array(playoffGames.enumerated()), id: \.offset) { index, game in
                        SeasonGameRowView(
                            game: game,
                            isLast: index == playoffGames.count - 1,
                            onTap: {
                                selectedGame = game
                                showingGameDetails = true
                                Task {
                                    await viewModel.fetchGameStats(
                                        playerId: playerId,
                                        season: season,
                                        gameId: game.gameID
                                    )
                                }
                            }
                        )
                    }
                }

                if !regularSeasonGames.isEmpty {
                    Text("Regular Season")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.gray.opacity(0.6))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 16)
                        .padding(.top, playoffGames.isEmpty ? 16 : 20)
                        .padding(.bottom, 8)

                    ForEach(Array(regularSeasonGames.enumerated()), id: \.offset) { index, game in
                        SeasonGameRowView(
                            game: game,
                            isLast: index == regularSeasonGames.count - 1,
                            onTap: {
                                selectedGame = game
                                showingGameDetails = true
                                Task {
                                    await viewModel.fetchGameStats(
                                        playerId: playerId,
                                        season: season,
                                        gameId: game.gameID
                                    )
                                }
                            }
                        )
                    }
                }
            }
            .padding(.bottom, 16)
        }
    }

    var body: some View {
        GeometryReader { geometry in
            gamesContent
                .frame(width: geometry.size.width)
                .background(
                    GeometryReader { contentGeo in
                        Color.clear.preference(
                            key: ContentHeightKey.self,
                            value: contentGeo.size.height
                        )
                    }
                )
                .cellSurface(cornerRadius: 12)
        }
        .frame(height: contentHeight)
        .onPreferenceChange(ContentHeightKey.self) { height in
            contentHeight = height
        }
        .sheet(isPresented: $showingGameDetails) {
            if let game = selectedGame {
                GameDetailsSheet(
                    game: game,
                    gameStats: viewModel.gameStats,
                    playerPhotoURL: playerPhotoURL,
                    playerName: playerName,
                    onGameDetailsTap: {
                        showingGameDetails = false
                        onGameDetailsTap(game.gameID)
                    },
                    onDismiss: {
                        showingGameDetails = false
                        selectedGame = nil
                        viewModel.gameStats = nil
                    }
                )
            }
        }
    }
}

private struct ContentHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}
