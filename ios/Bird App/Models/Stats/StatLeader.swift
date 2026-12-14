import Foundation

struct StatLeader: Codable, Identifiable {
    let playerID: Int
    let fullName: String
    let teamAbbr: String?
    let description: String?
    let value: String
    let rank: Int?
    let gamesPlayed: Int?

    var id: String {
        "\(playerID)-\(description ?? "")-\(rank ?? 0)"
    }

    enum CodingKeys: String, CodingKey {
        case playerID = "player_id"
        case fullName = "full_name"
        case teamAbbr = "team_abbr"
        case description
        case value
        case rank
        case gamesPlayed = "games_played"
    }

    // Custom decoder to handle both String and Double value types
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        playerID = try container.decode(Int.self, forKey: .playerID)
        fullName = try container.decode(String.self, forKey: .fullName)
        teamAbbr = try container.decodeIfPresent(String.self, forKey: .teamAbbr)
        description = try container.decodeIfPresent(String.self, forKey: .description)
        rank = try container.decodeIfPresent(Int.self, forKey: .rank)
        gamesPlayed = try container.decodeIfPresent(Int.self, forKey: .gamesPlayed)

        if let stringValue = try? container.decode(String.self, forKey: .value) {
            value = stringValue
        } else if let doubleValue = try? container.decode(Double.self, forKey: .value) {
            if doubleValue.truncatingRemainder(dividingBy: 1) == 0 {
                value = String(format: "%.0f", doubleValue)
            } else {
                value = String(format: "%.1f", doubleValue)
            }
        } else {
            throw DecodingError.typeMismatch(String.self, DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Value must be String or Double"))
        }
    }
}
