import Foundation

struct TeamStatLeader: Codable, Identifiable {
    let teamID: Int
    let teamName: String
    let teamAbbr: String
    let description: String?
    let value: String
    let rank: Int?
    let gamesPlayed: Int?

    var id: String {
        "\(teamID)-\(description ?? "")-\(rank ?? 0)"
    }

    enum CodingKeys: String, CodingKey {
        case teamID = "team_id"
        case teamName = "team_name"
        case teamAbbr = "team_abbr"
        case description
        case value
        case rank
        case gamesPlayed = "games_played"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        teamID = try container.decode(Int.self, forKey: .teamID)
        teamName = try container.decode(String.self, forKey: .teamName)
        teamAbbr = try container.decode(String.self, forKey: .teamAbbr)
        description = try container.decodeIfPresent(String.self, forKey: .description)
        rank = try container.decodeIfPresent(Int.self, forKey: .rank)
        gamesPlayed = try container.decodeIfPresent(Int.self, forKey: .gamesPlayed)

        if let stringValue = try? container.decode(String.self, forKey: .value) {
            value = stringValue
        } else if let doubleValue = try? container.decode(Double.self, forKey: .value) {
            if doubleValue.truncatingRemainder(dividingBy: 1) == 0 {
                value = String(format: "%.0f", doubleValue)
            } else if (doubleValue * 10).truncatingRemainder(dividingBy: 1) == 0 {
                value = String(format: "%.1f", doubleValue)
            } else {
                value = String(format: "%.2f", doubleValue)
            }
        } else {
            throw DecodingError.typeMismatch(String.self, DecodingError.Context(
                codingPath: decoder.codingPath,
                debugDescription: "Value must be String or Double"))
        }
    }
}
