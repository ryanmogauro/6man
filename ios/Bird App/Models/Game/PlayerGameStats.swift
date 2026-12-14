struct PlayerGameStats: Codable {
    let stats: PlayerGameStatsStandard
    let shotChart: [Shot]?
    
    enum CodingKeys: String, CodingKey{
        case stats = "game_log"
        case shotChart = "shots"
        
    }
}
    
