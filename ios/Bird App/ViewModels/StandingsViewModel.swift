import Foundation
import Combine

enum StandingsFilter: CaseIterable {
    case conference
    case division
    case league

    var title: String {
        switch self {
        case .conference:  return "Conference"
        case .division:    return "Division"
        case .league:      return "League"
        }
    }
}

@MainActor
class StandingsViewModel: ObservableObject {
    @Published var standings: [Standing] = []
    @Published var selectedFilter: StandingsFilter = .conference
    /// Season start year; `NBASeason.label` turns it into "2026-27".
    @Published var selectedSeason: Int = NBASeason.currentStartYear
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?

    func fetchStandings() {
        Task {
            isLoading = true
            errorMessage = nil

            do {
                let seasonId = NBASeason.regularSeasonID(selectedSeason)
                let response = try await APIService.shared.fetchStandings(seasonId: seasonId)
                standings = response
            } catch {
                errorMessage = error.localizedDescription
                standings = []
            }

            isLoading = false
        }
    }

    var filteredStandings: [[Standing]] {
        switch selectedFilter {
        case .league:
            return [leagueStandings]
        case .conference:
            return conferenceStandings
        case .division:
            return divisionStandings
        }
    }

    private var leagueStandings: [Standing] {
        standings.sorted { first, second in
            if first.wins != second.wins {
                return first.wins > second.wins
            }
            return first.losses < second.losses
        }
    }

    private var conferenceStandings: [[Standing]] {
        let east = standings
            .filter { $0.conference == "East" }
            .sorted { $0.playoffRank < $1.playoffRank }

        let west = standings
            .filter { $0.conference == "West" }
            .sorted { $0.playoffRank < $1.playoffRank }

        return [east, west]
    }

    private var divisionStandings: [[Standing]] {
        let divisions = ["Atlantic", "Central", "Southeast", "Northwest", "Pacific", "Southwest"]

        return divisions.compactMap { divisionName in
            let teams = standings
                .filter { $0.division == divisionName }
                .sorted { $0.divisionRank < $1.divisionRank }
            return teams.isEmpty ? nil : teams
        }
    }

    func sectionTitle(for index: Int) -> String {
        switch selectedFilter {
        case .league:
            return "NBA Standings"
        case .conference:
            return index == 0 ? "Eastern Conference" : "Western Conference"
        case .division:
            let divisions = ["Atlantic", "Central", "Southeast", "Northwest", "Pacific", "Southwest"]
            let activeDivisions = divisions.filter { division in
                standings.contains { $0.division == division }
            }
            return activeDivisions[safe: index] ?? ""
        }
    }
}

extension Array {
    subscript(safe index: Index) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
