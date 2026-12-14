import Foundation
import Combine

@MainActor
class GamesViewModel: ObservableObject {
    @Published var games: [GameGeneral] = []
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?

    // Set of game IDs that just received a live update this tick.
    // GameCell observes this to trigger its flash animation.
    // Cleared automatically after the animation completes (~0.8s).
    @Published var recentlyUpdatedIDs: Set<Int64> = []

    /// The day `games` and `errorMessage` describe. Nil while a day's
    /// fetch is outstanding, which is what the view waits on before it
    /// renders anything at all.
    @Published private(set) var settledDateKey: String?

    @Published var selectedDate: Date = GameDate.current {
        didSet {
            handleDateChange()
        }
    }

    /// Whether what we hold belongs to the day now selected.
    var isSelectedDateSettled: Bool {
        settledDateKey == GameDate.string(from: selectedDate)
    }

    private var cachedGames: [String: ([GameGeneral], Date)] = [:]

    // WebSocket — only active when selectedDate is today
    private let wsService = GamesWebSocketService(baseURL: APIService.shared.baseURL)
    private var wsCancellables = Set<AnyCancellable>()

    init() {
        subscribeToWebSocket()
    }

    // MARK: - WebSocket subscription

    private func subscribeToWebSocket() {
        // Snapshot: the Hub picks its own current day, which can disagree with
        // the day the user selected, so this is state for games we already
        // have rather than a replacement slate — the REST fetch decides which
        // games are on screen. No flash: nothing changed for the viewer yet.
        wsService.onSnapshot
            .sink { [weak self] games in
                guard let self else { return }
                self.applyLiveUpdates(games, flash: false)
            }
            .store(in: &wsCancellables)

        // Update: patch only the games that changed this tick.
        // Mark their IDs for the flash animation, then clear after 0.8s.
        wsService.onUpdate
            .sink { [weak self] updatedGames in
                guard let self else { return }
                self.applyLiveUpdates(updatedGames)
            }
            .store(in: &wsCancellables)
    }

    // Merge incoming updates into the existing games array.
    // Only games present in the update payload are touched — everything else
    // (team names, records, upcoming/final games) is left unchanged.
    private func applyLiveUpdates(_ updatedGames: [GameGeneral], flash: Bool = true) {
        var updatedIDs = Set<Int64>()

        games = games.map { existing in
            guard let update = updatedGames.first(where: { $0.id == existing.id }) else {
                return existing
            }
            updatedIDs.insert(existing.id)  // id is Int64

            // Merge: preserve team info from existing, update live fields from update
            return GameGeneral(
                id: existing.id,
                seasonId: existing.seasonId,
                seasonType: existing.seasonType,
                gameDate: existing.gameDate,
                homeTeamId: existing.homeTeamId,
                awayTeamId: existing.awayTeamId,
                homeScore: update.homeScore,
                awayScore: update.awayScore,
                status: update.status,
                network: update.network ?? existing.network,
                clock: update.clock ?? existing.clock,
                updatedAt: update.updatedAt,
                homeTeamAbbr: existing.homeTeamAbbr,
                awayTeamAbbr: existing.awayTeamAbbr,
                homeTeamNickname: existing.homeTeamNickname,
                awayTeamNickname: existing.awayTeamNickname,
                homeTeamRecord: update.homeTeamRecord ?? existing.homeTeamRecord,
                awayTeamRecord: update.awayTeamRecord ?? existing.awayTeamRecord,
                description: update.description ?? existing.description,
                seriesScoreText: update.seriesScoreText ?? existing.seriesScoreText
            )
        }

        // Re-sort so live games stay at the top as their status changes.
        games = sortGames(games)

        // Mark IDs for flash, then clear after animation duration.
        guard flash else { return }
        recentlyUpdatedIDs = updatedIDs
        Task {
            try? await Task.sleep(nanoseconds: 800_000_000) // 0.8s
            recentlyUpdatedIDs = []
        }
    }

    // MARK: - Date change handling

    private func handleDateChange() {
        // Let go of the outgoing day before the slide starts. The incoming
        // view then has nothing to lay out, so the transition carries an
        // empty slate instead of the previous day's cells and does not have
        // to rebuild them all again when the new games land.
        games = []
        errorMessage = nil
        settledDateKey = nil

        if GameDate.isToday(selectedDate) {
            fetchGamesFromREST()
            wsService.connect()
        } else {
            wsService.disconnect()
            fetchGamesFromREST()
        }
    }

    // MARK: - Public interface

    func fetchGames(forceRefresh: Bool = false, userInitiated: Bool = false) {
        if forceRefresh {
            resetCache()
        }
        if !userInitiated {
            games = []
            settledDateKey = nil
        }

        if GameDate.isToday(selectedDate) {
            fetchGamesFromREST()
            wsService.connect()
        } else {
            fetchGamesFromREST()
        }
    }

    func resetCache() {
        cachedGames.removeAll()
    }

    // MARK: - REST fetch

    private func fetchGamesFromREST() {
        let requestedDate = selectedDate
        let dateString = GameDate.string(from: requestedDate)

        Task {
            isLoading = true
            errorMessage = nil

            do {
                let response = try await APIService.shared.fetchGames(
                    for: GameDate.queryString(for: requestedDate)
                )
                // Swiping faster than the network can answer lands responses
                // out of order, so only the day still selected may write.
                guard GameDate.isSameDay(requestedDate, selectedDate) else { return }
                if response.isEmpty {
                    games = []
                } else {
                    games = sortGames(response)
                    cachedGames[dateString] = (response, Date())
                }
            } catch {
                guard GameDate.isSameDay(requestedDate, selectedDate) else { return }
                errorMessage = error.localizedDescription
                games = []
            }

            settledDateKey = dateString
            isLoading = false
        }
    }

    // MARK: - Sorting (unchanged from original)

    private func sortGames(_ games: [GameGeneral]) -> [GameGeneral] {
        return games.sorted { lhs, rhs in
            if lhs.isLive && !rhs.isLive { return true }
            if !lhs.isLive && rhs.isLive { return false }

            if lhs.isLive && rhs.isLive {
                if lhs.quarter != rhs.quarter {
                    return lhs.quarter < rhs.quarter
                }
                return lhs.timeInMinutes < rhs.timeInMinutes
            }

            if lhs.isUpcoming && rhs.isFinal { return true }
            if lhs.isFinal && rhs.isUpcoming { return false }

            if lhs.isUpcoming && rhs.isUpcoming {
                return lhs.timeInMinutes < rhs.timeInMinutes
            }

            return false
        }
    }
}
