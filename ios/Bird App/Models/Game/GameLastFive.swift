struct LastFiveGamesData: Codable {
    let awayTeam: [GameResult]
    let homeTeam: [GameResult]
    
    enum CodingKeys: String, CodingKey {
        case awayTeam = "away_team"
        case homeTeam = "home_team"
    }
}

struct GameResult: Codable {
    let gameDate: String
    let gameId: Int
    let homeScore: Int
    let awayScore: Int
    let homeTeamAbbr: String
    let awayTeamAbbr: String
    
    enum CodingKeys: String, CodingKey {
        case gameDate = "game_date"
        case gameId = "game_id"
        case homeScore = "home_score"
        case awayScore = "away_score"
        case homeTeamAbbr = "home_team_abbr"
        case awayTeamAbbr = "away_team_abbr"
    }
}
