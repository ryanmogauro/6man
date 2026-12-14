import Foundation

struct GameGeneral: Codable, Identifiable {
    let id: Int64
    let seasonId: Int
    let seasonType: Int
    let gameDate: String
    let homeTeamId: Int64
    let awayTeamId: Int64
    let homeScore: Int16?
    let awayScore: Int16?
    let status: String
    let network: String?
    let clock: String?
    let updatedAt: String
    let homeTeamAbbr: String
    let awayTeamAbbr: String
    let homeTeamNickname: String
    let awayTeamNickname: String
    let homeTeamRecord: String?
    let awayTeamRecord: String?
    /// Server-supplied label for the game, e.g. "Regular Season" or a playoff
    /// series description. Nullable.
    let description: String?
    /// Series standing text for playoff games, e.g. "LAL leads 2-1". Nullable.
    let seriesScoreText: String?

    enum CodingKeys: String, CodingKey {
        case id = "game_id"
        case seasonId = "season_id"
        case seasonType = "season_type"
        case gameDate = "game_date"
        case homeTeamId = "home_team_id"
        case awayTeamId = "away_team_id"
        case homeScore = "home_score"
        case awayScore = "away_score"
        case status
        case network = "national_broadcaster"
        case clock
        case updatedAt = "updated_at"
        case homeTeamAbbr = "home_team_abbreviation"
        case awayTeamAbbr = "away_team_abbreviation"
        case homeTeamNickname = "home_team_nickname"
        case awayTeamNickname = "away_team_nickname"
        case homeTeamRecord = "home_team_record"
        case awayTeamRecord = "away_team_record"
        case description
        case seriesScoreText = "series_score_text"
    }

    // MARK: - Computed Properties for Sorting

    var isLive: Bool {
        GameStatus.isLive(status)
    }

    var isUpcoming: Bool {
        GameStatus.isUpcoming(status)
    }

    var isFinal: Bool {
        GameStatus.isFinal(status)
    }

    // Parse time string (e.g., "7:00pm", "10:30pm") to minutes for sorting
    var timeInMinutes: Int {
        guard let clock = clock else { return Int.max }

        let lowercased = clock.lowercased()
        let isPM = lowercased.contains("pm")
        let isAM = lowercased.contains("am")

        let timeOnly = lowercased.replacingOccurrences(of: "pm", with: "")
            .replacingOccurrences(of: "am", with: "")
            .trimmingCharacters(in: .whitespaces)

        let components = timeOnly.split(separator: ":")
        guard components.count == 2,
              let hours = Int(components[0]),
              let minutes = Int(components[1]) else {
            return Int.max
        }

        var totalMinutes = (hours % 12) * 60 + minutes
        if isPM {
            totalMinutes += 12 * 60
        }

        return totalMinutes
    }

    // Parse quarter info from clock (e.g., "Q1", "Q2 10:30")
    var quarter: Int {
        guard let clock = clock else { return 0 }

        // Look for quarter pattern like "Q1", "Q2", etc.
        if clock.contains("Q1") { return 1 }
        if clock.contains("Q2") { return 2 }
        if clock.contains("Q3") { return 3 }
        if clock.contains("Q4") { return 4 }
        if clock.contains("OT") { return 5 } // Overtime

        return 0
    }
}
