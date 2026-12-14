import Foundation

/// The season the app shows when the user hasn't picked one.
///
/// Seasons are identified everywhere in the app by the calendar year they start
/// in: `2026` is the 2026-27 season. The backend keys most season-scoped routes
/// off a season id, which is that start year times ten (`20260`), with a trailing
/// `1` marking the playoffs (`20261`).
///
/// Derive defaults and picker bounds from here rather than writing a year in
/// place, so the app rolls over to the new season on its own every October.
enum NBASeason {
    /// Month a new season tips off. Anything earlier in the calendar year still
    /// belongs to the season that began the previous October.
    private static let startMonth = 10

    /// Start year of the season currently under way.
    static var currentStartYear: Int {
        startYear(containing: Date())
    }

    /// Start year of the season `date` falls in.
    static func startYear(containing date: Date, calendar: Calendar = .current) -> Int {
        let parts = calendar.dateComponents([.year, .month], from: date)
        guard let year = parts.year, let month = parts.month else { return 0 }
        return month >= startMonth ? year : year - 1
    }

    /// Month the postseason tips off.
    private static let playoffStartMonth = 4

    /// Start year of the season whose playoffs the app shows by default — the
    /// bracket under way once the postseason has begun, and the last one that
    /// was played until then.
    ///
    /// The regular season's default can't stand in for this: a season that
    /// opens in October doesn't reach its playoffs until April, so from
    /// October to March `currentStartYear` names a postseason that hasn't
    /// happened and the bracket comes back empty.
    static var currentPlayoffStartYear: Int {
        playoffStartYear(containing: Date())
    }

    /// Start year of the season whose playoffs are the most recent to have
    /// begun as of `date`.
    static func playoffStartYear(containing date: Date, calendar: Calendar = .current) -> Int {
        let season = startYear(containing: date, calendar: calendar)
        guard let month = calendar.dateComponents([.month], from: date).month else {
            return season
        }
        // April through September is the window in which the season that began
        // last October has reached its playoffs. Outside it, that bracket is
        // still ahead, so the one before it is the latest that exists.
        let hasTippedOff = month >= playoffStartMonth && month < startMonth
        return hasTippedOff ? season : season - 1
    }

    /// Season ids for the backend: `20260` for the 2026-27 regular season.
    static func regularSeasonID(_ startYear: Int) -> Int { startYear * 10 }

    /// Season ids for the backend: `20261` for the 2026-27 playoffs.
    static func playoffSeasonID(_ startYear: Int) -> Int { startYear * 10 + 1 }

    /// Every season from `earliest` through the one under way, newest first —
    /// the order the season pills list them in. Clamped so a device clock set
    /// before `earliest` still yields a usable list.
    static func startYearsDescending(from earliest: Int) -> [Int] {
        Array(stride(from: max(earliest, currentStartYear), through: earliest, by: -1))
    }

    /// Year of the most recent completed draft — the one that fed the season
    /// under way, since the draft runs in June and the season opens in October.
    static var latestDraftYear: Int { currentStartYear }

    /// Draft years from `earliest` through the most recent, newest first.
    static func draftYearsDescending(from earliest: Int) -> [Int] {
        Array(stride(from: max(earliest, latestDraftYear), through: earliest, by: -1))
    }

    /// Label for a season pill: `2026` renders as "2026-27".
    static func label(_ startYear: Int) -> String {
        "\(startYear)-\(String(format: "%02d", (startYear + 1) % 100))"
    }
}
