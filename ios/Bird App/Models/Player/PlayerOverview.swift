struct PlayerOverview: Decodable {
    let playerInfo: PlayerInfo
    let lastFiveGames: LastFiveGames?
    let awards: Awards
    let currentTeam: CurrentTeam?
    let recentSeason: RecentSeason?
    let currentInjury: CurrentInjury?

    enum CodingKeys: String, CodingKey{
        case playerInfo = "player"
        case lastFiveGames = "last_five_games"
        case awards
        case currentTeam = "current_team"
        case recentSeason = "recent_season"
        case currentInjury = "current_injury"
    }
}

struct CurrentInjury: Decodable {
    let status: String
    let returnDate: String
    let description: String

    enum CodingKeys: String, CodingKey {
        case status
        case returnDate = "return_date"
        case description
    }
}

struct RecentSeason: Decodable {
    let seasonId: Int64
    let gamesPlayed: Int?
    let pointsPerGame: Double?
    let assistsPerGame: Double?
    let reboundsPerGame: Double?

    enum CodingKeys: String, CodingKey {
        case seasonId = "season_id"
        case gamesPlayed = "games_played"
        case pointsPerGame = "points_per_game"
        case assistsPerGame = "assists_per_game"
        case reboundsPerGame = "rebounds_per_game"
    }
}
