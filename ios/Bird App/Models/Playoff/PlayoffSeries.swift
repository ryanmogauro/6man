import Foundation

struct PlayoffGame: Codable, Identifiable {
    var id: Int { game_id }
    let game_id: Int
    let game_date: String
    let game_num: Int
    let game_status: String
    let period: Int?
    let clock: String?
    let home_team_id: Int
    let home_team_score: Int?
    let home_team_name: String
    let away_team_id: Int
    let away_team_score: Int?
    let away_team_name: String
}

struct PlayoffSeries: Codable, Identifiable {
    var id: Int { seriesId }
    let seriesId: Int
    let seriesDesc: String
    let highSeedNbr: Int
    let highSeedAbbr: String
    let highSeedName: String
    let highSeedConf: String
    let highSeedSeriesWins: Int
    let lowSeedNbr: Int
    let lowSeedAbbr: String
    let lowSeedName: String
    let lowSeedConf: String
    let lowSeedSeriesWins: Int
    let game_one_date: String
    let games: [PlayoffGame]

    var winner: String? {
        if highSeedSeriesWins == 4 { return highSeedAbbr }
        if lowSeedSeriesWins == 4 { return lowSeedAbbr }
        return nil
    }

    var isComplete: Bool { winner != nil }

    var roundOrder: Int {
        let desc = seriesDesc.lowercased()
        if desc.contains("first") { return 1 }
        if desc.contains("second") || desc.contains("semi") { return 2 }
        if desc.contains("conf") { return 3 }
        if desc.contains("nba final") { return 4 }
        return 5
    }

    // Bracket display position within First Round (1→0, 4→1, 2→2, 3→3)
    var bracketPosition: Int {
        switch highSeedNbr {
        case 1: return 0
        case 4: return 1
        case 2: return 2
        case 3: return 3
        default: return highSeedNbr
        }
    }
}
