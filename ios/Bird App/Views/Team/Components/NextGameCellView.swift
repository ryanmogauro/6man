//  The game a team's overview leads with: the one in progress, or the next one
//  scheduled. One cell covers both, because the server sends one object for
//  both and which it is can change while the screen is open.
//
//  Laid out as a one-row schedule section: the same cell title, the same date
//  line, and the same name / logo / time metrics as a row in the Schedule tab.
import SwiftUI

struct NextGameCellView: View {
    let game: NextGame
    /// The season the logos and nicknames belong to. Nil for the season in
    /// progress, which is what this cell always shows.
    var season: Int? = nil

    private let logoSize: CGFloat = 24
    /// A floor for the centre column, so there is real air between the
    /// logos and the time rather than the two nearly touching.
    private let centerWidth: CGFloat = 62

    var body: some View {
        NavigationLink {
            GameDetailView(
                gameID: game.gameID,
                homeTeamID: game.homeTeamID,
                awayTeamID: game.awayTeamID,
                status: game.status,
                clock: game.clock,
                network: game.nationalBroadcaster,
                homeScore: game.homeScore ?? 0,
                awayScore: game.awayScore ?? 0,
                homeTeamName: game.homeTeamNickname,
                awayTeamName: game.awayTeamNickname,
                homeTeamAbbr: game.homeTeamAbbr,
                awayTeamAbbr: game.awayTeamAbbr,
                homeTeamRecord: nil,
                awayTeamRecord: nil,
                gameDate: game.gameDate,
                gameDescription: game.description,
                season: season
            )
        } label: {
            content
        }
        .buttonStyle(PlainButtonStyle())
    }

    // MARK: - Layout

    private var content: some View {
        VStack(spacing: 0) {
            header
            metaRow
            matchup
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cellSurface(cornerRadius: 12)
    }

    /// The cell title every other section on the overview carries, with the
    /// live dot ahead of it while a game is in progress.
    private var header: some View {
        HStack(spacing: 6) {
            if game.isLive {
                LivePulseDot()
            }

            Text(game.isLive ? "Live" : "Next Game")
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundColor(.white)

            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
    }

    /// The day on the left and, on the right, what kind of game this is — but
    /// only when the server says it is a kind at all. An ordinary
    /// regular-season game sends no description and gets nothing on the right.
    @ViewBuilder
    private var metaRow: some View {
        if dayLabel != nil || descriptionTag != nil {
            HStack {
                if let dayLabel {
                    Text(dayLabel)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.white.opacity(0.5))
                        .fixedSize()
                }

                Spacer(minLength: 8)

                if let descriptionTag {
                    Text(descriptionTag)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.white.opacity(0.5))
                        .lineLimit(1)
                        .fixedSize()
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 18)
        }
    }

    /// Away on the left and home on the right, the way every other matchup in
    /// the app reads. The two halves are given equal width and the centre a
    /// floor of its own, so the logos land the same distance from the middle
    /// however long the nicknames are.
    ///
    /// The row lines up on `.liveScore` rather than on plain centres: a live
    /// game's clock would otherwise count towards the centre stack's height
    /// and lift the scores clear of the crests they belong to.
    private var matchup: some View {
        HStack(alignment: .liveScore, spacing: 8) {
            HStack(spacing: 8) {
                teamName(nickname(teamID: game.awayTeamID,
                                  fallback: game.awayTeamNickname))
                TeamLogo(teamID: game.awayTeamID, season: season, size: logoSize)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)

            centerColumn

            HStack(spacing: 8) {
                TeamLogo(teamID: game.homeTeamID, season: season, size: logoSize)
                teamName(nickname(teamID: game.homeTeamID,
                                  fallback: game.homeTeamNickname))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 18)
    }

    private func teamName(_ name: String) -> some View {
        Text(name)
            .font(.system(size: 15, weight: .regular))
            .foregroundColor(.white)
            .lineLimit(2)
            .minimumScaleFactor(0.85)
    }

    /// The score while the game is on, the tip-off time before it. Both sides
    /// of a live score stay bright — only a finished game dims the loser, and
    /// this cell never shows one.
    @ViewBuilder
    private var centerColumn: some View {
        VStack(spacing: 1) {
            if game.isLive {
                HStack(spacing: 5) {
                    scoreText(game.awayScore)
                    Text("-")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.white.opacity(0.3))
                    scoreText(game.homeScore)
                }
                .frame(minWidth: centerWidth)
                // Scores sit on the crests' own centre line, so the clock
                // below them hangs past the bottom of the row.
                .alignmentGuide(.liveScore) { $0[VerticalAlignment.center] }

                Text(game.liveStatusLine)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.6))
                    .monospacedDigit()
            } else {
                // Stacked the way the time reads in a narrow column: the hour
                // over the meridiem. A 24-hour locale has no second part and
                // simply keeps the one line.
                Text(tipOff?.hour ?? "TBD")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.7))
                    .frame(minWidth: centerWidth)

                if let meridiem = tipOff?.meridiem {
                    Text(meridiem)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundColor(.white.opacity(0.5))
                }

                if let network = trimmed(game.nationalBroadcaster) {
                    Text(network)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(.gray)
                        .padding(.top, 3)
                }
            }
        }
        .lineLimit(1)
        .fixedSize()
    }

    /// 15pt, the size a live score reads at in a Schedule tab row and the same
    /// size as the nicknames either side of it.
    private func scoreText(_ score: Int?) -> some View {
        Text(score.map(String.init) ?? "–")
            .font(.system(size: 15, weight: .semibold, design: .rounded))
            .foregroundColor(.white)
            .monospacedDigit()
    }

    // MARK: - Derived

    /// Era-correct where the asset catalogue knows the season, the payload's
    /// own nickname otherwise.
    private func nickname(teamID: Int64, fallback: String) -> String {
        TeamAssets.nickname(teamID: teamID, season: season) ?? fallback
    }

    /// Read in the viewer's own zone, like the date on an upcoming schedule row.
    private var dayLabel: String? {
        GameDate.localTipOffDay(game.gameDate)
    }

    /// The tip-off split into the two lines it stacks as. The meridiem is nil
    /// where the locale has none, which keeps a 24-hour time on one line.
    private var tipOff: (hour: String, meridiem: String?)? {
        guard let label = GameDate.upcomingTimeLabel(gameDate: game.gameDate,
                                                      clock: game.clock) else { return nil }
        let parts = label.split(separator: " ", maxSplits: 1,
                                omittingEmptySubsequences: true)
        guard parts.count == 2 else { return (label, nil) }
        return (String(parts[0]), String(parts[1]))
    }

    /// The server's own wording for what kind of game this is, kept verbatim.
    private var descriptionTag: String? { trimmed(game.description) }

    private func trimmed(_ value: String?) -> String? {
        guard let value = value?.trimmingCharacters(in: .whitespacesAndNewlines),
              !value.isEmpty else { return nil }
        return value
    }
}

// MARK: - Score alignment

private extension VerticalAlignment {
    /// The line a live score sits on, so the crests either side of the centre
    /// column line up with the scores themselves instead of with the centre
    /// stack as a whole.
    ///
    /// Anything without an explicit guide - the two team halves, and the whole
    /// centre column before tip-off - falls back to its own centre, which is
    /// the crest's centre in each half and leaves the upcoming layout as it
    /// was.
    enum LiveScore: AlignmentID {
        static func defaultValue(in context: ViewDimensions) -> CGFloat {
            context[VerticalAlignment.center]
        }
    }

    static let liveScore = VerticalAlignment(LiveScore.self)
}

// MARK: - Live dot

/// The slow green pulse that marks a game in progress.
///
/// Driven by `.animation(_:value:)` rather than a `withAnimation` in `onAppear`
/// so a parent re-render cannot leave it stopped mid-fade.
struct LivePulseDot: View {
    var diameter: CGFloat = 7

    private static let live = Color(red: 0.29, green: 0.85, blue: 0.47)

    @State private var dimmed = false

    var body: some View {
        Circle()
            .fill(Self.live)
            .frame(width: diameter, height: diameter)
            .shadow(color: Self.live.opacity(0.65), radius: 3)
            .opacity(dimmed ? 0.28 : 1)
            .animation(
                .easeInOut(duration: 1.1).repeatForever(autoreverses: true),
                value: dimmed
            )
            .onAppear { dimmed = true }
            .accessibilityHidden(true)
    }
}

// MARK: - Preview

private func previewGame(live: Bool, description: String?) -> NextGame {
    NextGame(
        gameID: 22600353,
        gameDate: "2026-12-14T00:00:00Z",
        status: live ? "Live" : "Upcoming",
        isLive: live,
        isHome: false,
        homeTeamID: 1610612759,
        awayTeamID: 1610612746,
        homeTeamAbbr: "SAS",
        awayTeamAbbr: "LAC",
        homeTeamNickname: "Spurs",
        awayTeamNickname: "Clippers",
        homeScore: live ? 58 : nil,
        awayScore: live ? 61 : nil,
        period: live ? 3 : nil,
        clock: live ? "PT05M12.00S" : nil,
        nationalBroadcaster: live ? nil : "TNT",
        description: description
    )
}

#Preview("Upcoming, tagged") {
    NextGameCellView(game: previewGame(live: false, description: "NBA Cup Group Play"))
        .padding(8)
        .background(Color.black)
}

#Preview("Upcoming, untagged") {
    NextGameCellView(game: previewGame(live: false, description: nil))
        .padding(8)
        .background(Color.black)
}

#Preview("Live") {
    NextGameCellView(game: previewGame(live: true, description: nil))
        .padding(8)
        .background(Color.black)
}
