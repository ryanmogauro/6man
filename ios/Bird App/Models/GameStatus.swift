import Foundation

enum GameStatus: String, Codable {
    case scheduled = "scheduled"
    case live = "live"
    case final = "final"
    case postponed = "postponed"
    case cancelled = "cancelled"
}

// MARK: - Raw status helpers

/// The API's status strings aren't a closed set: a completed game carries an
/// overtime suffix — "Final/OT", then "Final/OT2", "Final/OT3" and so on for
/// multiple overtimes. Anything testing for a final game therefore has to
/// match the prefix; `status == "final"` silently fails on every overtime game.
extension GameStatus {
    static func isFinal(_ raw: String) -> Bool {
        raw.lowercased().hasPrefix("final")
    }

    static func isLive(_ raw: String) -> Bool {
        let lower = raw.lowercased()
        return lower.hasPrefix("live") || lower.contains("progress") || lower.contains("halftime")
    }

    static func isUpcoming(_ raw: String) -> Bool {
        let lower = raw.lowercased()
        return lower.hasPrefix("upcoming") || lower.hasPrefix("scheduled")
    }

    /// What to show for a completed game. Echoes the server's own wording so
    /// any overtime variant displays as sent, rather than being flattened to
    /// "Final" or reformatted into a shape the server doesn't use.
    static func finalLabel(for raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.lowercased() == "final" ? "Final" : trimmed
    }
}
