import Foundation

struct PlayerGameStatsStandard: Codable, Identifiable {
    let gameId: Int64
    let playerId: Int64
    let teamId: Int32
    let min: Int32?
    let fgm: Int32?
    let fga: Int32?
    let fgPct: Double?
    let fg3m: Int32?
    let fg3a: Int32?
    let fg3Pct: Double?
    let ftm: Int32?
    let fta: Int32?
    let ftPct: Double?
    let oreb: Int32?
    let dreb: Int32?
    let reb: Int32?
    let ast: Int32?
    let stl: Int32?
    let blk: Int32?
    let tov: Int32?
    let pf: Int32?
    let pts: Int32?
    let plusMinus: Int32?
    let wl: String?
    let starter: Bool?
    let trueShootingPercentage: Double?
    let usagePercentage: Double?
    let pie: Double?
    let netRating: Double?
    let offRating: Double?
    let defRating: Double?
    let pace: Double?
    
    var id: Int64 { gameId }
    
    enum CodingKeys: String, CodingKey {
        case gameId = "game_id"
        case playerId = "player_id"
        case teamId = "team_id"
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
        case wl
        case starter
        case trueShootingPercentage = "true_shooting_percentage"
        case usagePercentage = "usage_percentage"
        case pie
        case netRating = "net_rating"
        case offRating = "offensive_rating"
        case defRating = "defensive_rating"
        case pace
    }
    
}
