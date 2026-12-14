import SwiftUI

private extension Color {
}

struct GameLineupView: View {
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

    @Environment(\.openPlayerProfile) private var openPlayerProfile

    @State private var lineup: [LineupPlayer] = []
    @State private var isLoading = false
    @State private var loadFailed = false
    @State private var selectedPlayer: PlayerLog?

    var body: some View {
        VStack(spacing: 16) {
            if showsLineupCourt {
                if isLoading {
                    ProgressView()
                        .padding()

                } else if lineup.isEmpty {
                    lineupEmptyState

                } else {
                    LineupCourtView(
                        lineup: lineup,
                        homeTeamId: homeTeamId,
                        awayTeamId: awayTeamId
                    )
                }

                if isLive {
                    benchOutAndKey
                }

            } else if isLoadingLogs && playerLogs.isEmpty {
                ProgressView()
                    .padding()

            } else {
                FinalLineupView(
                    homeStarters: starters(forTeam: homeTeamId),
                    awayStarters: starters(forTeam: awayTeamId),
                    homeTeamAbbr: homeTeamAbbr,
                    awayTeamAbbr: awayTeamAbbr,
                    onSelectPlayer: { selectedPlayer = $0 }
                )

                benchOutAndKey
            }
        }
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
                onSelectProfile: { playerID in
                    openPlayerProfile(playerID)
                    selectedPlayer = nil
                },
                onDismiss: {
                    selectedPlayer = nil
                }
            )
        }
        .task {
            if showsLineupCourt {
                await fetchLineup()
            }
        }
    }

    private var isUpcoming: Bool { gameStatus == "Upcoming" }

    private var isLive: Bool {
        let status = gameStatus.lowercased()
        return status.contains("live") || status.contains("progress")
    }

    private var showsLineupCourt: Bool { isUpcoming || isLive }

    @ViewBuilder
    private var lineupEmptyState: some View {
        VStack(spacing: 6) {
            Text("No lineup information at this time")
                .font(.system(size: 17, weight: .medium))
                .foregroundColor(.gray)
                .multilineTextAlignment(.center)

            if !loadFailed {
                Text(isUpcoming ? "Starting fives are posted closer to tip-off."
                                : "Lineups appear once they're announced.")
                    .font(.system(size: 13))
                    .foregroundColor(.gray.opacity(0.7))
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.vertical, 40)
        .padding(.horizontal, 32)
    }

    @ViewBuilder
    private var benchOutAndKey: some View {
        BenchCellView(
            homeBench: bench(forTeam: homeTeamId),
            awayBench: bench(forTeam: awayTeamId),
            homeTeamAbbr: homeTeamAbbr,
            awayTeamAbbr: awayTeamAbbr,
            onSelectPlayer: { selectedPlayer = $0 }
        )

        OutCellView(
            homeOut: out(from: homeInactives),
            awayOut: out(from: awayInactives),
            homeTeamAbbr: homeTeamAbbr,
            awayTeamAbbr: awayTeamAbbr
        )

        LineupKeyView(
            showsRating: showsRating,
            showsDidNotPlay: showsDidNotPlay,
            showsInjury: showsInjury
        )
    }

    private func starters(forTeam teamId: Int) -> [StarterEntry] {
        playerLogs
            .filter { $0.team_id == teamId && $0.is_starter == true }
            .map(StarterEntry.init)
    }

    private func inactives(forTeam teamId: Int) -> [InactivePlayer] {
        teamId == homeTeamId ? homeInactives : awayInactives
    }

    /// A line with no minutes - null or zero - is a did-not-play, and those are left to the inactive list.
    private func bench(forTeam teamId: Int) -> [BenchEntry] {
        let didNotPlay = inactives(forTeam: teamId)
            .filter { $0.parsedStatus == .didNotPlay }
        let didNotPlayIDs = Set(didNotPlay.map(\.playerId))

        let played = playerLogs
            .filter {
                $0.team_id == teamId
                    && $0.is_starter != true
                    && ($0.min ?? 0) > 0
                    && !didNotPlayIDs.contains($0.player_id)
            }
            .sorted {
                ($0.min ?? 0) != ($1.min ?? 0)
                    ? ($0.min ?? 0) > ($1.min ?? 0)
                    : $0.player_name < $1.player_name
            }
            .map(BenchEntry.init(log:))

        return played + didNotPlay.map(BenchEntry.init(inactive:))
    }

    /// A dressed player who never got in is bench, not out: "Did Not Play" against "Did Not Dress".
    private func out(from inactives: [InactivePlayer]) -> [InactivePlayer] {
        inactives.filter { $0.parsedStatus != .didNotPlay }
    }

    private var showsRating: Bool {
        playerLogs.contains { $0.sixManRating != nil }
    }

    private var showsDidNotPlay: Bool {
        (homeInactives + awayInactives).contains { $0.parsedStatus == .didNotPlay }
    }

    private var showsInjury: Bool {
        out(from: homeInactives + awayInactives).contains { $0.reason == "injury" }
    }

    private func fetchLineup() async {
        isLoading = true;  loadFailed = false
        defer { isLoading = false }

        do {
            lineup = try await APIService.shared.fetchUpcomingLineup(gameId: gameId)
            Log.debug(.games, "Loaded \(lineup.count) lineup players")
        } catch {
            loadFailed = true
            Log.error(.games, "Failed to load lineup: \(error.localizedDescription)")
        }
    }
}

struct LineupCourtView: View {
    let lineup: [LineupPlayer]
    let homeTeamId: Int
    let awayTeamId: Int

    private var homePlayers: [LineupPlayer] {
        lineup.filter { $0.teamId == homeTeamId }
    }

    private var awayPlayers: [LineupPlayer] {
        lineup.filter { $0.teamId == awayTeamId }
    }

    var body: some View {
        VStack(spacing: 0) {
            Text("Expected Starters")
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 16)

            GeometryReader { geo in
                let availableWidth = geo.size.width
                let scale = availableWidth / 50.0
                let courtWidth = 50.0 * scale
                let courtLength = 94.0 * scale

                ZStack {
                    FullCourtView(scale: scale, showHoop: false)

                    ForEach(homePlayers) { player in
                        PlayerMarker(player: player, isHome: true)
                            .position(positionForPlayer(player, isHome: true, courtWidth: courtWidth, courtLength: courtLength))
                    }

                    ForEach(awayPlayers) { player in
                        PlayerMarker(player: player, isHome: false)
                            .position(positionForPlayer(player, isHome: false, courtWidth: courtWidth, courtLength: courtLength))
                    }
                }
                .frame(width: courtWidth, height: courtLength)
            }
            .aspectRatio(50.0 / 94.0, contentMode: .fit)
        }
        .cellSurface(cornerRadius: 12)
    }

    private func positionForPlayer(_ player: LineupPlayer, isHome: Bool, courtWidth: CGFloat, courtLength: CGFloat) -> CGPoint {
        let centerX = courtWidth / 2

        let baseY: CGFloat = isHome ? courtLength * 0.78 : courtLength * 0.22

        switch player.position {
        case "PG":
            let yOffset: CGFloat = isHome ? -courtLength * 0.135 : courtLength * 0.135
            return CGPoint(x: centerX - courtWidth * 0.18, y: baseY + yOffset)

        case "SG":
            let yOffset: CGFloat = isHome ? -courtLength * 0.135 : courtLength * 0.135
            return CGPoint(x: centerX + courtWidth * 0.18, y: baseY + yOffset)

        case "SF":
            let yOffset: CGFloat = isHome ? courtLength * 0.06 : -courtLength * 0.06
            return CGPoint(x: centerX - courtWidth * 0.28, y: baseY + yOffset)

        case "PF":
            let yOffset: CGFloat = isHome ? courtLength * 0.06 : -courtLength * 0.06
            return CGPoint(x: centerX + courtWidth * 0.28, y: baseY + yOffset)

        case "C":
            let yOffset: CGFloat = isHome ? courtLength * 0.14 : -courtLength * 0.14
            return CGPoint(x: centerX, y: baseY + yOffset)

        default:
            return CGPoint(x: centerX, y: baseY)
        }
    }
}

struct PlayerMarker: View {
    let player: LineupPlayer
    let isHome: Bool

    @Environment(\.openPlayerProfile) private var openPlayerProfile

    private var playerPhotoURL: String {
        "https://cdn.nba.com/headshots/nba/latest/1040x760/\(player.playerId).png"
    }

    var body: some View {
        VStack(spacing: 4) {
            AsyncImage(url: URL(string: playerPhotoURL)) { image in
                image
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } placeholder: {
                Circle()
                    .fill(Color.gray.opacity(0.3))
            }
            .frame(width: 44, height: 44)
            .background(Color(.sRGB, red: 90/255, green: 90/255, blue: 95/255))
            .clipShape(Circle())
            .overlay(
                Circle()
                    .stroke(Color(.sRGB, red: 90/255, green: 90/255, blue: 95/255), lineWidth: 1.5)
            )

            HStack(spacing: 3) {
                if let jersey = player.jersey {
                    Text("\(jersey)")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.gray.opacity(0.7))
                }
                Text(player.lastName)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.white)
            }
            .lineLimit(1)
            .fixedSize()
        }
        .contentShape(Rectangle())
        // A tap gesture rather than a button, so a swipe across the court
        // can't open a player. There is no box score to show for a game
        // that hasn't tipped off, so the profile is where it goes.
        .onTapGesture { openPlayerProfile(Int64(player.playerId)) }
    }
}

// MARK: - Court slots

private enum CourtSlot: CaseIterable {
    case backcourtLeft, backcourtRight, wingLeft, wingRight, post

    private var acrossFraction: CGFloat {
        switch self {
        case .backcourtLeft:  return -0.18
        case .backcourtRight: return  0.18
        case .wingLeft:       return -0.28
        case .wingRight:      return  0.28
        case .post:           return  0
        }
    }

    private var baselineFraction: CGFloat {
        switch self {
        case .backcourtLeft, .backcourtRight: return -0.135
        case .wingLeft, .wingRight:           return  0.06
        case .post:                           return  0.14
        }
    }

    func point(
        baseY: CGFloat,
        towardBaseline: CGFloat,
        courtWidth: CGFloat,
        courtLength: CGFloat
    ) -> CGPoint {
        CGPoint(
            x: courtWidth / 2 + acrossFraction * courtWidth,
            y: baseY + baselineFraction * courtLength * towardBaseline
        )
    }
}

/// `rank` only orders the players, never names a slot, so a side with two centres or four guards still fills five distinct spots.
private func assignSlots<Player>(
    _ players: [Player],
    rank: (Player) -> Int
) -> [(player: Player, slot: CourtSlot)] {
    let ordered = players.enumerated()
        .sorted { lhs, rhs in
            let (left, right) = (rank(lhs.element), rank(rhs.element))
            return left == right ? lhs.offset < rhs.offset : left < right
        }
        .map(\.element)

    return zip(ordered, CourtSlot.allCases).map { (player: $0, slot: $1) }
}

private func startPositionRank(_ position: String) -> Int {
    switch position {
    case "G": return 0
    case "F": return 1
    case "C": return 2
    default:  return 1
    }
}

// MARK: - Final games

struct StarterEntry: Identifiable {
    let playerId: Int
    let shortName: String
    let rating: Double?
    let position: String
    let log: PlayerLog

    var id: Int { playerId }

    init(_ log: PlayerLog) {
        self.log = log
        playerId = log.player_id
        shortName = StarterEntry.abbreviate(log.player_name)
        rating = log.sixManRating
        position = log.start_position?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased() ?? ""
    }

    private static func abbreviate(_ fullName: String) -> String {
        let parts = fullName.split(separator: " ")
        guard let first = parts.first, parts.count > 1 else { return fullName }
        return "\(first.prefix(1)). \(parts.dropFirst().joined(separator: " "))"
    }
}

struct FinalLineupView: View {
    let homeStarters: [StarterEntry]
    let awayStarters: [StarterEntry]
    let homeTeamAbbr: String
    let awayTeamAbbr: String
    let onSelectPlayer: (PlayerLog) -> Void

    /// Both sides need a full five, every one carrying a position. The mix no longer has to be 2 G / 2 F / 1 C.
    private var fullLineupDetails: Bool {
        canPlaceOnCourt(homeStarters) && canPlaceOnCourt(awayStarters)
    }

    private func canPlaceOnCourt(_ starters: [StarterEntry]) -> Bool {
        starters.count == CourtSlot.allCases.count
            && starters.allSatisfy { !$0.position.isEmpty }
    }

    var body: some View {
        if homeStarters.isEmpty || awayStarters.isEmpty {
            Text("No lineup data available")
                .foregroundColor(.gray)
                .padding()
        } else if fullLineupDetails {
            FinalLineupCourtView(
                homeStarters: homeStarters,
                awayStarters: awayStarters,
                homeTeamAbbr: homeTeamAbbr,
                awayTeamAbbr: awayTeamAbbr,
                onSelectPlayer: onSelectPlayer
            )
        } else {
            StartersCellView(
                homeStarters: homeStarters,
                awayStarters: awayStarters,
                homeTeamAbbr: homeTeamAbbr,
                awayTeamAbbr: awayTeamAbbr,
                onSelectPlayer: onSelectPlayer
            )
        }
    }
}

/// Court diagram, ordered off `start_position`. Home defends the bottom half.
struct FinalLineupCourtView: View {
    let homeStarters: [StarterEntry]
    let awayStarters: [StarterEntry]
    let homeTeamAbbr: String
    let awayTeamAbbr: String
    let onSelectPlayer: (PlayerLog) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Starters")
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundColor(.white)
                .padding(.horizontal, 16)
                .padding(.top, 16)

            GeometryReader { geo in
                let scale = geo.size.width / 50.0
                let courtWidth = 50.0 * scale
                let courtLength = 94.0 * scale

                ZStack {
                    FullCourtView(
                        scale: scale,
                        showHoop: false,
                        homeTeamAbbr: homeTeamAbbr,
                        awayTeamAbbr: awayTeamAbbr
                    )

                    ForEach(placements(for: homeStarters, isHome: true, courtWidth: courtWidth, courtLength: courtLength), id: \.starter.id) { placement in
                        StarterMarker(starter: placement.starter, onTap: onSelectPlayer)
                            .position(placement.point)
                    }

                    ForEach(placements(for: awayStarters, isHome: false, courtWidth: courtWidth, courtLength: courtLength), id: \.starter.id) { placement in
                        StarterMarker(starter: placement.starter, onTap: onSelectPlayer)
                            .position(placement.point)
                    }
                }
                .frame(width: courtWidth, height: courtLength)
            }
            .aspectRatio(50.0 / 94.0, contentMode: .fit)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cellSurface(cornerRadius: 12)
    }

    private func placements(
        for starters: [StarterEntry],
        isHome: Bool,
        courtWidth: CGFloat,
        courtLength: CGFloat
    ) -> [(starter: StarterEntry, point: CGPoint)] {
        let baseY: CGFloat = isHome ? courtLength * 0.78 : courtLength * 0.22
        // Positive moves a player toward their own baseline.
        let towardBaseline: CGFloat = isHome ? 1 : -1

        return assignSlots(starters, rank: { startPositionRank($0.position) })
            .map { assignment in
                (
                    starter: assignment.player,
                    point: assignment.slot.point(
                        baseY: baseY,
                        towardBaseline: towardBaseline,
                        courtWidth: courtWidth,
                        courtLength: courtLength
                    )
                )
            }
    }
}

/// Fallback when the server's starter data can't fill a court: a column per team.
struct StartersCellView: View {
    let homeStarters: [StarterEntry]
    let awayStarters: [StarterEntry]
    let homeTeamAbbr: String
    let awayTeamAbbr: String
    let onSelectPlayer: (PlayerLog) -> Void

    var body: some View {
        VStack(spacing: 20) {
            Text("Starters")
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity, alignment: .center)

            HStack(alignment: .top, spacing: 12) {
                teamColumn(starters: awayStarters, abbr: awayTeamAbbr, side: .leading)
                teamColumn(starters: homeStarters, abbr: homeTeamAbbr, side: .trailing)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity)
        .cellSurface(cornerRadius: 12)
    }

    private func teamColumn(
        starters: [StarterEntry],
        abbr: String,
        side: HorizontalAlignment
    ) -> some View {
        VStack(alignment: side, spacing: 18) {
            HStack(spacing: 6) {
                Image("\(abbr)Logo")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 22, height: 22)

                Text(abbr)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.gray)
            }

            ForEach(starters) { starter in
                StarterMarker(starter: starter, onTap: onSelectPlayer)
            }
        }
        .frame(maxWidth: .infinity, alignment: side == .leading ? .leading : .trailing)
    }
}

/// Headshot with the rating pill clipping its top-right corner, name underneath.
struct StarterMarker: View {
    let starter: StarterEntry
    let onTap: (PlayerLog) -> Void
    var season: Int? = nil
    var photoSize: CGFloat = 44

    private var photoURL: URL? {
        URL(string: "https://cdn.nba.com/headshots/nba/latest/1040x760/\(starter.playerId).png")
    }

    var body: some View {
        VStack(spacing: 5) {
            ZStack(alignment: .topTrailing) {
                AsyncImage(url: photoURL) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    case .failure, .empty:
                        Image("DefaultPlayerPhoto")
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    @unknown default:
                        Image("DefaultPlayerPhoto")
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    }
                }
                .frame(width: photoSize, height: photoSize)
                .background(Color(.sRGB, red: 90/255, green: 90/255, blue: 95/255))
                .clipShape(Circle())
                .overlay(
                    Circle()
                        .stroke(Color(.sRGB, red: 90/255, green: 90/255, blue: 95/255), lineWidth: 1.5)
                )

                if let rating = starter.rating {
                    PlayerRatingPill(rating: rating, teamID: Int64(starter.log.team_id), season: season)
                        .offset(x: 11, y: -4)
                }
            }
            .padding(.horizontal, 13)
            .padding(.top, 4)

            Text(starter.shortName)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.white)
                .lineLimit(1)
                .fixedSize()
        }
        .contentShape(Rectangle())
        // A tap gesture rather than a button, so a swipe across the court
        // can't open a player.
        .onTapGesture { onTap(starter.log) }
    }
}

#if DEBUG
struct GameLineupView_Previews: PreviewProvider {
    static var previews: some View {
        GameLineupView(
            gameId: 22500264,
            gameStatus: "Upcoming",
            homeTeamId: 1610612747,
            awayTeamId: 1610612750
        )
        .padding()
        .background(Color.black)
        .previewLayout(.sizeThatFits)
    }
}
#endif
