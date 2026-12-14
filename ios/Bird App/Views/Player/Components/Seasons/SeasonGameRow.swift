import SwiftUI

struct SeasonGameRowView: View {
    let game: PlayerSeasonGameLog
    let isLast: Bool
    let onTap: () -> Void

    private var playerWon: Bool {
        guard let playerScore = game.playerTeamScore,
              let opponentScore = game.opposingTeamScore else {
            return false
        }
        return playerScore > opponentScore
    }

    /// Nicknames with a space wrap on their own. Single-word ones need a
    /// soft hyphen to give the layout a break point — it only shows when the
    /// line actually wraps ("Timber-" / "wolves").
    private var displayTeamName: String {
        let name = game.opposingTeamNickname ?? game.opposingTeamAbbr ?? "—"
        let breakPoints = ["Timberwolves": "Timber\u{00AD}wolves"]
        return breakPoints[name] ?? name
    }

    private var winnerScore: String {
        let playerScore = Int(game.playerTeamScore ?? 0)
        let oppScore = Int(game.opposingTeamScore ?? 0)
        return "\(max(playerScore, oppScore))"
    }

    private var loserScore: String {
        let playerScore = Int(game.playerTeamScore ?? 0)
        let oppScore = Int(game.opposingTeamScore ?? 0)
        return "\(min(playerScore, oppScore))"
    }

    var body: some View {
        Button {
            onTap()
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                Text(GameDate.shortDisplay(game.gameDate))
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundColor(.gray)
                    .padding(.leading, 8)

                HStack(alignment: .center, spacing: 12) {
                    Image("\(game.opposingTeamAbbr ?? "default")Logo")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 28, height: 28)
                        .padding(.leading, 4)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(displayTeamName)
                            .font(.system(size: 15, weight: .regular, design: .rounded))
                            .foregroundColor(.white.opacity(0.85))
                            // Long nicknames (Timberwolves, Trail Blazers)
                            // wrap rather than truncate
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)

                        // Score — the win/loss accent lives on the row's
                        // trailing edge instead of under this line
                        (Text(winnerScore)
                            .font(.system(size: 12, weight: .medium))
                         + Text("-")
                            .font(.system(size: 12, weight: .light))
                         + Text(loserScore)
                            .font(.system(size: 12, weight: .light)))
                            .foregroundColor(.gray)
                    }

                    Spacer()

                    HStack(spacing: 12) {
                        GameRowStatPill(
                            value: formatMinutes(game.min.map { Int32($0) }),
                            label: "MIN"
                        )

                        GameRowStatPill(
                            value: "\(game.pts ?? 0)",
                            label: "PTS"
                        )

                        GameRowStatPill(
                            value: "\(game.ast ?? 0)",
                            label: "AST"
                        )

                        GameRowStatPill(
                            value: "\(game.reb ?? 0)",
                            label: "REB"
                        )

                        GameRowStatPill(
                            value: "\(game.fgm ?? 0)/\(game.fga ?? 0)",
                            label: "FG",
                            allowScaling: true
                        )
                    }
                }
                // minHeight, not a fixed height, so a wrapped team name has
                // room to grow while single-line rows keep their size
                .frame(minHeight: 46)
                // Win/loss accent, centered on the stat row and pushed out
                // past the row's trailing padding to sit on its right edge.
                .overlay(alignment: .trailing) {
                    // Flat against the row's edge, curving out to full width
                    // at the top and bottom.
                    UnevenRoundedRectangle(
                        topLeadingRadius: 2.5,
                        bottomLeadingRadius: 2.5,
                        bottomTrailingRadius: 0,
                        topTrailingRadius: 0,
                        style: .continuous
                    )
                    .fill(playerWon ? Color.green : Color.red)
                    .frame(width: 2.5, height: 28)
                    .offset(x: 16)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 12)
            .padding(.trailing, 16)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
            .overlay(
                Rectangle()
                    .fill(Color.white.opacity(0.05))
                    .frame(height: isLast ? 0 : 0.5),
                alignment: .bottom
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    private func formatMinutes(_ minutes: Int32?) -> String {
        guard let minutes = minutes else { return "0" }
        
        if minutes >= 60 {
            let hrs = minutes / 60
            let mins = minutes % 60
            return "\(hrs):\(String(format: "%02d", mins))"
        } else {
            return "\(minutes)"
        }
    }
}

// MARK: - Preview
#if DEBUG
#Preview("Win") {
    SeasonGameRowView(
        game: PlayerSeasonGameLog(
            playerID: 2544,
            gameID: 22400001,
            gameDate: "2025-04-11T00:00:00Z",
            seasonID: 20240,
            playerTeamAbbr: "LAL",
            playerTeamNickname: "Lakers",
            playerTeamScore: 120,
            opposingTeamAbbr: "MIN",
            opposingTeamNickname: "Timberwolves",
            opposingTeamScore: 103,
            min: 38,
            fgm: 10, fga: 18, fgPct: 0.556,
            fg3m: 2, fg3a: 5, fg3Pct: 0.400,
            ftm: 5, fta: 6, ftPct: 0.833,
            oreb: 1, dreb: 6, reb: 7,
            ast: 8, stl: 2, blk: 1, tov: 3, pf: 2,
            pts: 27, plusMinus: 12
        ),
        isLast: false,
        onTap: {}
    )
    .background(Color("CellBackground"))
    .preferredColorScheme(.dark)
}

#Preview("Loss") {
    SeasonGameRowView(
        game: PlayerSeasonGameLog(
            playerID: 2544,
            gameID: 22400002,
            gameDate: "2025-04-09T00:00:00Z",
            seasonID: 20240,
            playerTeamAbbr: "LAL",
            playerTeamNickname: "Lakers",
            playerTeamScore: 96,
            opposingTeamAbbr: "BOS",
            opposingTeamNickname: "Celtics",
            opposingTeamScore: 113,
            min: 35,
            fgm: 7, fga: 19, fgPct: 0.368,
            fg3m: 1, fg3a: 4, fg3Pct: 0.250,
            ftm: 3, fta: 4, ftPct: 0.750,
            oreb: 0, dreb: 5, reb: 5,
            ast: 6, stl: 1, blk: 0, tov: 4, pf: 3,
            pts: 18, plusMinus: -15
        ),
        isLast: true,
        onTap: {}
    )
    .background(Color("CellBackground"))
    .preferredColorScheme(.dark)
}
#endif

struct GameRowStatPill: View {
    let value: String
    let label: String
    let allowScaling: Bool

    init(value: String, label: String, allowScaling: Bool = false) {
        self.value = value
        self.label = label
        self.allowScaling = allowScaling
    }

    var body: some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.custom("SFProRounded-Medium", size: 15))
                .fontWeight(.bold)
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(allowScaling ? 0.7 : 1.0)

            Text(label)
                .font(.system(size: 9, weight: .semibold))
                .fontWeight(.medium)
                .foregroundColor(.gray)
                .lineLimit(1)
        }
        .frame(minWidth: 30)
    }
}
