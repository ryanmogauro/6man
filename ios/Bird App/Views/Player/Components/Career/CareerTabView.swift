import SwiftUI

struct CareerTabView: View {
    @ObservedObject var viewModel: PlayerViewModel

    // Game card for a tapped career high or top performance - the same sheet
    // the season rows use.
    @StateObject private var gameDetailsViewModel = GameDetailsViewModel()
    @State private var selectedGame: SelectedGame?

    /// A game opened in the details card. Career highs and top performances
    /// both land here; only a performance carries a rating.
    private struct SelectedGame: Identifiable {
        let log: PlayerSeasonGameLog
        let rating: Double?

        var id: Int64 { log.gameID }
    }

    /// Opens the card on a game and fetches the line it fills itself with.
    private func showGame(_ log: PlayerSeasonGameLog, rating: Double? = nil) {
        selectedGame = SelectedGame(log: log, rating: rating)
        // Drop the last game's stats so the card never opens on them.
        gameDetailsViewModel.gameStats = nil
        Task {
            await gameDetailsViewModel.fetchGameStats(
                playerId: viewModel.playerID,
                season: "",
                gameId: log.gameID
            )
        }
    }

    private var playerPhotoURL: String? {
        guard let info = viewModel.playerInfo else { return nil }
        return "https://cdn.nba.com/headshots/nba/latest/1040x760/\(info.id).png"
    }

    var body: some View {
        VStack {
            if viewModel.isLoadingCareer {
                ProgressView("Loading career stats...")
                    .progressViewStyle(CircularProgressViewStyle())
                    .padding(.top, 50)
                Spacer()
            } else if let error = viewModel.careerError {
                VStack {
                    Text("Error loading career data")
                        .font(.headline)
                        .foregroundColor(.red)
                    
                    Text(error)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 20)
                    
                    Button("Retry") {
                        viewModel.loadCareerData()
                    }
                    .buttonStyle(.borderedProminent)
                    .padding(.top, 16)
                }
                .padding(.top, 50)
                Spacer()
            } else if let careerStats = viewModel.careerStats {
                ScrollView {
                    LazyVStack(spacing: 16) {
                        CareerTotalsView(totals: careerStats.careerTotals)
                            .padding(.horizontal, 8)
                        
                        TopSeasonsView(seasons: careerStats.topSeasons)
                            .padding(.horizontal, 8)

                        CareerHighsView(careerHighs: careerStats.careerHighs) { high in
                            showGame(high.asGameLog(playerID: viewModel.playerID))
                        }
                        .padding(.horizontal, 8)
                        
                        TopPerformancesView(performances: careerStats.topPerformances) { performance in
                            showGame(
                                performance.asGameLog(playerID: viewModel.playerID),
                                rating: performance.sixManRating
                            )
                        }
                        .padding(.horizontal, 8)
                        
                        Spacer(minLength: 100)
                    }
                    .padding(.top, 16)
                }
            } else {
                Text("No career data available")
                    .foregroundColor(.secondary)
                    .padding(.top, 50)
                Spacer()
            }
        }
        .sheet(item: $selectedGame) { selection in
            GameDetailsSheet(
                game: selection.log,
                gameStats: gameDetailsViewModel.gameStats,
                rating: selection.rating,
                knowsPlayerTeam: false,
                playerPhotoURL: playerPhotoURL,
                playerName: viewModel.playerInfo?.fullName,
                onGameDetailsTap: {
                    selectedGame = nil
                    viewModel.navigateToGame(selection.log.gameID)
                },
                onDismiss: {
                    selectedGame = nil
                    gameDetailsViewModel.gameStats = nil
                }
            )
        }
    }
}

#if DEBUG
struct CareerTabView_Previews: PreviewProvider {
    static var previews: some View {
        CareerTabView(viewModel: PlayerViewModel(playerID: 977))
            .preferredColorScheme(.dark)
    }
}
#endif
