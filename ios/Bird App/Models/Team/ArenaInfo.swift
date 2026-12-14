import Foundation

struct ArenaInfo: Decodable {
    let arenaId: Int64
    let name: String
    let city: String
    let state: String
    let capacity: Int
    let opened: Int?
    let address: String?
    
    enum CodingKeys: String, CodingKey {
        case arenaId = "arena_id"
        case name = "arena_name"
        case city
        case state
        case capacity
        case opened = "year_opened"
        case address
    }
}
