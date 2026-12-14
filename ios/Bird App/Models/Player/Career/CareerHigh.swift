import Foundation

struct CareerHigh: Codable, Identifiable {
    let statName: String
    let careerHigh: Int
    let gameDate: String
    let gameId: Int64
    let homeTeamAbbr: String
    let awayTeamAbbr: String
    
    var id: String { statName }
    
    enum CodingKeys: String, CodingKey {
        case statName = "stat_name"
        case careerHigh = "career_high"
        case gameDate = "game_date"
        case gameId = "game_id"
        case homeTeamAbbr = "home_team_abbr"
        case awayTeamAbbr = "away_team_abbr"
    }
    
    /// Shapes a career high into the game log the details popup expects.
    /// The career highs payload carries no scores or per-game stats — those
    /// are fetched separately by game id — so those fields stay nil.
    func asGameLog(playerID: Int64) -> PlayerSeasonGameLog {
        PlayerSeasonGameLog(
            playerID: playerID,
            gameID: gameId,
            gameDate: gameDate,
            seasonID: 0,
            playerTeamAbbr: homeTeamAbbr,
            playerTeamNickname: nil,
            playerTeamScore: nil,
            opposingTeamAbbr: awayTeamAbbr,
            opposingTeamNickname: nil,
            opposingTeamScore: nil,
            min: nil, fgm: nil, fga: nil, fgPct: nil,
            fg3m: nil, fg3a: nil, fg3Pct: nil,
            ftm: nil, fta: nil, ftPct: nil,
            oreb: nil, dreb: nil, reb: nil,
            ast: nil, stl: nil, blk: nil,
            tov: nil, pf: nil, pts: nil, plusMinus: nil
        )
    }

    var displayStatName: String {
        switch statName {
        case "ast": return "Assists"
        case "blk": return "Blocks"
        case "dreb": return "Def Reb"
        case "fg3a": return "3PA"
        case "fg3m": return "3PM"
        case "fga": return "FGA"
        case "fgm": return "FGM"
        case "fta": return "FTA"
        case "ftm": return "FTM"
        case "min": return "Minutes"
        case "oreb": return "Off Reb"
        case "pf": return "Fouls"
        case "plus_minus": return "+/-"
        case "pts": return "Points"
        case "reb": return "Rebounds"
        case "stl": return "Steals"
        case "tov": return "Turnovers"
        default: return statName.uppercased()
        }
    }
}

extension CareerHigh {
    /// The game's own date, for era-correct logos.
    var date: Date? { GameDate.parse(gameDate) }

    /// Season the game was played in, as a start year, so a 2006 high gets the
    /// identity the franchise wore then.
    var season: Int? { date.map { TeamAssets.season(for: $0) } }
}
