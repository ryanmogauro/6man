import Foundation

struct LineupPlayer: Codable, Identifiable {
    let playerId: Int
    let position: String
    let lastName: String
    let jersey: Int?
    let teamId: Int
    
    var id: Int { playerId }
    
    enum CodingKeys: String, CodingKey {
        case playerId = "player_id"
        case position
        case lastName = "last_name"
        case jersey
        case teamId = "team_id"
    }
}
