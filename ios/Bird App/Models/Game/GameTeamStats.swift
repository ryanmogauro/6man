import Foundation

/// One team's traditional totals for a game, as summed from the player logs.
///
/// Makes and attempts arrive raw; the percentage is derived here so the two can
/// never disagree.
struct TeamBoxStats: Codable {
    let teamId: Int64
    let points: Int
    let fgm: Int
    let fga: Int
    let fg3m: Int
    let fg3a: Int
    let ftm: Int
    let fta: Int
    let oreb: Int
    let dreb: Int
    let reb: Int
    let ast: Int
    let stl: Int
    let blk: Int
    let tov: Int
    let pf: Int
    let playersRecorded: Int

    enum CodingKeys: String, CodingKey {
        case teamId = "team_id"
        case points, fgm, fga, fg3m, fg3a, ftm, fta, oreb, dreb, reb, ast, stl, blk, tov, pf
        case playersRecorded = "players_recorded"
    }
}

/// One team's advanced metrics for a game. Every field is optional: the table
/// reaches back to 1996-97 but lags the current season, and a row that exists
/// can still be missing individual metrics.
struct TeamAdvancedStats: Codable {
    let teamId: Int64
    let offensiveRating: Double?
    let defensiveRating: Double?
    let netRating: Double?
    let assistPercentage: Double?
    let assistToTurnover: Double?
    let offensiveReboundPercentage: Double?
    let defensiveReboundPercentage: Double?
    let reboundPercentage: Double?
    let turnoverRatio: Double?
    let effectiveFieldGoalPercentage: Double?
    let trueShootingPercentage: Double?
    let pace: Double?
    let possessions: Double?
    let pie: Double?

    enum CodingKeys: String, CodingKey {
        case teamId = "team_id"
        case offensiveRating = "offensive_rating"
        case defensiveRating = "defensive_rating"
        case netRating = "net_rating"
        case assistPercentage = "assist_percentage"
        case assistToTurnover = "assist_to_turnover"
        case offensiveReboundPercentage = "offensive_rebound_percentage"
        case defensiveReboundPercentage = "defensive_rebound_percentage"
        case reboundPercentage = "rebound_percentage"
        case turnoverRatio = "turnover_ratio"
        case effectiveFieldGoalPercentage = "effective_field_goal_percentage"
        case trueShootingPercentage = "true_shooting_percentage"
        case pace, possessions, pie
    }
}

/// Both teams' stats for a game, in two halves that arrive independently.
///
/// A half is nil when the server has nothing for it, which is the signal not to
/// draw that cell at all: the logs are missing until a game is under way, and
/// advanced stats are missing for most of the current season.
struct GameTeamStats: Codable {
    let gameId: Int64
    let homeTeamId: Int64
    let awayTeamId: Int64
    /// The official score. Authoritative where the summed logs are not, so this
    /// is what the points row shows.
    let homeScore: Int?
    let awayScore: Int?
    /// Set when the summed logs do not reach the official score, meaning every
    /// total below understates the real one.
    let boxStatsPartial: Bool
    let home: TeamBoxStats?
    let away: TeamBoxStats?
    let homeAdvanced: TeamAdvancedStats?
    let awayAdvanced: TeamAdvancedStats?

    enum CodingKeys: String, CodingKey {
        case gameId = "game_id"
        case homeTeamId = "home_team_id"
        case awayTeamId = "away_team_id"
        case homeScore = "home_score"
        case awayScore = "away_score"
        case boxStatsPartial = "box_stats_partial"
        case home, away
        case homeAdvanced = "home_advanced"
        case awayAdvanced = "away_advanced"
    }

    /// Both sides present. A comparison with one column filled would read as a
    /// blowout against an empty opponent, so it is all or nothing.
    var hasBoxStats: Bool { home != nil && away != nil }
    var hasAdvancedStats: Bool { homeAdvanced != nil && awayAdvanced != nil }
    var hasAnything: Bool { hasBoxStats || hasAdvancedStats }
}
