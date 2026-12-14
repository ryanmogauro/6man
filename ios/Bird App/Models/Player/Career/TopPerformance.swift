import Foundation

struct TopPerformance: Codable, Identifiable {
    let gameId: Int64
    let gameDate: String
    let homeTeamAbbr: String
    let awayTeamAbbr: String
    /// Final score. Null for a game the payload has no result for, the same
    /// games `wl` is null for.
    let homeTeamScore: Int?
    let awayTeamScore: Int?
    let pts: Int
    let ast: Int
    let reb: Int
    let stl: Int
    let blk: Int
    let performanceScore: Int
    let min: Int
    let fgm: Int
    let fga: Int
    let fgPct: Double?
    let fg3m: Int
    let fg3a: Int
    let fg3Pct: Double?
    let ftm: Int
    let fta: Int
    let ftPct: Double?
    let oreb: Int
    let dreb: Int
    let tov: Int
    let pf: Int
    /// Null for games with no recorded result — the badge is hidden then.
    let wl: String?
    let starter: Bool?
    /// Server-side performance rating, and the order these games are ranked in.
    /// Never null: an unrated game is left out of the list.
    let sixManRating: Double
    
    var id: Int64 { gameId }
    
    enum CodingKeys: String, CodingKey {
        case gameId = "game_id"
        case gameDate = "game_date"
        case homeTeamAbbr = "home_team_abbr"
        case awayTeamAbbr = "away_team_abbr"
        case homeTeamScore = "home_team_score"
        case awayTeamScore = "away_team_score"
        case pts, ast, reb, stl, blk
        case performanceScore = "performance_score"
        case min, fgm, fga
        case fgPct = "fg_pct"
        case fg3m, fg3a
        case fg3Pct = "fg3_pct"
        case ftm, fta
        case ftPct = "ft_pct"
        case oreb, dreb, tov, pf, wl, starter
        // `6man_rating` can't be a Swift identifier, so the key is spelled out.
        case sixManRating = "6man_rating"
    }
}

extension TopPerformance {
    /// The game's own date, for era-correct logos and colours.
    var date: Date? { GameDate.parse(gameDate) }

    /// Season the game was played in, as a start year, so a 2005 game gets the
    /// identity the franchise wore then rather than today's.
    var season: Int? { date.map { TeamAssets.season(for: $0) } }

    /// Whether the player was the home side, where the payload says enough to
    /// tell.
    ///
    /// Nothing names his team outright, but the two scores and his own result
    /// together do: a win belongs to whichever side scored more. `wl` is null
    /// for a game with no recorded result, and that game has no scores either,
    /// so it stays unknown.
    var playedAtHome: Bool? {
        guard let homeTeamScore,
              let awayTeamScore,
              homeTeamScore != awayTeamScore,
              let wl else { return nil }

        let homeWon = homeTeamScore > awayTeamScore
        switch wl {
        case "W": return homeWon
        case "L": return !homeWon
        default: return nil
        }
    }

    /// Shapes a top performance into the game log the details card expects.
    ///
    /// The card frames one side as the player's own - its colours, its crest
    /// first - so the scores are only safe to hand over once `playedAtHome`
    /// has worked out which side that is. Where it cannot, the scores stay nil
    /// and the card shows the matchup instead, as it did before the payload
    /// carried them. No season id either - the card falls back to the date.
    func asGameLog(playerID: Int64) -> PlayerSeasonGameLog {
        // Box-score values are far inside Int16, but clamp rather than trap if
        // a payload ever sends something absurd.
        func short(_ value: Int) -> Int16 { Int16(clamping: value) }

        // Unknown side keeps the old home-first order.
        let atHome = playedAtHome
        let isHome = atHome ?? true

        var playerScore: Int16?
        var opposingScore: Int16?
        if let atHome, let homeTeamScore, let awayTeamScore {
            playerScore = short(atHome ? homeTeamScore : awayTeamScore)
            opposingScore = short(atHome ? awayTeamScore : homeTeamScore)
        }

        return PlayerSeasonGameLog(
            playerID: playerID,
            gameID: gameId,
            gameDate: gameDate,
            seasonID: 0,
            playerTeamAbbr: isHome ? homeTeamAbbr : awayTeamAbbr,
            playerTeamNickname: nil,
            playerTeamScore: playerScore,
            opposingTeamAbbr: isHome ? awayTeamAbbr : homeTeamAbbr,
            opposingTeamNickname: nil,
            opposingTeamScore: opposingScore,
            min: short(min), fgm: short(fgm), fga: short(fga), fgPct: fgPct,
            fg3m: short(fg3m), fg3a: short(fg3a), fg3Pct: fg3Pct,
            ftm: short(ftm), fta: short(fta), ftPct: ftPct,
            oreb: short(oreb), dreb: short(dreb), reb: short(reb),
            ast: short(ast), stl: short(stl), blk: short(blk),
            tov: short(tov), pf: short(pf), pts: short(pts), plusMinus: nil
        )
    }
}
