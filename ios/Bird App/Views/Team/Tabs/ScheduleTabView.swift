//  Re-written 11/16/25 to eliminate the inner ScrollView and
//  make the tab open exactly like FotMob (3 past, split, upcoming).
import SwiftUI

// ──────────────────────────────────────────────────────────
// MARK: - Scroll-target ID (outer ScrollViewReader uses this)
// ──────────────────────────────────────────────────────────
enum ScheduleID: Hashable {
    case splitMarker
}

// ──────────────────────────────────────────────────────────
// MARK: - Public façade
// ──────────────────────────────────────────────────────────
struct ScheduleTabView: View {
    @ObservedObject var viewModel: TeamViewModel
    @Binding var freezeHeader: Bool              // keeps header tall
    let onReady: () -> Void                      // called once
    
    @State private var selectedSeason = NBASeason.currentStartYear
    @State private var didCallReady = false
    
    var body: some View {
        Group {
            if viewModel.isLoadingSchedule {
                loading
            } else if let err = viewModel.scheduleError {
                error(err)
            } else {
                mainContent
                    .onAppear {
                        // Trigger scroll only after data is loaded and view is rendered
                        if !didCallReady {
                            freezeHeader = true
                            didCallReady = true
                            // Delay slightly to ensure view is fully laid out
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                                onReady()
                            }
                        }
                    }
            }
        }
    }
}

// ──────────────────────────────────────────────────────────
// MARK: - View states
// ──────────────────────────────────────────────────────────
private extension ScheduleTabView {
    var loading: some View {
        VStack {
            ProgressView("Loading schedule…")
                .progressViewStyle(.circular)
                .padding(.top, 50)
            Spacer()
        }
    }
    
    func error(_ message: String) -> some View {
        VStack {
            Text("Error loading schedule")
                .font(.headline)
                .foregroundColor(.red)
                .padding(.top, 50)
            Text(message)
                .font(.caption)
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
                .padding(.horizontal, 20)
            Button("Retry") { viewModel.loadScheduleData() }
                .buttonStyle(.borderedProminent)
                .padding(.top, 16)
            Spacer()
        }
    }
}

// ──────────────────────────────────────────────────────────
// MARK: - Main body (single, outer ScrollView handles scrolling)
// ──────────────────────────────────────────────────────────
private extension ScheduleTabView {
    var mainContent: some View {
        LazyVStack(spacing: 16) {
            HStack {
                TeamSeasonPickerView(selectedSeason: $selectedSeason) {
                    viewModel.loadScheduleForSeason(selectedSeason)
                }
                Spacer()
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)

            if let season = viewModel.currentSeasonGames {
                SeasonBody(
                    season: season,
                    teamAbbr: viewModel.teamInfo?.abbreviation ?? "",
                    seasonYear: selectedSeason
                )
                .padding(.horizontal, 8)
            }
        }
        .padding(.bottom, 100)
        // Keeps a live score moving while the tab is on screen.
        .task(id: viewModel.currentSeasonGames?.liveGame?.gameID) {
            while viewModel.currentSeasonGames?.liveGame != nil, !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 15_000_000_000)
                guard !Task.isCancelled else { return }
                await viewModel.refreshLiveSchedule()
            }
        }
    }
}

// ──────────────────────────────────────────────────────────
// MARK: - Season dispatch
// ──────────────────────────────────────────────────────────
private struct SeasonBody: View {
    let season: TeamSeason
    let teamAbbr: String
    let seasonYear: Int
    
    var body: some View {
        if season.liveGame != nil || season.upcomingRegularSeason?.isEmpty == false {
            CurrentSeasonLayout(season: season, teamAbbr: teamAbbr, seasonYear: seasonYear)
        } else {
            PastSeasonView(
                season: season,
                teamAbbr: teamAbbr,
                hasPlayoffs: season.pastPlayoffs?.isEmpty == false,
                seasonYear: seasonYear
            )
        }
    }
}

// ──────────────────────────────────────────────────────────
// MARK: - Current season layout
// ──────────────────────────────────────────────────────────
private struct CurrentSeasonLayout: View {
    let season: TeamSeason
    let teamAbbr: String
    let seasonYear: Int

    private var pastGames: [TeamGame] {
        season.pastRegularSeason.sorted { $0.gameDate > $1.gameDate }
    }
    private var upcoming: [TeamGame] {
        (season.upcomingRegularSeason ?? []).sorted { $0.gameDate < $1.gameDate }
    }

    @State private var showAllPastGames = false
    private let defaultPastGamesCount = 3
    private var visiblePastGames: [TeamGame] {
        showAllPastGames ? pastGames : Array(pastGames.prefix(defaultPastGamesCount))
    }
    private var hasMorePastGames: Bool {
        pastGames.count > defaultPastGamesCount
    }

    var body: some View {
        VStack(spacing: 8) {
            // Past matches (show 3 by default, expand on button)
            GameSectionView(
                title: "Past Games",
                games: visiblePastGames,
                teamAbbr: teamAbbr,
                isPast: true,
                showViewMore: hasMorePastGames && !showAllPastGames,
                isExpanded: $showAllPastGames,
                season: seasonYear
            )

            // Split marker – outer ScrollViewReader scrolls to this ID
            Color.clear
                .frame(height: 0)
                .id(ScheduleID.splitMarker)

            if let liveGame = season.liveGame {
                GameSectionView(
                    title: "Live Games",
                    games: [liveGame],
                    teamAbbr: teamAbbr,
                    isPast: false,
                    isLive: true,
                    isExpanded: .constant(false),
                    season: seasonYear
                )
            }

            // Upcoming matches
            if !upcoming.isEmpty {
                GameSectionView(
                    title: "Upcoming Games",
                    games: upcoming,
                    teamAbbr: teamAbbr,
                    isPast: false,
                    showViewMore: false,
                    isExpanded: .constant(false),
                    season: seasonYear
                )
            }
        }
    }
}

// ──────────────────────────────────────────────────────────
// MARK: - Past season layout (unchanged from your original)
// ──────────────────────────────────────────────────────────
private struct PastSeasonView: View {
    let season: TeamSeason
    let teamAbbr: String
    let hasPlayoffs: Bool
    let seasonYear: Int
    
    private var regSeason: [TeamGame] {
        season.pastRegularSeason.sorted { $0.gameDate > $1.gameDate }
    }
    private var playoffs: [TeamGame] {
        (season.pastPlayoffs ?? []).sorted { $0.gameDate > $1.gameDate }
    }
    
    var body: some View {
        VStack(spacing: 16) {
            if hasPlayoffs {
                GameSectionView(
                    title: "Playoffs",
                    games: playoffs,
                    teamAbbr: teamAbbr,
                    isPast: true,
                    isPlayoff: true,
                    showViewMore: false,
                    isExpanded: .constant(false),
                    season: seasonYear
                )
            }
            GameSectionView(
                title: "Regular Season",
                games: regSeason,
                teamAbbr: teamAbbr,
                isPast: true,
                showViewMore: false,
                isExpanded: .constant(false),
                season: seasonYear
            )

            VStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 40))
                    .foregroundColor(.gray)
                Text("End of Season")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.gray)
            }
            .padding(.vertical, 40)
            .frame(maxWidth: .infinity)
            .cellSurface()
        }
    }
}

// ──────────────────────────────────────────────────────────
// MARK: - Shared UI pieces (identical to your originals)
// ──────────────────────────────────────────────────────────

struct GameSectionView: View {
    let title: String
    let games: [TeamGame]
    let teamAbbr: String
    let isPast: Bool
    var isPlayoff: Bool = false
    var isLive: Bool = false
    var showViewMore: Bool = false
    @Binding var isExpanded: Bool
    /// Season these games belong to, for era-correct logos in the detail view.
    var season: Int? = nil

    var body: some View {
        if games.isEmpty { return AnyView(EmptyView()) }
        return AnyView(
            VStack(spacing: 0) {
                HStack(spacing: 6) {
                    if isLive {
                        LivePulseDot()
                    }
                    Text(title)
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundColor(.white)
                    Spacer()

                }
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 12)

                ForEach(Array(games.enumerated()), id: \.offset) { idx, game in
                    NavigationLink(destination: GameDetailView(
                        gameID: game.gameID,
                        homeTeamID: Int64(game.homeTeamID),
                        awayTeamID: Int64(game.awayTeamID),
                        status: game.status,
                        clock: game.time,
                        network: nil,
                        homeScore: Int(game.homeScore ?? 0),
                        awayScore: Int(game.awayScore ?? 0),
                        homeTeamName: game.homeTeamName,
                        awayTeamName: game.awayTeamName,
                        homeTeamAbbr: game.homeTeamAbbr,
                        awayTeamAbbr: game.awayTeamAbbr,
                        homeTeamRecord: nil,
                        awayTeamRecord: nil,
                        gameDate: game.gameDate,
                        season: season
                    )) {
                        GameRowView(
                            game: game,
                            isPast: isPast,
                            isPlayoff: isPlayoff,
                            isLive: isLive,
                            teamAbbr: teamAbbr,
                            showDate: true,
                            isLast: idx == games.count - 1,
                            season: season
                        )
                    }
                    .buttonStyle(PlainButtonStyle())
                }

                if showViewMore {
                    Button(isExpanded ? "View Less" : "View More") {
                        withAnimation { isExpanded.toggle() }
                    }
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundColor(.gray)
                    .padding(.vertical, 12)
                }
            }
            .cellSurface()
        )
    }
}

// MARK: - Season picker (unchanged)
struct TeamSeasonPickerView: View {
    @Binding var selectedSeason: Int
    let onSeasonChange: () -> Void
    
    private let seasons = NBASeason.startYearsDescending(from: 2010).map {
        (id: $0, label: NBASeason.label($0))
    }
    
    var body: some View {
        Menu {
            ForEach(seasons, id: \.id) { season in
                Button(season.label) {
                    selectedSeason = season.id
                    onSeasonChange()
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text(NBASeason.label(selectedSeason))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white)
                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white.opacity(0.8))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 20)
                    .fill(Color.white.opacity(0.1))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20)
                    .stroke(Color.white.opacity(0.2), lineWidth: 0.5)
            )
        }
    }
}

// MARK: - Game row (redesigned to match TeamFormView)
struct GameRowView: View {
    let game: TeamGame
    let isPast: Bool
    var isPlayoff: Bool = false
    var isLive: Bool = false
    let teamAbbr: String
    let showDate: Bool
    var isLast: Bool = false
    /// Season these games belong to, so names and logos match the era.
    var season: Int? = nil

    private var isHome: Bool { game.homeTeamAbbr == teamAbbr }

    // Determine if away/home team won for individual score opacity
    private var awayWon: Bool? {
        guard isPast,
              let h = game.homeScore,
              let a = game.awayScore else { return nil }
        return a > h
    }
    private var homeWon: Bool? {
        guard isPast,
              let h = game.homeScore,
              let a = game.awayScore else { return nil }
        return h > a
    }

    var body: some View {
        VStack(spacing: 0) {
            if showDate {
                HStack {
                    Text(dateLabel)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.white.opacity(0.5))
                        .fixedSize()
                    Spacer(minLength: 8)
                    if let description = game.description?
                        .trimmingCharacters(in: .whitespacesAndNewlines),
                       !description.isEmpty {
                        Text(seriesLabel(description))
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.white.opacity(0.5))
                            .lineLimit(1)
                            .fixedSize()
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 4)
            }

            HStack(spacing: 6) {
                // Away team — fixed width so logo always aligns
                HStack(spacing: 4) {
                    Text(TeamAssets.nickname(teamID: Int64(game.awayTeamID), season: season)
                        ?? game.awayTeamName)
                        .font(.system(size: 15, weight: .regular))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Image("\(game.awayTeamAbbr)Logo")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 22, height: 22)
                }
                .frame(maxWidth: .infinity, alignment: .trailing)

                if isLive {
                    VStack(spacing: 2) {
                        Text("\(game.awayScore.map(String.init) ?? "–") - \(game.homeScore.map(String.init) ?? "–")")
                            .font(.system(size: 15, weight: .semibold).monospacedDigit())
                            .foregroundColor(.white)
                        Text(liveStatusLine)
                            .font(.system(size: 11, weight: .semibold, design: .rounded).monospacedDigit())
                            .foregroundColor(.white.opacity(0.6))
                    }
                    .lineLimit(1)
                    .fixedSize()
                    .frame(minWidth: 72)
                } else if isPast {
                    HStack(spacing: 4) {
                        if let score = game.awayScore {
                            Text("\(score)")
                                .font(.system(size: 15, weight: .medium).monospacedDigit())
                                .foregroundColor(awayWon == true ? .white : .white.opacity(0.4))
                                .lineLimit(1)
                                .fixedSize()
                                .frame(width: 32, alignment: .trailing)
                        }
                        Text("-")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.white.opacity(0.3))
                        if let score = game.homeScore {
                            Text("\(score)")
                                .font(.system(size: 15, weight: .medium).monospacedDigit())
                                .foregroundColor(homeWon == true ? .white : .white.opacity(0.4))
                                .lineLimit(1)
                                .fixedSize()
                                .frame(width: 32, alignment: .leading)
                        }
                    }
                    .fixedSize()
                } else {
                    VStack(spacing: 2) {
                        Text(upcomingTimeLabel ?? "TBD")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(.white.opacity(0.6))
                            .multilineTextAlignment(.center)
                            .frame(minWidth: 55)

                        Rectangle()
                            .fill(Color.clear)
                            .frame(width: 20, height: 2.5)
                    }
                    .fixedSize()
                }

                // Home team — fixed width so logo always aligns
                HStack(spacing: 4) {
                    Image("\(game.homeTeamAbbr)Logo")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 22, height: 22)
                    Text(TeamAssets.nickname(teamID: Int64(game.homeTeamID), season: season)
                        ?? game.homeTeamName)
                        .font(.system(size: 15, weight: .regular))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .overlay(
            Rectangle()
                .fill(Color.black.opacity(0.22))
                .frame(height: isLast ? 0 : 1),
            alignment: .bottom
        )
    }

    /// "First Round Game 2": only a series opener shows the round, later games just "Game n".
    private func seriesLabel(_ description: String) -> String {
        guard let range = description.range(of: "Game ", options: .backwards) else {
            return description
        }
        let number = description[range.upperBound...]
            .trimmingCharacters(in: .whitespaces)
        guard !number.isEmpty, number.allSatisfy(\.isNumber) else {
            return description
        }
        return number == "1" ? description : "Game \(number)"
    }

    private func formatDate(_ str: String) -> String {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
        guard let d = f.date(from: String(str.prefix(10))) else { return str }
        f.dateFormat = "EEE, MMM d"; return f.string(from: d)
    }
    /// An upcoming game's day is read in the viewer's zone; a finished game keeps the payload's, since a legacy bare date would shift back a day.
    private var dateLabel: String {
        if !isPast, let local = GameDate.localTipOffDay(game.gameDate) {
            return local
        }
        return formatDate(game.gameDate)
    }

    private var liveStatusLine: String {
        LiveGameClock(clock: game.time, period: game.quarter.flatMap { Int($0) }).statusLine
    }

    private var upcomingTimeLabel: String? {
        GameDate.upcomingTimeLabel(gameDate: game.gameDate, clock: game.time)
    }
}
#Preview("Game Rows") {
    let winGame = TeamGame(
        gameDate: "2025-04-28",
        gameID: 1,
        homeScore: 112,
        awayScore: 98,
        homeTeamID: 1610612738,
        awayTeamID: 1610612748,
        homeTeamAbbr: "BOS",
        awayTeamAbbr: "MIA",
        homeTeamName: "Celtics",
        awayTeamName: "Heat",
        status: "Final",
        time: nil,
        quarter: nil,
        description: "Western Conference Finals Game 2"
    )
    let lossGame = TeamGame(
        gameDate: "2025-04-26",
        gameID: 2,
        homeScore: 105,
        awayScore: 119,
        homeTeamID: 1610612738,
        awayTeamID: 1610612751,
        homeTeamAbbr: "BOS",
        awayTeamAbbr: "BKN",
        homeTeamName: "Celtics",
        awayTeamName: "Nets",
        status: "Final",
        time: nil,
        quarter: nil,
        description: nil
    )
    let upcomingGame = TeamGame(
        gameDate: "2025-05-10",
        gameID: 3,
        homeScore: nil,
        awayScore: nil,
        homeTeamID: 1610612752,
        awayTeamID: 1610612738,
        homeTeamAbbr: "NYK",
        awayTeamAbbr: "BOS",
        homeTeamName: "Knicks",
        awayTeamName: "Celtics",
        status: "Scheduled",
        time: "8:00 PM",
        quarter: nil,
        description: nil
    )

    VStack(spacing: 0) {
        GameRowView(game: winGame, isPast: true, teamAbbr: "BOS", showDate: true)
        GameRowView(game: lossGame, isPast: true, teamAbbr: "BOS", showDate: true)
        GameRowView(game: upcomingGame, isPast: false, teamAbbr: "BOS", showDate: true, isLast: true)
    }
    .cellSurface()
    .padding(.horizontal, 8)
}
