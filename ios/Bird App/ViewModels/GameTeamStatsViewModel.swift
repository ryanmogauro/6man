import Foundation

/// Loads the Stats tab's team comparison.
///
/// A live game's totals move, so `reload` is cheap to call again and replaces
/// what is held rather than merging; the tab calls it on appear and whenever
/// the game's status changes.
@MainActor
final class GameTeamStatsViewModel: ObservableObject {
    @Published private(set) var stats: GameTeamStats?
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?

    private var loadedGameID: Int64?

    /// True once a load has finished and produced nothing to draw. Separate
    /// from `stats == nil`, which is also true before the first load and would
    /// otherwise flash an empty state under the spinner.
    var isEmpty: Bool {
        guard let stats else { return false }
        return !stats.hasAnything
    }

    func load(gameID: Int64, force: Bool = false) async {
        guard force || loadedGameID != gameID else { return }
        loadedGameID = gameID
        isLoading = true
        errorMessage = nil

        do {
            stats = try await APIService.shared.fetchGameTeamStats(gameID: gameID)
        } catch {
            errorMessage = error.localizedDescription
            Log.debug(.api, "Team stats failed for \(gameID): \(error)")
        }

        isLoading = false
    }
}
