struct TeamRosterEntry: Decodable {
    let seasonID: Int64
    let playerID: Int64
    let fullName: String
    let birthDate: String
    let position: String?
    let countryName: String?
    let countryIso2: String?
    let jersey: Int?
    
    enum CodingKeys: String, CodingKey {
        case seasonID = "season_id"
        case playerID = "player_id"
        case fullName = "full_name"
        case birthDate = "birth_date"
        case position = "position"
        case countryName = "country_name"
        case countryIso2 = "country_iso2"
        case jersey
    }
    
    init(seasonID: Int64, playerID: Int64, fullName: String, birthDate: String, position: String?, countryName: String? = nil, countryIso2: String? = nil, jersey: Int? = nil) {
        self.seasonID = seasonID
        self.playerID = playerID
        self.fullName = fullName
        self.birthDate = birthDate
        self.position = position
        self.countryName = countryName
        self.countryIso2 = countryIso2
        self.jersey = jersey
    }
}
