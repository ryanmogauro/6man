import Foundation

struct PlayerMovement: Decodable {
    let id = UUID()
    let date: String
    let notes: String
    let teamAbbr: String
    let movementType: String? // e.g., "Trade", "Signing", "Waived", etc.
    
    enum CodingKeys: String, CodingKey {
        case date
        case notes
        case teamAbbr = "team_abbreviation"
        case movementType = "movement_type"
    }
}
