import Foundation

@MainActor
class GameDetailViewModel: ObservableObject {
    @Published var detail: GameDetailResponse?
    @Published var isLoading = false
    @Published var errorMessage: String?

    func loadDetails(gameID: Int64, homeTeamID: Int64, awayTeamID: Int64, status: String) {
        Log.debug(.gameDetail, "Loading game \(gameID) (home \(homeTeamID) vs away \(awayTeamID), status '\(status)')")
        
        Task {
            isLoading = true
            
            do {
                detail = try await APIService.shared.fetchGameDetails(
                    gameID: Int(gameID),
                    homeTeamID: Int(homeTeamID),
                    awayTeamID: Int(awayTeamID),
                    status: status
                )
                
                if errorMessage != nil {
                    errorMessage = nil
                }
                
            } catch {
                Log.error(.gameDetail, "Failed to load game \(gameID): \(error.localizedDescription)")
                errorMessage = error.localizedDescription
                
                if detail != nil {
                    detail = nil
                }
            }
            
            isLoading = false
        }
    }
}
