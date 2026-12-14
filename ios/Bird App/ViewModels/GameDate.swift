import Foundation

/// A game date labels a slate, not a moment in time: every `Date` here is midnight in the league's zone.
enum GameDate {
    /// The league's day boundary. Mirrors `CurrentGameDate()` in the Go backend.
    private static let pacific = TimeZone(identifier: "America/Los_Angeles")!

    private static var calendar: Calendar {
        var calendar = Calendar.current
        calendar.timeZone = pacific
        return calendar
    }

    // MARK: - The current game date

    static var current: Date { gameDate(for: Date()) }

    /// Flips at 3am Pacific, not midnight: a 12:30am finish still belongs to the previous slate.
    static func gameDate(for instant: Date) -> Date {
        let calendar = self.calendar
        let startOfDay = calendar.startOfDay(for: instant)
        guard calendar.component(.hour, from: instant) < 3 else { return startOfDay }
        return calendar.date(byAdding: .day, value: -1, to: startOfDay) ?? startOfDay
    }

    // MARK: - Building game dates

    /// Reads the picker's instant in the device's zone, then rebuilds it at midnight Pacific.
    static func fromDeviceDay(_ date: Date) -> Date {
        let day = Calendar.current.dateComponents([.year, .month, .day], from: date)
        var rebuilt = DateComponents()
        rebuilt.year = day.year
        rebuilt.month = day.month
        rebuilt.day = day.day
        return calendar.date(from: rebuilt) ?? calendar.startOfDay(for: date)
    }

    static func adding(days: Int, to date: Date) -> Date {
        calendar.date(byAdding: .day, value: days, to: date) ?? date
    }

    // MARK: - Comparing game dates

    static func isSameDay(_ lhs: Date, _ rhs: Date) -> Bool {
        calendar.isDate(lhs, inSameDayAs: rhs)
    }

    static func isToday(_ date: Date, now: Date = Date()) -> Bool {
        isSameDay(date, gameDate(for: now))
    }

    // MARK: - Rendering game dates

    /// "yyyy-MM-dd". For the `date=` parameter use `queryString(for:)`.
    static func string(from date: Date) -> String {
        queryFormatter.string(from: date)
    }

    /// Zero: `GET /games?date=D` answers with D's own slate. Was -1 while `game_date` held midnight Eastern.
    private static let queryDayOffset = 0

    static func queryString(for date: Date) -> String {
        string(from: adding(days: queryDayOffset, to: date))
    }

    static func dayID(_ date: Date) -> String {
        dayIDFormatter.string(from: date)
    }

    static func label(for date: Date, now: Date = Date()) -> String {
        let calendar = self.calendar
        let offset = calendar.dateComponents(
            [.day],
            from: gameDate(for: now),
            to: calendar.startOfDay(for: date)
        ).day

        switch offset {
        case -1: return "Yesterday"
        case 0:  return "Today"
        case 1:  return "Tomorrow"
        default: return shortLabelFormatter.string(from: date)
        }
    }

    static func mediumDisplay(_ date: Date) -> String {
        mediumDisplayFormatter.string(from: date)
    }

    // Fixed locale on the wire formats, so a non-Gregorian calendar cannot reach the query string.
    private static let queryFormatter = formatter("yyyy-MM-dd", locale: .posix)
    private static let dayIDFormatter = formatter("yyyyMMdd", locale: .posix)
    private static let shortLabelFormatter = formatter("MMM d", locale: .device)
    private static let mediumDisplayFormatter = formatter("MM/dd/yyyy", locale: .device)

    private enum FormatterLocale { case posix, device }

    private static func formatter(_ format: String, locale: FormatterLocale) -> DateFormatter {
        let formatter = DateFormatter()
        if case .posix = locale {
            formatter.locale = Locale(identifier: "en_US_POSIX")
        }
        formatter.timeZone = pacific
        formatter.dateFormat = format
        return formatter
    }

    // MARK: - Payload dates

    /// Payload dates are midnight *Eastern* sent as UTC, so they are read back in UTC - Pacific lands a day early.
    static func parse(_ string: String) -> Date? {
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime]
        if let date = iso.date(from: string) { return date }

        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = iso.date(from: string) { return date }

        for format in ["yyyy-MM-dd'T'HH:mm:ssZ", "EEE, MMM d, yyyy", "yyyy-MM-dd"] {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = TimeZone(identifier: "UTC")
            formatter.dateFormat = format
            if let date = formatter.date(from: string) { return date }
        }
        return nil
    }

    static func shortDisplay(_ string: String) -> String {
        guard let date = parse(string) else { return string }
        return shortDisplayFormatter.string(from: date)
    }

    private static let shortDisplayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "M/d/yyyy"
        return formatter
    }()

    // MARK: - Tip-off times

    /// The zone the backend pins a dateless `game_date` to on newer rows.
    private static let eastern = TimeZone(identifier: "America/New_York")!

    /// Midnight *Eastern* only. Midnight UTC is 7pm EST, the most common tip-off slot, so it stays a real time.
    private static func isSlateMarker(_ instant: Date) -> Bool {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = eastern
        let time = calendar.dateComponents([.hour, .minute], from: instant)
        return time.hour == 0 && time.minute == 0
    }

    static func localTipOff(_ string: String) -> String? {
        // A day-only payload parses as midnight UTC, a real evening further west, so rule the shape out first.
        guard string.contains(":") else { return nil }
        guard let instant = parse(string), !isSlateMarker(instant) else { return nil }
        return instant.formatted(date: .omitted, time: .shortened)
    }

    /// Unplayed games only: a legacy bare-day row is 00:00:00Z and would shift a day through here.
    static func localTipOffDay(_ string: String) -> String? {
        guard string.contains(":") else { return nil }
        guard let instant = parse(string), !isSlateMarker(instant) else { return nil }
        return instant.formatted(
            .dateTime.weekday(.abbreviated).month(.abbreviated).day()
        )
    }

    static func upcomingTimeLabel(gameDate: String?, clock: String?) -> String? {
        if let gameDate, let local = localTipOff(gameDate) { return local }
        let trimmed = clock?.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed?.isEmpty == false ? trimmed : nil
    }
}
