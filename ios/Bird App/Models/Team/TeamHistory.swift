import Foundation

struct TeamHistory: Decodable {
    let retiredJerseys: [RetiredJersey]
    let franchiseLeaders: [FranchiseLeader]

    enum CodingKeys: String, CodingKey {
        case retiredJerseys = "retired_jerseys"
        case franchiseLeaders = "franchise_leaders"
    }
}

struct FranchiseLeader: Decodable, Identifiable {
    let statCategory: String
    let playerID: Int64
    let playerName: String
    let statTotal: Int

    var id: String { "\(statCategory)-\(playerID)" }

    enum CodingKeys: String, CodingKey {
        case statCategory = "stat_category"
        case playerID = "player_id"
        case playerName = "player_name"
        case statTotal = "stat_total"
    }
}
