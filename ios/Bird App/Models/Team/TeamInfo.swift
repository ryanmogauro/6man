struct TeamInfo: Decodable {
    let teamID: Int64
    let abbreviation: String
    let city: String
    let conference: String
    let division: String
    let fullName: String
    let nickname: String
    let firstYear: Int32
    let arena: ArenaInfo
    
    enum CodingKeys: String, CodingKey {
        case teamID = "team_id"
        case abbreviation
        case city
        case conference
        case division
        case fullName = "full_name"
        case nickname
        case firstYear = "first_year"
        case arena = "arenas"
        
    }
}
