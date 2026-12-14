import Foundation

@MainActor
class PlayoffsViewModel: ObservableObject {
    @Published var allSeries: [PlayoffSeries] = []
    @Published var selectedYear: Int = NBASeason.currentPlayoffStartYear
    @Published var isLoading = false
    @Published var errorMessage: String?

    var season: Int { NBASeason.playoffSeasonID(selectedYear) }

    func fetchPlayoffs() {
        Task {
            isLoading = true
            errorMessage = nil
            do {
                allSeries = try await APIService.shared.fetchPlayoffs(season: season)
            } catch {
                errorMessage = error.localizedDescription
            }
            isLoading = false
        }
    }

    /// Round titles for the chip bar, in bracket order.
    static let roundNames = ["First Round", "Conf. Semis", "Conf. Finals", "NBA Finals"]

    /// Fixed-shape bracket columns (8 → 4 → 2 → 1 slots), East above West.
    /// Slots the data doesn't cover yet (in-progress seasons) are nil so the
    /// view renders TBD placeholders and connectors still line up.
    var bracketColumns: [[PlayoffSeries?]] {
        [
            conferenceSlots(round: 1, perConference: 4),
            conferenceSlots(round: 2, perConference: 2),
            conferenceSlots(round: 3, perConference: 1),
            [finalsSeries],
        ]
    }

    private func conferenceSlots(round: Int, perConference: Int) -> [PlayoffSeries?] {
        var slots = [PlayoffSeries?](repeating: nil, count: perConference * 2)
        for series in allSeries where series.roundOrder == round {
            let conferenceOffset = series.highSeedConf.lowercased() == "east" ? 0 : perConference
            let index = conferenceOffset + slotIndex(for: series, round: round)
            if slots.indices.contains(index) { slots[index] = series }
        }
        return slots
    }

    /// Position within a conference so adjacent cards feed the same next-round
    /// series: round 1 orders 1v8, 4v5, 2v7, 3v6; round 2 puts the semi fed by
    /// the 1/8 and 4/5 winners on top (its high seed is always in {1,4,5,8}).
    private func slotIndex(for series: PlayoffSeries, round: Int) -> Int {
        switch round {
        case 1: return series.bracketPosition
        case 2: return [1, 4, 5, 8].contains(series.highSeedNbr) ? 0 : 1
        default: return 0
        }
    }

    var finalsSeries: PlayoffSeries? {
        allSeries.first { $0.roundOrder == 4 }
    }

    var isCurrentSeason: Bool {
        selectedYear == NBASeason.currentStartYear
    }

    /// Display form of a season: the calendar year it ends in
    /// (2024-25 → "2025"). Fetches and bracket logic still key off the
    /// start year (`selectedYear`).
    func formatSeason(_ year: Int) -> String {
        "\(year + 1)"
    }
}
