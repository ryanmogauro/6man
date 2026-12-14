import Foundation

@MainActor
class TeamViewModel: ObservableObject {
    @Published var teamInfo: TeamInfo?
    @Published var standings: [TeamStandings] = []
    @Published var lastFiveGames: [TeamGameLog] = []
    @Published var seasonRanks: [TeamSeasonRank] = []
    @Published var arenaInfo: ArenaInfo?
    @Published var retiredJerseys: [RetiredJersey]?
    @Published var franchiseLeaders: [FranchiseLeader] = []
    @Published var currentSeasonGames: TeamSeason?
    @Published var coaches: [TeamCoach] = []
    @Published var teamAwards: [TeamAward] = []
    @Published var rosterPlayers: [TeamRosterEntry] = []
    @Published var draftPicks: [TeamDraftPick] = []
    /// The game in progress, or the next one scheduled. Nil once the season
    /// is over, which the overview renders by leaving the cell out.
    @Published var nextGame: NextGame?
    @Published var topPlayers: [TeamTopPlayer] = []
    

    @Published var selectedTab: TeamTab = .overview
    
    @Published var isLoadingOverview = false
    @Published var isLoadingRoster = false
    @Published var isLoadingSchedule = false
    @Published var isLoadingHistory = false
    @Published var isLoadingDraft = false
    
    @Published var overviewError: String?
    @Published var rosterError: String?
    @Published var scheduleError: String?
    @Published var historyError: String?
    @Published var draftError: String?
    
    // Data loaded flags to prevent unnecessary API calls
    private var hasLoadedOverview = false
    /// Season the roster was last requested for — set before the request goes
    /// out, cleared again if it fails. This tracks a season rather than a plain
    /// "loaded" flag because TeamView gives each tab a fresh identity, so the
    /// roster tab is rebuilt with its picker reset to the current season while
    /// this view model survives. Comparing seasons lets the tab ask for what it
    /// is about to show and refetch only on a real mismatch.
    private var requestedRosterSeason: Int?
    private var hasLoadedSchedule = false
    private var hasLoadedHistory = false
    private var hasLoadedDraft = false
    
    
    private let teamID: Int64
    
    init(teamID: Int64) {
        self.teamID = teamID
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
        case .roster:
            loadRosterData()
        case .schedule:
            loadScheduleData()
        case .draft:
            loadDraftData()
        case .history:
            loadHistoryData()
        }
    }
    
    // MARK: - Overview Data (Single API call)
    
    private func loadOverviewData() {
        guard !hasLoadedOverview else { return }
        
        Task {
            isLoadingOverview = true
            overviewError = nil
            
            do {
                // Single API call that returns team info, standings, recent games, and arena
                let response = try await APIService.shared.fetchTeamOverview(teamID: teamID)
                
                teamInfo = response.teamInfo
                standings = response.standings
                lastFiveGames = response.lastFiveGames ?? []
                seasonRanks = response.seasonRanks
                arenaInfo = teamInfo?.arena
                coaches = response.coaches ?? []
                teamAwards = response.awards ?? []
                nextGame = response.nextGame
                topPlayers = response.topPlayers ?? []

                hasLoadedOverview = true
                
            } catch {
                Log.error(.team, "Failed to load overview: \(error.localizedDescription)")
                overviewError = error.localizedDescription
                
                teamInfo = nil
                standings = []
                lastFiveGames = []
                seasonRanks = []
                arenaInfo = nil
                coaches = []
                teamAwards = []
                nextGame = nil
                topPlayers = []
            }
            
            isLoadingOverview = false
        }
    }
    
    func loadScheduleData() {
            guard !hasLoadedSchedule else { return }

            Task {
                isLoadingSchedule = true
                scheduleError = nil

                do {
                    currentSeasonGames = try await APIService.shared.fetchTeamSeasonGames(
                        teamID: teamID,
                        seasonID: NBASeason.currentStartYear
                    )
                    hasLoadedSchedule = true
                } catch {
                    Log.error(.team, "Failed to load schedule: \(error.localizedDescription)")
                    scheduleError = error.localizedDescription
                }

                isLoadingSchedule = false
            }
        }
        
        /// Refetches the current season without the loading state.
        func refreshLiveSchedule() async {
            guard let latest = try? await APIService.shared.fetchTeamSeasonGames(
                teamID: teamID,
                seasonID: NBASeason.currentStartYear
            ) else { return }
            // A past season picked while this was in flight must not be overwritten.
            guard currentSeasonGames?.liveGame != nil else { return }
            currentSeasonGames = latest
        }

        func loadScheduleForSeason(_ seasonID: Int) {
            Task {
                isLoadingSchedule = true
                scheduleError = nil
                
                do {
                    currentSeasonGames = try await APIService.shared.fetchTeamSeasonGames(
                        teamID: teamID,
                        seasonID: seasonID
                    )
                } catch {
                    Log.error(.team, "Failed to load schedule for season \(seasonID): \(error.localizedDescription)")
                    scheduleError = error.localizedDescription
                }
                
                isLoadingSchedule = false
            }
        }
    
    // MARK: - Other Tab Data (Load on demand)
    
    /// Fetch `season` unless it is already loaded or on its way, so the tab's
    /// `onAppear` and the tab-change trigger cannot both request the same one.
    func loadRosterIfNeeded(season: Int) {
        guard requestedRosterSeason != season else { return }
        loadRosterForSeason(season)
    }

    func loadRosterForSeason(_ season: Int) {
        requestedRosterSeason = season

        Task {
            isLoadingRoster = true
            rosterError = nil
            
            do {
                let response = try await APIService.shared.fetchTeamRoster(
                    teamID: teamID,
                    season: season
                )
                // Two quick picks leave two requests in flight. Only the one
                // still wanted may write, so a slow earlier response cannot
                // overwrite a newer pick and desync the roster from the picker.
                if requestedRosterSeason == season {
                    rosterPlayers = response.players
                    if let rosterCoaches = response.coaches, !rosterCoaches.isEmpty {
                        coaches = rosterCoaches
                    }
                }
            } catch {
                Log.error(.team, "Failed to load roster: \(error.localizedDescription)")
                // Same test as the success path: a superseded request must not
                // report its failure, which would otherwise clear the season and
                // make the newer response look unwanted when it arrives.
                if requestedRosterSeason == season {
                    rosterError = error.localizedDescription
                    rosterPlayers = []
                    // Record no season, so appearing again retries rather than
                    // sitting on an empty roster.
                    requestedRosterSeason = nil
                }
            }
            
            isLoadingRoster = false
        }
    }

    /// Seeds the first roster fetch. Which season to show is the roster tab's
    /// own decision, so afterwards it reconciles via `loadRosterIfNeeded(season:)`
    /// and this stays out of the way.
    private func loadRosterData() {
        guard requestedRosterSeason == nil else { return }
        loadRosterForSeason(NBASeason.currentStartYear)
    }
    
    private func loadDraftData() {
        guard !hasLoadedDraft else { return }

        Task {
            isLoadingDraft = true
            draftError = nil

            do {
                draftPicks = try await APIService.shared.fetchTeamDraftHistory(teamID: teamID)
                hasLoadedDraft = true
            } catch {
                Log.error(.team, "Failed to load draft history: \(error.localizedDescription)")
                draftError = error.localizedDescription
                draftPicks = []
            }

            isLoadingDraft = false
        }
    }

    private func loadHistoryData() {
        guard !hasLoadedHistory else { return }

        Task {
            isLoadingHistory = true
            historyError = nil

            do {
                let response = try await APIService.shared.fetchTeamHistory(teamID: teamID)
                retiredJerseys = response.retiredJerseys
                franchiseLeaders = response.franchiseLeaders
                hasLoadedHistory = true
            } catch {
                Log.error(.team, "Failed to load history: \(error.localizedDescription)")
                historyError = error.localizedDescription
                retiredJerseys = nil
                franchiseLeaders = []
            }

            isLoadingHistory = false
        }
    }
}
