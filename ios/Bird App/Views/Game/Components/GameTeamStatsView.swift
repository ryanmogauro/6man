import SwiftUI

// MARK: - Model for one rendered row

private enum BetterSide {
    case away, home
}

/// `compare` is separate from `text`: a shooting line prints "41/91 (45%)" but ranks on the percentage, rounded to the printed precision.
private struct StatLine: Identifiable {
    let id = UUID()
    let label: String
    let awayText: String
    let homeText: String
    let awayCompare: Double?
    let homeCompare: Double?
    let higherIsBetter: Bool?
    var awayPrefix: String? = nil
    var homePrefix: String? = nil

    var better: BetterSide? {
        guard let higherIsBetter,
              let away = awayCompare,
              let home = homeCompare,
              away != home
        else { return nil }
        let awayWins = higherIsBetter ? away > home : away < home
        return awayWins ? .away : .home
    }
}

// MARK: - Team tint

private struct TeamTint {
    let fill: Color
    let pill: Color
    let label: Color

    private static let surface = "#1C1C1E"

    init(teamID: Int64, season: Int?) {
        let hex = TeamAssets.colors(teamID: teamID, season: season)?.signature
        fill = Color(teamHex: hex) ?? Color.white.opacity(0.85)

        let deepened = hex.map { blendHex($0, with: TeamTint.surface, amount: 0.55) }
        pill = Color(teamHex: deepened) ?? Color.white.opacity(0.2)
        label = TeamTint.isLight(hex: deepened) ? .black : .white
    }

    /// WCAG relative luminance, with the sRGB gamma expansion.
    private static func isLight(hex: String?) -> Bool {
        guard let raw = hex?.trimmingCharacters(in: .whitespacesAndNewlines) else {
            return true  // the white fallback fill above
        }
        let value = raw.hasPrefix("#") ? String(raw.dropFirst()) : raw
        guard value.count == 6, let rgb = Int(value, radix: 16) else { return true }

        func channel(_ byte: Int) -> Double {
            let c = Double(byte) / 255
            return c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        let r = channel((rgb >> 16) & 0xFF)
        let g = channel((rgb >> 8) & 0xFF)
        let b = channel(rgb & 0xFF)
        return 0.2126 * r + 0.7152 * g + 0.0722 * b > 0.45
    }
}

// MARK: - Entry point

struct GameTeamStatsView: View {
    let stats: GameTeamStats
    let awayAbbr: String
    let homeAbbr: String
    var season: Int? = nil

    private var awayTint: TeamTint { TeamTint(teamID: stats.awayTeamId, season: season) }
    private var homeTint: TeamTint { TeamTint(teamID: stats.homeTeamId, season: season) }

    var body: some View {
        VStack(spacing: 12) {
            if let away = stats.away, let home = stats.home {
                TeamStatsCard(
                    title: "Stats",
                    awayAbbr: awayAbbr,
                    homeAbbr: homeAbbr,
                    awayTint: awayTint,
                    homeTint: homeTint,
                    lines: boxLines(away: away, home: home),
                    footnote: stats.boxStatsPartial
                        ? "Provisional — the box score is still being corrected, so totals may trail the final score."
                        : nil
                )
            }

            if let away = stats.awayAdvanced, let home = stats.homeAdvanced {
                TeamStatsCard(
                    title: "Advanced Stats",
                    awayAbbr: awayAbbr,
                    homeAbbr: homeAbbr,
                    awayTint: awayTint,
                    homeTint: homeTint,
                    lines: advancedLines(away: away, home: home),
                    footnote: nil
                )
            }
        }
    }

    // MARK: Traditional

    private func boxLines(away: TeamBoxStats, home: TeamBoxStats) -> [StatLine] {
        [
            shooting("Field goals", away.fgm, away.fga, home.fgm, home.fga),
            shooting("3-pointers", away.fg3m, away.fg3a, home.fg3m, home.fg3a),
            shooting("Free throws", away.ftm, away.fta, home.ftm, home.fta),
            count("Rebounds", away.reb, home.reb, higherIsBetter: true),
            count("Offensive rebounds", away.oreb, home.oreb, higherIsBetter: true),
            count("Assists", away.ast, home.ast, higherIsBetter: true),
            count("Steals", away.stl, home.stl, higherIsBetter: true),
            count("Blocks", away.blk, home.blk, higherIsBetter: true),
            count("Turnovers", away.tov, home.tov, higherIsBetter: false),
            count("Fouls", away.pf, home.pf, higherIsBetter: false),
        ]
    }

    private func shooting(_ label: String,
                          _ awayMade: Int, _ awayAtt: Int,
                          _ homeMade: Int, _ homeAtt: Int) -> StatLine {
        func parts(_ made: Int, _ att: Int) -> (prefix: String?, text: String) {
            guard att > 0 else { return (nil, "\(made)/\(att)") }
            let rate = Int((Double(made) / Double(att) * 100).rounded())
            return ("\(made)/\(att)", "(\(rate)%)")
        }
        func pct(_ made: Int, _ att: Int) -> Double? {
            guard att > 0 else { return nil }
            return (Double(made) / Double(att) * 100).rounded()
        }
        let awaySide = parts(awayMade, awayAtt)
        let homeSide = parts(homeMade, homeAtt)
        return StatLine(label: label,
                        awayText: awaySide.text,
                        homeText: homeSide.text,
                        awayCompare: pct(awayMade, awayAtt),
                        homeCompare: pct(homeMade, homeAtt),
                        higherIsBetter: true,
                        awayPrefix: awaySide.prefix,
                        homePrefix: homeSide.prefix)
    }

    private func count(_ label: String, _ away: Int, _ home: Int, higherIsBetter: Bool) -> StatLine {
        StatLine(label: label,
                 awayText: "\(away)", homeText: "\(home)",
                 awayCompare: Double(away), homeCompare: Double(home),
                 higherIsBetter: higherIsBetter)
    }

    // MARK: Advanced

    private func advancedLines(away: TeamAdvancedStats, home: TeamAdvancedStats) -> [StatLine] {
        [
            percentLine("Player impact (PIE)", away.pie, home.pie, higherIsBetter: true),
            decimal("Offensive rating", away.offensiveRating, home.offensiveRating, higherIsBetter: true),
            decimal("Defensive rating", away.defensiveRating, home.defensiveRating, higherIsBetter: false),
            decimal("Net rating", away.netRating, home.netRating, higherIsBetter: true, signed: true),
            percentLine("Effective FG%", away.effectiveFieldGoalPercentage, home.effectiveFieldGoalPercentage, higherIsBetter: true),
            percentLine("True shooting%", away.trueShootingPercentage, home.trueShootingPercentage, higherIsBetter: true),
            percentLine("Assist%", away.assistPercentage, home.assistPercentage, higherIsBetter: true),
            decimal("Assist / turnover", away.assistToTurnover, home.assistToTurnover, higherIsBetter: true),
            percentLine("Offensive rebound%", away.offensiveReboundPercentage, home.offensiveReboundPercentage, higherIsBetter: true),
            percentLine("Defensive rebound%", away.defensiveReboundPercentage, home.defensiveReboundPercentage, higherIsBetter: true),
            decimal("Turnover ratio", away.turnoverRatio, home.turnoverRatio, higherIsBetter: false),
            decimal("Pace", away.pace, home.pace, higherIsBetter: nil),
            decimal("Possessions", away.possessions, home.possessions, higherIsBetter: nil, decimals: 0),
        ].compactMap { $0 }
    }

    private func percent(_ value: Double) -> String {
        String(format: "%.1f%%", value * 100)
    }

    private func rounded(_ value: Double, places: Int) -> Double {
        let scale = pow(10.0, Double(places))
        return (value * scale).rounded() / scale
    }

    private func percentLine(_ label: String, _ away: Double?, _ home: Double?,
                             higherIsBetter: Bool) -> StatLine? {
        guard let away, let home else { return nil }
        return StatLine(label: label,
                        awayText: percent(away), homeText: percent(home),
                        awayCompare: rounded(away * 100, places: 1),
                        homeCompare: rounded(home * 100, places: 1),
                        higherIsBetter: higherIsBetter)
    }

    private func decimal(_ label: String, _ away: Double?, _ home: Double?,
                         higherIsBetter: Bool?, signed: Bool = false,
                         decimals: Int = 1) -> StatLine? {
        guard let away, let home else { return nil }
        func text(_ value: Double) -> String {
            let base = String(format: "%.\(decimals)f", value)
            return signed && value > 0 ? "+\(base)" : base
        }
        return StatLine(label: label,
                        awayText: text(away), homeText: text(home),
                        awayCompare: rounded(away, places: decimals),
                        homeCompare: rounded(home, places: decimals),
                        higherIsBetter: higherIsBetter)
    }
}

// MARK: - Card

private struct TeamStatsCard: View {
    let title: String
    let awayAbbr: String
    let homeAbbr: String
    let awayTint: TeamTint
    let homeTint: TeamTint
    let lines: [StatLine]
    let footnote: String?

    var body: some View {
        VStack(spacing: 0) {
            Text(title)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.bottom, 14)

            HStack {
                Text(awayAbbr)
                    .foregroundColor(awayTint.fill)
                Spacer()
                Text(homeAbbr)
                    .foregroundColor(homeTint.fill)
            }
            .font(.system(size: 12, weight: .heavy))
            .padding(.bottom, 10)

            VStack(spacing: 0) {
                ForEach(lines) { line in
                    StatComparisonRow(line: line, awayTint: awayTint, homeTint: homeTint)
                }
            }

            if let footnote {
                Text(footnote)
                    .font(.system(size: 11))
                    .foregroundColor(.gray)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 12)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 16)
        .cellSurface(cornerRadius: 12)
    }
}

// MARK: - Row

private struct StatComparisonRow: View {
    let line: StatLine
    let awayTint: TeamTint
    let homeTint: TeamTint

    private let pillInset: CGFloat = 6
    private let pillRise: CGFloat = 3

    private let splitGap: CGFloat = 6

    var body: some View {
        HStack(spacing: 8) {
            value(line.awayText, prefix: line.awayPrefix,
                  highlighted: line.better == .away, tint: awayTint)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text(line.label)
                .font(.system(size: 13))
                .foregroundColor(.white.opacity(0.75))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .layoutPriority(1)

            value(line.homeText, prefix: line.homePrefix,
                  highlighted: line.better == .home, tint: homeTint)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .frame(minHeight: 40)
    }

    @ViewBuilder
    private func value(_ text: String, prefix: String?,
                       highlighted: Bool, tint: TeamTint) -> some View {
        HStack(spacing: splitGap) {
            if let prefix {
                numeral(prefix, color: .white)
                    .padding(.leading, pillInset)
            }

            numeral(text, color: highlighted ? tint.label : .white)
                .padding(.horizontal, pillInset)
                .padding(.vertical, pillRise)
                .background(
                    Capsule().fill(highlighted ? tint.pill : Color.clear)
                )
        }
    }

    private func numeral(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 15, weight: .semibold, design: .rounded))
            .monospacedDigit()
            .foregroundColor(color)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
    }
}
