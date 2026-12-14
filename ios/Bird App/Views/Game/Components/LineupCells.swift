import SwiftUI

// MARK: - Shared pieces

func shortPlayerName(_ fullName: String) -> String {
    let parts = fullName.split(separator: " ")
    guard let first = parts.first, parts.count > 1 else { return fullName }
    return "\(first.prefix(1)). \(parts.dropFirst().joined(separator: " "))"
}

struct LineupTagPill: View {
    let text: String
    var fontSize: CGFloat = 9

    var body: some View {
        Text(text)
            .font(.system(size: fontSize, weight: .bold, design: .rounded))
            .foregroundColor(.white)
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .background(Capsule().fill(Color(white: 0.34)))
    }
}

struct InjuryBadge: View {
    var diameter: CGFloat = 17

    var body: some View {
        ZStack {
            Circle().fill(.white)
            Image(systemName: "cross.fill")
                .font(.system(size: diameter * 0.52, weight: .bold))
                .foregroundColor(Color(red: 0.87, green: 0.29, blue: 0.29))
        }
        .frame(width: diameter, height: diameter)
    }
}

struct LineupPlayerMarker: View {
    let playerId: Int
    let shortName: String
    var teamId: Int? = nil
    var rating: Double? = nil
    var tag: String? = nil
    var isInjured: Bool = false
    var detail: String? = nil
    var season: Int? = nil
    var photoSize: CGFloat = 44
    /// The player's game card, where he has one.
    var onTap: (() -> Void)? = nil

    @Environment(\.openPlayerProfile) private var openPlayerProfile

    private var photoURL: URL? {
        URL(string: "https://cdn.nba.com/headshots/nba/latest/1040x760/\(playerId).png")
    }

    var body: some View {
        marker
            .contentShape(Rectangle())
            // A tap gesture rather than a button, so a swipe across the cell
            // can't open a player.
            .onTapGesture {
                // A player who is out, or who never dressed, has no box score
                // to show, so his profile is where the tap goes.
                if let onTap {
                    onTap()
                } else {
                    openPlayerProfile(Int64(playerId))
                }
            }
    }

    private var marker: some View {
        VStack(spacing: 5) {
            ZStack(alignment: .topTrailing) {
                ZStack(alignment: .bottomTrailing) {
                    AsyncImage(url: photoURL) { phase in
                        switch phase {
                        case .success(let image):
                            image.resizable().aspectRatio(contentMode: .fill)
                        case .failure, .empty:
                            Image("DefaultPlayerPhoto").resizable().aspectRatio(contentMode: .fill)
                        @unknown default:
                            Image("DefaultPlayerPhoto").resizable().aspectRatio(contentMode: .fill)
                        }
                    }
                    .frame(width: photoSize, height: photoSize)
                    .background(Color(.sRGB, red: 90 / 255, green: 90 / 255, blue: 95 / 255))
                    .clipShape(Circle())
                    .overlay(
                        Circle()
                            .stroke(Color(.sRGB, red: 90 / 255, green: 90 / 255, blue: 95 / 255), lineWidth: 1.5)
                    )
                    .opacity(rating == nil ? 0.75 : 1)

                    if isInjured {
                        InjuryBadge().offset(x: 2, y: 2)
                    }
                }

                if let rating {
                    PlayerRatingPill(
                        rating: rating,
                        teamID: teamId.map(Int64.init),
                        season: season
                    )
                    .offset(x: 11, y: -4)
                } else if let tag {
                    LineupTagPill(text: tag).offset(x: 11, y: -4)
                }
            }
            .padding(.horizontal, 13)
            .padding(.top, 4)

            Text(shortName)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            if let detail {
                Text(detail)
                    .font(.system(size: 10))
                    .foregroundColor(.gray)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

private struct TwoTeamCell<Content: View>: View {
    let title: String
    let homeTeamAbbr: String
    let awayTeamAbbr: String
    let showsTeamHeaders: Bool
    let anchorsToEnds: Bool
    let awayColumn: Content
    let homeColumn: Content

    init(
        title: String,
        homeTeamAbbr: String,
        awayTeamAbbr: String,
        showsTeamHeaders: Bool = true,
        anchorsToEnds: Bool = false,
        @ViewBuilder awayColumn: () -> Content,
        @ViewBuilder homeColumn: () -> Content
    ) {
        self.title = title
        self.homeTeamAbbr = homeTeamAbbr
        self.awayTeamAbbr = awayTeamAbbr
        self.showsTeamHeaders = showsTeamHeaders
        self.anchorsToEnds = anchorsToEnds
        self.awayColumn = awayColumn()
        self.homeColumn = homeColumn()
    }

    var body: some View {
        VStack(spacing: 20) {
            Text(title)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity, alignment: .center)

            HStack(alignment: .top, spacing: 12) {
                VStack(spacing: 16) {
                    if showsTeamHeaders {
                        teamHeader(awayTeamAbbr)
                    }
                    awayColumn
                }
                .frame(maxWidth: .infinity, alignment: anchorsToEnds ? .leading : .center)

                VStack(spacing: 16) {
                    if showsTeamHeaders {
                        teamHeader(homeTeamAbbr)
                    }
                    homeColumn
                }
                .frame(maxWidth: .infinity, alignment: anchorsToEnds ? .trailing : .center)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity)
        .cellSurface(cornerRadius: 12)
    }

    private func teamHeader(_ abbr: String) -> some View {
        HStack(spacing: 6) {
            Image("\(abbr)Logo")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 22, height: 22)

            Text(abbr)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(.gray)
        }
    }
}

// MARK: - Bench

struct BenchEntry: Identifiable {
    let playerId: Int
    let shortName: String
    let teamId: Int
    let rating: Double?
    let minutes: Int?
    let didNotPlay: Bool
    let log: PlayerLog?

    var id: Int { playerId }

    init(log: PlayerLog) {
        self.playerId = log.player_id
        self.shortName = shortPlayerName(log.player_name)
        self.teamId = log.team_id
        self.rating = log.sixManRating
        self.minutes = log.min
        self.didNotPlay = false
        self.log = log
    }

    init(inactive: InactivePlayer) {
        self.playerId = inactive.playerId
        self.shortName = shortPlayerName(inactive.playerName)
        self.teamId = inactive.teamId
        self.rating = nil
        self.minutes = nil
        self.didNotPlay = true
        self.log = nil
    }
}

struct BenchCellView: View {
    let homeBench: [BenchEntry]
    let awayBench: [BenchEntry]
    let homeTeamAbbr: String
    let awayTeamAbbr: String
    var season: Int? = nil
    let onSelectPlayer: (PlayerLog) -> Void

    var body: some View {
        if homeBench.isEmpty && awayBench.isEmpty {
            EmptyView()
        } else {
            TwoTeamCell(
                title: "Bench",
                homeTeamAbbr: homeTeamAbbr,
                awayTeamAbbr: awayTeamAbbr,
                showsTeamHeaders: false,
                anchorsToEnds: true,
                awayColumn: { column(awayBench) },
                homeColumn: { column(homeBench) }
            )
        }
    }

    private func column(_ entries: [BenchEntry]) -> some View {
        VStack(spacing: 16) {
            if entries.isEmpty {
                Text("No bench minutes")
                    .font(.system(size: 11))
                    .foregroundColor(.gray)
            } else {
                ForEach(entries) { entry in
                    LineupPlayerMarker(
                        playerId: entry.playerId,
                        shortName: entry.shortName,
                        teamId: entry.teamId,
                        rating: entry.rating,
                        tag: entry.didNotPlay ? "DNP" : nil,
                        season: season,
                        onTap: entry.log.map { log in { onSelectPlayer(log) } }
                    )
                }
            }
        }
    }
}

// MARK: - Out

struct OutCellView: View {
    let homeOut: [InactivePlayer]
    let awayOut: [InactivePlayer]
    let homeTeamAbbr: String
    let awayTeamAbbr: String
    var season: Int? = nil

    var body: some View {
        if homeOut.isEmpty && awayOut.isEmpty {
            EmptyView()
        } else {
            TwoTeamCell(
                title: "Out",
                homeTeamAbbr: homeTeamAbbr,
                awayTeamAbbr: awayTeamAbbr,
                awayColumn: { column(awayOut) },
                homeColumn: { column(homeOut) }
            )
        }
    }

    private func column(_ players: [InactivePlayer]) -> some View {
        VStack(spacing: 16) {
            if players.isEmpty {
                Text("Nobody out")
                    .font(.system(size: 11))
                    .foregroundColor(.gray)
            } else {
                ForEach(players) { player in
                    LineupPlayerMarker(
                        playerId: player.playerId,
                        shortName: player.shortName,
                        teamId: player.teamId,
                        isInjured: player.reason == "injury",
                        detail: player.outDetail,
                        season: season
                    )
                }
            }
        }
    }
}

// MARK: - Key

struct LineupKeyView: View {
    let showsRating: Bool
    let showsDidNotPlay: Bool
    let showsInjury: Bool

    private var isEmpty: Bool { !showsRating && !showsDidNotPlay && !showsInjury }

    var body: some View {
        if isEmpty {
            EmptyView()
        } else {
            VStack(alignment: .leading, spacing: 14) {
                if showsRating {
                    row(label: "6 Man rating") {
                        PlayerRatingPill(rating: 7.4, fontSize: 10)
                    }
                }
                if showsDidNotPlay {
                    row(label: "Did not play") {
                        LineupTagPill(text: "DNP")
                    }
                }
                if showsInjury {
                    row(label: "Injured") {
                        InjuryBadge(diameter: 22)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 18)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func row<Badge: View>(label: String, @ViewBuilder badge: () -> Badge) -> some View {
        HStack(spacing: 14) {
            badge()
                .frame(width: 34, alignment: .center)

            Text(label)
                .font(.system(size: 15, weight: .regular))
                .foregroundColor(.white)

            Spacer(minLength: 0)
        }
    }
}

#if DEBUG
struct LineupCells_Previews: PreviewProvider {
    private static func inactive(
        _ id: Int, _ team: Int, _ name: String, _ status: String,
        _ statusLabel: String, _ reason: String, _ reasonLabel: String
    ) -> InactivePlayer {
        let json = """
        {
          "player_id": \(id), "team_id": \(team), "player_name": "\(name)",
          "jersey_num": null, "position": null,
          "status": "\(status)", "status_label": "\(statusLabel)",
          "reason": "\(reason)", "reason_label": "\(reasonLabel)",
          "raw_comment": null
        }
        """
        return try! JSONDecoder().decode(InactivePlayer.self, from: Data(json.utf8))
    }

    static var previews: some View {
        ScrollView {
            VStack(spacing: 16) {
                OutCellView(
                    homeOut: [
                        inactive(1, 1610612737, "Vit Krejci", "dnd", "Did Not Dress",
                                 "injury", "Injury/Illness"),
                    ],
                    awayOut: [
                        inactive(2, 1610612738, "Drew Peterson", "nwt", "Not With Team",
                                 "league_suspension", "1 Game NBA Suspension"),
                    ],
                    homeTeamAbbr: "ATL",
                    awayTeamAbbr: "BOS"
                )

                LineupKeyView(showsRating: true, showsDidNotPlay: true, showsInjury: true)
            }
            .padding()
        }
        .background(Color.black)
    }
}
#endif
