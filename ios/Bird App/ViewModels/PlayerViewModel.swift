import Foundation

@MainActor
class PlayerViewModel: ObservableObject {
    @Published var playerInfo: PlayerInfo?
    @Published var currentTeam: CurrentTeam?
    @Published var awards: Awards = []
    @Published var lastFiveGames: LastFiveGames = []
    @Published var recentSeason: RecentSeason?
    @Published var currentInjury: CurrentInjury?
    @Published var selectedTab: PlayerTab = .overview
    
    @Published var loadedSeasons: [Int: SeasonData] = [:] // Cache loaded seasons
    @Published var availableSeasons: [Int] = []
    @Published var mostRecentSeason: Int?
    
    @Published var careerStats: PlayerCareerStats?
    
    @Published var injuries: [PlayerInjury] = []
    @Published var selectedHistoryType: HistoryType = .injuries
    @Published var movements: [PlayerMovement] = []
    @Published var trades: [PlayerTrade] = []
    @Published var disciplinary: [PlayerDiscipline] = []
    
    @Published var isLoadingOverview = false
    @Published var isLoadingSeasonOverview = false
    @Published var loadingSeasons: Set<Int> = []
    @Published var isLoadingCareer = false
    @Published var isLoadingHistory = false
    
    @Published var overviewError: String?
    @Published var seasonOverviewError: String?
    @Published var seasonErrors: [Int: String] = [:]
    @Published var careerError: String?
    @Published var historyError: String?
    
    private var hasLoadedOverview = false
    private var hasLoadedSeasonOverview = false
    private var hasLoadedCareer = false
    private var hasLoadedHistory = false
    
    let playerID: Int64
    
    init(playerID: Int64) {
        self.playerID = playerID
    }
    
    // MARK: - Nested Types
    
    struct SeasonData {
        let stats: PlayerSeasonStats?
        let gameLogs: [PlayerSeasonGameLog]
        let shots: [Shot]?
        /// Empty for the overview response, which doesn't carry awards.
        var awards: [SeasonAward] = []
    }
    
    enum HistoryType: CaseIterable {
        // Declaration order drives allCases, which is the picker's order.
        case movement
        case injuries
        case disciplinary
        
        var title: String {
            switch self {
            case .injuries: return "Injuries"
            case .movement: return "Movement"
            case .disciplinary: return "Disciplinary"
            }
        }
    }
    
    // MARK: - Public Methods
    
    func loadInitialData() {
        loadOverviewData()
    }
    
    func loadTabData() {
        switch selectedTab {
        case .overview:
            if !hasLoadedOverview {
                loadOverviewData()
            }
        case .season:
            if !hasLoadedSeasonOverview {
                loadSeasonOverview()
            }
        case .career:
            if !hasLoadedCareer {
                loadCareerData()
            }
        case .history:
            if !hasLoadedHistory {
                loadHistoryData()
            }
        }
    }
    
    // MARK: - Overview Data
    
    private func loadOverviewData() {
        guard !hasLoadedOverview else { return }
        
        Task {
            isLoadingOverview = true
            overviewError = nil
            
            do {
                let response = try await APIService.shared.fetchPlayerInfo(playerID: playerID)

                playerInfo = response.playerInfo
                currentTeam = response.currentTeam
                awards = response.awards
                lastFiveGames = response.lastFiveGames ?? []
                recentSeason = response.recentSeason
                currentInjury = response.currentInjury

                hasLoadedOverview = true

            } catch {
                // The whole error, not localizedDescription: a DecodingError's
                // message alone is "the data is missing" with no field named.
                Log.error(.player, "Failed to load overview: \(error)")
                overviewError = error.localizedDescription

                playerInfo = nil
                currentTeam = nil
                awards = []
                lastFiveGames = []
                recentSeason = nil
                currentInjury = nil
            }
            
            isLoadingOverview = false
        }
    }
    
    // MARK: - Season Overview
    
    private func loadSeasonOverview() {
        guard !hasLoadedSeasonOverview else { return }
        
        Task {
            isLoadingSeasonOverview = true
            seasonOverviewError = nil
            
            do {
                let response = try await APIService.shared.fetchPlayerSeasonOverview(playerID: playerID)

                // Deduplicate seasons (20240 and 20241 both represent 2024 season)
                // Keep only the base season (ending in 0) for each year
                availableSeasons = Array(Set(response.availableSeasons.map { $0 / 10 }))
                    .sorted(by: >)
                    .map { $0 * 10 }

                // Normalize mostRecentSeason to base format (ending in 0)
                mostRecentSeason = (response.mostRecentSeason / 10) * 10
                
                let seasonData = SeasonData(
                    stats: response.stats,
                    gameLogs: response.gameLogs.sorted { $0.gameDate > $1.gameDate },
                    shots: nil
                )
                loadedSeasons[response.mostRecentSeason] = seasonData
                
                hasLoadedSeasonOverview = true
                
            } catch {
                Log.error(.player, "Failed to load season overview: \(error.localizedDescription)")
                seasonOverviewError = error.localizedDescription
            }
            
            isLoadingSeasonOverview = false
        }
    }
    
    // MARK: - Individual Season Data
    
    func loadSeasonData(for season: Int) {
        guard loadedSeasons[season] == nil && !loadingSeasons.contains(season) else {
            return
        }
        
        Task {
            loadingSeasons.insert(season)
            seasonErrors[season] = nil
            
            do {
                let response = try await APIService.shared.fetchPlayerSeason(
                    playerID: playerID,
                    season: season
                )
                
                let seasonData = SeasonData(
                    stats: response.stats,
                    gameLogs: response.gameLogs.sorted { $0.gameDate > $1.gameDate },
                    shots: response.shots,
                    awards: response.awards ?? []
                )

                loadedSeasons[season] = seasonData
                loadingSeasons.remove(season)
                
                
            } catch {
                Log.error(.player, "Failed to load season \(season): \(error.localizedDescription)")
                seasonErrors[season] = error.localizedDescription
                loadingSeasons.remove(season)
            }
        }
    }
    
    // MARK: - Season Accessors
    
    func getSeasonStats(for season: Int) -> PlayerSeasonStats? {
        return loadedSeasons[season]?.stats
    }
    
    func getSeasonGames(for season: Int) -> [PlayerSeasonGameLog] {
        return loadedSeasons[season]?.gameLogs ?? []
    }

    func getSeasonShots(for season: Int) -> [Shot]? {
        return loadedSeasons[season]?.shots
    }

    func getSeasonAwards(for season: Int) -> [SeasonAward] {
        return loadedSeasons[season]?.awards ?? []
    }
    
    func isSeasonLoaded(_ season: Int) -> Bool {
        return loadedSeasons[season] != nil
    }
    
    func isSeasonLoading(_ season: Int) -> Bool {
        return loadingSeasons.contains(season)
    }
    
    func getSeasonError(for season: Int) -> String? {
        return seasonErrors[season]
    }
    
    func getMostRecentSeason() -> Int {
        return mostRecentSeason ?? Calendar.current.component(.year, from: Date())
    }
    
    func navigateToGame(_ gameId: Int64) {
        // TODO: Implement navigation to GameView
        Log.debug(.player, "Navigate to game \(gameId)")
    }
    
    // MARK: - Career Data
    
    func loadCareerData() {
        guard !hasLoadedCareer else { return }
        
        Task {
            isLoadingCareer = true
            careerError = nil
            
            do {
                careerStats = try await APIService.shared.fetchPlayerCareer(playerID: playerID)
                hasLoadedCareer = true
                Log.debug(.player, "Loaded career: \(careerStats?.careerHighs.count ?? 0) highs, \(careerStats?.topSeasons.count ?? 0) seasons, \(careerStats?.topPerformances.count ?? 0) performances")
            } catch {
                Log.error(.player, "Failed to load career: \(error.localizedDescription)")
                careerError = error.localizedDescription
                careerStats = nil
            }
            
            isLoadingCareer = false
        }
    }
    
    // MARK: - History Data
    
    func loadHistoryData() {
        guard !hasLoadedHistory else { return }

        Task {
            isLoadingHistory = true
            historyError = nil

            do {
                let response = try await APIService.shared.fetchPlayerMovements(playerID: playerID)
                movements = response.movement
                trades = response.trades ?? []
                hasLoadedHistory = true
            } catch {
                Log.error(.player, "Failed to load history: \(error.localizedDescription)")
                historyError = error.localizedDescription
                movements = []
                trades = []
            }

            isLoadingHistory = false
        }
    }
    
    func loadHistoryForType(_ type: HistoryType) {
        selectedHistoryType = type
        
        Task {
            isLoadingHistory = true
            historyError = nil
            
            do {
                switch type {
                case .injuries:
                    injuries = try await APIService.shared.fetchPlayerInjuries(playerID: playerID)
                case .movement:
                    let response = try await APIService.shared.fetchPlayerMovements(playerID: playerID)
                    movements = response.movement
                    trades = response.trades ?? []
                case .disciplinary:
                    disciplinary = try await APIService.shared.fetchPlayerDiscplinary(playerID: playerID)
                }
            } catch {
                Log.error(.player, "Failed to load \(type.title): \(error.localizedDescription)")
                historyError = error.localizedDescription
            }
            
            isLoadingHistory = false
        }
    }
}
