import SwiftUI

struct GameDetailsSheet: View {
    let game: PlayerSeasonGameLog
    let gameStats: PlayerGameStats?
    /// The game's `6man_rating`, when the payload that opened this card carries
    /// one. Nil leaves the headshot unbadged.
    var rating: Double? = nil
    /// False when the game log was shaped from a career high or a top
    /// performance: those payloads name both teams but not the player's, so
    /// `playerTeamAbbr` is the home side rather than his.
    var knowsPlayerTeam: Bool = true
    let playerPhotoURL: String?
    let playerName: String?
    let onGameDetailsTap: () -> Void
    let onDismiss: () -> Void

    // Tracks how far the sheet has been scrolled, to drive the glass header.
    @State private var scrollOffset: CGFloat = 0

    var body: some View {
        NavigationView {
            ZStack(alignment: .top) {
                // Full-bleed team color fade behind everything, so it also
                // fills the card's rounded corner cutouts and bleeds to the
                // very top of the sheet.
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
                            key: SheetScrollOffsetKey.self,
                            value: geo.frame(in: .named("sheetScroll")).minY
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
                                abbreviation: game.playerTeamAbbr, season: season))
                            .font(.system(size: 16, weight: .semibold))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 20)
                        .padding(.bottom, 12)

                        VStack(spacing: 12) {
                            playerHeadshot

                            if let name = playerName {
                                Text(name)
                                    .font(.system(size: 22, weight: .semibold))
                                    .foregroundColor(.white)
                            }

                            HStack(spacing: 8) {
                                HStack(spacing: 4) {
                                    Image("\(game.playerTeamAbbr ?? "default")Logo")
                                        .resizable()
                                        .aspectRatio(contentMode: .fit)
                                        .frame(width: 20, height: 20)

                                    // Career highs arrive without scores, so
                                    // show the matchup alone in that case.
                                    if let playerScore = game.playerTeamScore,
                                       let opposingScore = game.opposingTeamScore {
                                        HStack(spacing: 3) {
                                            Text("\(playerScore)")
                                                .font(.system(size: 13, weight: .bold))
                                                .foregroundColor(playerTeamWon ? .white : .gray.opacity(0.6))

                                            Text("-")
                                                .font(.system(size: 12, weight: .regular))
                                                .foregroundColor(.gray)

                                            Text("\(opposingScore)")
                                                .font(.system(size: 13, weight: .bold))
                                                .foregroundColor(playerTeamWon ? .gray.opacity(0.6) : .white)
                                        }
                                    } else {
                                        Text("vs")
                                            .font(.system(size: 12, weight: .regular))
                                            .foregroundColor(.gray)
                                    }

                                    Image("\(game.opposingTeamAbbr ?? "default")Logo")
                                        .resizable()
                                        .aspectRatio(contentMode: .fit)
                                        .frame(width: 20, height: 20)
                                }

                                Text("•")
                                    .foregroundColor(.gray)
                                    .font(.system(size: 11))

                                Text(formatGameDate(game.gameDate))
                                    .font(.system(size: 12, weight: .regular))
                                    .foregroundColor(.white.opacity(0.6))
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, 16)

                        statGrid(mainStatRows)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 16)

                        if let shots = gameStats?.shotChart, !shots.isEmpty {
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
                        if let stats = gameStats?.stats, hasAdvancedStats(stats) {
                            Divider()
                                .background(Color.gray.opacity(0.2))
                                .padding(.horizontal, 16)
                                .padding(.top, 12)

                            VStack(alignment: .leading, spacing: 16) {
                                Text("Advanced Stats")
                                    .font(.system(size: 18, weight: .semibold))
                                    .foregroundColor(.white)

                                statGrid(advancedStatRows)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 16)
                        }
                    }
                    .background(cardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                }
                .coordinateSpace(name: "sheetScroll")
                .onPreferenceChange(SheetScrollOffsetKey.self) { value in
                    scrollOffset = value
                }

                scrollGlassHeader
            }
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarHidden(true)
        }
    }

    // MARK: - Sub-views

    /// The player's headshot, wearing the game's rating the same way the
    /// top-rated-player cell badges it.
    private var playerHeadshot: some View {
        ZStack(alignment: .topTrailing) {
            headshotImage

            if let rating {
                PlayerRatingPill(
                    rating: rating,
                    teamAbbr: game.playerTeamAbbr,
                    season: season,
                    fontSize: 12,
                    usesTeamColor: knowsPlayerTeam
                )
                .offset(x: 12, y: -2)
            }
        }
    }

    @ViewBuilder
    private var headshotImage: some View {
        if let photoURL = playerPhotoURL, let url = URL(string: photoURL) {
            AsyncImage(url: url) { image in
                image
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } placeholder: {
                Circle()
                    .fill(Color(.sRGB, red: 58/255, green: 58/255, blue: 62/255))
            }
            .frame(width: 80, height: 80)
            // Headshots are cut out, so they need a solid disc behind
            // them - same grey as the placeholder and empty states.
            .background(Circle().fill(Color(.sRGB, red: 58/255, green: 58/255, blue: 62/255)))
            .clipShape(Circle())
        } else {
            Circle()
                .fill(Color(.sRGB, red: 58/255, green: 58/255, blue: 62/255))
                .frame(width: 80, height: 80)
        }
    }

    // MARK: - Styling (team color + glass header)

    /// Season the game was played in. The id is year * 10 + type, but tolerate a
    /// bare year in case the payload ever changes. Career highs and top
    /// performances arrive without one, so fall back to the game's own date.
    private var season: Int? {
        let raw = Int(game.seasonID)
        if raw > 10_000 { return raw / 10 }
        if raw > 0 { return raw }
        return GameDate.parse(game.gameDate).map { TeamAssets.season(for: $0) }
    }

    /// Team color used for the top fade and the glass header tint.
    private var teamColor: Color {
        Color("\(game.playerTeamAbbr ?? "default")Color")
    }

    /// Team name shown in the collapsed glass header.
    private var teamName: String {
        game.playerTeamNickname ?? game.playerTeamAbbr ?? ""
    }

    /// Which side of the score line is highlighted, matching the box score
    /// sheet's winner/loser treatment.
    private var playerTeamWon: Bool {
        (game.playerTeamScore ?? 0) > (game.opposingTeamScore ?? 0)
    }

    private var topTeamFade: LinearGradient {
        LinearGradient(
            colors: [teamColor.opacity(0.6), .clear],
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
            LinearGradient(
                colors: [teamColor.opacity(0.6), .clear],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 220)
        }
    }

    /// 0 while the player header is visible, ramping to 1 once it scrolls
    /// away — drives the glass header fade-in.
    private var headerProgress: CGFloat {
        let start: CGFloat = 60   // begin fading in after this much scroll
        let end: CGFloat = 110    // fully shown here
        let scrolled = max(0, -scrollOffset)
        return max(0, min(1, (scrolled - start) / (end - start)))
    }

    /// Frosted header that appears on scroll: Liquid Glass on iOS 26+,
    /// blur material below. Shows the player name over the team name.
    private var scrollGlassHeader: some View {
        VStack(spacing: 2) {
            if let name = playerName {
                Text(name)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(.white)
            }
            Text(teamName)
                .font(.system(size: 13, weight: .regular))
                .foregroundColor(.white.opacity(0.7))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(
            ZStack {
                GlassHeaderBackground(fogProgress: 1)
                LinearGradient(
                    colors: [teamColor.opacity(0.35), .clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .ignoresSafeArea(edges: .top)
        )
        .opacity(headerProgress)
        .allowsHitTesting(false)
    }

    // MARK: - Private Properties & Methods

    /// Same twelve tiles, in the same order, as the box score sheet.
    private var mainStatRows: [(label: String, value: String)] {
        guard let stats = gameStats?.stats else { return [] }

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
    }

    /// 4x3 grid of stat tiles, matching the box score sheet.
    private func statGrid(_ stats: [(label: String, value: String)]) -> some View {
        VStack(spacing: 10) {
            ForEach(0..<3) { rowIndex in
                HStack(spacing: 10) {
                    ForEach(0..<4) { colIndex in
                        let index = rowIndex * 4 + colIndex
                        if index < stats.count {
                            let stat = stats[index]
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
    }

    private func formatGameDate(_ dateString: String) -> String {
        GameDate.shortDisplay(dateString)
    }

    private func formatPercentage(_ pct: Double?) -> String {
        guard let pct = pct else { return "0%" }
        return String(format: "%.1f%%", pct * 100)
    }

    private func formatPlusMinus(_ value: Int32?) -> String {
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

    private var advancedStatRows: [(label: String, value: String)] {
        guard let stats = gameStats?.stats else { return [] }
        var rows: [(label: String, value: String)] = []

        if let ts = stats.trueShootingPercentage {
            rows.append(("True Shooting %", formatPercentage(ts)))
        }

        if let usage = stats.usagePercentage {
            rows.append(("Usage %", formatPercentage(usage)))
        }

        if let pie = stats.pie {
            rows.append(("PIE", formatPercentage(pie)))
        }

        if let netRtg = stats.netRating {
            rows.append(("Net Rating", formatRating(netRtg)))
        }

        if let offRtg = stats.offRating {
            rows.append(("Offensive Rating", formatRating(offRtg)))
        }

        if let defRtg = stats.defRating {
            rows.append(("Defensive Rating", formatRating(defRtg)))
        }

        if let pace = stats.pace {
            rows.append(("Pace", formatRating(pace)))
        }

        return rows
    }

    private func formatRating(_ value: Double) -> String {
        String(format: "%.1f", value)
    }
}

// MARK: - Scroll tracking

private struct SheetScrollOffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {}
}

// MARK: - StatRow Component
