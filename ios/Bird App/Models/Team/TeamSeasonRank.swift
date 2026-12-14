import Foundation

struct TeamSeasonRank: Identifiable, Decodable {
    let id = UUID()
    let seasonId: Int
    let confRank: Int
    
    enum CodingKeys: String, CodingKey {
        case seasonId = "season_id"
        case confRank = "conf_rank"
    }
    
    var displaySeason: String {
        let startYear = seasonId / 10
        let endYear = (startYear + 1) % 100
        return String(format: "%d-%02d", startYear, endYear)
    }
}
