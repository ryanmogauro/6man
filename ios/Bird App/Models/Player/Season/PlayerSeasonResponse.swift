// MARK: - Individual Season Response
struct PlayerSeasonResponse: Codable {
    let stats: PlayerSeasonStats?
    let gameLogs: [PlayerSeasonGameLog]
    let shots: [Shot]?
    let awards: [SeasonAward]?

    enum CodingKeys: String, CodingKey {
        case stats
        case gameLogs = "game_logs_by_season"
        case shots
        case awards
    }
}

/// An award the player earned in the season being viewed. Distinct from the
/// career-wide `Award`, which keys its team number differently.
struct SeasonAward: Codable {
    let awardTitle: String
    let category: String?
    let season: String?
    let teamNumber: Int?

    enum CodingKeys: String, CodingKey {
        case awardTitle = "award_title"
        case category
        case season
        case teamNumber = "team_number"
    }
}
