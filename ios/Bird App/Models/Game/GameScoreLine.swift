import Foundation

struct GameScoreLine: Codable, Identifiable {
    let id = UUID()
    
    let h_q1: Int?
    let h_q2: Int?
    let h_q3: Int?
    let h_q4: Int?
    let h_ot1: Int?
    let h_ot2: Int?
    let h_ot3: Int?
    let h_ot4: Int?
    let h_total: Int?
    
    let a_q1: Int?
    let a_q2: Int?
    let a_q3: Int?
    let a_q4: Int?
    let a_ot1: Int?
    let a_ot2: Int?
    let a_ot3: Int?
    let a_ot4: Int?
    let a_total: Int?
    
    // MARK: - Computed Properties
    /// Returns home scores as an array [Q1, Q2, Q3, Q4, OT1, OT2, OT3, OT4]
    var homeScores: [Int?] {
        [h_q1, h_q2, h_q3, h_q4, h_ot1, h_ot2, h_ot3, h_ot4]
    }
    
    /// Returns away scores as an array [Q1, Q2, Q3, Q4, OT1, OT2, OT3, OT4]
    var awayScores: [Int?] {
        [a_q1, a_q2, a_q3, a_q4, a_ot1, a_ot2, a_ot3, a_ot4]
    }
    
    /// Returns the trimmed home scores (removes trailing nils)
    var trimmedHomeScores: [Int?] {
        trimTrailingNils(from: homeScores)
    }
    
    /// Returns the trimmed away scores (removes trailing nils)
    var trimmedAwayScores: [Int?] {
        trimTrailingNils(from: awayScores)
    }
    
    // MARK: - Helper Methods
    private func trimTrailingNils(from scores: [Int?]) -> [Int?] {
        var trimmed = scores
        while trimmed.last == nil && trimmed.count > 4 {
            trimmed.removeLast()
        }
        return trimmed
    }
}
