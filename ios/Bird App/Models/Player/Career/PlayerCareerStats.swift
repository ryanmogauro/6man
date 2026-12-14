struct PlayerCareerStats: Codable {
    let careerHighs: [CareerHigh]
    let careerTotals: CareerTotals
    let topPerformances: [TopPerformance]
    let topSeasons: [TopSeason]
    
    enum CodingKeys: String, CodingKey {
        case careerHighs = "career_highs"
        case careerTotals = "career_totals"
        case topPerformances = "top_performances"
        case topSeasons = "top_seasons"
    }
}
