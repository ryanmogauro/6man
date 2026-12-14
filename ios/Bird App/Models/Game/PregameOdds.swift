struct PregameOdds: Decodable{
    let spread: Float
    let total: Float
    let moneylineAway: Int
    let moneylineHome: Int

    enum CodingKeys: String, CodingKey{
        case spread
        case total
        case moneylineAway = "moneyline_away"
        case moneylineHome = "moneyline_home"
    }
}
