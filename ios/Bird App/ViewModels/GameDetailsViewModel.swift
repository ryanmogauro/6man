//  ViewModel for managing game details state
import Foundation

@MainActor
class GameDetailsViewModel: ObservableObject {
    @Published var gameStats: PlayerGameStats?
    @Published var isLoading = false
    @Published var errorMessage: String?
    
    private let apiService: APIService
    
    init(apiService: APIService = APIService.shared) {
        self.apiService = apiService
    }
    
    func fetchGameStats(playerId: Int64, season: String, gameId: Int64) async {
        isLoading = true
        errorMessage = nil

        do {
            gameStats = try await apiService.fetchPlayerGameStats(
                playerId: playerId,
                gameId: gameId
            )
            Log.debug(.gameDetail, "Loaded stats for player \(playerId), game \(gameId): \(gameStats?.shotChart?.count ?? 0) shots")
        } catch {
            errorMessage = "Failed to load game details: \(error.localizedDescription)"
            Log.error(.gameDetail, "Failed to fetch game stats: \(error.localizedDescription)")
        }

        isLoading = false
    }
}
