import Foundation

class APIService {
    static let shared = APIService()
    private init() {}
    
    let baseURL = AppConfig.apiBaseURL
    
    func fetchGames(for date: String) async throws -> GamesResponse {
        guard let url = URL(string: "\(baseURL)/games?date=\(date)") else {
            throw URLError(.badURL)
        }

        let (data, _) = try await URLSession.shared.data(from: url)

        // Handle null response (when there are no games)
        if let jsonString = String(data: data, encoding: .utf8), jsonString.trimmingCharacters(in: .whitespacesAndNewlines) == "null" {
            return []
        }

        return try JSONDecoder().decode(GamesResponse.self, from: data)
    }
    
    func fetchGameDetails(gameID: Int, homeTeamID: Int, awayTeamID: Int, status: String) async throws -> GameDetailResponse {
        guard let url = URL(string: "\(baseURL)/games/\(gameID)/detailed") else {
            throw URLError(.badURL)
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.addValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "home_team_id": homeTeamID,
            "away_team_id": awayTeamID,
            "status": status.lowercased()
        ]

        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (gamedata, _) = try await URLSession.shared.data(for: request)

        if let json = try? JSONSerialization.jsonObject(with: gamedata) as? [String: Any],
           let errorMessage = json["error"] as? String {
            throw NSError(domain: "APIError", code: -1, userInfo: [NSLocalizedDescriptionKey: errorMessage])
        }

        return try JSONDecoder().decode(GameDetailResponse.self, from: gamedata)
    }
    
    func fetchRedditPosts() async throws -> RedditResponse {
        guard let url = URL(string: "\(baseURL)/news/reddit") else{
            throw URLError(.badURL)
        }
        
        let (data, _) = try await URLSession.shared.data(from: url)
        return try JSONDecoder().decode(RedditResponse.self, from: data)
    }
    
    func fetchNewsArticles() async throws -> NewsResponse {
        guard let url = URL(string: "\(baseURL)/news/articles") else {
            throw URLError(.badURL)
        }
        
        let (data, _) = try await URLSession.shared.data(from: url)
        return try JSONDecoder().decode(NewsResponse.self, from: data)
    }
    
    func fetchPlayerInfo(playerID: Int64) async throws -> PlayerOverview {
        guard let url = URL(string: "\(baseURL)/players/\(playerID)") else {
            throw URLError(.badURL)
        }
        
        let(data, _) = try await URLSession.shared.data(from: url)
        return try JSONDecoder().decode(PlayerOverview.self, from: data)
    }
    
    func fetchPlayerCareer(playerID: Int64) async throws -> Any {
        guard let url = URL(string: "\(baseURL)/players/\(playerID)/career") else {
            throw URLError(.badURL)
        }
        
        let (data, _) = try await URLSession.shared.data(from: url)
        // TODO: Define response model and decode
        return data
    }
    
    
    func fetchTeamOverview(teamID: Int64) async throws -> TeamOverview {
            guard let url = URL(string: "\(baseURL)/teams/\(teamID)") else {
                throw URLError(.badURL)
            }
            
            let (data, _) = try await URLSession.shared.data(from: url)
            return try JSONDecoder().decode(TeamOverview.self, from: data)
    }
    
    func fetchTeamSeasonGames(teamID: Int64, seasonID: Int) async throws -> TeamSeason {
        guard let url = URL(string: "\(baseURL)/teams/\(teamID)/games/\(seasonID)") else {
            throw URLError(.badURL)
        }
        
        let (data, _) = try await URLSession.shared.data(from: url)
        return try JSONDecoder().decode(TeamSeason.self, from: data)
    }
    
    func fetchPlayerInjuries(playerID: Int64) async throws -> [PlayerInjury] {
        guard let url = URL(string: "\(baseURL)/players/\(playerID)/injuries") else {
            throw URLError(.badURL)
        }
        
        let (data, _) = try await URLSession.shared.data(from: url)
        return try JSONDecoder().decode([PlayerInjury].self, from: data)
    }
    
    func fetchPlayerDiscplinary(playerID: Int64) async throws -> [PlayerDiscipline]{
        guard let url = URL(string: "\(baseURL)/players/\(playerID)/disciplinary") else {
            throw URLError(.badURL)
        }
        
        let (data, _) = try await URLSession.shared.data(from: url)
        return try JSONDecoder().decode([PlayerDiscipline].self, from: data)
    }
    
    func fetchPlayerMovements(playerID: Int64) async throws -> AllPlayerMovement{
        guard let url = URL(string: "\(baseURL)/players/\(playerID)/transactions") else {
            throw URLError(.badURL)
        }
        
        let (data, _) = try await URLSession.shared.data(from: url)
        return try JSONDecoder().decode(AllPlayerMovement.self, from: data)
    }
    
    func fetchPlayerSeasonOverview(playerID: Int64) async throws -> PlayerSeasonOverview {
        guard let url = URL(string: "\(baseURL)/players/\(playerID)/seasons") else {
            throw URLError(.badURL)
        }
        
        let (data, _) = try await URLSession.shared.data(from: url)
        return try JSONDecoder().decode(PlayerSeasonOverview.self, from: data)
    }

    func fetchPlayerSeason(playerID: Int64, season: Int) async throws -> PlayerSeasonResponse {
        // Season is already in the *10 format (e.g., 20240), don't multiply again
        guard let url = URL(string: "\(baseURL)/players/\(playerID)/seasons/\(season)") else {
            throw URLError(.badURL)
        }

        let (data, _) = try await URLSession.shared.data(from: url)
        return try JSONDecoder().decode(PlayerSeasonResponse.self, from: data)
    }
    
    func fetchGameTeamStats(gameID: Int64) async throws -> GameTeamStats {
        guard let url = URL(string: "\(baseURL)/games/\(gameID)/team-stats") else {
            throw URLError(.badURL)
        }

        let (data, _) = try await URLSession.shared.data(from: url)
        return try JSONDecoder().decode(GameTeamStats.self, from: data)
    }

    func fetchPlayerGameStats(playerId: Int64, gameId: Int64) async throws -> PlayerGameStats{
        guard let url = URL(string: "\(baseURL)/players/\(playerId)/games/\(gameId)") else {
            throw URLError(.badURL)
        }

        let (data, _) = try await URLSession.shared.data(from: url)
        let result = try JSONDecoder().decode(PlayerGameStats.self, from: data)
        Log.debug(.api, "Decoded shot chart: \(result.shotChart?.count ?? 0) shots")
        return result
    }
    
    func fetchPlayerCareer(playerID: Int64) async throws -> PlayerCareerStats {
        guard let url = URL(string: "\(baseURL)/players/\(playerID)/career/stats") else {
            throw URLError(.badURL)
        }
        
        let (data, _) = try await URLSession.shared.data(from: url)
        return try JSONDecoder().decode(PlayerCareerStats.self, from: data)
    }
    
    func fetchTeamRoster(teamID: Int64, season: Int) async throws -> TeamRosterResponse {
        guard let url = URL(string: "\(baseURL)/teams/\(teamID)/roster/\(season*10)") else {
            throw URLError(.badURL)
        }
        let (data, _) = try await URLSession.shared.data(from: url)
        return try JSONDecoder().decode(TeamRosterResponse.self, from: data)
    }

    func searchPlayers(query: String) async throws -> [PlayerSearchResult] {
        guard !query.isEmpty else {
            return []
        }

        guard let encodedQuery = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "\(baseURL)/players/search?query=\(encodedQuery)") else {
            throw URLError(.badURL)
        }

        let (data, _) = try await URLSession.shared.data(from: url)
        return try JSONDecoder().decode([PlayerSearchResult].self, from: data)
    }

    func fetchStandings(seasonId: Int) async throws -> [Standing] {
        guard let url = URL(string: "\(baseURL)/standings/league/\(seasonId)") else {
            throw URLError(.badURL)
        }

        let (data, _) = try await URLSession.shared.data(from: url)

        do {
            let standings = try JSONDecoder().decode([Standing].self, from: data)
            Log.debug(.standings, "Decoded \(standings.count) standings")
            return standings
        } catch let DecodingError.keyNotFound(key, context) {
            Log.error(.standings, "Missing key '\(key.stringValue)' at \(context.codingPath.map(\.stringValue).joined(separator: ".")): \(context.debugDescription)")
            throw DecodingError.keyNotFound(key, context)
        } catch let DecodingError.typeMismatch(type, context) {
            Log.error(.standings, "Type mismatch for \(type) at \(context.codingPath.map(\.stringValue).joined(separator: ".")): \(context.debugDescription)")
            throw DecodingError.typeMismatch(type, context)
        } catch {
            Log.error(.standings, "Decoding failed: \(error)")
            throw error
        }
    }
    
    func fetchDraft(season: Int) async throws -> [DraftPick] {
        guard let url = URL(string: "\(baseURL)/draft/\(season)") else {
            throw URLError(.badURL)
        }

        let (data, _) = try await URLSession.shared.data(from: url)

        // Handle null response (when there is no draft data)
        if let jsonString = String(data: data, encoding: .utf8),
           jsonString.trimmingCharacters(in: .whitespacesAndNewlines) == "null" {
            return []
        }

        return try JSONDecoder().decode([DraftPick].self, from: data)
    }

    func fetchTeamDraftHistory(teamID: Int64) async throws -> [TeamDraftPick] {
        guard let url = URL(string: "\(baseURL)/teams/\(teamID)/draft-history") else {
            throw URLError(.badURL)
        }

        let (data, _) = try await URLSession.shared.data(from: url)
        return try JSONDecoder().decode([TeamDraftPick].self, from: data)
    }

    func fetchTeamHistory(teamID: Int64) async throws -> TeamHistory {
        guard let url = URL(string: "\(baseURL)/teams/\(teamID)/history") else {
            throw URLError(.badURL)
        }

        let (data, _) = try await URLSession.shared.data(from: url)
        return try JSONDecoder().decode(TeamHistory.self, from: data)
    }

    func fetchStatLeaders(season: Int) async throws -> [StatLeader] {
        guard let url = URL(string: "\(baseURL)/stats/leaders/\(season)") else {
            throw URLError(.badURL)
        }

        let (data, _) = try await URLSession.shared.data(from: url)
        return try JSONDecoder().decode([StatLeader].self, from: data)
    }

    func fetchStatLeadersByStat(statName: String, season: Int) async throws -> [StatLeader] {
        let lowerCaseStatName = statName.lowercased()
        guard let url = URL(string: "\(baseURL)/stats/leaders/\(season)/\(lowerCaseStatName)") else {
            throw URLError(.badURL)
        }

        let (data, _) = try await URLSession.shared.data(from: url)
        return try JSONDecoder().decode([StatLeader].self, from: data)
    }

    func fetchTeamStatLeaders(season: Int) async throws -> [TeamStatLeader] {
        guard let url = URL(string: "\(baseURL)/stats/teams/leaders/\(season)") else {
            throw URLError(.badURL)
        }

        let (data, _) = try await URLSession.shared.data(from: url)
        return try JSONDecoder().decode([TeamStatLeader].self, from: data)
    }

    func fetchTeamStatLeadersByStat(statName: String, season: Int) async throws -> [TeamStatLeader] {
        let lowerCaseStatName = statName.lowercased()
        guard let url = URL(string: "\(baseURL)/stats/teams/leaders/\(season)/\(lowerCaseStatName)") else {
            throw URLError(.badURL)
        }

        let (data, _) = try await URLSession.shared.data(from: url)
        return try JSONDecoder().decode([TeamStatLeader].self, from: data)
    }

    func fetchUpcomingLineup(gameId: Int) async throws -> [LineupPlayer] {
        guard let url = URL(string: "\(baseURL)/games/\(gameId)/upcoming-lineup") else {
            throw URLError(.badURL)
        }

        let (data, _) = try await URLSession.shared.data(from: url)
        return try JSONDecoder().decode([LineupPlayer].self, from: data)
    }

    func fetchPlayoffs(season: Int) async throws -> [PlayoffSeries] {
        guard let url = URL(string: "\(baseURL)/games/playoffs/\(season)") else {
            throw URLError(.badURL)
        }

        let (data, _) = try await URLSession.shared.data(from: url)

        do {
            return try JSONDecoder().decode([PlayoffSeries].self, from: data)
        } catch let DecodingError.keyNotFound(key, ctx) {
            Log.error(.playoffs, "Missing key '\(key.stringValue)' at \(ctx.codingPath.map(\.stringValue).joined(separator: ".")): \(ctx.debugDescription)")
            throw DecodingError.keyNotFound(key, ctx)
        } catch let DecodingError.typeMismatch(type, ctx) {
            Log.error(.playoffs, "Type mismatch for \(type) at \(ctx.codingPath.map(\.stringValue).joined(separator: ".")): \(ctx.debugDescription)")
            throw DecodingError.typeMismatch(type, ctx)
        } catch let DecodingError.valueNotFound(type, ctx) {
            Log.error(.playoffs, "Value not found for \(type) at \(ctx.codingPath.map(\.stringValue).joined(separator: ".")): \(ctx.debugDescription)")
            throw DecodingError.valueNotFound(type, ctx)
        } catch let DecodingError.dataCorrupted(ctx) {
            Log.error(.playoffs, "Data corrupted at \(ctx.codingPath.map(\.stringValue).joined(separator: ".")): \(ctx.debugDescription)")
            throw DecodingError.dataCorrupted(ctx)
        } catch {
            Log.error(.playoffs, "Decoding failed: \(error)")
            throw error
        }
    }
}
