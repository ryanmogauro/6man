struct RetiredJersey: Decodable{
    let playerID: Int64?
    let playerName: String
    let year: Int32
    let number: String?
    
    enum CodingKeys: String, CodingKey {
        case playerID = "player_id"
        case playerName = "player_name"
        case year
        case number
    }
}
