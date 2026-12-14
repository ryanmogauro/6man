import SwiftUI

// MARK: - Game Tabs
enum GameTab: CaseIterable {
    case overview, lineups, stats

    var title: String {
        switch self {
        case .overview: "Overview"
        case .lineups: "Lineups"
        case .stats: "Stats"
        }
    }
}

private enum HeaderMetrics {
    static let maxHeight: CGFloat = 204
    /// Collapsed height, safe area included.
    static let minHeight: CGFloat = 130
    static let tabBarHeight: CGFloat = 48
}

private final class HeaderCollapseModel: ObservableObject {
    @Published var headerHeight: CGFloat = HeaderMetrics.maxHeight
}

struct GameDetailView: View {
    @StateObject private var viewModel = GameDetailViewModel()
    @Environment(\.presentationMode) var presentationMode

    let gameID: Int64
    let homeTeamID: Int64
    let awayTeamID: Int64
    let status: String
    let clock: String?
    let network: String?
    let homeScore: Int
    let awayScore: Int
    let homeTeamName: String
    let awayTeamName: String
    let homeTeamAbbr: String
    let awayTeamAbbr: String
    let homeTeamRecord: String?
    let awayTeamRecord: String?
    var gameDate: String? = nil
    var gameDescription: String? = nil
    var seriesScoreText: String? = nil
    var season: Int? = nil

    /// Names as of the season viewed: the API reports today's name even for an old game.
    private var resolvedHomeName: String {
        TeamAssets.nickname(teamID: homeTeamID, season: season) ?? homeTeamName
    }
    private var resolvedAwayName: String {
        TeamAssets.nickname(teamID: awayTeamID, season: season) ?? awayTeamName
    }

    @State private var selectedTab: GameTab = .overview
    @State private var slideEdge: Edge = .trailing
    @State private var horizontalScrollRegions: [CGRect] = []

    @State private var collapseModel = HeaderCollapseModel()

    /// Set by a tap on a header crest; drives the hidden link below.
    @State private var pushedTeamID: Int64?

    /// Set when a profile is asked for anywhere in the game, a player card
    /// inside a sheet included.
    @State private var pushedPlayerID: Int64?

    var body: some View {
        GeometryReader { geometry in
            let safeTop = geometry.safeAreaInsets.top

            ZStack(alignment: .top) {
                ScrollView {
                    GeometryReader { geo in
                        Color.clear.onChange(of: geo.frame(in: .named("ScrollSpace")).minY) { _, y in
                            updateHeaderHeight(with: y)
                        }
                    }
                    .frame(height: 0)

                    VStack(spacing: 0) {
                        Group {
                            switch selectedTab {
                            case .overview:
                                Group {
                                    if let detail = viewModel.detail {
                                        gameContentView(for: detail)
                                    } else if viewModel.isLoading {
                                        VStack {
                                            ProgressView("Loading...")
                                                .foregroundColor(.white)
                                                .padding(.top, 40)
                                            Spacer()
                                        }
                                    } else if let error = viewModel.errorMessage {
                                        VStack {
                                            Text("Error: \(error)")
                                                .foregroundColor(.red)
                                                .padding(.top, 40)
                                            Spacer()
                                        }
                                    }
                                }
                            case .lineups:
                                LineupsTabView(
                                    gameId: Int(gameID),
                                    gameStatus: status,
                                    homeTeamId: Int(homeTeamID),
                                    awayTeamId: Int(awayTeamID),
                                    playerLogs: (viewModel.detail?.home_team_player_logs ?? [])
                                        + (viewModel.detail?.away_team_player_logs ?? []),
                                    isLoadingLogs: viewModel.isLoading,
                                    homeTeamAbbr: homeTeamAbbr,
                                    awayTeamAbbr: awayTeamAbbr,
                                    homeScore: homeScore,
                                    awayScore: awayScore,
                                    gameDate: viewModel.detail?.metadata?.dateString ?? "",
                                    homeInactives: viewModel.detail?.home_team_inactives ?? [],
                                    awayInactives: viewModel.detail?.away_team_inactives ?? []
                                )
                            case .stats:
                                StatsTabView(
                                    gameId: gameID,
                                    gameStatus: status,
                                    awayTeamAbbr: awayTeamAbbr,
                                    homeTeamAbbr: homeTeamAbbr,
                                    season: season
                                )
                            }
                        }
                        .id(selectedTab)
                        .transition(.asymmetric(
                            insertion: .move(edge: slideEdge).combined(with: .opacity),
                            removal: .move(edge: slideEdge == .trailing ? .leading : .trailing).combined(with: .opacity)
                        ))
                    }
                    .padding(.top, HeaderMetrics.maxHeight + HeaderMetrics.tabBarHeight + 8)
                    .padding(.horizontal, 8)
                }
                .coordinateSpace(name: "ScrollSpace")
                .simultaneousGesture(tabSwipe)
                .onPreferenceChange(HorizontalScrollRegionsKey.self) { regions in
                    horizontalScrollRegions = regions
                }

                GameDetailHeaderChrome(
                    collapse: collapseModel,
                    selectedTab: selectedTab,
                    onSelectTab: { selectTab($0) },
                    awayLogo: TeamAssets.logoName(teamID: awayTeamID, fallbackAbbreviation: awayTeamAbbr, season: season),
                    homeLogo: TeamAssets.logoName(teamID: homeTeamID, fallbackAbbreviation: homeTeamAbbr, season: season),
                    awayName: resolvedAwayName,
                    homeName: resolvedHomeName,
                    awayScore: awayScore,
                    homeScore: homeScore,
                    awayRecord: awayTeamRecord,
                    homeRecord: homeTeamRecord,
                    status: status,
                    clock: clock,
                    gameDate: gameDate,
                    network: network,
                    seriesScoreText: seriesScoreText,
                    awayTeamID: awayTeamID,
                    homeTeamID: homeTeamID,
                    onSelectTeam: { pushedTeamID = $0 }
                )
                .zIndex(1)

                GeometryReader { _ in
                    CustomBackButton()
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                        .position(x: 16 + 22, y: safeTop + 8 + 22)
                }
                .allowsHitTesting(true)
                .zIndex(2)
            }
            .background(Color.black)
            .background(teamPushLink)
            .background(playerPushLink)
            .environment(\.openPlayerProfile, { pushedPlayerID = $0 })
            .ignoresSafeArea(edges: .top)
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden(true)
                // Not .navigationBarHidden(true): it can change the content inset after the first layout pass, which moves the probe.
            .toolbar(.hidden, for: .navigationBar)
            .simultaneousGesture(
                DragGesture(minimumDistance: 10, coordinateSpace: .global)
                    .onChanged { value in
                        // Only trigger from left edge (first 50 points)
                        if value.startLocation.x < 50 && value.translation.width > 0 {
                        }
                    }
                    .onEnded { value in
                        if value.startLocation.x < 50 &&
                           value.translation.width > 80 &&
                           abs(value.translation.height) < 100 {
                            presentationMode.wrappedValue.dismiss()
                        }
                    }
            )
            .onAppear {
                viewModel.loadDetails(
                    gameID: gameID,
                    homeTeamID: homeTeamID,
                    awayTeamID: awayTeamID,
                    status: status
                )
            }
            .onChange(of: selectedTab) { _, _ in
                withAnimation(.easeOut(duration: 0.25)) {
                    collapseModel.headerHeight = HeaderMetrics.maxHeight
                }
            }
        }
    }

    /// Hidden link the header crests activate, so the crest itself stays a
    /// tap gesture rather than a button.
    private var teamPushLink: some View {
        NavigationLink(
            isActive: Binding(
                get: { pushedTeamID != nil },
                set: { if !$0 { pushedTeamID = nil } }
            )
        ) {
            if let teamID = pushedTeamID {
                TeamView(teamID: teamID)
            }
        } label: {
            EmptyView()
        }
        .hidden()
    }

    /// Hidden link for a player's profile. It lives here rather than in the
    /// cell that asks: a card presented as a sheet can only push on the stack
    /// it was presented from.
    private var playerPushLink: some View {
        NavigationLink(
            isActive: Binding(
                get: { pushedPlayerID != nil },
                set: { if !$0 { pushedPlayerID = nil } }
            )
        ) {
            if let pushedPlayerID {
                PlayerView(playerID: pushedPlayerID)
            }
        } label: {
            EmptyView()
        }
        .hidden()
    }

    // MARK: - Tab switching

    private var tabSwipe: some Gesture {
        DragGesture(minimumDistance: 20, coordinateSpace: .named("ScrollSpace"))
            .onEnded { value in
                guard abs(value.translation.width) > abs(value.translation.height) else { return }
                guard value.startLocation.x >= 50 else { return }
                guard !horizontalScrollRegions.contains(where: { $0.contains(value.startLocation) }) else { return }

                let tabs = GameTab.allCases
                guard let current = tabs.firstIndex(of: selectedTab) else { return }

                var destination = current
                if value.velocity.width < -100 || value.translation.width < -80 {
                    destination = min(current + 1, tabs.count - 1)
                } else if value.velocity.width > 100 || value.translation.width > 80 {
                    destination = max(current - 1, 0)
                }
                guard destination != current else { return }
                selectTab(tabs[destination])
            }
    }

    private func selectTab(_ tab: GameTab) {
        guard tab != selectedTab else { return }
        let tabs = GameTab.allCases
        if let from = tabs.firstIndex(of: selectedTab),
           let to = tabs.firstIndex(of: tab) {
            slideEdge = to > from ? .trailing : .leading
        }
        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
            selectedTab = tab
        }
    }

    // MARK: - Helpers

    @ViewBuilder
    private func gameContentView(for detail: GameDetailResponse) -> some View {
        let gameStatus = detail.status.lowercased()

        if gameStatus.contains("final") || gameStatus.contains("completed") {
            FinalGameContentView(
                detail: detail,
                homeTeamAbbr: homeTeamAbbr,
                awayTeamAbbr: awayTeamAbbr,
                homeTeamName: resolvedHomeName,
                awayTeamName: resolvedAwayName,
                gameId: Int(gameID),
                homeScore: homeScore,
                awayScore: awayScore,
                gameDescription: gameDescription,
                season: season
            )
        } else if gameStatus.contains("live") || gameStatus.contains("progress") || gameStatus.contains("halftime") {
            LiveGameContentView(
                detail: detail,
                homeTeamAbbr: homeTeamAbbr,
                awayTeamAbbr: awayTeamAbbr,
                homeTeamName: resolvedHomeName,
                awayTeamName: resolvedAwayName,
                gameId: Int(gameID),
                homeScore: homeScore,
                awayScore: awayScore,
                gameDescription: gameDescription,
                season: season
            )
        } else {
            UpcomingGameContentView(
                detail: detail,
                homeTeamAbbr: homeTeamAbbr,
                awayTeamAbbr: awayTeamAbbr,
                homeTeamName: resolvedHomeName,
                awayTeamName: resolvedAwayName,
                gameDescription: gameDescription,
                season: season
            )
        }
    }

    private func updateHeaderHeight(with offset: CGFloat) {
        let proposed = HeaderMetrics.maxHeight + offset
        let clamped = max(HeaderMetrics.minHeight, min(HeaderMetrics.maxHeight, proposed))
        if abs(clamped - collapseModel.headerHeight) > 0.5 {
            collapseModel.headerHeight = clamped
        }
    }
}

// MARK: - Opening a profile

private struct OpenPlayerProfileKey: EnvironmentKey {
    static let defaultValue: (Int64) -> Void = { _ in }
}

extension EnvironmentValues {
    /// Pushes a player's profile onto the game's own navigation stack.
    var openPlayerProfile: (Int64) -> Void {
        get { self[OpenPlayerProfileKey.self] }
        set { self[OpenPlayerProfileKey.self] = newValue }
    }
}

// MARK: - Pinned Header Chrome

private struct GameDetailHeaderChrome: View {
    @ObservedObject var collapse: HeaderCollapseModel
    let selectedTab: GameTab
    let onSelectTab: (GameTab) -> Void

    let awayLogo: String
    let homeLogo: String
    let awayName: String
    let homeName: String
    let awayScore: Int
    let homeScore: Int
    let awayRecord: String?
    let homeRecord: String?
    let status: String
    let clock: String?
    let gameDate: String?
    let network: String?
    let seriesScoreText: String?
    let awayTeamID: Int64
    let homeTeamID: Int64
    let onSelectTeam: (Int64) -> Void

    /// 1 = fully expanded, 0 = fully collapsed.
    private var collapseFraction: CGFloat {
        let range = HeaderMetrics.maxHeight - HeaderMetrics.minHeight
        guard range > 0 else { return 1 }
        let normalized = (collapse.headerHeight - HeaderMetrics.minHeight) / range
        return max(0, min(1, normalized))
    }

    private var chromeHeight: CGFloat {
        collapse.headerHeight + HeaderMetrics.tabBarHeight
    }

    var body: some View {
        let frac = collapseFraction
        return ZStack(alignment: .bottom) {
            ZStack {
                Color.white.opacity(0.06)

                GlassHeaderBackground(fogProgress: 1)
                    .opacity(1 - frac)
            }

            VStack(spacing: 0) {
                GameHeader(
                    progress: frac,
                    awayLogo: awayLogo,
                    homeLogo: homeLogo,
                    awayName: awayName,
                    homeName: homeName,
                    awayScore: awayScore,
                    homeScore: homeScore,
                    awayRecord: awayRecord,
                    homeRecord: homeRecord,
                    status: status,
                    clock: clock,
                    gameDate: gameDate,
                    network: network,
                    seriesScoreText: seriesScoreText,
                    height: collapse.headerHeight,
                    background: .clear,
                    onTapAwayTeam: { onSelectTeam(awayTeamID) },
                    onTapHomeTeam: { onSelectTeam(homeTeamID) }
                )

                tabBar
            }
        }
        .frame(height: chromeHeight)
        .frame(maxWidth: .infinity)
        // No .ignoresSafeArea here: the enclosing ZStack already ignores it, and applying it to a framed view grows that frame by the inset.
    }

    private var tabBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            ScrollViewReader { proxy in
                HStack(alignment: .top, spacing: 28) {
                    ForEach(GameTab.allCases, id: \.self) { tab in
                        Text(tab.title)
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundColor(
                                selectedTab == tab ? .white : .white.opacity(0.6)
                            )
                            .padding(.top, 14)
                            .frame(height: HeaderMetrics.tabBarHeight, alignment: .top)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                onSelectTab(tab)
                            }
                            .id(tab)
                    }
                }
                .padding(.horizontal, 20)
                .onChange(of: selectedTab) { _, newTab in
                    withAnimation { proxy.scrollTo(newTab, anchor: .center) }
                }
            }
        }
        .frame(height: HeaderMetrics.tabBarHeight)
    }
}

// MARK: - Custom Back Button
struct CustomBackButton: View {
    @Environment(\.presentationMode) var presentationMode

    var body: some View {
        Button(action: {
            presentationMode.wrappedValue.dismiss()
        }) {
            Image(systemName: "chevron.left")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(.white)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Tab Views

struct LineupsTabView: View {
    let gameId: Int
    let gameStatus: String
    let homeTeamId: Int
    let awayTeamId: Int
    var playerLogs: [PlayerLog] = []
    var isLoadingLogs: Bool = false
    var homeTeamAbbr: String = ""
    var awayTeamAbbr: String = ""
    var homeScore: Int = 0
    var awayScore: Int = 0
    var gameDate: String = ""
    var homeInactives: [InactivePlayer] = []
    var awayInactives: [InactivePlayer] = []

    var body: some View {
        VStack(spacing: 0) {
            GameLineupView(
                gameId: gameId,
                gameStatus: gameStatus,
                homeTeamId: homeTeamId,
                awayTeamId: awayTeamId,
                playerLogs: playerLogs,
                isLoadingLogs: isLoadingLogs,
                homeTeamAbbr: homeTeamAbbr,
                awayTeamAbbr: awayTeamAbbr,
                homeScore: homeScore,
                awayScore: awayScore,
                gameDate: gameDate,
                homeInactives: homeInactives,
                awayInactives: awayInactives
            )
            .padding(.top, 16)

            Spacer(minLength: 300)
        }
        .frame(maxWidth: .infinity, minHeight: 800)
    }
}

struct StatsTabView: View {
    let gameId: Int64
    let gameStatus: String
    let awayTeamAbbr: String
    let homeTeamAbbr: String
    var season: Int? = nil

    @StateObject private var viewModel = GameTeamStatsViewModel()

    private var isLive: Bool { GameStatus.isLive(gameStatus) }

    var body: some View {
        VStack(spacing: 0) {
            if let stats = viewModel.stats, stats.hasAnything {
                GameTeamStatsView(
                    stats: stats,
                    awayAbbr: awayTeamAbbr,
                    homeAbbr: homeTeamAbbr,
                    season: season
                )
                .padding(.top, 16)
            } else if viewModel.isLoading {
                ProgressView()
                    .tint(.white)
                    .padding(.top, 60)
            } else {
                emptyState
            }

            Spacer(minLength: 300)
        }
        .frame(maxWidth: .infinity, minHeight: 800)
        .task(id: gameId) {
            await viewModel.load(gameID: gameId)
        }
        .onChange(of: gameStatus) { _, _ in
            Task { await viewModel.load(gameID: gameId, force: true) }
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        VStack(spacing: 6) {
            Text(viewModel.errorMessage == nil ? "No stats yet" : "Couldn't load stats")
                .font(.system(size: 17, weight: .medium))
                .foregroundColor(.gray)

            if viewModel.errorMessage == nil {
                Text(isLive ? "Stats appear once the box score updates."
                            : "Team stats aren't available for this game.")
                    .font(.system(size: 13))
                    .foregroundColor(.gray.opacity(0.7))
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.top, 60)
        .padding(.horizontal, 32)
    }
}
