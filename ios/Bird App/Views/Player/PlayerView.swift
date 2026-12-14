import SwiftUI

// MARK: - Player Tab Enum

enum PlayerTab: CaseIterable {
    case overview
    case season
    case career
    case history
    
    var title: String {
        switch self {
        case .overview: return "Overview"
        case .season: return "Season"
        case .career: return "Career"
        case .history: return "History"
        }
    }
}

struct PlayerView: View {
    @StateObject private var viewModel: PlayerViewModel
    
    @State private var headerHeight: CGFloat = 250
    private let maxHeight: CGFloat = 250
    private let minHeight: CGFloat = 145
    
    @Namespace private var tabAnimation

    /// Edge the incoming tab content slides in from on a tab change.
    @State private var slideEdge: Edge = .trailing

    /// Programmatic navigation for the header's team pill.
    @State private var pushedTeamID: Int64?

    init(playerID: Int64) {
        self._viewModel = StateObject(wrappedValue: PlayerViewModel(playerID: playerID))
    }
    
    var body: some View {
        ZStack(alignment: .top) {
            ScrollView {
                GeometryReader { geo in
                    let offset = geo.frame(in: .named("scroll")).minY
                    Color.clear
                        .onAppear {
                            updateHeaderHeight(with: offset)
                        }
                        .onChange(of: offset) { oldValue, newValue in
                            updateHeaderHeight(with: newValue)
                        }
                }
                .frame(height: 0)
                
                VStack(spacing: 0) {
                    switch viewModel.selectedTab {
                    case .overview:
                        OverviewTabView(viewModel: viewModel)
                    case .season:
                        SeasonsTabView(viewModel: viewModel)
                    case .career:
                        CareerTabView(viewModel: viewModel)
                    case .history:
                        HistoryTabView(viewModel: viewModel)
                    }
                }
                // Fresh identity per tab so a change is a directional slide
                // instead of views diffing in place.
                .id(viewModel.selectedTab)
                .transition(.asymmetric(
                    insertion: .move(edge: slideEdge).combined(with: .opacity),
                    removal: .move(edge: slideEdge == .trailing ? .leading : .trailing).combined(with: .opacity)
                ))
                .padding(.top, headerHeight)
            }
            .coordinateSpace(name: "scroll")
            // Simultaneous so vertical scrolling is never blocked; a
            // decisive horizontal swipe switches tabs.
            .simultaneousGesture(tabSwipe)
            
            collapsibleHeader
                .frame(height: headerHeight)
                .frame(maxWidth: .infinity)
                .animation(.easeInOut(duration: 0.2), value: headerHeight)
        }
        // Opaque, so a profile pushed from a sheet covers what was behind it
        // rather than letting that card's backdrop show through.
        .background(Color.black)
        .ignoresSafeArea(edges: .top)
        // Hidden link that performs the push for the header's team pill.
        .background(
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
        )
        .onAppear {
            viewModel.loadInitialData()
        }
        .onChange(of: viewModel.selectedTab) { _, _ in
            viewModel.loadTabData()
        }
    }
}

// MARK: - Collapsible Header

// MARK: - Collapsible Header

extension PlayerView {
    // The main header view. We use a ZStack to layer the expanding content,
    // the collapsing title, and the tab bar.
    private var collapsibleHeader: some View {
        let fraction = collapseFraction

        return ZStack(alignment: .bottom) {
            // Expanded, the header wears the same surface as the cells; real
            // frosted glass fades in over it as the header collapses and
            // content slides underneath.
            ZStack {
                Color.white.opacity(0.06)

                GlassHeaderBackground(fogProgress: 1)
                    .opacity(1 - fraction)
            }

            // --- Content that is aligned to the BOTTOM of the header ---
            VStack(spacing: 0) {
                Spacer() // Pushes content down
                
                HStack(alignment: .center, spacing: 16) {
                    // FIX: The frame modifier was incorrectly placed on the AsyncImage container.
                    // It needs to be on the Image view within the .success case, as it was originally.
                    AsyncImage(url: URL(string: "https://cdn.nba.com/headshots/nba/latest/1040x760/\(viewModel.playerInfo?.id ?? 0).png")) { phase in
                        switch phase {
                        case .success(let image):
                            image
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                                .frame(width: 60, height: 60)
                                .clipShape(Circle())

                        case .failure:
                            Circle()
                                .fill(Color.red.opacity(0.3))
                                .frame(width: 60, height: 60)
                                .overlay(Image(systemName: "exclamationmark.triangle")
                                    .font(.system(size: 20)))

                        case .empty:
                            Circle()
                                .fill(Color.gray.opacity(0.3))
                                .frame(width: 60, height: 60)
                                .overlay(ProgressView())
                        @unknown default:
                            EmptyView().frame(width: 60, height: 60)
                        }
                    }
                    .padding(.top, 12)

                    VStack(alignment: .leading, spacing: 8) {
                        if let player = viewModel.playerInfo {
                            Text(player.fullName)
                                .font(.system(size: 26, weight: .bold))
                                .foregroundColor(.white)
                                .lineLimit(1)
                                .minimumScaleFactor(0.5)
                                .padding(.top, 12)

                            if fraction > 0.3 {
                                if let team = viewModel.currentTeam {
                                    HStack(spacing: 6) {
                                        Image("\(team.teamAbbreviation)Logo")
                                            .resizable()
                                            .aspectRatio(contentMode: .fit)
                                            .frame(width: 20, height: 20)

                                        Text(team.teamNickname)
                                            .font(.system(size: 14, weight: .medium))
                                            .foregroundColor(.white.opacity(0.9))
                                    }
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(
                                        Capsule()
                                            .fill(Color.white.opacity(0.08))
                                    )
                                    .opacity(fraction)
                                    // A tap gesture (not a button) so a tab
                                    // swipe starting here can't open the team.
                                    .contentShape(Capsule())
                                    .onTapGesture { pushedTeamID = team.teamId }
                                } else {
                                    HStack(spacing: 6) {
                                        Circle()
                                            .fill(Color.gray)
                                            .frame(width: 6, height: 6)

                                        Text("Inactive")
                                            .font(.system(size: 14, weight: .medium))
                                            .foregroundColor(.gray.opacity(0.9))
                                    }
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(
                                        Capsule()
                                            .fill(Color.white.opacity(0.08))
                                    )
                                    .opacity(fraction)
                                }
                            }
                        } else if viewModel.isLoadingOverview {
                        }
                    }
                    Spacer()
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 16)
                .opacity(fraction) // Fades out as the header collapses
                
                // The tab bar is part of this bottom-aligned content
                tabBar
            }
            
            // --- Content that is aligned to the TOP of the header ---
            // 2. Collapsed Title (Fades In)
            if let player = viewModel.playerInfo {
                HStack {
                    Spacer()
                    Text(player.fullName)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(.white)
                    Spacer()
                }
                .padding(.bottom, 48) // Positions it vertically in the top portion
                .opacity(1 - fraction) // Fades in (inverse of the other content)
            }
        }
    }
    
    // Computed property for tab indicator color based on current team
    private var tabIndicatorColor: Color {
        if let team = viewModel.currentTeam {
            return Color("\(team.teamAbbreviation)Color")
        } else {
            return Color("AccentColor")
        }
    }

    // A dedicated view for the tab bar.
    /// A decisive horizontal swipe on the content moves to the neighboring
    /// tab, mirroring the tab-tap animation.
    private var tabSwipe: some Gesture {
        DragGesture(minimumDistance: 20)
            .onEnded { value in
                guard abs(value.translation.width) > abs(value.translation.height) else { return }
                let tabs = PlayerTab.allCases
                guard let current = tabs.firstIndex(of: viewModel.selectedTab) else { return }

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

    /// Single entry point for tab changes (taps and swipes): picks the slide
    /// direction from the tab order, then animates the switch.
    private func selectTab(_ tab: PlayerTab) {
        guard tab != viewModel.selectedTab else { return }
        let tabs = PlayerTab.allCases
        if let from = tabs.firstIndex(of: viewModel.selectedTab),
           let to = tabs.firstIndex(of: tab) {
            slideEdge = to > from ? .trailing : .leading
        }
        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
            viewModel.selectedTab = tab
        }
    }

    private var tabBar: some View {
        HStack(spacing: 28) {
            ForEach(PlayerTab.allCases, id: \.self) { tab in
                // Each tab item is a ZStack to ensure a stable frame.
                ZStack {
                    // The text is vertically centered inside the ZStack by default.
                    Text(tab.title)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundColor(viewModel.selectedTab == tab ? .white : .white.opacity(0.6))
                        .lineLimit(1)
                }
                .frame(height: 48) // FIX 1: Give each item the FULL height of the tab bar.
                .contentShape(Rectangle())
                .onTapGesture {
                    selectTab(tab)
                }
                .overlay(alignment: .bottom) {
                    // FIX 2: Overlay the indicator on the STABLE ZStack frame.
                    // Because the ZStack is 48pt tall, aligning the capsule to its
                    // bottom guarantees it will be at the bottom of the entire header.
                    if viewModel.selectedTab == tab {
                        Capsule()
                            .fill(tabIndicatorColor)
                            .frame(width: 50, height: 3.5)
                            .matchedGeometryEffect(id: "tabIndicator", in: tabAnimation)
                    }
                }
            }
            Spacer()
        }
        .padding(.horizontal, 20)
        .frame(height: 48)
    }
}
// MARK: - Tab Views

struct OverviewTabView: View {
    @ObservedObject var viewModel: PlayerViewModel
    
    var body: some View {
        if viewModel.isLoadingOverview {
            VStack {
                ProgressView("Loading player data...")
                    .progressViewStyle(CircularProgressViewStyle())
                    .padding(.top, 50)
                Spacer()
            }
        } else if let error = viewModel.overviewError {
            VStack {
                Text("Error loading player data")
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
            LazyVStack(spacing: 0) {
                if let currentInjury = viewModel.currentInjury {
                    InjuryStatusCell(injury: currentInjury)
                        .padding(.horizontal, 8)
                        .padding(.top, 16)
                }

                // Details Section - Different for active vs inactive players
                if let info = viewModel.playerInfo {
                    if info.active?.lowercased() == "true" {
                        DetailsCellView(playerInfo: info)
                            .padding(.horizontal, 8)
                            .padding(.top, viewModel.currentInjury == nil ? 0 : 16)
                    } else {
                        InactivePlayerDetailCell(playerInfo: info)
                            .padding(.horizontal, 8)
                            .padding(.top, viewModel.currentInjury == nil ? 0 : 16)
                    }
                }

                if let recentSeason = viewModel.recentSeason {
                    RecentSeasonCell(recentSeason: recentSeason) {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                            viewModel.selectedTab = .season
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.top, 16)
                }

                if let info = viewModel.playerInfo {
                    MorePlayerInfoCell(playerInfo: info, isActive: info.active?.lowercased() == "true")
                        .padding(.horizontal, 8)
                        .padding(.top, 16)
                }

                // Last Five Games Section (only for active players)
                if let info = viewModel.playerInfo,
                   info.active?.lowercased() == "true",
                   !viewModel.lastFiveGames.isEmpty {
                    LastFiveGamesView(games: viewModel.lastFiveGames)
                        .padding(.horizontal, 8)
                        .padding(.top, 16)
                }

                AccoladesCell(awards: viewModel.awards)
                    .padding(.horizontal, 8)
                    .padding(.top, 16)

                Spacer(minLength: 100) // Bottom padding
            }
        }
    }
    
}

// MARK: - Helper Views

// MARK: - Collapsing Logic

extension PlayerView {
    private func updateHeaderHeight(with offset: CGFloat) {
        let scrollUpAmount = -offset
        let proposed = maxHeight - scrollUpAmount
        let clamped = max(minHeight, min(maxHeight, proposed))
        
        if abs(clamped - headerHeight) > 0.5 {
            headerHeight = clamped
        }
    }
    
    private var collapseFraction: CGFloat {
        let range = maxHeight - minHeight
        guard range > 0 else { return 0 }
        let normalized = (headerHeight - minHeight) / range
        return max(0, min(1, normalized))
    }
}
