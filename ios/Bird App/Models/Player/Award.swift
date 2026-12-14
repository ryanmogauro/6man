import Foundation

struct Award: Codable {
    let season: String
    let title: String
    let teamNumber: Int32?

    enum CodingKeys: String, CodingKey{
        case season
        case title = "award_title"
        case teamNumber = "award_team_number"
    }
}
