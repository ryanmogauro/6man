////
////  PlayerGameLogOpp.swift
////  Bird App
////
////  Created by Ryan Mogauro  on 9/14/25.
////
//
//struct PlayerGameLog: Codable, Identifiable {
//    let id: Int64
//    let player_id: Int64
//    let game_id: Int64
//    let gameDate: String
//    let season: Int
//    let homeAbbr: String?
//    let awayAbbr: String?
//    let homeTeamScore: Int32?
//    let opponentScore: Int32?
//    let min: Int32? // Minutes played in this game
//    let pts: Int32? // Points scored
//    let reb: Int32? // Total rebounds
//    let ast: Int32? // Assists
//    let stl: Int32? // Steals
//    let blk: Int32? // Blocks
//    let turnover: Int32? // Turnovers
//    let fg_made: Int32? // Field goals made
//    let fg_att: Int32? // Field goal attempts
//    let fg_pct: Double? // Field goal percentage for this game
//    let fg3_made: Int32? // Three-pointers made
//    let fg3_att: Int32? // Three-point attempts
//    let fg3_pct: Double? // Three-point percentage for this game
//    let ft_made: Int32? // Free throws made
//    let ft_att: Int32? // Free throw attempts
//    let ft_pct: Double? // Free throw percentage for this game
//    let oreb: Int32? // Offensive rebounds
//    let dreb: Int32? // Defensive rebounds
//    let pf: Int32? // Personal fouls
//    let plus_minus: Int32? // Plus/minus for this game
//    //let dnp_reason: String? // Did not play reason (if applicable)
//    
//    enum CodingKeys: String, CodingKey {
//        case id, gameDate = "game_date", season
//        case isHome = "is_home"
//        case opponentAbbr = "opponent_abbr"
//        case playerTeamScore = "player_team_score"
//        case opponentScore = "opponent_score"
//        case min, pts, reb, ast, stl, blk, turnover
//        case fg_made, fg_att, fg_pct
//        case fg3_made, fg3_att, fg3_pct
//        case ft_made, ft_att, ft_pct
//        case oreb, dreb, pf, plus_minus
//        case dnp_reason
//    }
//}
