# 6man for iOS

The SwiftUI app. See the [repository README](../README.md) for the project as a whole.

## Features

| Area | What it does |
| --- | --- |
| **Games** | Scoreboard by date; live games push score updates over a WebSocket rather than polling |
| **Game detail** | Box score, shot chart on a scaled court, starting lineups, pregame and live odds, arena info, highlight reels |
| **Players** | Career totals and highs, top seasons and performances, season-by-season game logs, awards, injuries, transactions, disciplinary history |
| **Teams** | Roster, full schedule by season, franchise leaders, draft history, retired numbers, championships, arena, season-by-season history |
| **Standings** | League and conference tables with per-team form |
| **Playoffs** | Full bracket with series cards, by season |
| **Stats** | League leaders by category, with detail sheets |
| **Compare** | Side-by-side comparison of two players |
| **News** | Articles plus an r/nba feed |

Team logos and colors are resolved per *season*, not per team, so a 1995 Cleveland game
renders in the right uniform-era branding instead of today's identity.

## Architecture

MVVM, with no third-party architecture framework.

```
Bird App/
├── Bird_AppApp.swift      @main entry point
├── ContentView.swift      root tab container
├── Support/               AppConfig (environment), Log (os.Logger wrapper)
├── Models/                Codable types, one per API payload
│   ├── Game/ Player/ Team/ Playoff/ Stats/ External Content/
├── ViewModels/            @MainActor ObservableObjects, one per screen
│   ├── APIService.swift            single async/await REST client
│   └── GamesWebSocketService.swift live-score socket
└── Views/                 SwiftUI, grouped by feature
    ├── Games/ Game/ Player/ Team/ Standings/ Playoffs/ Stats/ News/ Compare/ Draft/
    └── Components/        shared UI (TeamLogo, loaders, glass helpers)
```

Conventions worth knowing (see also [CONTRIBUTING](../CONTRIBUTING.md)):

- **One screen, one view model.** Views own a `@StateObject` view model; view models own
  loading flags and error strings and never import SwiftUI.
- **`APIService` is the only place that builds URLs.** Everything else calls a typed
  `async throws` method on it.
- **Nested `Components/` folders hold view code used by exactly one feature.** Anything
  shared across features belongs in top-level `Views/Components/`.
- **Logging goes through `Log`**, never `print`. `Log.debug` compiles out of release
  builds; `Log.error` survives. Both are filterable by category in Console.app.

### Tech stack

- Swift 5, SwiftUI, Swift Concurrency (`async`/`await`), Combine for the socket publishers
- iOS 17.0 minimum, iPhone and iPad
- [Kingfisher](https://github.com/onevcat/Kingfisher) — remote image loading and caching
- [YouTubePlayerKit](https://github.com/SvenTiigi/YouTubePlayerKit) — highlight playback
- [FlagAndCountryCode](https://github.com/exyte/FlagAndCountryCode) — player nationality flags

Dependencies resolve through Swift Package Manager and are pinned in
`Bird App.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved`.

## Getting started

**Requirements:** Xcode 26 or newer. The app runs on iOS 17 and later.

```bash
git clone https://github.com/ryanmogauro/6man.git
open "6man/ios/Bird App.xcodeproj"
```

Xcode resolves the three Swift packages on first open. Pick an iOS simulator and press
Run: the app loads live data from `https://api.6man.org`, with no configuration or keys.

To run on a physical device, select your own signing team under
**Signing & Capabilities** and change the bundle identifier if Xcode asks for a unique one.

### Using a different backend

`AppConfig` resolves the backend host at launch, first match wins:

1. `BIRD_API_BASE_URL` in the scheme's environment variables. The shared **Bird App**
   scheme already contains the variable, unticked — enable it in
   **Product → Scheme → Edit Scheme → Run → Arguments** and set your URL.
2. `BirdAPIBaseURL` in the app's Info.plist, for builds that cannot use a scheme.
3. `https://api.6man.org`, the default.

The live-score socket uses the same host (`ws` or `wss` to match).

## Backend

The app talks to the Go API in [`../api`](../api), described by
[`openapi.yaml`](../api/openapi.yaml). The hosted instance is provided as is, with
no uptime promise. Live scores arrive on the `/ws/games` socket as
`{ "type": "snapshot" | "games_update", "payload": [Game] }`.

Season-by-season team branding comes from the `TeamEras` data set in
`Assets.xcassets`.

## Known gaps

Being honest about what is not done, since this is a portfolio project as much as an app:

- **No test target.** The decoding layer and `AppConfig` resolution are the obvious first
  candidates.
- **`GamesView.swift` is very large** and still defines `PlayerSearchView` inline; it wants
  splitting into its own files.
- **`GameDetailViewModel` and `GameDetailsViewModel` are different types** serving
  different screens. The names should say which is which.
- A handful of `TODO`s for date formatting and game navigation remain in
  `PlayerView` and `APIService`.

## Assets and trademarks

See [NOTICE](../NOTICE).
