import SwiftUI

// MARK: - Tabs
enum TeamTab: CaseIterable {
    case overview, roster, schedule, draft, history
    
    var title: String {
        switch self {
        case .overview:  "Overview"
        case .roster:    "Roster"
        case .schedule:  "Schedule"
        case .draft:     "Draft"
        case .history:   "History"
        }
    }
}

// MARK: - Horizontal scroll regions

/// Collects the frames of cells that handle their own horizontal drags, so
/// TeamView's tab-swipe gesture can ignore drags that start inside them.
struct HorizontalScrollRegionsKey: PreferenceKey {
    static var defaultValue: [CGRect] = []

    static func reduce(value: inout [CGRect], nextValue: () -> [CGRect]) {
        value.append(contentsOf: nextValue())
    }
}

extension View {
    /// Marks this view as owning horizontal drags. The coordinate space must
    /// be the one the enclosing tab-swipe gesture measures in.
    func horizontalScrollRegion(in coordinateSpace: String = "scroll") -> some View {
        background(
            GeometryReader { geo in
                Color.clear.preference(
                    key: HorizontalScrollRegionsKey.self,
                    value: [geo.frame(in: .named(coordinateSpace))]
                )
            }
        )
    }
}

/// Shared geometry for the pinned team header.
private enum HeaderMetrics {
    static let maxHeight: CGFloat = 250
    /// Tall enough when collapsed to fit the top row (back button + team
    /// cluster) with the tab bar below it.
    static let minHeight: CGFloat = 160
}

/// Scroll-tracking state isolated from the main view tree. Only the pinned
/// chrome observes it, so the per-frame scroll updates re-render just the
/// header — never the tab content — keeping vertical scrolling smooth.
private final class HeaderCollapseModel: ObservableObject {
    @Published var headerHeight: CGFloat = HeaderMetrics.maxHeight
}

struct TeamView: View {
    // ──────────────────────────
    // View-model
    // ──────────────────────────
    @StateObject private var viewModel: TeamViewModel
    @Environment(\.dismiss) private var dismiss

    // ──────────────────────────
    // Collapsible header
    // ──────────────────────────
    /// Held here without observing: writes to it don't re-evaluate this
    /// view's body; only TeamHeaderChrome subscribes.
    @State private var collapseModel = HeaderCollapseModel()

    // Freeze header during the one-time auto-scroll in Schedule tab
    @State private var freezeHeader = false

    /// Edge the incoming tab content slides in from on a tab change.
    @State private var slideEdge: Edge = .trailing

    /// Frames of cells that scroll horizontally themselves — drags starting
    /// inside these belong to the cell, not the tab pager.
    @State private var horizontalScrollRegions: [CGRect] = []

    init(teamID: Int64) {
        _viewModel = StateObject(wrappedValue: TeamViewModel(teamID: teamID))
    }
    
    // ──────────────────────────
    // Body
    // ──────────────────────────
    var body: some View {
        // Outer reader captures the real top safe-area inset before the
        // ZStack extends under it — the header's top row sits just below it.
        GeometryReader { outer in
        ScrollViewReader { proxy in
            ZStack(alignment: .top) {
                ScrollView {
                    // Track scroll offset to shrink / grow header
                    GeometryReader { geo in
                        Color.clear
                            .onChange(of: geo.frame(in: .named("scroll")).minY) { _, newY in
                                updateHeaderHeight(with: newY)
                            }
                    }
                    .frame(height: 0)
                    
                    VStack(spacing: 0) {
                        switch viewModel.selectedTab {
                        case .overview:
                            TeamOverviewTabView(viewModel: viewModel)
                        case .roster:
                            RosterTabView(viewModel: viewModel)
                        case .schedule:
                            ScheduleTabView(
                                viewModel: viewModel,
                                freezeHeader: $freezeHeader
                            ) {
                                proxy.scrollTo(ScheduleID.splitMarker,
                                               anchor: .center)
                                freezeHeader = false
                            }
                        case .draft:
                            DraftTabView(viewModel: viewModel)
                        case .history:
                            TeamHistoryTabView(viewModel: viewModel)
                        }
                    }
                    // Fresh identity per tab so a change is a directional
                    // slide instead of views diffing in place.
                    .id(viewModel.selectedTab)
                    .transition(.asymmetric(
                        insertion: .move(edge: slideEdge).combined(with: .opacity),
                        removal: .move(edge: slideEdge == .trailing ? .leading : .trailing).combined(with: .opacity)
                    ))
                    // Constant top padding (not headerHeight-linked): content
                    // and the shrinking header track the finger 1:1, with no
                    // layout feedback while scrolling.
                    .padding(.top, HeaderMetrics.maxHeight)
                }
                .coordinateSpace(name: "scroll")
                .onPreferenceChange(HorizontalScrollRegionsKey.self) { regions in
                    horizontalScrollRegions = regions
                }
                // Simultaneous so vertical scrolling is never blocked; a
                // decisive horizontal swipe switches tabs.
                .simultaneousGesture(tabSwipe)

                TeamHeaderChrome(
                    collapse: collapseModel,
                    viewModel: viewModel,
                    topInset: outer.safeAreaInsets.top,
                    onSelectTab: { selectTab($0) }
                )
            }
            .ignoresSafeArea(edges: .top)
        }
        }
        // The header draws its own glass back button, so the system bar
        // (whose empty regions swallow touches) goes away.
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { viewModel.loadInitialData() }
        .onChange(of: viewModel.selectedTab) { _, _ in viewModel.loadTabData() }
    }
}

// MARK: - Collapsible header & helpers
private extension TeamView {
    /// A decisive horizontal swipe on the content moves to the neighboring
    /// tab, mirroring the tab-tap animation.
    var tabSwipe: some Gesture {
        DragGesture(minimumDistance: 20, coordinateSpace: .named("scroll"))
            .onEnded { value in
                guard abs(value.translation.width) > abs(value.translation.height) else { return }
                // A drag that begins on a horizontally scrolling cell (e.g.
                // Past Conference Finishes) scrolls that cell instead.
                guard !horizontalScrollRegions.contains(where: { $0.contains(value.startLocation) }) else { return }
                let tabs = TeamTab.allCases
                guard let current = tabs.firstIndex(of: viewModel.selectedTab) else { return }

                var destination = current
                if value.velocity.width < -100 || value.translation.width < -80 {
                    destination = min(current + 1, tabs.count - 1)
                } else if value.velocity.width > 100 || value.translation.width > 80 {
                    // Swiping back past the first tab pops the screen, standing
                    // in for the hidden system back gesture.
                    if current == 0 {
                        dismiss()
                        return
                    }
                    destination = current - 1
                }
                guard destination != current else { return }
                selectTab(tabs[destination])
            }
    }

    /// Single entry point for tab changes (taps and swipes): picks the
    /// slide direction from the tab order, then animates the switch.
    func selectTab(_ tab: TeamTab) {
        guard tab != viewModel.selectedTab else { return }
        let tabs = TeamTab.allCases
        if let from = tabs.firstIndex(of: viewModel.selectedTab),
           let to = tabs.firstIndex(of: tab) {
            slideEdge = to > from ? .trailing : .leading
        }
        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
            viewModel.selectedTab = tab
        }
    }

}

// MARK: - Pinned Header Chrome

/// The collapsible team header and tab bar, isolated in their own view.
/// This is the only subscriber to HeaderCollapseModel, so the scroll-driven
/// per-frame updates re-render this chrome alone.
private struct TeamHeaderChrome: View {
    @ObservedObject var collapse: HeaderCollapseModel
    @ObservedObject var viewModel: TeamViewModel
    let topInset: CGFloat
    let onSelectTab: (TeamTab) -> Void

    @Environment(\.dismiss) private var dismiss

    @Namespace private var tabAnimation

    var body: some View {
        collapsibleHeader
            .frame(height: collapse.headerHeight)
            .frame(maxWidth: .infinity)
    }

    // MARK: Collapsible Header

    private var collapsibleHeader: some View {
        let frac = collapseFraction
        let collapseAmount = 1 - frac // 0 = expanded, 1 = fully collapsed
        return ZStack(alignment: .bottom) {
            // Expanded, the header wears the same surface as the cells; real
            // frosted glass fades in over it as the header collapses and
            // content slides underneath. (GlassHeaderBackground fades a solid
            // tint out over the glass, so it's pinned frosted and faded in.)
            ZStack {
                Color.white.opacity(0.06)

                GlassHeaderBackground(fogProgress: 1)
                    .opacity(collapseAmount)
            }

            // Top row, right under the status bar: back button leading, with
            // the team cluster popping up centered as the header collapses.
            VStack(spacing: 0) {
                ZStack {
                    if let t = viewModel.teamInfo {
                        HStack(spacing: 6) {
                            Image("\(t.abbreviation.uppercased())Logo")
                                .resizable()
                                .scaledToFit()
                                .frame(height: 24)

                            Text(t.fullName)
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundColor(.white)
                                .lineLimit(1)
                        }
                        .opacity(collapseAmount)
                        .scaleEffect(0.9 + 0.1 * collapseAmount)
                        .offset(y: frac * 6)
                        .allowsHitTesting(false)
                    }

                    HStack {
                        backButton
                        Spacer()
                    }
                    .padding(.leading, 16)
                }
                .padding(.top, topInset + 2)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            VStack(spacing: 0) {
                Spacer()

                // Expanded team info – fades out as the cluster pops in
                HStack(spacing: 12) {
                    if let t = viewModel.teamInfo {
                        Image("\(t.abbreviation.uppercased())Logo")
                            .resizable()
                            .scaledToFit()
                            .frame(height: 46)

                        Text(t.fullName)
                            .font(.system(size: 28, weight: .bold))
                            .foregroundColor(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    Spacer()
                }
                .padding(.leading, 20)
                .padding(.bottom, 16)
                .opacity(frac)

                // Tab bar stays pinned to the header's bottom edge
                tabBar
            }
        }
    }

    private var collapseFraction: CGFloat {
        let range = HeaderMetrics.maxHeight - HeaderMetrics.minHeight
        guard range > 0 else { return 0 }
        let normalized = (collapse.headerHeight - HeaderMetrics.minHeight) / range
        return max(0, min(1, normalized))
    }

    /// Replaces the hidden system bar's chevron so navigation still works.
    private var backButton: some View {
        Button { dismiss() } label: {
            Image(systemName: "chevron.left")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(.white)
                .frame(width: 44, height: 44)
                .glassSurface(in: Circle())
        }
        .buttonStyle(.plain)
    }

    // MARK: Tabs

    private var tabBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            ScrollViewReader { proxy in
                HStack(spacing: 28) {
                    ForEach(TeamTab.allCases, id: \.self) { tab in
                        ZStack {
                            Text(tab.title)
                                .font(.system(size: 15, weight: .semibold,
                                              design: .rounded))
                                .foregroundColor(
                                    viewModel.selectedTab == tab
                                    ? .white : .white.opacity(0.6)
                                )
                        }
                        .frame(height: 48)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            onSelectTab(tab)
                        }
                        .overlay(alignment: .bottom) {
                            if viewModel.selectedTab == tab {
                                let colorName = (viewModel.teamInfo?.abbreviation ?? "Default") + "Color"
                                Capsule()
                                    .fill(Color(colorName))
                                    .frame(width: 50, height: 3.5)
                                    .matchedGeometryEffect(id: "tabIndicator", in: tabAnimation)
                            }
                        }
                        .id(tab)
                    }
                }
                .padding(.horizontal, 20)
                .onChange(of: viewModel.selectedTab) { _, newTab in
                    withAnimation { proxy.scrollTo(newTab, anchor: .center) }
                }
            }
        }
        .frame(height: 48)
    }
}

// MARK: - Tab Views

struct TeamOverviewTabView: View {
    @ObservedObject var viewModel: TeamViewModel
    
    var body: some View {
        if viewModel.isLoadingOverview {
            VStack {
                ProgressView("Loading team data...")
                    .progressViewStyle(CircularProgressViewStyle())
                    .padding(.top, 50)
                Spacer()
            }
        } else if let error = viewModel.overviewError {
            VStack {
                Text("Error loading team data")
                    .font(.headline)
                    .foregroundColor(.red)
                    .padding(.top, 50)
                
                Text(error)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 20)
                
                Button("Retry") {
                    viewModel.loadInitialData()
                }
                .buttonStyle(.borderedProminent)
                .padding(.top, 16)
                
                Spacer()
            }
        } else {
            LazyVStack(spacing: 16) {
                // The game in progress, or the next one up. Left out entirely
                // once the schedule is done, which is a real state here.
                if let nextGame = viewModel.nextGame {
                    NextGameCellView(game: nextGame)
                        .padding(.horizontal, 8)
                }

                if !viewModel.standings.isEmpty, let info = viewModel.teamInfo {
                    StandingsCellView(standings: viewModel.standings,
                                      abbr: info.abbreviation
                    )
                        .padding(.horizontal, 8)
                }

                if !viewModel.lastFiveGames.isEmpty {
                    TeamLastFiveGamesView(
                        games: viewModel.lastFiveGames,
                        teamAbbr: viewModel.teamInfo?.abbreviation ?? ""
                    ) {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                            viewModel.selectedTab = .schedule
                        }
                    }
                }
                
                // Best players this season by average 6man rating
                if !viewModel.topPlayers.isEmpty {
                    TopRatedPlayersView(
                        players: viewModel.topPlayers,
                        teamAbbr: viewModel.teamInfo?.abbreviation ?? ""
                    )
                    .padding(.horizontal, 8)
                }

                if !viewModel.seasonRanks.isEmpty {
                    SeasonRankCell(seasonRanks: viewModel.seasonRanks)
                }

                // Trophies Section (always shown — un-won rows read "0")
                TeamTrophiesCellView(awards: viewModel.teamAwards)
                    .padding(.horizontal, 8)
                
                if let arena = viewModel.arenaInfo {
                    ArenaCellView(arena: arena, abbr: viewModel.teamInfo?.abbreviation ?? "")
                        .padding(.horizontal, 8)
                }

                if !viewModel.coaches.isEmpty {
                    CoachesCellView(coaches: viewModel.coaches)
                        .padding(.horizontal, 8)
                }

                Spacer(minLength: 100) // Bottom padding
            }
            .padding(.top, 16)
        }
    }
}

struct DraftTabView: View {
    @ObservedObject var viewModel: TeamViewModel

    var body: some View {
        if viewModel.isLoadingDraft {
            VStack {
                ProgressView("Loading draft history...")
                    .progressViewStyle(CircularProgressViewStyle())
                    .padding(.top, 50)
                Spacer()
            }
        } else if let error = viewModel.draftError {
            VStack {
                Text("Error loading draft history")
                    .font(.headline)
                    .foregroundColor(.red)
                    .padding(.top, 50)

                Text(error)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 20)

                Button("Retry") {
                    viewModel.loadTabData()
                }
                .buttonStyle(.borderedProminent)
                .padding(.top, 16)

                Spacer()
            }
        } else {
            LazyVStack(spacing: 16) {
                DraftHistoryCellView(draftPicks: viewModel.draftPicks)
                    .padding(.horizontal, 8)

                Spacer(minLength: 100) // Bottom padding
            }
            .padding(.top, 16)
        }
    }
}

struct TeamHistoryTabView: View {
    @ObservedObject var viewModel: TeamViewModel

    var body: some View {
        if viewModel.isLoadingHistory {
            VStack {
                ProgressView("Loading history...")
                    .progressViewStyle(CircularProgressViewStyle())
                    .padding(.top, 50)
                Spacer()
            }
        } else if let error = viewModel.historyError {
            VStack {
                Text("Error loading history")
                    .font(.headline)
                    .foregroundColor(.red)
                    .padding(.top, 50)

                Text(error)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 20)

                Button("Retry") {
                    viewModel.loadTabData()
                }
                .buttonStyle(.borderedProminent)
                .padding(.top, 16)

                Spacer()
            }
        } else {
            LazyVStack(spacing: 16) {
                // Team History — every name the franchise has worn, with its logos
                if let info = viewModel.teamInfo {
                    TeamHistoryCellView(teamID: info.teamID)
                        .padding(.horizontal, 8)
                }

                if let info = viewModel.teamInfo {
                    TeamInfoCellView(teamInfo: info)
                        .padding(.horizontal, 8)
                }

                if !viewModel.franchiseLeaders.isEmpty {
                    FranchiseLeadersCellView(franchiseLeaders: viewModel.franchiseLeaders)
                        .padding(.horizontal, 8)
                }

                if let retiredJerseys = viewModel.retiredJerseys {
                    RetiredNumbersCellView(retiredNumbers: retiredJerseys)
                        .padding(.horizontal, 8)
                }

                Spacer(minLength: 100) // Bottom padding
            }
            .padding(.top, 16)
        }
    }
}

// MARK: - Helper Views

// MARK: - Collapsing Logic

extension TeamView {
    private func updateHeaderHeight(with offset: CGFloat) {
        let proposed = HeaderMetrics.maxHeight + offset
        let clamped = max(HeaderMetrics.minHeight, min(HeaderMetrics.maxHeight, proposed))

        if abs(clamped - collapseModel.headerHeight) > 0.5 {
            collapseModel.headerHeight = clamped
        }
    }
}

// MARK: - Shimmer Extension

extension View {
}
