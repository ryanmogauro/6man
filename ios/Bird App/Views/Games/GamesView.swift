import Foundation
import SwiftUI
import Combine
import UIKit

// MARK: - Player Search Models

struct PlayerSearchResult: Codable, Identifiable {
    let id: Int64
    let fullName: String

    enum CodingKeys: String, CodingKey {
        case id = "player_id"
        case fullName = "full_name"
    }
}

// MARK: - Player Search ViewModel

@MainActor
class PlayerSearchViewModel: ObservableObject {
    @Published var searchQuery: String = ""
    @Published var searchResults: [PlayerSearchResult] = []
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?

    private var searchTask: Task<Void, Never>?
    private var cancellables = Set<AnyCancellable>()

    init() {
        // Debounce search query to avoid making too many API calls
        $searchQuery
            .debounce(for: .milliseconds(300), scheduler: RunLoop.main)
            .removeDuplicates()
            .sink { [weak self] query in
                self?.performSearch(query: query)
            }
            .store(in: &cancellables)
    }

    private func performSearch(query: String) {
        searchTask?.cancel()

        guard !query.trimmingCharacters(in: .whitespaces).isEmpty else {
            searchResults = []
            errorMessage = nil
            return
        }

        isLoading = true
        errorMessage = nil

        searchTask = Task {
            do {
                let response = try await APIService.shared.searchPlayers(query: query)

                guard !Task.isCancelled else { return }

                searchResults = response
                isLoading = false
            } catch {
                guard !Task.isCancelled else { return }

                errorMessage = "Failed to search players: \(error.localizedDescription)"
                searchResults = []
                isLoading = false
            }
        }
    }

    func clearSearch() {
        searchQuery = ""
        searchResults = []
        errorMessage = nil
    }
}

struct GamesView: View {
    @StateObject private var viewModel = GamesViewModel()
    @State private var showingDatePicker = false
    @State private var showingPlayerSearch = false
    @State private var selectedPlayerID: Int64?
    @State private var tempSelectedDate: Date = GameDate.current
    @State private var lastConfirmedDate: Date = GameDate.current
    /// Edge the incoming day's games slide in from.
    @State private var slideEdge: Edge = .trailing
    /// Set by a row tap; drives the hidden NavigationLink below.
    @State private var pushedGame: GameGeneral?
    /// 0 = header fully transparent, 1 = cloudy glass. Driven by scroll.
    @State private var headerFog: CGFloat = 0
    @State private var showsLoadingBar = false
    @Environment(\.scenePhase) private var scenePhase

    private var selectedDateID: String {
        GameDate.dayID(viewModel.selectedDate)
    }

    var body: some View {
        NavigationView {
            ZStack {
                mainContent
                    .onAppear {
                        viewModel.fetchGames()
                    }
                    .safeAreaInset(edge: .top, spacing: 0) {
                        navigationHeader
                    }
                    .navigationBarHidden(true)
            }
            .background(
                NavigationLink(
                    isActive: Binding(
                        get: { pushedGame != nil },
                        set: { if !$0 { pushedGame = nil } }
                    )
                ) {
                    if let game = pushedGame {
                        GameDetailView(
                            gameID: game.id,
                            homeTeamID: game.homeTeamId,
                            awayTeamID: game.awayTeamId,
                            status: game.status,
                            clock: game.clock,
                            network: game.network,
                            homeScore: Int(game.homeScore ?? 0),
                            awayScore: Int(game.awayScore ?? 0),
                            homeTeamName: game.homeTeamNickname,
                            awayTeamName: game.awayTeamNickname,
                            homeTeamAbbr: game.homeTeamAbbr,
                            awayTeamAbbr: game.awayTeamAbbr,
                            homeTeamRecord: game.homeTeamRecord,
                            awayTeamRecord: game.awayTeamRecord,
                            gameDate: game.gameDate,
                            gameDescription: game.description,
                            seriesScoreText: game.seriesScoreText,
                            season: game.seasonId / 10
                        )
                    }
                } label: {
                    EmptyView()
                }
                .hidden()
            )
            .sheet(isPresented: $showingDatePicker) {
                VStack(spacing: 0) {
                    RoundedRectangle(cornerRadius: 2.5)
                        .fill(Color.gray.opacity(0.5))
                        .frame(width: 40, height: 5)
                        .padding(.top, 12)

                    Text("Select Date")
                        .font(.system(size: 18, weight: .semibold, design: .rounded))
                        .foregroundColor(.white)
                        .padding(.top, 16)
                        .padding(.bottom, 20)

                    DatePicker(
                        "",
                        selection: $tempSelectedDate,
                        displayedComponents: [.date]
                    )
                    .datePickerStyle(GraphicalDatePickerStyle())
                    .tint(Color("AccentColor"))
                    .accentColor(Color("AccentColor"))
                    .padding(.horizontal, 20)
                    .colorScheme(.dark)

                    Spacer()

                    HStack {
                        Spacer()
                        Button(action: {
                            viewModel.selectedDate = GameDate.fromDeviceDay(tempSelectedDate)
                            showingDatePicker = false
                        }) {
                            Text("Done")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundColor(Color("AccentColor"))
                        }
                        .buttonStyle(PlainButtonStyle())
                        .padding(.trailing, 20)
                        .padding(.bottom, 20)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color("CellBackground"))
                .presentationDetents([.medium])
                .presentationDragIndicator(.hidden)
            }
            .sheet(isPresented: $showingPlayerSearch) {
                PlayerSearchView(selectedPlayerID: $selectedPlayerID)
            }
            .background(
                NavigationLink(
                    destination: selectedPlayerID.map { PlayerView(playerID: $0) },
                    isActive: Binding(
                        get: { selectedPlayerID != nil },
                        set: { if !$0 { selectedPlayerID = nil } }
                    )
                ) {
                    EmptyView()
                }
                .hidden()
            )
        }
        .navigationViewStyle(StackNavigationViewStyle())
        .background(Color.black)
        .preferredColorScheme(.dark)
    }

    // MARK: - Extracted Views

    private var mainContent: some View {
        VStack(spacing: 0) {
            slateForSelectedDate
                .id(selectedDateID)
                .transition(.asymmetric(
                    insertion: .move(edge: slideEdge).combined(with: .opacity),
                    removal: .move(edge: slideEdge == .trailing ? .leading : .trailing).combined(with: .opacity)
                ))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .top) {
            if showsLoadingBar {
                SweepLoadingBar()
                    .transition(.opacity)
            }
        }
        .task(id: viewModel.isLoading) {
            guard viewModel.isLoading else {
                withAnimation(.easeOut(duration: 0.18)) { showsLoadingBar = false }
                return
            }
            try? await Task.sleep(nanoseconds: 250_000_000)
            guard !Task.isCancelled, viewModel.isLoading else { return }
            withAnimation(.easeIn(duration: 0.18)) { showsLoadingBar = true }
        }
        .contentShape(Rectangle())
        .simultaneousGesture(dateSwipe)
        .onChange(of: viewModel.selectedDate) { _, _ in
            headerFog = 0
        }
    }

    @ViewBuilder
    private var slateForSelectedDate: some View {
        VStack(spacing: 0) {
            if !viewModel.isSelectedDateSettled {
                Color.clear
            } else if let error = viewModel.errorMessage {
                Spacer()
                Text("Error: \(error)")
                    .foregroundColor(.red)
                    .multilineTextAlignment(.center)
                    .padding()
                Spacer()
            } else if viewModel.games.isEmpty {
                Spacer()
                VStack(spacing: 4) {
                    Text("No games on this date")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.gray.opacity(0.8))
                    Text("(\(GameDate.mediumDisplay(viewModel.selectedDate)))")
                        .font(.system(size: 14, weight: .regular))
                        .foregroundColor(.gray.opacity(0.6))
                }
                .padding()
                Spacer()
            } else {
                gamesListView
            }
        }
    }

    /// Ramps the header from clear to cloudy over the first 40pt of travel.
    private func updateHeaderFog(with offset: CGFloat) {
        let progress = max(0, min(1, -offset / 40))
        if abs(progress - headerFog) > 0.01 {
            headerFog = progress
        }
    }

    /// A decisive horizontal swipe on the slate moves one day.
    private var dateSwipe: some Gesture {
        DragGesture(minimumDistance: 20)
            .onEnded { value in
                guard abs(value.translation.width) > abs(value.translation.height) else { return }

                if value.velocity.width < -100 || value.translation.width < -80 {
                    shiftDate(by: 1)
                } else if value.velocity.width > 100 || value.translation.width > 80 {
                    shiftDate(by: -1)
                }
            }
    }

    private func shiftDate(by days: Int) {
        let newDate = GameDate.adding(days: days, to: viewModel.selectedDate)

        slideEdge = days > 0 ? .trailing : .leading
        withAnimation(.easeInOut(duration: 0.25)) {
            viewModel.selectedDate = newDate
        }
    }

    private var gamesListView: some View {
        ScrollView {
            GeometryReader { geo in
                Color.clear.onChange(of: geo.frame(in: .named("gamesScroll")).minY) { _, y in
                    updateHeaderFog(with: y)
                }
            }
            .frame(height: 0)

            LazyVStack(spacing: 10) {
                VStack(spacing: 10) {
                    ForEach(viewModel.games) { game in
                        GameCell(
                            game: game,
                            isRecentlyUpdated: viewModel.recentlyUpdatedIDs.contains(game.id)
                        )
                        .id(game.id)
                        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .onTapGesture { pushedGame = game }
                    }
                }
            }
            .padding(.horizontal, 8)
            .padding(.top, 20)
            .padding(.bottom, 20)
        }
        .coordinateSpace(name: "gamesScroll")
        .refreshable {
            viewModel.fetchGames(forceRefresh: true, userInitiated: true)
        }
    }

    private var navigationHeader: some View {
        VStack(spacing: 0) {
            customNavigationBar
            dateScrollerView
        }
        .background(
            GlassHeaderBackground(fogProgress: 1)
                .opacity(headerFog)
                .ignoresSafeArea(edges: .top)
        )
    }

    private var customNavigationBar: some View {
        HStack {
            Image("6manWordmark")
                .resizable()
                .scaledToFit()
                .frame(height: 40)

            Spacer()

            HStack(spacing: 4) {
                Button(action: {
                    showingPlayerSearch = true
                }) {
                    headerIcon("magnifyingglass")
                }

                Button(action: {
                    tempSelectedDate = viewModel.selectedDate
                    lastConfirmedDate = viewModel.selectedDate
                    showingDatePicker.toggle()
                }) {
                    headerIcon("calendar")
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .glassSurface(in: Capsule())
        }
        .padding(.horizontal)
        .padding(.vertical, 12)
    }

    private func headerIcon(_ systemName: String) -> some View {
        Image(systemName: systemName)
            .font(.system(size: 17, weight: .semibold))
            .foregroundColor(.white)
            .frame(width: 36, height: 36)
            .contentShape(Rectangle())
    }

    private var dateScrollerView: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 16) {
                    ForEach(generateDateList(), id: \.gameDayID) { date in
                        DateButton(
                            date: date,
                            isSelected: GameDate.isSameDay(viewModel.selectedDate, date),
                            label: GameDate.label(for: date)
                        ) {
                            withAnimation(.easeInOut(duration: 0.3)) {
                                viewModel.selectedDate = date
                            }
                        }
                    }
                }
                .padding(.horizontal)
            }
            .padding(.top, 8)
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    withAnimation(.easeInOut(duration: 0.3)) {
                        proxy.scrollTo(selectedDateID, anchor: .center)
                    }
                }
            }
            .onChange(of: viewModel.selectedDate) { newDate in
                withAnimation(.easeInOut(duration: 0.3)) {
                    proxy.scrollTo(GameDate.dayID(viewModel.selectedDate), anchor: .center)
                }
            }
        }
    }

    // MARK: - Helper Functions
    private func generateDateList() -> [Date] {
        (-3...3).map { GameDate.adding(days: $0, to: viewModel.selectedDate) }
    }
}

// ============================================================================
// MARK: - Date+Extensions.swift
// ============================================================================

import Foundation

extension Date {
    /// Per-day identity for `ForEach`, on the league's calendar.
    var gameDayID: String { GameDate.dayID(self) }
}

// MARK: - Player Search View

struct PlayerSearchView: View {
    @StateObject private var viewModel = PlayerSearchViewModel()
    @Environment(\.dismiss) var dismiss
    @Binding var selectedPlayerID: Int64?

    @FocusState private var searchFocused: Bool

    // Shared leading margin so the title, content, and search bar line up.
    private let margin: CGFloat = 20
    private let avatarSize: CGFloat = 50

    private let trending = [
        "LeBron James", "Stephen Curry", "Giannis Antetokounmpo",
        "Luka Doncic", "Victor Wembanyama", "Jayson Tatum", "Nikola Jokic"
    ]

    var body: some View {
        ZStack {
            Color("BackgroundColor").ignoresSafeArea()

            VStack(spacing: 0) {
                title
                content
                searchBar
            }
        }
        .preferredColorScheme(.dark)
        .onAppear { searchFocused = true }
    }

    // MARK: - Title

    private var title: some View {
        HStack {
            Text("Search")
                .font(.system(size: 34, weight: .bold))
                .foregroundStyle(.primary)
            Spacer()
        }
        .padding(.horizontal, margin)
        .padding(.top, 12)
        .padding(.bottom, 18)
    }

    // MARK: - Content states

    @ViewBuilder
    private var content: some View {
        if viewModel.searchQuery.isEmpty {
            trendingSection
        } else if viewModel.isLoading {
            loadingState
        } else if let error = viewModel.errorMessage {
            stateView(
                icon: "wifi.exclamationmark",
                tint: .orange,
                title: "Couldn’t Load Results",
                message: error
            )
        } else if viewModel.searchResults.isEmpty {
            stateView(
                icon: "magnifyingglass",
                tint: .secondary,
                title: "No Players Found",
                message: "No results for “\(viewModel.searchQuery)”. Try a different name."
            )
        } else {
            resultsList
        }
    }

    private var trendingSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Trending")
                .font(.system(size: 13, weight: .semibold))
                .textCase(.uppercase)
                .foregroundStyle(.secondary)

            FlowLayout(spacing: 10) {
                ForEach(trending, id: \.self) { name in
                    Button {
                        viewModel.searchQuery = name
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: "chart.line.uptrend.xyaxis")
                                .font(.system(size: 12, weight: .bold))
                            Text(name)
                                .font(.system(size: 15, weight: .medium))
                        }
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .glassSurface(in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.horizontal, margin)
    }

    private func stateView(
        icon: String,
        tint: Color,
        title: String,
        message: String
    ) -> some View {
        VStack(spacing: 18) {
            Image(systemName: icon)
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 84, height: 84)
                .glassSurface(in: Circle())

            VStack(spacing: 6) {
                Text(title)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.primary)
                Text(message)
                    .font(.system(size: 15))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(2)
            }
        }
        .padding(.horizontal, 44)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var loadingState: some View {
        VStack(spacing: 16) {
            ProgressView()
                .controlSize(.large)
                .tint(Color("AccentColor"))
            Text("Searching…")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var resultsList: some View {
        List {
            ForEach(viewModel.searchResults) { player in
                Button {
                    select(player)
                } label: {
                    PlayerSearchResultRow(player: player, avatarSize: avatarSize)
                }
                .buttonStyle(.plain)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 6, leading: margin, bottom: 6, trailing: margin))
                .listRowSeparatorTint(Color.white.opacity(0.07))
                .alignmentGuide(.listRowSeparatorLeading) { _ in
                    margin + avatarSize + 14
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .scrollIndicators(.hidden)
    }

    // MARK: - Bottom search bar (thumb-reachable, floats above the keyboard)

    private var searchBar: some View {
        HStack(spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.secondary)

                TextField("Search", text: $viewModel.searchQuery)
                    .textFieldStyle(.plain)
                    .font(.system(size: 17))
                    .focused($searchFocused)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.words)
                    .submitLabel(.search)
            }
            .padding(.horizontal, 16)
            .frame(height: 52)
            .glassSurface(in: Capsule())

            Button {
                if viewModel.searchQuery.isEmpty {
                    dismiss()
                } else {
                    viewModel.clearSearch()
                    searchFocused = true
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 52, height: 52)
                    .glassSurface(in: Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, margin)
        .padding(.top, 8)
        .padding(.bottom, 6)
    }

    // MARK: - Actions

    private func select(_ player: PlayerSearchResult) {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        selectedPlayerID = player.id
        dismiss()
    }
}

// MARK: - Result row

struct PlayerSearchResultRow: View {
    let player: PlayerSearchResult
    var avatarSize: CGFloat = 50

    var body: some View {
        HStack(spacing: 14) {
            avatar

            Text(player.fullName)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.primary)
                .lineLimit(1)

            Spacer(minLength: 8)

            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }

    private var avatar: some View {
        AsyncImage(
            url: URL(string: "https://cdn.nba.com/headshots/nba/latest/1040x760/\(player.id).png")
        ) { phase in
            switch phase {
            case .success(let image):
                image
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            case .failure, .empty:
                ZStack {
                    Color.gray.opacity(0.22)
                    Image(systemName: "person.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(.secondary)
                }
            @unknown default:
                Color.gray.opacity(0.22)
            }
        }
        .frame(width: avatarSize, height: avatarSize)
        .background(Color("CellBackground"))
        .clipShape(Circle())
        .overlay(Circle().stroke(Color.white.opacity(0.12), lineWidth: 1))
    }
}

// MARK: - Flow layout for wrapping pills

/// A simple wrapping layout: subviews left-to-right, wrapping when they run out of room.
struct FlowLayout: Layout {
    var spacing: CGFloat = 10

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > maxWidth && x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: maxWidth, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX && x > bounds.minX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), anchor: .topLeading, proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

// MARK: - Date Button
struct DateButton: View {
    let date: Date
    let isSelected: Bool
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundColor(isSelected ? .white : .gray)
                .animation(.easeInOut(duration: 0.3), value: isSelected)
                .padding(.top, 6)
                .padding(.bottom, 10)
                .frame(width: 80)
                .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
    }
}
