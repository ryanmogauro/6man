import Foundation

struct PlayerInfo: Codable {
    let id: Int64
    let firstName: String
    let lastName: String
    let fullName: String
    let jerseyNumber: Int?
    let position: String?
    let height: Double?
    let weight: Double?
    let birthDate: String?
    /// Null until the player has a season on record, which is every rookie.
    let debut_season_id: Int64?
    let final_season_id: Int64?
    let college: College?
    let country: Country?
    let draftYear: Int?
    let draftNumber: Int?
    let draftRound: String?
    let countryId: Int64?
    let collegeId: Int?
    let active: String?
    let instaHandle: String?

    enum CodingKeys: String, CodingKey {
        case id = "player_id"
        case firstName = "first_name"
        case lastName = "last_name"
        case fullName = "full_name"
        case jerseyNumber = "jersey"
        case position
        case height = "height_cm"
        case weight = "weight_kg"
        case birthDate = "birth_date"
        case debut_season_id
        case final_season_id
        case college = "colleges"
        case country = "countries"
        case draftYear = "draft_year"
        case draftNumber = "draft_number"
        case draftRound = "draft_round"
        case countryId = "country_id"
        case collegeId = "college_id"
        case active
        case instaHandle = "insta_handle"
    }
}

struct CurrentTeam: Codable {
    let teamId: Int64
    let teamAbbreviation: String
    let teamNickname: String

    enum CodingKeys: String, CodingKey {
        case teamId = "team_id"
        case teamAbbreviation = "team_abbreviation"
        case teamNickname = "team_nickname"
    }
}

struct College: Codable{
    let college_id: Int32
    let name: String
    let is_college: Bool
}

struct Country: Codable{
    let country_id: Int64
    let name: String
    let alpha3: String
    
    enum CodingKeys: String, CodingKey {
        case country_id
        case name = "iso2"
        case alpha3
    }
}
