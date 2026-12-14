import Foundation

struct Standing: Codable, Identifiable, Equatable {
    let teamId: Int64
    let conference: String
    let playoffRank: Int
    let conferenceRecord: String?
    let division: String
    let divisionRecord: String?
    let divisionRank: Int
    let wins: Int
    let losses: Int
    let homeRecord: String?
    let roadRecord: String?
    let conferenceGamesBack: String?
    let divisionGamesBack: String?
    let lastTen: String?
    let abbreviation: String
    let nickname: String

    // Computed property for Identifiable conformance - uses teamId
    var id: Int {
        Int(teamId)
    }

    enum CodingKeys: String, CodingKey {
        case teamId = "team_id"
        case conference
        case playoffRank = "playoff_rank"
        case conferenceRecord = "conference_record"
        case division
        case divisionRecord = "division_record"
        case divisionRank = "division_rank"
        case wins
        case losses
        case homeRecord = "home_record"
        case roadRecord = "road_record"
        case conferenceGamesBack = "conference_games_back"
        case divisionGamesBack = "division_games_back"
        case lastTen = "last_ten"
        case abbreviation
        case nickname
    }

    static func == (lhs: Standing, rhs: Standing) -> Bool {
        lhs.teamId == rhs.teamId
    }
}
