struct PlayerLog: Codable, Identifiable {
    var id: Int { player_id }
    let game_id: Int
    let player_id: Int
    let team_id: Int
    /// Null for a player who didn't dress — distinct from 0 minutes played.
    let min: Int?
    let fgm: Int
    let fga: Int
    let fg_pct: Double?
    let fg3m: Int
    let fg3a: Int
    let fg3_pct: Double?
    let ftm: Int
    let fta: Int
    let ft_pct: Double?
    let oreb: Int
    let dreb: Int
    let reb: Int
    let ast: Int
    let stl: Int
    let blk: Int
    let tov: Int
    let pf: Int
    let pts: Int
    let plus_minus: Int?
    let wl: String?
    let starter: Bool?
    let player_name: String
    /// Server-side performance rating. Null when the game has no rating for this player.
    let sixManRating: Double?
    let is_starter: Bool?
    /// "G", "F" or "C" for starters; null for everyone else.
    let start_position: String?

    // `6man_rating` can't be a Swift identifier, so the keys are spelled out.
    enum CodingKeys: String, CodingKey {
        case game_id, player_id, team_id, min
        case fgm, fga, fg_pct, fg3m, fg3a, fg3_pct, ftm, fta, ft_pct
        case oreb, dreb, reb, ast, stl, blk, tov, pf, pts
        case plus_minus, wl, starter, player_name
        case sixManRating = "6man_rating"
        case is_starter, start_position
    }
}
