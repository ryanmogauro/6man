struct AllPlayerMovement: Decodable{
    let trades: [PlayerTrade]?
    let movement: [PlayerMovement]

    enum CodingKeys: String, CodingKey {
        case trades
        case movement = "movements"
    }
}
