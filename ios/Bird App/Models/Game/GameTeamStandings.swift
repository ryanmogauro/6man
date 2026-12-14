// Data model matching your JSON structure
struct GameTeamStandings: Codable {
    let conference: String
    let playoffRank: Int
    let wins: Int
    let losses: Int
    let lastTen: String
    let conferenceGamesBack: String
    
   
    
    enum CodingKeys: String, CodingKey{
        case conference
        case playoffRank = "playoff_rank"
        case wins
        case losses
        case lastTen = "last_ten"
        case conferenceGamesBack = "conference_games_back"
    }
}

struct GameTeamStandingsData: Codable {
    let home_team_standings: GameTeamStandings
    let away_team_standings: GameTeamStandings
}
