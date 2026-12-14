struct TeamOverview: Decodable {
    let teamInfo: TeamInfo
    /// The team in context plus its two closest neighbours in the conference.
    let standings: [TeamStandings]
    let lastFiveGames: [TeamGameLog]?
    let seasonRanks: [TeamSeasonRank]
    let coaches: [TeamCoach]?
    let awards: [TeamAward]?
    /// The game in progress if the team is playing one, otherwise the next on
    /// its schedule. Null once a season is over — a real state, not a failure.
    let nextGame: NextGame?
    /// The team's best players by average 6man rating, best first.
    let topPlayers: [TeamTopPlayer]?

    enum CodingKeys: String, CodingKey {
        case teamInfo = "team"
        case standings = "standings"
        case lastFiveGames = "last_five_games"
        case seasonRanks = "season_ranks"
        case coaches = "coaches"
        case awards = "awards"
        case nextGame = "next_game"
        case topPlayers = "top_players"
    }
}

struct TeamAward: Decodable, Identifiable {
    let id: Int
    let team_id: String
    let team_abbreviation: String
    let year_awarded: Int
    let award_type: String
}

// MARK: - Next game

/// The one game a team's overview leads with.
///
/// `status` is the server's own spelling ("Live", "Upcoming"), carried through
/// rather than normalized; `isLive` is the same thing as the boolean to branch
/// on, so no screen has to compare status strings itself.
struct NextGame: Decodable, Equatable {
    let gameID: Int64
    let gameDate: String
    let status: String
    let isLive: Bool
    /// Saves every caller re-deriving the fixture from the two team ids.
    let isHome: Bool

    let homeTeamID: Int64
    let awayTeamID: Int64
    let homeTeamAbbr: String
    let awayTeamAbbr: String
    let homeTeamNickname: String
    let awayTeamNickname: String

    /// Populated only once a game is under way. A scheduled game sends nulls,
    /// so a missing score must not read as 0 — that is what an unfinalized row
    /// looks like too.
    let homeScore: Int?
    let awayScore: Int?
    let period: Int?
    let clock: String?

    let nationalBroadcaster: String?
    /// Labels special games — "NBA Cup Group Play", "Play-In Tournament
    /// (8 vs 7)". Null for an ordinary regular-season game.
    let description: String?

    enum CodingKeys: String, CodingKey {
        case gameID = "game_id"
        case gameDate = "game_date"
        case status
        case isLive = "is_live"
        case isHome = "is_home"
        case homeTeamID = "home_team_id"
        case awayTeamID = "away_team_id"
        case homeTeamAbbr = "home_team_abbr"
        case awayTeamAbbr = "away_team_abbr"
        case homeTeamNickname = "home_team_nickname"
        case awayTeamNickname = "away_team_nickname"
        case homeScore = "home_score"
        case awayScore = "away_score"
        case period
        case clock
        case nationalBroadcaster = "national_broadcaster"
        case description
    }
}

// MARK: - Next game presentation

extension NextGame {
    var liveStatusLine: String {
        LiveGameClock(clock: clock, period: period).statusLine
    }
}

// MARK: - Live clock

/// Words a live game's period and clock, for any payload that carries the pair.
struct LiveGameClock {
    let clock: String?
    let period: Int?

    /// "Q3", "OT", "2OT". Nil when the game has not tipped off.
    var periodLabel: String? {
        guard let period, period > 0 else { return nil }
        switch period {
        case 1...4: return "Q\(period)"
        case 5:     return "OT"
        default:    return "\(period - 4)OT"
        }
    }

    /// The running clock as the feed words it, or nil when `clock` holds
    /// something that is not one.
    ///
    /// `games.clock` is not a single format. A live row carries the feed's own
    /// text ("Q4 :58.1", "END Q3"); a finished row carries "Final" or an
    /// ISO-8601 duration run down to zero ("PT00M00.00S"); older rows carry
    /// the tip-off time ("8:00 PM"); some carry only spaces. Only the first of
    /// those belongs on a live cell, so the rest are ruled out here rather
    /// than reaching the screen verbatim.
    var liveClockText: String? {
        guard let raw = clock?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty else { return nil }

        if raw.hasPrefix("PT") { return Self.clockFromISODuration(raw) }
        if GameStatus.isFinal(raw) { return nil }
        // A tip-off time is not a game clock.
        if raw.range(of: #"\d\s*[AP]M"#, options: [.regularExpression, .caseInsensitive]) != nil {
            return nil
        }
        return raw
    }

    /// What a live cell shows beside the score: the period and the clock,
    /// without repeating a period the feed's clock text already names.
    var statusLine: String {
        guard let clockText = liveClockText else { return periodLabel ?? "Live" }
        guard let periodLabel,
              clockText.range(of: #"Q\d"#, options: [.regularExpression, .caseInsensitive]) == nil
        else { return clockText }
        return "\(periodLabel) \(clockText)"
    }

    /// "PT05M12.00S" → "5:12". Nil for a clock that has run out, which is not
    /// a time worth showing.
    private static func clockFromISODuration(_ raw: String) -> String? {
        let body = raw.dropFirst(2)
        guard body.hasSuffix("S"), let mark = body.firstIndex(of: "M") else { return nil }
        let minutes = Int(body[body.startIndex..<mark]) ?? 0
        let seconds = Int(Double(body[body.index(after: mark)...].dropLast()) ?? 0)
        guard minutes > 0 || seconds > 0 else { return nil }
        return String(format: "%d:%02d", minutes, seconds)
    }
}

// MARK: - Top players

/// One of a team's leading players by average 6man rating, with the per-game
/// averages over the same games.
///
/// `gamesPlayed` is how many games those averages cover, and the server sends
/// it instead of applying a minimum: on a young season a threshold removes
/// genuine stars (a four-game Anthony Edwards) while the rating itself stays
/// well behaved at small samples. It is shown so a short sample is visible.
struct TeamTopPlayer: Decodable, Equatable, Identifiable {
    let playerID: Int64
    let fullName: String
    let gamesPlayed: Int
    let avgSixManRating: Double
    let ppg: Double
    let apg: Double
    let rpg: Double

    var id: Int64 { playerID }

    enum CodingKeys: String, CodingKey {
        case playerID = "player_id"
        case fullName = "full_name"
        case gamesPlayed = "games_played"
        // `6man_rating` can't be a Swift identifier, so the key is spelled out.
        case avgSixManRating = "avg_6man_rating"
        case ppg, apg, rpg
    }
}
