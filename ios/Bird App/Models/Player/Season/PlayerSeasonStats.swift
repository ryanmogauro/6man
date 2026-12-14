struct PlayerSeasonStats: Codable {
    let season: Int
    let teamAbbr: String
    let gp: Int
    let gs: Int
    let min: Double
    let pts: Double
    let reb: Double
    let ast: Double
    let stl: Double
    let blk: Double
    let turnover: Double
    let fgPct: Double?
    let fg3Pct: Double?
    let ftPct: Double?
    let oreb: Double
    let dreb: Double
    let pf: Double
    let avg6manRating: Double?
    let sixManGames: Int?
 
    enum CodingKeys: String, CodingKey {
        case season
        case teamAbbr = "team_abbr"
        case gp
        case gs
        case min
        case pts
        case reb
        case ast
        case stl
        case blk
        case turnover
        case fgPct = "fg_pct"
        case fg3Pct = "fg3_pct"
        case ftPct = "ft_pct"
        case oreb
        case dreb
        case pf
        case avg6manRating = "avg_6man_rating"
        case sixManGames = "6man_games"
    }
}
