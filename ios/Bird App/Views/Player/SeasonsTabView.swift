import SwiftUI

struct SeasonsTabView: View {
    @ObservedObject var viewModel: PlayerViewModel
    @State private var selectedSeason: Int?
    
    var body: some View {
        VStack(spacing: 0) {
            if viewModel.isLoadingSeasonOverview {
                // Loading the initial overview (metadata + most recent season)
                VStack {
                    ProgressView("Loading season data...")
                        .progressViewStyle(CircularProgressViewStyle())
                        .padding()
                    
                    Text("Getting seasons and recent games...")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(.top, 50)
                Spacer()
                
            } else if let error = viewModel.seasonOverviewError {
                VStack {
                    Text("Error loading seasons")
                        .font(.headline)
                        .foregroundColor(.red)
                        .padding(.top, 50)
                    
                    Text(error)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 20)
                    
                    Button("Retry") {
                        viewModel.loadTabData()
                    }
                    .buttonStyle(.borderedProminent)
                    .padding(.top, 16)
                }
                .padding()
                Spacer()
                
            } else if viewModel.availableSeasons.isEmpty {
                VStack {
                    Text("No season data available")
                        .font(.headline)
                        .foregroundColor(.secondary)
                        .padding(.top, 50)
                    Spacer()
                }
                
            } else {
                // Overview loaded! Most recent season is already cached
                let currentSeason = selectedSeason ?? viewModel.getMostRecentSeason()

                LazyVStack(spacing: 16) {
                    if viewModel.isSeasonLoading(currentSeason) {
                        VStack(spacing: 12) {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle())
                            
                            Text("Loading \(currentSeason) season...")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 40)
                        
                    } else if let error = viewModel.getSeasonError(for: currentSeason) {
                        VStack(spacing: 12) {
                            Text("Error loading season data")
                                .font(.headline)
                                .foregroundColor(.red)
                            
                            Text(error)
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 20)
                            
                            Button("Retry") {
                                viewModel.loadSeasonData(for: currentSeason)
                            }
                            .buttonStyle(.bordered)
                        }
                        .padding(.vertical, 40)
                        
                    } else if viewModel.isSeasonLoaded(currentSeason) {
                        VStack(spacing: 16) {
                            SeasonAveragesView(
                                seasonStats: viewModel.getSeasonStats(for: currentSeason),
                                shots: viewModel.getSeasonShots(for: currentSeason),
                                playerPhotoURL: viewModel.playerInfo != nil ? "https://cdn.nba.com/headshots/nba/latest/1040x760/\(viewModel.playerInfo!.id).png" : nil,
                                playerName: viewModel.playerInfo?.fullName,
                                awards: viewModel.getSeasonAwards(for: currentSeason),
                                availableSeasons: viewModel.availableSeasons,
                                selectedSeason: Binding(
                                    get: { selectedSeason ?? viewModel.getMostRecentSeason() },
                                    set: { newSeason in
                                        selectedSeason = newSeason
                                        if !viewModel.isSeasonLoaded(newSeason) {
                                            viewModel.loadSeasonData(for: newSeason)
                                        }
                                    }
                                )
                            )
                            .padding(.horizontal, 8)
                            .padding(.top, 16)

                            SeasonGamesListView(
                                games: viewModel.getSeasonGames(for: currentSeason),
                                playerId: viewModel.playerID,
                                season: formatSeasonForAPI(currentSeason),
                                playerPhotoURL: viewModel.playerInfo != nil ? "https://cdn.nba.com/headshots/nba/latest/1040x760/\(viewModel.playerInfo!.id).png" : nil,
                                playerName: viewModel.playerInfo?.fullName,
                                onGameDetailsTap: { gameId in
                                    viewModel.navigateToGame(gameId)
                                }
                            )
                            .padding(.horizontal, 8)
                        }
                        
                    } else {
                        // Season not loaded yet (shouldn't happen with overview flow)
                        VStack {
                            ProgressView()
                            Text("Loading season data...")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .padding(.top, 8)
                        }
                        .padding(.vertical, 40)
                        .onAppear {
                            if !viewModel.isSeasonLoaded(currentSeason) {
                                viewModel.loadSeasonData(for: currentSeason)
                            }
                        }
                    }
                    
                    Spacer(minLength: 100)
                }
            }
        }
        .onAppear {
            if selectedSeason == nil && !viewModel.availableSeasons.isEmpty {
                selectedSeason = viewModel.getMostRecentSeason()
            }
        }
    }
    
    // Helper function to convert season year to API format
    // e.g., 20240 -> "2024-25"
    private func formatSeasonForAPI(_ season: Int) -> String {
        // Season comes in as 20240 or 20241, extract the year by dividing by 10
        let startYear = season / 10
        let nextYear = (startYear + 1) % 100
        return "\(startYear)-\(String(format: "%02d", nextYear))"
    }
}
