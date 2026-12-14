//  Drives the side-by-side player season comparison feature.
//  Manages two independent player "slots", each with its own season
//  selection. Reuses the same season endpoints the player profile uses
//  (APIService.fetchPlayerSeasonOverview / fetchPlayerSeason).
import Foundation

@MainActor
class ComparePlayersViewModel: ObservableObject {
    /// Identifies which of the two comparison columns we're acting on.
    enum Slot {
        case a
        case b
    }

    /// All state for a single player column.
    struct PlayerSlot {
        var player: PlayerSearchResult?
        var availableSeasons: [Int] = []
        var mostRecentSeason: Int?
        var selectedSeason: Int?
        var loadedSeasons: [Int: PlayerSeasonStats] = [:]
        var isLoadingOverview = false
        var isLoadingSeason = false
        var error: String?

        /// Stats for the currently selected season (nil while loading / unselected).
        var currentStats: PlayerSeasonStats? {
            guard let season = selectedSeason else { return nil }
            return loadedSeasons[season]
        }

        /// Most recent team abbreviation for the selected season (handles
        /// multi-team seasons like "DAL, LAL" by taking the last team).
        var teamAbbr: String? {
            currentStats?.teamAbbr
                .components(separatedBy: ",")
                .last?
                .trimmingCharacters(in: .whitespaces)
        }
    }

    @Published var slotA = PlayerSlot()
    @Published var slotB = PlayerSlot()

    // MARK: - Accessors

    func slot(_ slot: Slot) -> PlayerSlot {
        slot == .a ? slotA : slotB
    }

    private func mutate(_ slot: Slot, _ change: (inout PlayerSlot) -> Void) {
        switch slot {
        case .a: change(&slotA)
        case .b: change(&slotB)
        }
    }

    // MARK: - Player selection

    /// Assign a player to a slot and load their season overview (available
    /// seasons + most recent season's stats). Defaults the selection to the
    /// most recent season.
    func selectPlayer(_ result: PlayerSearchResult, in slot: Slot) {
        mutate(slot) { s in
            s.player = result
            s.availableSeasons = []
            s.mostRecentSeason = nil
            s.selectedSeason = nil
            s.loadedSeasons = [:]
            s.error = nil
            s.isLoadingOverview = true
        }

        Task {
            do {
                let response = try await APIService.shared.fetchPlayerSeasonOverview(playerID: result.id)

                // Deduplicate seasons (20240 and 20241 both represent the 2024
                // season) by collapsing to the base season ending in 0.
                let seasons = Array(Set(response.availableSeasons.map { $0 / 10 }))
                    .sorted(by: >)
                    .map { $0 * 10 }
                let recent = (response.mostRecentSeason / 10) * 10

                mutate(slot) { s in
                    // Ignore a stale response if the user swapped players.
                    guard s.player?.id == result.id else { return }
                    s.availableSeasons = seasons
                    s.mostRecentSeason = recent
                    s.selectedSeason = recent
                    if let stats = response.stats {
                        s.loadedSeasons[recent] = stats
                    }
                    s.isLoadingOverview = false
                }
            } catch {
                mutate(slot) { s in
                    guard s.player?.id == result.id else { return }
                    s.error = error.localizedDescription
                    s.isLoadingOverview = false
                }
            }
        }
    }

    // MARK: - Season selection

    /// Change the selected season for a slot, loading it on demand if it
    /// hasn't been fetched yet.
    func selectSeason(_ season: Int, in slot: Slot) {
        mutate(slot) { $0.selectedSeason = season }

        let current = self.slot(slot)
        guard let playerID = current.player?.id,
              current.loadedSeasons[season] == nil else { return }

        mutate(slot) { s in
            s.isLoadingSeason = true
            s.error = nil
        }

        Task {
            do {
                let response = try await APIService.shared.fetchPlayerSeason(playerID: playerID, season: season)
                mutate(slot) { s in
                    guard s.player?.id == playerID else { return }
                    if let stats = response.stats {
                        s.loadedSeasons[season] = stats
                    }
                    s.isLoadingSeason = false
                }
            } catch {
                mutate(slot) { s in
                    guard s.player?.id == playerID else { return }
                    s.error = error.localizedDescription
                    s.isLoadingSeason = false
                }
            }
        }
    }
}
