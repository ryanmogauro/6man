struct TopSeason: Codable, Identifiable {
    let playerId: Int64
    let seasonId: Int
    let teamAbbreviation: String
    let playerAge: Int
    let gp: Int
    let gs: Int
    let mpg: Double
    let fgPct: Double?
    let fg3Pct: Double?
    let ftPct: Double?
    let orpg: Double
    let drpg: Double
    let rpg: Double
    let apg: Double
    let spg: Double
    let bpg: Double
    let topg: Double
    let pfpg: Double
    let ppg: Double
    let fantasyPpg: Double
    
    var id: String { "\(playerId)-\(seasonId)" }
    
    enum CodingKeys: String, CodingKey {
        case playerId = "player_id"
        case seasonId = "season_id"
        case teamAbbreviation = "team_abbreviation"
        case playerAge = "player_age"
        case gp, gs, mpg
        case fgPct = "fg_pct"
        case fg3Pct = "fg3_pct"
        case ftPct = "ft_pct"
        case orpg, drpg, rpg, apg, spg, bpg, topg, pfpg, ppg
        case fantasyPpg = "fantasy_ppg"
    }
    
    var seasonDisplayName: String {
        let startYear = seasonId / 10
        let endYear = startYear + 1
        return "\(startYear)-\(String(endYear).suffix(2))"
    }
}
