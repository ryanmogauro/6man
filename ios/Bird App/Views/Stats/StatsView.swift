import SwiftUI

/// Shared geometry for the pinned stats header.
private enum HeaderMetrics {
    static let maxHeight: CGFloat = 220
    /// Tall enough when collapsed to fit the top row (season pill + title
    /// cluster) with the filter tab bar below it.
    static let minHeight: CGFloat = 160
    static let tabBarHeight: CGFloat = 48
}

/// Scroll-tracking state isolated from the main view tree. Only the pinned
/// chrome observes it, so the per-frame scroll updates re-render just the
/// header — never the stat cards — keeping vertical scrolling smooth.
private final class HeaderCollapseModel: ObservableObject {
    @Published var headerHeight: CGFloat = HeaderMetrics.maxHeight
}

struct StatsView: View {
    @StateObject private var viewModel = StatsViewModel()
    /// Held here without observing: writes to it don't re-evaluate this
    /// view's body; only StatsHeaderChrome subscribes.
    @State private var collapseModel = HeaderCollapseModel()

    @State private var pushedPlayerID: Int64?
    @State private var pushedTeamID: Int64?
    /// Edge the incoming stats slide in from on a filter change.
    @State private var slideEdge: Edge = .trailing

    var body: some View {
        // Outer reader captures the real top safe-area inset before the
        // ZStack extends under it — the season pill sits just below it.
        GeometryReader { outer in
            ZStack(alignment: .top) {
                ScrollView {
                    GeometryReader { geo in
                        Color.clear.onChange(of: geo.frame(in: .named("scroll")).minY) { _, y in
                            updateHeaderHeight(with: y)
                        }
                    }
                    .frame(height: 0)

                    VStack(spacing: 0) {
                        statsContent
                    }
                    .padding(.top, 12)
                    // Constant top padding (not headerHeight-linked): content
                    // and the shrinking header track the finger 1:1, with no
                    // layout feedback while scrolling.
                    .padding(.top, HeaderMetrics.maxHeight)
                }
                .coordinateSpace(name: "scroll")
                // Simultaneous so vertical scrolling is never blocked; a
                // decisive horizontal swipe switches filter tabs.
                .simultaneousGesture(tabSwipe)

                // Pinned chrome: collapsible header with the filter tabs.
                StatsHeaderChrome(
                    collapse: collapseModel,
                    viewModel: viewModel,
                    topInset: outer.safeAreaInsets.top,
                    onSelectFilter: { selectFilter($0) }
                )
            }
            .ignoresSafeArea(edges: .top)
        }
        // Tab root has no back button to lose; hiding the empty system bar
        // keeps the season pill in the top row tappable.
        .toolbar(.hidden, for: .navigationBar)
        .background(
            playerPushLink
                .background(teamPushLink)
                .sheet(item: $viewModel.selectedTeamStat) { _ in
                    TeamStatLeaderDetailSheet(
                        viewModel: viewModel,
                        onSelectTeam: { pushedTeamID = $0 }
                    )
                    .onDisappear {
                        viewModel.clearSelectedTeamStat()
                    }
                }
        )
        .sheet(item: $viewModel.selectedStat) { stat in
            StatLeaderDetailSheet(
                viewModel: viewModel,
                onSelectProfile: { pushedPlayerID = $0 }
            )
            .onDisappear {
                viewModel.clearSelectedStat()
            }
        }
        .onAppear {
            loadSelectedFilter()
        }
        .onChange(of: viewModel.selectedSeason) { _, _ in
            viewModel.groupedPreviews = []
            viewModel.teamGroupedPreviews = []
            loadSelectedFilter()
        }
        .onChange(of: viewModel.selectedFilter) { _, _ in
            loadSelectedFilter()
        }
    }

    private func loadSelectedFilter() {
        switch viewModel.selectedFilter {
        case .players:
            if viewModel.groupedPreviews.isEmpty {
                viewModel.fetchStatPreviews()
            }
        case .teams:
            if viewModel.teamGroupedPreviews.isEmpty {
                viewModel.fetchTeamStatPreviews()
            }
        }
    }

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

    private var teamPushLink: some View {
        NavigationLink(
            isActive: Binding(
                get: { pushedTeamID != nil },
                set: { if !$0 { pushedTeamID = nil } }
            )
        ) {
            if let pushedTeamID {
                TeamView(teamID: pushedTeamID)
            }
        } label: {
            EmptyView()
        }
        .hidden()
    }

    private func updateHeaderHeight(with offset: CGFloat) {
        let proposed = HeaderMetrics.maxHeight + offset
        let clamped = max(HeaderMetrics.minHeight, min(HeaderMetrics.maxHeight, proposed))
        if abs(clamped - collapseModel.headerHeight) > 0.5 {
            collapseModel.headerHeight = clamped
        }
    }

    /// A decisive horizontal swipe on the list moves to the neighboring
    /// filter tab, mirroring the tab-tap animation.
    private var tabSwipe: some Gesture {
        DragGesture(minimumDistance: 20)
            .onEnded { value in
                guard abs(value.translation.width) > abs(value.translation.height) else { return }
                let filters = StatsFilter.allCases
                guard let current = filters.firstIndex(of: viewModel.selectedFilter) else { return }

                var destination = current
                if value.velocity.width < -100 || value.translation.width < -80 {
                    destination = min(current + 1, filters.count - 1)
                } else if value.velocity.width > 100 || value.translation.width > 80 {
                    destination = max(current - 1, 0)
                }
                guard destination != current else { return }
                selectFilter(filters[destination])
            }
    }

    /// Single entry point for filter changes (taps and swipes): picks the
    /// slide direction from the tab order, then animates the switch.
    private func selectFilter(_ filter: StatsFilter) {
        guard filter != viewModel.selectedFilter else { return }
        let filters = StatsFilter.allCases
        if let from = filters.firstIndex(of: viewModel.selectedFilter),
           let to = filters.firstIndex(of: filter) {
            slideEdge = to > from ? .trailing : .leading
        }
        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
            viewModel.selectedFilter = filter
        }
    }

    // MARK: - Content Views

    private var statsContent: some View {
        VStack(spacing: 0) {
            if viewModel.selectedFilter == .teams {
                if viewModel.isLoadingTeams {
                    ProgressView("Loading Team Stats...")
                        .progressViewStyle(CircularProgressViewStyle())
                        .padding()
                } else if let errorMessage = viewModel.teamsErrorMessage {
                    Text(errorMessage)
                        .foregroundColor(.red)
                        .padding()
                } else if viewModel.teamGroupedPreviews.isEmpty {
                    Text("No team stats available for this season.")
                        .foregroundColor(.secondary)
                        .padding()
                } else {
                    teamStatsSections
                }
            } else {
                if viewModel.isLoading {
                    ProgressView("Loading Stat Leaders...")
                        .progressViewStyle(CircularProgressViewStyle())
                        .padding()
                } else if let errorMessage = viewModel.errorMessage {
                    Text(errorMessage)
                        .foregroundColor(.red)
                        .padding()
                } else if viewModel.groupedPreviews.isEmpty {
                    Text("No stat leaders available for this season.")
                        .foregroundColor(.secondary)
                        .padding()
                } else {
                    statsSections
                }
            }
        }
        // Fresh identity per filter so the change is a directional slide —
        // the old side pushes out one edge while the new one comes in the
        // other — instead of rows diffing awkwardly in place.
        .id(viewModel.selectedFilter)
        .transition(.asymmetric(
            insertion: .move(edge: slideEdge).combined(with: .opacity),
            removal: .move(edge: slideEdge == .trailing ? .leading : .trailing).combined(with: .opacity)
        ))
    }

    private var teamStatsSections: some View {
        ForEach(viewModel.teamGroupedPreviews) { groupWithPreviews in
            VStack(alignment: .leading, spacing: 12) {
                Text(groupWithPreviews.group.title)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 16)
                    .padding(.top, 8)

                ForEach(groupWithPreviews.statPreviews) { preview in
                    TeamStatLeaderCard(preview: preview) {
                        viewModel.fetchTeamStatLeadersByStat(preview.stat)
                    }
                    .padding(.horizontal, 8)
                }
            }
            .padding(.bottom, 20)
        }
    }

    private var statsSections: some View {
        ForEach(viewModel.groupedPreviews) { groupWithPreviews in
            VStack(alignment: .leading, spacing: 12) {
                Text(groupWithPreviews.group.title)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 16)
                    .padding(.top, 8)

                ForEach(groupWithPreviews.statPreviews) { preview in
                    StatLeaderCard(preview: preview) {
                        viewModel.fetchStatLeadersByStat(preview.stat)
                    }
                    .padding(.horizontal, 8)
                }
            }
            .padding(.bottom, 20)
        }
    }
}

// MARK: - Pinned Header Chrome

/// The collapsible header and filter tab bar, isolated in their own view.
/// This is the only subscriber to HeaderCollapseModel, so the scroll-driven
/// per-frame updates re-render this chrome alone.
private struct StatsHeaderChrome: View {
    @ObservedObject var collapse: HeaderCollapseModel
    @ObservedObject var viewModel: StatsViewModel
    let topInset: CGFloat
    let onSelectFilter: (StatsFilter) -> Void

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
        // Collapsed cluster: [title] 8pt gap [pill], centered as a group on
        // the screen. Both offsets are relative to screen center, derived
        // from the estimated rendered widths below.
        let pillWidth: CGFloat = 106
        let titleWidth: CGFloat = 88
        let pillSlide = (titleWidth + 8) / 2
        let titleOffset = -(pillWidth + 8) / 2
        return ZStack(alignment: .bottom) {
            // Expanded, the header wears the same flat surface as the cells:
            // a thin white wash over black, no blur. Real frosted glass then
            // fades in over it as the header collapses and content slides
            // underneath. (GlassHeaderBackground fades a solid tint out over
            // the glass, so it's pinned frosted and faded in by opacity.)
            ZStack {
                Color.white.opacity(0.06)

                GlassHeaderBackground(fogProgress: 1)
                    .opacity(collapseAmount)
            }

            // Top row, right under the status bar: season pill centered.
            // On collapse the pill slides right while a small title pops up
            // just left of it — the squared ramp makes the slide trail the
            // title's pop.
            VStack(spacing: 0) {
                ZStack {
                    seasonPicker
                        .offset(x: collapseAmount * collapseAmount * pillSlide)

                    Text("Stat Leaders")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(.white)
                        .opacity(collapseAmount)
                        .scaleEffect(0.9 + 0.1 * collapseAmount)
                        .offset(x: titleOffset, y: frac * 6)
                        .allowsHitTesting(false)
                }
                .padding(.top, topInset + 2)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            VStack(spacing: 0) {
                Spacer()

                // Expanded title - fades out as the small cluster pops in
                HStack {
                    Text("Stat Leaders")
                        .font(.system(size: 32, weight: .bold))
                        .foregroundColor(.white)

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

    // MARK: Season Picker

    /// Liquid Glass season pill, matching the other headers.
    private var seasonPicker: some View {
        Menu {
            ForEach(NBASeason.startYearsDescending(from: 1976), id: \.self) { year in
                Button(formatSeason(year)) {
                    viewModel.selectedSeason = year
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text(formatSeason(viewModel.selectedSeason))
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)
                Image(systemName: "chevron.down")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white.opacity(0.8))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 9)
            .glassSurface(in: Capsule())
        }
    }

    private func formatSeason(_ season: Int) -> String {
        let startYear = season
        let endYear = (startYear + 1) % 100
        return "\(startYear)-\(String(format: "%02d", endYear))"
    }

    // MARK: Filter Tabs

    private var tabBar: some View {
        HStack(spacing: 28) {
            ForEach(StatsFilter.allCases, id: \.self) { filter in
                ZStack {
                    Text(filter.title)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundColor(
                            viewModel.selectedFilter == filter
                            ? .white : .white.opacity(0.6)
                        )
                }
                .frame(height: HeaderMetrics.tabBarHeight)
                .contentShape(Rectangle())
                .onTapGesture {
                    onSelectFilter(filter)
                }
                .overlay(alignment: .bottom) {
                    if viewModel.selectedFilter == filter {
                        Capsule()
                            .fill(Color("AccentColor"))
                            .frame(width: 50, height: 3.5)
                            .matchedGeometryEffect(id: "tabIndicator", in: tabAnimation)
                    }
                }
            }
            Spacer()
        }
        .padding(.horizontal, 20)
        .frame(height: HeaderMetrics.tabBarHeight)
    }
}
