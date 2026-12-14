import SwiftUI

struct GameBoxScoreView: View {
    let homePlayers: [PlayerLog]
    let awayPlayers: [PlayerLog]
    let homeTeamName: String
    let awayTeamName: String
    let homeTeamColor: Color
    let awayTeamColor: Color
    let gameId: Int
    let homeTeamAbbr: String
    let awayTeamAbbr: String
    let homeScore: Int
    let awayScore: Int
    let gameDate: String
    let homeTeamId: Int
    let awayTeamId: Int
    /// Season the game belongs to, for era-correct logos and colours.
    var season: Int? = nil

    @Environment(\.openPlayerProfile) private var openPlayerProfile

    @State private var selectedTeam: SelectedTeam = .away
    @State private var isExpanded = false
    @State private var selectedPlayer: PlayerLog?
    @State private var showPlayerSheet = false

    private let statColumns = ["MIN", "PTS", "AST", "REB", "STL", "BLK", "FG", "3PT", "FT"]

    private var displayedPlayers: [PlayerLog] {
        let players = selectedTeam == .home ? homePlayers : awayPlayers
        // Players who didn't dress sort to the bottom.
        let sorted = players.sorted { ($0.min ?? 0) > ($1.min ?? 0) }
        return isExpanded ? sorted : Array(sorted.prefix(5))
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                HStack {
                    Button {
                        withAnimation { selectedTeam = .away }
                    } label: {
                        Text(awayTeamName)
                            .font(.system(size: 15, weight: .medium, design: .rounded))
                            .foregroundColor(selectedTeam == .away ? .white : .gray)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .padding(.horizontal, 8)
                    }
                    Button {
                        withAnimation { selectedTeam = .home }
                    } label: {
                        Text(homeTeamName)
                            .font(.system(size: 15, weight: .medium, design: .rounded))
                            .foregroundColor(selectedTeam == .home ? .white : .gray)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .padding(.horizontal, 8)
                    }
                }
                GeometryReader { geometry in
                    Rectangle()
                        .fill(selectedTeam == .away ? awayTeamColor : homeTeamColor)
                        .frame(width: geometry.size.width / 2, height: 3)
                        .offset(x: selectedTeam == .away ? 0 : geometry.size.width / 2)
                }
                .frame(height: 3)
            }
            .padding(.bottom, 16)

            HStack(spacing: 0) {
                VStack(spacing: 0) {
                    Text("PLAYER")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(.gray)
                        .frame(width: 100)
                        .padding(.vertical, 8)

                    ForEach(displayedPlayers) { player in
                        Button {
                            selectedPlayer = player
                            showPlayerSheet = true
                        } label: {
                            Text(formatPlayerName(player.player_name))
                                .font(.system(size: 14, weight: .medium, design: .rounded))
                                .foregroundColor(.white.opacity(0.9))
                                .frame(width: 100, height: 40)
                        }
                    }
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    VStack(spacing: 0) {
                        HStack(spacing: 0) {
                            ForEach(statColumns, id: \.self) { column in
                                Text(column)
                                    .font(.system(size: 12, weight: .medium, design: .rounded))
                                    .foregroundColor(.gray)
                                    .frame(width: 50)
                                    .padding(.vertical, 8)
                            }
                        }

                        ForEach(displayedPlayers) { p in
                            Button {
                                selectedPlayer = p
                                showPlayerSheet = true
                            } label: {
                                HStack(spacing: 0) {
                                    Text(p.min.map(String.init) ?? "-")
                                        .font(.system(size: 15, weight: .medium, design: .rounded))
                                        .monospacedDigit()
                                        .foregroundColor(.white.opacity(0.9))
                                        .frame(width: 50)
                                    Text("\(p.pts)")
                                        .font(.system(size: 15, weight: .medium, design: .rounded))
                                        .monospacedDigit()
                                        .foregroundColor(.white.opacity(0.9))
                                        .frame(width: 50)
                                    Text("\(p.ast)")
                                        .font(.system(size: 15, weight: .medium, design: .rounded))
                                        .monospacedDigit()
                                        .foregroundColor(.white.opacity(0.9))
                                        .frame(width: 50)
                                    Text("\(p.reb)")
                                        .font(.system(size: 15, weight: .medium, design: .rounded))
                                        .monospacedDigit()
                                        .foregroundColor(.white.opacity(0.9))
                                        .frame(width: 50)
                                    Text("\(p.stl)")
                                        .font(.system(size: 15, weight: .medium, design: .rounded))
                                        .monospacedDigit()
                                        .foregroundColor(.white.opacity(0.9))
                                        .frame(width: 50)
                                    Text("\(p.blk)")
                                        .font(.system(size: 15, weight: .medium, design: .rounded))
                                        .monospacedDigit()
                                        .foregroundColor(.white.opacity(0.9))
                                        .frame(width: 50)
                                    Text("\(p.fgm)-\(p.fga)")
                                        .font(.system(size: 15, weight: .medium, design: .rounded))
                                        .monospacedDigit()
                                        .foregroundColor(.white.opacity(0.9))
                                        .frame(width: 50)
                                    Text("\(p.fg3m)-\(p.fg3a)")
                                        .font(.system(size: 15, weight: .medium, design: .rounded))
                                        .monospacedDigit()
                                        .foregroundColor(.white.opacity(0.9))
                                        .frame(width: 50)
                                    Text("\(p.ftm)-\(p.fta)")
                                        .font(.system(size: 15, weight: .medium, design: .rounded))
                                        .monospacedDigit()
                                        .foregroundColor(.white.opacity(0.9))
                                        .frame(width: 50)
                                }
                                .frame(height: 40)
                            }
                        }
                    }
                }
                // The stat table owns its own horizontal drags, so the game
                // detail tab swipe skips anything starting in here.
                .horizontalScrollRegion(in: "ScrollSpace")
            }

            if (selectedTeam == .home ? homePlayers.count : awayPlayers.count) > 5 {
                Button(isExpanded ? "View Less" : "View More") {
                    withAnimation { isExpanded.toggle() }
                }
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundColor(.gray)
                .padding(.vertical, 12)
            }
        }
        .cellSurface(cornerRadius: 12)
        .sheet(item: $selectedPlayer) { player in
            BoxScorePlayerSheet(
                player: player,
                gameId: gameId,
                homeTeamAbbr: homeTeamAbbr,
                awayTeamAbbr: awayTeamAbbr,
                homeScore: homeScore,
                awayScore: awayScore,
                gameDate: gameDate,
                homeTeamId: homeTeamId,
                awayTeamId: awayTeamId,
                season: season,
                onSelectProfile: { playerID in
                    openPlayerProfile(playerID)
                    selectedPlayer = nil
                },
                onDismiss: {
                    selectedPlayer = nil
                }
            )
        }
    }

    private func formatPlayerName(_ fullName: String) -> String {
        let components = fullName.split(separator: " ")
        guard components.count > 1 else { return fullName }
        return "\(components.first!.prefix(1)). \(components.dropFirst().joined(separator: " "))"
    }
}

enum SelectedTeam: String, CaseIterable, Identifiable {
    case away = "Away"
    case home = "Home"
    var id: String { self.rawValue }
}

// MARK: - BoxScorePlayerSheet

struct BoxScorePlayerSheet: View {
    let player: PlayerLog
    let gameId: Int
    let homeTeamAbbr: String
    let awayTeamAbbr: String
    let homeScore: Int
    let awayScore: Int
    let gameDate: String
    let homeTeamId: Int
    let awayTeamId: Int
    var season: Int? = nil
    /// Hands the player's id to whoever presented this card, so the profile is
    /// pushed on that stack instead of inside the sheet.
    let onSelectProfile: (Int64) -> Void
    let onDismiss: () -> Void

    @StateObject private var viewModel = GameDetailsViewModel()

    // Tracks how far the sheet has been scrolled, to drive the glass header.
    @State private var scrollOffset: CGFloat = 0

    private var playerPhotoURL: String {
        "https://cdn.nba.com/headshots/nba/latest/1040x760/\(player.player_id).png"
    }

    private var playerTeamColor: Color {
        if player.team_id == homeTeamId {
            return Color.team(homeTeamAbbr, season: season)
        } else {
            return Color.team(awayTeamAbbr, season: season)
        }
    }

    private var playerTeamAbbr: String {
        player.team_id == homeTeamId ? homeTeamAbbr : awayTeamAbbr
    }

    var body: some View {
        // No NavigationView: its bar was hidden anyway, and nothing is
        // pushed from here — a profile is pushed by whoever presented
        // this sheet.
        // `.task` needs a view to hang on, so the branches sit in a
        // Group — transparent, unlike the NavigationView it replaces.
        Group {
            if viewModel.isLoading {
                VStack {
                    Spacer()
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: playerTeamColor))
                        .scaleEffect(1.5)
                    Text("Loading player stats...")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.gray)
                        .padding(.top, 16)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color("CellBackground").ignoresSafeArea())
            } else {
                ZStack(alignment: .top) {
                    // Full-bleed team color fade behind everything, so it
                    // also fills the card's rounded corner cutouts and bleeds
                    // to the very top of the sheet.
                    ZStack(alignment: .top) {
                        // One dark surface for the whole sheet - the same colour the
                        // shot chart's court uses, so card, backdrop and court read
                        // as a single continuous panel.
                        Color("CellBackground")
                        topTeamFade.frame(height: 220)
                    }
                    .ignoresSafeArea()

                ScrollView {
                    GeometryReader { geo in
                        Color.clear.preference(
                            key: BoxScoreScrollOffsetKey.self,
                            value: geo.frame(in: .named("boxScoreScroll")).minY
                        )
                    }
                    .frame(height: 0)

                    VStack(spacing: 0) {
                        VStack(spacing: 0) {
                        HStack {
                            Spacer()
                            Button("Done") {
                                onDismiss()
                            }
                            // The team's second colour, which is what reads against
                            // the fade behind it - white only when nothing else does.
                            .foregroundColor(TeamAssets.headerControlColor(
                                abbreviation: player.team_id == homeTeamId ? homeTeamAbbr : awayTeamAbbr,
                                season: season))
                            .font(.system(size: 16, weight: .semibold))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 20)
                        .padding(.bottom, 12)
                    
                        VStack(spacing: 12) {
                            // The headshot and the name open the player's full
                            // profile, on the stack this card was presented from:
                            // a push from inside the sheet lands on top of the card.
                            VStack(spacing: 12) {
                                playerHeadshot

                                Text(player.player_name)
                                    .font(.system(size: 22, weight: .semibold))
                                    .foregroundColor(.white)
                            }
                            .contentShape(Rectangle())
                            .onTapGesture { onSelectProfile(Int64(player.player_id)) }
                        
                            HStack(spacing: 8) {
                                HStack(spacing: 4) {
                                    Image(TeamAssets.logoName(abbreviation: awayTeamAbbr, season: season))
                                        .resizable()
                                        .aspectRatio(contentMode: .fit)
                                        .frame(width: 20, height: 20)

                                    HStack(spacing: 3) {
                                        Text("\(awayScore)")
                                            .font(.system(size: 13, weight: .bold))
                                            .foregroundColor(awayScore > homeScore ? .white : .gray.opacity(0.6))

                                        Text("-")
                                            .font(.system(size: 12, weight: .regular))
                                            .foregroundColor(.gray)

                                        Text("\(homeScore)")
                                            .font(.system(size: 13, weight: .bold))
                                            .foregroundColor(homeScore > awayScore ? .white : .gray.opacity(0.6))
                                    }

                                    Image(TeamAssets.logoName(abbreviation: homeTeamAbbr, season: season))
                                        .resizable()
                                        .aspectRatio(contentMode: .fit)
                                        .frame(width: 20, height: 20)
                                }

                                Text("•")
                                    .foregroundColor(.gray)
                                    .font(.system(size: 11))

                                Text(formatGameDate(gameDate))
                                    .font(.system(size: 12, weight: .regular))
                                    .foregroundColor(.white.opacity(0.6))
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, 16)

                        VStack(spacing: 10) {
                            ForEach(0..<3) { rowIndex in
                                HStack(spacing: 10) {
                                    ForEach(0..<4) { colIndex in
                                        let index = rowIndex * 4 + colIndex
                                        if index < mainStatRows.count {
                                            let stat = mainStatRows[index]
                                            VStack(spacing: 6) {
                                                Text(stat.value)
                                                    .font(.system(size: 20, weight: .bold))
                                                    .foregroundColor(.white)
                                                Text(stat.label)
                                                    .font(.system(size: 11, weight: .medium))
                                                    .foregroundColor(.gray)
                                                    .textCase(.uppercase)
                                            }
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 14)
                                            .background(Color.white.opacity(0.08))
                                            .cornerRadius(10)
                                        }
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 16)

                        if let shots = viewModel.gameStats?.shotChart, !shots.isEmpty {
                            Divider()
                                .background(Color.gray.opacity(0.2))
                                .padding(.horizontal, 16)
                                .padding(.top, 12)

                            VStack(alignment: .center, spacing: 12) {
                                ShotChartView(shots: shots)
                                    .frame(maxWidth: .infinity, alignment: .center)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                        }

                        // Advanced Stats section (inside same cell, under shot chart)
                        if let stats = viewModel.gameStats?.stats, hasAdvancedStats(stats) {
                            Divider()
                                .background(Color.gray.opacity(0.2))
                                .padding(.horizontal, 16)
                                .padding(.top, 12)

                            VStack(alignment: .leading, spacing: 16) {
                                Text("Advanced Stats")
                                    .font(.system(size: 18, weight: .semibold))
                                    .foregroundColor(.white)

                                let advStats = advancedStatRows(stats)
                                VStack(spacing: 10) {
                                    ForEach(0..<3) { rowIndex in
                                        HStack(spacing: 10) {
                                            ForEach(0..<4) { colIndex in
                                                let index = rowIndex * 4 + colIndex
                                                if index < advStats.count {
                                                    let stat = advStats[index]
                                                    VStack(spacing: 6) {
                                                        Text(stat.value)
                                                            .font(.system(size: 20, weight: .bold))
                                                            .foregroundColor(.white)
                                                        Text(stat.label)
                                                            .font(.system(size: 11, weight: .medium))
                                                            .foregroundColor(.gray)
                                                            .textCase(.uppercase)
                                                            .lineLimit(1)
                                                            .minimumScaleFactor(0.8)
                                                    }
                                                    .frame(maxWidth: .infinity)
                                                    .padding(.vertical, 14)
                                                    .background(Color.white.opacity(0.08))
                                                    .cornerRadius(10)
                                                } else {
                                                    Color.clear
                                                        .frame(maxWidth: .infinity)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.top, 12)
                            .padding(.bottom, 16)
                        }
                    }
                    .background(cardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                }
                .coordinateSpace(name: "boxScoreScroll")
                .onPreferenceChange(BoxScoreScrollOffsetKey.self) { value in
                    scrollOffset = value
                }

                scrollGlassHeader
                }
            }
        }
        .task {
            await viewModel.fetchGameStats(
                playerId: Int64(player.player_id),
                season: "", // We don't need season for this API call
                gameId: Int64(gameId)
            )
        }
    }

    // MARK: - Sub-views

    /// The headshot, wearing the game's rating the way the top-rated-player
    /// cell badges it — whatever was tapped to get here showed the same number.
    private var playerHeadshot: some View {
        ZStack(alignment: .topTrailing) {
            headshotImage

            if let rating = player.sixManRating {
                PlayerRatingPill(
                    rating: rating,
                    teamID: Int64(player.team_id),
                    season: season,
                    fontSize: 12
                )
                .offset(x: 12, y: -2)
            }
        }
    }

    private var headshotImage: some View {
        AsyncImage(url: URL(string: playerPhotoURL)) { image in
            image
                .resizable()
                .aspectRatio(contentMode: .fill)
        } placeholder: {
            Circle()
                .fill(Color(.sRGB, red: 58/255, green: 58/255, blue: 62/255))
        }
        .frame(width: 80, height: 80)
        // Headshots are cut out, so they need a solid disc behind them - same
        // grey as the placeholder and empty states.
        .background(Circle().fill(Color(.sRGB, red: 58/255, green: 58/255, blue: 62/255)))
        .clipShape(Circle())
    }

    // MARK: - Styling (team color + glass header)

    /// The team color → transparent fade used for both the sheet background
    /// and the card, so they line up seamlessly.
    private var topTeamFade: LinearGradient {
        LinearGradient(
            colors: [playerTeamColor.opacity(0.6), .clear],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    /// Card background: the team color fades from the top into the sheet's own
    /// surface. The base is deliberately the same recipe as the backdrop behind
    /// the sheet, so an overscroll bounce exposes an identical colour instead of
    /// a seam.
    private var cardBackground: some View {
        ZStack(alignment: .top) {
            Color("CellBackground")
            topTeamFade.frame(height: 180)
        }
    }

    /// 0 while the player header is visible, ramping to 1 once it scrolls
    /// away — drives the glass header fade-in.
    private var headerProgress: CGFloat {
        let start: CGFloat = 90    // begin fading in after this much scroll
        let end: CGFloat = 150     // fully shown here
        let scrolled = max(0, -scrollOffset)
        return max(0, min(1, (scrolled - start) / (end - start)))
    }

    /// Frosted header that appears on scroll: Liquid Glass on iOS 26+,
    /// blur material below. Shows the player name over the team.
    private var scrollGlassHeader: some View {
        VStack(spacing: 2) {
            Text(player.player_name)
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(.white)
            Text(playerTeamAbbr)
                .font(.system(size: 13, weight: .regular))
                .foregroundColor(.white.opacity(0.7))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(
            ZStack {
                GlassHeaderBackground(fogProgress: 1)
                LinearGradient(
                    colors: [playerTeamColor.opacity(0.35), .clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .ignoresSafeArea(edges: .top)
        )
        .opacity(headerProgress)
        .allowsHitTesting(false)
    }

    // MARK: - Private Properties

    private var mainStatRows: [(label: String, value: String)] {
        // Use fetched stats if available, otherwise fall back to PlayerLog data
        if let stats = viewModel.gameStats?.stats {
            return [
                ("min", "\(stats.min ?? 0)"),
                ("pts", "\(stats.pts ?? 0)"),
                ("reb", "\(stats.reb ?? 0)"),
                ("ast", "\(stats.ast ?? 0)"),
                ("+/-", formatPlusMinus(stats.plusMinus)),
                ("stl", "\(stats.stl ?? 0)"),
                ("blk", "\(stats.blk ?? 0)"),
                ("to", "\(stats.tov ?? 0)"),
                ("fg", "\(stats.fgm ?? 0)-\(stats.fga ?? 0)"),
                ("3pt", "\(stats.fg3m ?? 0)-\(stats.fg3a ?? 0)"),
                ("ft", "\(stats.ftm ?? 0)-\(stats.fta ?? 0)"),
                ("pf", "\(stats.pf ?? 0)")
            ]
        } else {
            return [
                ("min", player.min.map(String.init) ?? "-"),
                ("pts", "\(player.pts)"),
                ("reb", "\(player.reb)"),
                ("ast", "\(player.ast)"),
                ("+/-", formatPlusMinus(player.plus_minus)),
                ("stl", "\(player.stl)"),
                ("blk", "\(player.blk)"),
                ("to", "\(player.tov)"),
                ("fg", "\(player.fgm)-\(player.fga)"),
                ("3pt", "\(player.fg3m)-\(player.fg3a)"),
                ("ft", "\(player.ftm)-\(player.fta)"),
                ("pf", "\(player.pf)")
            ]
        }
    }

    private func formatPercentage(_ pct: Double?) -> String {
        guard let pct = pct else { return "0%" }
        return String(format: "%.1f%%", pct * 100)
    }

    private func formatPercentage(_ pct: Double) -> String {
        String(format: "%.1f%%", pct * 100)
    }

    private func formatPlusMinus(_ value: Int32?) -> String {
        guard let value = value else { return "" }
        if value > 0 {
            return "+\(value)"
        }
        return "\(value)"
    }

    private func formatPlusMinus(_ value: Int?) -> String {
        guard let value = value else { return "" }
        if value > 0 {
            return "+\(value)"
        }
        return "\(value)"
    }

    // MARK: - Advanced Stats Helpers

    private func hasAdvancedStats(_ stats: PlayerGameStatsStandard) -> Bool {
        return stats.trueShootingPercentage != nil ||
               stats.usagePercentage != nil ||
               stats.pie != nil ||
               stats.netRating != nil ||
               stats.offRating != nil ||
               stats.defRating != nil ||
               stats.pace != nil
    }

    private func advancedStatRows(_ stats: PlayerGameStatsStandard) -> [(label: String, value: String)] {
        var rows: [(label: String, value: String)] = []

        if let ts = stats.trueShootingPercentage {
            rows.append(("TS%", formatPercentage(ts)))
        }

        if let usage = stats.usagePercentage {
            rows.append(("USG%", formatPercentage(usage)))
        }

        if let pie = stats.pie {
            rows.append(("PIE", formatPercentage(pie)))
        }

        if let netRtg = stats.netRating {
            rows.append(("Net Rtg", formatRating(netRtg)))
        }

        if let offRtg = stats.offRating {
            rows.append(("Off Rtg", formatRating(offRtg)))
        }

        if let defRtg = stats.defRating {
            rows.append(("Def Rtg", formatRating(defRtg)))
        }

        if let pace = stats.pace {
            rows.append(("Pace", formatRating(pace)))
        }

        return rows
    }

    private func formatRating(_ value: Double) -> String {
        String(format: "%.1f", value)
    }

    private func formatGameDate(_ dateString: String) -> String {
        let formatter = DateFormatter()

        let formats = [
            "EEE, MMM d, yyyy",         // Tue, Oct 31, 2000
            "EEEE, MMMM d, yyyy",       // Saturday, December 19, 2024
            "yyyy-MM-dd'T'HH:mm:ss'Z'", // ISO format
            "yyyy-MM-dd"                // Simple date format
        ]

        for format in formats {
            formatter.dateFormat = format
            if let date = formatter.date(from: dateString) {
                let displayFormatter = DateFormatter()
                displayFormatter.dateFormat = "MM/dd/yyyy"
                return displayFormatter.string(from: date)
            }
        }

        // If no format matches, return original string
        return dateString
    }
}

// MARK: - Scroll tracking

private struct BoxScoreScrollOffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {}
}
