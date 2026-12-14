struct LastFiveGame: Decodable{
    let gameDate: String
    let opponentAbbr: String
    let isHomeTeam: Bool
    /// Null when the player didn't dress — a DNP, which is different from
    /// having played zero minutes.
    let min: Int32?
    let pts: Int32
    let reb: Int32
    let ast: Int32
    let plusMinus: Int32?
    
    enum CodingKeys: String, CodingKey {
        case gameDate = "game_date"
        case opponentAbbr = "opponent_abbr"
        case isHomeTeam = "is_home_team"
        case min
        case pts
        case reb
        case ast
        case plusMinus = "plus_minus"
    }
}

typealias LastFiveGames = [LastFiveGame]
