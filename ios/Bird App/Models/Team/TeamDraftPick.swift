struct TeamDraftPick: Decodable{
    let playerID: Int64?
    let playerName: String
    let roundNumber: Int
    let overallPick: Int
    let season: String
    
    enum CodingKeys: String, CodingKey {
        case playerID = "player_id"
        case playerName = "player_name"
        case roundNumber = "round_number"
        case overallPick = "overall_pick"
        case season
        
    }
}
