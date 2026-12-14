struct TeamGame: Decodable, Equatable {
    let gameDate: String
    let gameID: Int64
    let homeScore: Int32?
    let awayScore: Int32?
    let homeTeamID: Int
    let awayTeamID: Int
    let homeTeamAbbr: String
    let awayTeamAbbr: String
    let homeTeamName: String
    let awayTeamName: String
    let status: String
    let time: String?
    let quarter: String?
    /// Optional context for the game (e.g. a playoff series label). Null for
    /// most games — the row simply omits it.
    let description: String?

    enum CodingKeys: String, CodingKey {
        case gameDate = "game_date"
        case gameID = "game_id"
        case homeTeamID = "home_team_id"
        case awayTeamID = "away_team_id"
        case homeScore = "home_score"
        case awayScore = "away_score"
        case homeTeamAbbr = "home_team_abbr"
        case awayTeamAbbr = "away_team_abbr"
        case homeTeamName = "home_team_name"
        case awayTeamName = "away_team_name"
        case status
        case time = "clock"
        case quarter = "period"
        case description
    }
}

struct TeamSeason: Decodable, Equatable {
    /// The game in progress, if there is one.
    let liveGame: TeamGame?
    let pastRegularSeason: [TeamGame]
    let upcomingRegularSeason: [TeamGame]?
    let pastPlayoffs: [TeamGame]?
    let upcomingPlayoffs: [TeamGame]?

    enum CodingKeys: String, CodingKey {
        case liveGame = "live_game"
        case pastRegularSeason = "past_regular_season"
        case upcomingRegularSeason = "upcoming_regular_season"
        case pastPlayoffs = "past_playoffs"
        case upcomingPlayoffs
    }
}
