import Foundation

/// A player who was on a team's roster for a game but did not appear in it.
///
/// The server reads these off the advanced box score, which carries a row for
/// every player a team listed and a comment on the ones who sat. That comment
/// has been written some thirty different ways across the seasons, so the server
/// parses it and sends the two parts separately: `status` for how unavailable
/// the player was, `reason` for why. Both arrive with a `_label` already spelled
/// for display — nothing here needs formatting before it goes on screen.
///
/// `rawComment` is the original text, kept for the cases the parse could not
/// categorise.
struct InactivePlayer: Codable, Identifiable {
    let playerId: Int
    let teamId: Int
    let playerName: String
    let jerseyNum: String?
    let position: String?

    /// `dnp`, `dnd`, `nwt` or `unknown`. Match against `Status` rather than the
    /// label, which is wording and may change.
    let status: String
    /// "Did Not Play", "Did Not Dress", "Not With Team".
    let statusLabel: String
    /// `coachs_decision`, `injury`, `rest`, `league_suspension`, … or
    /// `unspecified` when the box score gave no reason.
    let reason: String
    /// "Coach's Decision", "Injury/Illness", or the box score's own wording for
    /// the free-text seasons ("Sprained Left Ankle"). Never empty.
    let reasonLabel: String
    let rawComment: String?

    var id: Int { playerId }

    /// The status values the server sends. `unknown` covers the comments that
    /// say a player did not play without saying whether he dressed.
    enum Status: String {
        case didNotPlay = "dnp"
        case didNotDress = "dnd"
        case notWithTeam = "nwt"
        case unknown
    }

    var parsedStatus: Status {
        Status(rawValue: status) ?? .unknown
    }

    /// True when the box score recorded no reason, in which case the reason
    /// label is a placeholder and only the status is worth showing.
    var hasReason: Bool { reason != "unspecified" }

    /// First initial and last name, matching the starters and the bench.
    var shortName: String { shortPlayerName(playerName) }

    /// The line under a name in the Out cell: why the player was unavailable,
    /// falling back to how unavailable he was when the box score recorded no
    /// reason. The cell's own title already says he was out, so this carries
    /// the part the title cannot.
    var outDetail: String { hasReason ? reasonLabel : statusLabel }

    enum CodingKeys: String, CodingKey {
        case playerId = "player_id"
        case teamId = "team_id"
        case playerName = "player_name"
        case jerseyNum = "jersey_num"
        case position
        case status
        case statusLabel = "status_label"
        case reason
        case reasonLabel = "reason_label"
        case rawComment = "raw_comment"
    }
}
