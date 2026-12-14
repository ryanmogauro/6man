struct TeamStandings: Decodable, Identifiable {
    var id: Int { teamId }
    let teamId: Int
    let abbreviation: String
    let nickname: String
    let conference: String
    let wins: Int
    let losses: Int
    let conferenceRank: Int
    let l10: String
    let gamesBack: Double

    enum CodingKeys: String, CodingKey {
        case teamId = "team_id"
        case abbreviation
        case nickname
        case conference
        case wins
        case losses
        case conferenceRank = "playoff_rank"
        case gamesBack = "conference_games_back"
        case l10 = "last_ten"
    }
}
