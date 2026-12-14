import Foundation

enum StatsFilter: String, CaseIterable {
    case players = "Players"
    case teams = "Teams"

    var title: String {
        self.rawValue
    }
}

// Helper to organize preview data by stat name
struct StatPreview: Identifiable {
    let id = UUID()
    let stat: StatDefinition
    let leaders: [StatLeader]
}

struct StatGroupWithPreviews: Identifiable {
    let id = UUID()
    let group: StatGroup
    let statPreviews: [StatPreview]
}

struct TeamStatPreview: Identifiable {
    let id = UUID()
    let stat: StatDefinition
    let leaders: [TeamStatLeader]
}

struct TeamStatGroupWithPreviews: Identifiable {
    let id = UUID()
    let group: StatGroup
    let statPreviews: [TeamStatPreview]
}

@MainActor
class StatsViewModel: ObservableObject {
    @Published var selectedFilter: StatsFilter = .players
    @Published var selectedSeason: Int = NBASeason.currentStartYear
    @Published var isLoading = false
    @Published var errorMessage: String?

    @Published var groupedPreviews: [StatGroupWithPreviews] = []

    @Published var selectedStat: StatDefinition?
    @Published var detailedLeaders: [StatLeader] = []
    @Published var isLoadingDetails = false
    @Published var detailsErrorMessage: String?

    @Published var teamGroupedPreviews: [TeamStatGroupWithPreviews] = []
    @Published var isLoadingTeams = false
    @Published var teamsErrorMessage: String?

    @Published var selectedTeamStat: StatDefinition?
    @Published var detailedTeamLeaders: [TeamStatLeader] = []
    @Published var isLoadingTeamDetails = false
    @Published var teamDetailsErrorMessage: String?

    let statGroups = StatGroup.allGroups
    let teamStatGroups = StatGroup.allTeamGroups
    private let apiService = APIService.shared

    func fetchStatPreviews() {
        isLoading = true
        errorMessage = nil

        Task {
            do {
                let allLeaders = try await apiService.fetchStatLeaders(season: selectedSeason)
                self.groupedPreviews = organizePreviewsByGroups(allLeaders)
                self.isLoading = false
            } catch {
                self.errorMessage = "Failed to load stat leaders: \(error.localizedDescription)"
                self.isLoading = false
            }
        }
    }

    private func organizePreviewsByGroups(_ leaders: [StatLeader]) -> [StatGroupWithPreviews] {
        return statGroups.map { group in
            let previews = group.stats.compactMap { stat -> StatPreview? in
                let matchingLeaders = leaders
                    .filter { $0.description == stat.displayName }
                    .sorted { $0.rank ?? 0 < $1.rank ?? 0 }
                    .prefix(3)

                guard !matchingLeaders.isEmpty else { return nil }
                return StatPreview(stat: stat, leaders: Array(matchingLeaders))
            }

            return StatGroupWithPreviews(group: group, statPreviews: previews)
        }
    }

    func fetchStatLeadersByStat(_ stat: StatDefinition) {
        selectedStat = stat
        isLoadingDetails = true
        detailsErrorMessage = nil

        Task {
            do {
                let leaders = try await apiService.fetchStatLeadersByStat(
                    statName: stat.statName,
                    season: selectedSeason
                )
                self.detailedLeaders = leaders
                self.isLoadingDetails = false
            } catch {
                self.detailsErrorMessage = "Failed to load stat leaders: \(error.localizedDescription)"
                self.isLoadingDetails = false
            }
        }
    }

    func clearSelectedStat() {
        selectedStat = nil
        detailedLeaders = []
        detailsErrorMessage = nil
    }

    // MARK: - Teams

    func fetchTeamStatPreviews() {
        isLoadingTeams = true
        teamsErrorMessage = nil

        Task {
            do {
                let allLeaders = try await apiService.fetchTeamStatLeaders(season: selectedSeason)
                self.teamGroupedPreviews = organizeTeamPreviewsByGroups(allLeaders)
                self.isLoadingTeams = false
            } catch {
                self.teamsErrorMessage = "Failed to load team stats: \(error.localizedDescription)"
                self.isLoadingTeams = false
            }
        }
    }

    private func organizeTeamPreviewsByGroups(_ leaders: [TeamStatLeader]) -> [TeamStatGroupWithPreviews] {
        teamStatGroups.compactMap { group in
            let previews = group.stats.compactMap { stat -> TeamStatPreview? in
                let matchingLeaders = leaders
                    .filter { $0.description == stat.displayName }
                    .sorted { $0.rank ?? 0 < $1.rank ?? 0 }
                    .prefix(3)

                guard !matchingLeaders.isEmpty else { return nil }
                return TeamStatPreview(stat: stat, leaders: Array(matchingLeaders))
            }

            guard !previews.isEmpty else { return nil }
            return TeamStatGroupWithPreviews(group: group, statPreviews: previews)
        }
    }

    func fetchTeamStatLeadersByStat(_ stat: StatDefinition) {
        selectedTeamStat = stat
        isLoadingTeamDetails = true
        teamDetailsErrorMessage = nil

        Task {
            do {
                let leaders = try await apiService.fetchTeamStatLeadersByStat(
                    statName: stat.statName,
                    season: selectedSeason
                )
                self.detailedTeamLeaders = leaders
                self.isLoadingTeamDetails = false
            } catch {
                self.teamDetailsErrorMessage = "Failed to load team stats: \(error.localizedDescription)"
                self.isLoadingTeamDetails = false
            }
        }
    }

    func clearSelectedTeamStat() {
        selectedTeamStat = nil
        detailedTeamLeaders = []
        teamDetailsErrorMessage = nil
    }
}
