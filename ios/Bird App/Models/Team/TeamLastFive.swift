struct TeamGameLog: Decodable {
    let gameDate: String
    let gameID: Int64
    let homeScore: Int32
    let awayScore: Int32
    let homeTeamID: Int64
    let awayTeamID: Int64
    let homeTeamAbbr: String
    let awayTeamAbbr: String
    let homeTeamName: String
    let awayTeamName: String

    enum CodingKeys: String, CodingKey {
        case gameDate = "game_date"
        case gameID = "game_id"
        case homeScore = "home_score"
        case awayScore = "away_score"
        case homeTeamID = "home_team_id"
        case awayTeamID = "away_team_id"
        case homeTeamAbbr = "home_team_abbr"
        case awayTeamAbbr = "away_team_abbr"
        case homeTeamName = "home_team_nickname"
        case awayTeamName = "away_team_nickname"
    }
}
