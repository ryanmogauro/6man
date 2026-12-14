struct CareerTotals: Codable {
    let playerId: Int64
    let seasonsPlayed: Int
    let totalTeamSeasons: Int
    let totalGp: Int
    let totalGs: Int?
    let totalMin: Int
    let totalPts: Int
    let totalReb: Int
    let totalAst: Int
    let totalStl: Int
    let totalBlk: Int
    let totalTov: Int
    let totalPf: Int
    let totalOreb: Int
    let totalDreb: Int
    let careerPpg: Double
    let careerRpg: Double
    let careerApg: Double
    let careerSpg: Double
    let careerBpg: Double
    
    enum CodingKeys: String, CodingKey {
        case playerId = "player_id"
        case seasonsPlayed = "seasons_played"
        case totalTeamSeasons = "total_team_seasons"
        case totalGp = "total_gp"
        case totalGs = "total_gs"
        case totalMin = "total_min"
        case totalPts = "total_pts"
        case totalReb = "total_reb"
        case totalAst = "total_ast"
        case totalStl = "total_stl"
        case totalBlk = "total_blk"
        case totalTov = "total_tov"
        case totalPf = "total_pf"
        case totalOreb = "total_oreb"
        case totalDreb = "total_dreb"
        case careerPpg = "career_ppg"
        case careerRpg = "career_rpg"
        case careerApg = "career_apg"
        case careerSpg = "career_spg"
        case careerBpg = "career_bpg"
    }
}
