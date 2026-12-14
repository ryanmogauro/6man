import Foundation

struct PlayerSeasonGameLog: Codable {
    let playerID: Int64
    let gameID: Int64
    let gameDate: String // You may want to use Date with a custom decoder
    let seasonID: Int16
    let playerTeamAbbr: String?
    let playerTeamNickname: String?
    let playerTeamScore: Int16?
    let opposingTeamAbbr: String?
    let opposingTeamNickname: String?
    let opposingTeamScore: Int16?
    let min: Int16?
    let fgm: Int16?
    let fga: Int16?
    let fgPct: Double?
    let fg3m: Int16?
    let fg3a: Int16?
    let fg3Pct: Double?
    let ftm: Int16?
    let fta: Int16?
    let ftPct: Double?
    let oreb: Int16?
    let dreb: Int16?
    let reb: Int16?
    let ast: Int16?
    let stl: Int16?
    let blk: Int16?
    let tov: Int16?
    let pf: Int16?
    let pts: Int16?
    let plusMinus: Int16?
    
    enum CodingKeys: String, CodingKey {
        case playerID = "player_id"
        case gameID = "game_id"
        case gameDate = "game_date"
        case seasonID = "season_id"
        case playerTeamAbbr = "player_team_abbr"
        case playerTeamNickname = "player_team_nickname"
        case playerTeamScore = "player_team_score"
        case opposingTeamAbbr = "opposing_team_abbr"
        case opposingTeamNickname = "opposing_team_nickname"
        case opposingTeamScore = "opposing_team_score"
        case min
        case fgm
        case fga
        case fgPct = "fg_pct"
        case fg3m
        case fg3a
        case fg3Pct = "fg3_pct"
        case ftm
        case fta
        case ftPct = "ft_pct"
        case oreb
        case dreb
        case reb
        case ast
        case stl
        case blk
        case tov
        case pf
        case pts
        case plusMinus = "plus_minus"
    }
}

extension PlayerSeasonGameLog {
}
