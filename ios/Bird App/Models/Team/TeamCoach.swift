import Foundation

struct TeamCoach: Decodable, Identifiable {
    var id: UUID = UUID()
    let coachName: String
    let isInterim: Bool
    let coachType: String

    var displayType: String {
        isInterim ? "Interim \(coachType)" : coachType
    }

    enum CodingKeys: String, CodingKey {
        case coachName = "coach_name"
        case isInterim = "is_interim"
        case coachType = "coach_type"
    }
}

struct TeamRosterResponse: Decodable {
    let players: [TeamRosterEntry]
    let coaches: [TeamCoach]?

    enum CodingKeys: String, CodingKey {
        case players = "roster"
        case coaches
    }
}
