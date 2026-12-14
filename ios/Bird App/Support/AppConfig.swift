import Foundation

/// Settings that change between environments.
///
/// The backend host is resolved at launch, first match wins:
///
/// 1. `BIRD_API_BASE_URL` in the scheme's environment variables. The shared scheme has
///    the variable present but disabled.
/// 2. `BirdAPIBaseURL` in the app's Info.plist, for builds that cannot use a scheme.
/// 3. `defaultBaseURL`, the deployed API.
enum AppConfig {
    static let defaultBaseURL = "https://api.6man.org"

    /// Base URL of the Bird backend, with no trailing slash.
    static let apiBaseURL: String = {
        let candidates = [
            ProcessInfo.processInfo.environment["BIRD_API_BASE_URL"],
            Bundle.main.object(forInfoDictionaryKey: "BirdAPIBaseURL") as? String,
        ]

        let resolved = candidates
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty }

        return (resolved ?? defaultBaseURL).trimmingTrailingSlashes()
    }()
}

private extension String {
    func trimmingTrailingSlashes() -> String {
        var copy = self
        while copy.hasSuffix("/") { copy.removeLast() }
        return copy
    }
}
