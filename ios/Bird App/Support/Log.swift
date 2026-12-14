import Foundation
import os

/// Thin wrapper over `os.Logger` so the app logs through the unified logging system
/// instead of `print`, which keeps output out of release builds and lets Console.app
/// filter by subsystem and category.
///
/// Messages are built as ordinary Swift strings before they reach `Logger`, so any
/// type can be interpolated at the call site:
///
///     Log.error(.api, "Standings decode failed: \(error)")
///
enum Log {
    enum Category: String {
        case api
        case games
        case gameDetail
        case news
        case player
        case playoffs
        case standings
        case team
        case webSocket
    }

    /// Verbose tracing. Compiled out of release builds.
    static func debug(_ category: Category, _ message: @autoclosure () -> String) {
        #if DEBUG
        let msg = message()
        logger(for: category).debug("\(msg, privacy: .public)")
        #endif
    }

    /// Something unexpected that the app recovered from.
    static func error(_ category: Category, _ message: @autoclosure () -> String) {
        let msg = message()
        logger(for: category).error("\(msg, privacy: .public)")
    }

    private static let subsystem = Bundle.main.bundleIdentifier ?? "com.bird.Bird-App"

    private static func logger(for category: Category) -> Logger {
        Logger(subsystem: subsystem, category: category.rawValue)
    }
}
