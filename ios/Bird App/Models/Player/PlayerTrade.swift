// Add to your models file
struct PlayerTrade: Codable, Identifiable {
    let tradeId: Int
    let tradeDate: String
    let teamNickname: String
    let teamAbbreviation: String
    
    var id: Int { tradeId }
    
    enum CodingKeys: String, CodingKey {
        case tradeId = "trade_id"
        case tradeDate = "trade_date"
        case teamNickname = "team_nickname"
        case teamAbbreviation = "team_abbreviation"
    }
}

enum TimelineItem: Identifiable {
    case movement(PlayerMovement)
    case trade(PlayerTrade)
    
    var id: String {
        switch self {
        case .movement(let m): return "movement-\(m.id)"
        case .trade(let t): return "trade-\(t.tradeId)"
        }
    }
    
    var date: String {
        switch self {
        case .movement(let m): return m.date
        case .trade(let t): return t.tradeDate
        }
    }
    
    var teamAbbr: String {
        switch self {
        case .movement(let m): return m.teamAbbr
        case .trade(let t): return t.teamAbbreviation
        }
    }
}
