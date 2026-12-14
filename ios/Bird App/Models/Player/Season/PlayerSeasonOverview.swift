struct PlayerSeasonOverview: Codable {
    let mostRecentSeason: Int
    let gameLogs: [PlayerSeasonGameLog]
    let stats: PlayerSeasonStats?
    let availableSeasons: [Int]
    
    enum CodingKeys: String, CodingKey {
        case mostRecentSeason = "most_recent_season"
        case gameLogs = "game_logs"
        case stats
        case availableSeasons = "available_seasons"
    }
}
