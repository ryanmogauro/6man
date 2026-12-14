import SwiftUI
import UIKit

/// FotMob-style horizontal series card: one row per team with logo, seed,
/// nickname and series wins on the trailing edge. Pass `nil` to render a
/// TBD placeholder for a series that hasn't been set yet.
struct BracketSeriesCard: View {
    let series: PlayoffSeries?

    static let cardHeight: CGFloat = 74

    private let logoSize: CGFloat = 22

    var body: some View {
        VStack(spacing: 10) {
            if let series {
                teamRow(
                    abbr: series.highSeedAbbr,
                    seed: series.highSeedNbr,
                    name: series.highSeedName,
                    wins: series.highSeedSeriesWins,
                    dimmed: series.isComplete && series.winner != series.highSeedAbbr
                )
                teamRow(
                    abbr: series.lowSeedAbbr,
                    seed: series.lowSeedNbr,
                    name: series.lowSeedName,
                    wins: series.lowSeedSeriesWins,
                    dimmed: series.isComplete && series.winner != series.lowSeedAbbr
                )
            } else {
                placeholderRow
                placeholderRow
            }
        }
        .padding(.horizontal, 10)
        .frame(height: Self.cardHeight)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color("CellBackground"))
        )
    }

    /// Losing team keeps its logo at full strength; only the name and score
    /// drop to a darker tone (no strikethrough).
    private func teamRow(abbr: String, seed: Int, name: String, wins: Int, dimmed: Bool) -> some View {
        let textColor: Color = dimmed ? .white.opacity(0.45) : .white
        return HStack(spacing: 6) {
            Image("\(abbr)Logo")
                .resizable()
                .scaledToFit()
                .frame(width: logoSize, height: logoSize)

            Text("\(seed)")
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(.white.opacity(0.35))
                .frame(minWidth: 8)

            Text(nickname(name))
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(textColor)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            Spacer(minLength: 4)

            Text("\(wins)")
                .font(.system(size: 14, weight: .semibold).monospacedDigit())
                .foregroundColor(textColor)
        }
    }

    private var placeholderRow: some View {
        HStack(spacing: 6) {
            Circle()
                .strokeBorder(Color.white.opacity(0.15), lineWidth: 1)
                .frame(width: logoSize, height: logoSize)

            Text("TBD")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.white.opacity(0.3))

            Spacer(minLength: 4)
        }
    }

    /// "Boston Celtics" → "Celtics"; keeps the only two-word nickname intact.
    private func nickname(_ fullName: String) -> String {
        if fullName.hasSuffix("Trail Blazers") { return "Trail Blazers" }
        return fullName.components(separatedBy: " ").last ?? fullName
    }
}

/// FotMob-style Finals showcase card: full-width, with each team's color
/// blended into its half of the background, logos at the edges and the
/// series wins flanking the trophy in the middle. Pass `nil` to render a
/// TBD placeholder before the matchup is set.
struct FinalsSeriesCard: View {
    let series: PlayoffSeries?
    /// Calendar year of these finals — picks the era-correct center mark:
    /// the script "The Finals" wordmark for 2004–2017, the redesigned
    /// trophy from 2022 on, and the classic trophy for everything else.
    let playoffYear: Int

    static let cardHeight: CGFloat = 140

    private let logoSize: CGFloat = 46

    var body: some View {
        content
            .padding(.horizontal, 20)
            .frame(height: Self.cardHeight)
            .frame(maxWidth: .infinity)
            .background(background)
            .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    @ViewBuilder
    private var content: some View {
        if let series {
            let highDimmed = series.isComplete && series.winner != series.highSeedAbbr
            let lowDimmed = series.isComplete && series.winner != series.lowSeedAbbr
            HStack(spacing: 0) {
                teamColumn(abbr: series.highSeedAbbr, dimmed: highDimmed)
                Spacer()
                winsText(series.highSeedSeriesWins, dimmed: highDimmed)
                Spacer()
                centerMark
                Spacer()
                winsText(series.lowSeedSeriesWins, dimmed: lowDimmed)
                Spacer()
                teamColumn(abbr: series.lowSeedAbbr, dimmed: lowDimmed)
            }
        } else {
            HStack(spacing: 0) {
                placeholderColumn
                Spacer()
                centerMark.opacity(0.35)
                Spacer()
                placeholderColumn
            }
        }
    }

    /// Each team's color holds pure near its edge, then the two fade
    /// directly into each other across the middle. The in-between stops are
    /// mixed in OKLab space: perceptual interpolation keeps lightness even
    /// through the transition, so any pairing melts together seamlessly
    /// instead of dipping through the muddy midtones of an sRGB blend. The
    /// bottom still darkens slightly so edge text stays legible.
    @ViewBuilder
    private var background: some View {
        if let series {
            LinearGradient(
                stops: teamBlendStops(
                    from: "\(series.highSeedAbbr)Color",
                    to: "\(series.lowSeedAbbr)Color"
                ),
                startPoint: .leading,
                endPoint: .trailing
            )
            .overlay(
                LinearGradient(
                    colors: [.black.opacity(0), .black.opacity(0.3)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
        } else {
            Color("CellBackground")
        }
    }

    /// Losing team keeps its logo at full strength, matching the compact
    /// card's treatment — only the text drops back.
    private func teamColumn(abbr: String, dimmed: Bool) -> some View {
        VStack(spacing: 6) {
            Image("\(abbr)Logo")
                .resizable()
                .scaledToFit()
                .frame(width: logoSize, height: logoSize)

            Text(abbr)
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(.white.opacity(dimmed ? 0.5 : 1))
        }
    }

    private func winsText(_ wins: Int, dimmed: Bool) -> some View {
        Text("\(wins)")
            .font(.system(size: 28, weight: .semibold).monospacedDigit())
            .foregroundColor(.white.opacity(dimmed ? 0.5 : 1))
    }

    @ViewBuilder
    private var centerMark: some View {
        switch playoffYear {
        case 2022...:
            Image("Finals2022Logo")
                .resizable()
                .scaledToFit()
                .frame(height: 76)
        case 2004...2017:
            // Wide script wordmark rather than a portrait trophy: cap the
            // width so it doesn't crowd the win counts beside it.
            Image("Finals2004Logo")
                .resizable()
                .scaledToFit()
                .frame(width: 120, height: 76)
        default:
            Image("NBATrophy")
                .resizable()
                .scaledToFit()
                .frame(height: 76)
        }
    }

    private var placeholderColumn: some View {
        VStack(spacing: 6) {
            Circle()
                .strokeBorder(Color.white.opacity(0.15), lineWidth: 1)
                .frame(width: logoSize, height: logoSize)

            Text("TBD")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(.white.opacity(0.3))
        }
    }
}

// MARK: - OKLab team-color blending

/// Gradient stops holding each named color pure until 30% in from its
/// edge, with the middle 40% sampled from an OKLab-space mix of the two.
private func teamBlendStops(from highAsset: String, to lowAsset: String) -> [Gradient.Stop] {
    guard let high = UIColor(named: highAsset), let low = UIColor(named: lowAsset) else {
        // Missing colorset: plain two-color fade beats crashing on math.
        return [
            .init(color: Color(highAsset), location: 0.3),
            .init(color: Color(lowAsset), location: 0.7)
        ]
    }
    let a = oklab(high), b = oklab(low)
    let steps = 8
    return (0...steps).map { i in
        let t = CGFloat(i) / CGFloat(steps)
        let mixed = (a.0 + (b.0 - a.0) * t, a.1 + (b.1 - a.1) * t, a.2 + (b.2 - a.2) * t)
        return .init(color: color(oklab: mixed), location: 0.3 + 0.4 * t)
    }
}

/// sRGB → OKLab (Björn Ottosson's constants).
private func oklab(_ color: UIColor) -> (CGFloat, CGFloat, CGFloat) {
    var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, alpha: CGFloat = 0
    color.getRed(&r, green: &g, blue: &b, alpha: &alpha)
    func lin(_ c: CGFloat) -> CGFloat { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
    let (lr, lg, lb) = (lin(r), lin(g), lin(b))
    let l = cbrt(0.4122214708 * lr + 0.5363325363 * lg + 0.0514459929 * lb)
    let m = cbrt(0.2119034982 * lr + 0.6806995451 * lg + 0.1073969566 * lb)
    let s = cbrt(0.0883024619 * lr + 0.2817188376 * lg + 0.6299787005 * lb)
    return (0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
            1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
            0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)
}

/// OKLab → sRGB, clamped to gamut.
private func color(oklab: (CGFloat, CGFloat, CGFloat)) -> Color {
    let (L, a, b) = oklab
    let l = pow(L + 0.3963377774 * a + 0.2158037573 * b, 3)
    let m = pow(L - 0.1055613458 * a - 0.0638541728 * b, 3)
    let s = pow(L - 0.0894841775 * a - 1.2914855480 * b, 3)
    func srgb(_ c: CGFloat) -> CGFloat {
        let v = max(0, min(1, c))
        return v <= 0.0031308 ? 12.92 * v : 1.055 * pow(v, 1 / 2.4) - 0.055
    }
    return Color(
        red: srgb(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s),
        green: srgb(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s),
        blue: srgb(-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s)
    )
}

#Preview("Finals Card") {
    VStack(spacing: 16) {
        FinalsSeriesCard(series: PlayoffSeries(
            seriesId: 15,
            seriesDesc: "NBA Finals",
            highSeedNbr: 1,
            highSeedAbbr: "BOS",
            highSeedName: "Boston Celtics",
            highSeedConf: "East",
            highSeedSeriesWins: 4,
            lowSeedNbr: 5,
            lowSeedAbbr: "DAL",
            lowSeedName: "Dallas Mavericks",
            lowSeedConf: "West",
            lowSeedSeriesWins: 1,
            game_one_date: "2024-06-06",
            games: []
        ), playoffYear: 2024)
        FinalsSeriesCard(series: nil, playoffYear: 2008)
    }
    .padding()
    .background(Color.black)
}

#Preview("Completed Series") {
    BracketSeriesCard(series: PlayoffSeries(
        seriesId: 1,
        seriesDesc: "First Round",
        highSeedNbr: 1,
        highSeedAbbr: "BOS",
        highSeedName: "Boston Celtics",
        highSeedConf: "East",
        highSeedSeriesWins: 4,
        lowSeedNbr: 8,
        lowSeedAbbr: "MIA",
        lowSeedName: "Miami Heat",
        lowSeedConf: "East",
        lowSeedSeriesWins: 1,
        game_one_date: "2024-04-21",
        games: []
    ))
    .frame(width: 170)
    .padding()
    .background(Color.black)
}

#Preview("In Progress + TBD") {
    VStack(spacing: 12) {
        BracketSeriesCard(series: PlayoffSeries(
            seriesId: 2,
            seriesDesc: "Second Round",
            highSeedNbr: 2,
            highSeedAbbr: "NYK",
            highSeedName: "New York Knicks",
            highSeedConf: "East",
            highSeedSeriesWins: 3,
            lowSeedNbr: 3,
            lowSeedAbbr: "MIL",
            lowSeedName: "Milwaukee Bucks",
            lowSeedConf: "East",
            lowSeedSeriesWins: 2,
            game_one_date: "2025-05-01",
            games: []
        ))
        BracketSeriesCard(series: nil)
    }
    .frame(width: 170)
    .padding()
    .background(Color.black)
}
