//  The view every screen should use to show a team's mark, so a 2005 row gets the
//  SuperSonics and not the Thunder.
import Foundation
import SwiftUI

/// A franchise's logo for a season, falling back to its abbreviation when there is
/// no artwork - never to today's logo, which is the mistake this replaces.
///
///     TeamLogo(teamID: standing.teamId, season: viewModel.selectedSeason, size: 24)
///     TeamLogo(abbreviation: game.homeTeamAbbr, season: game.seasonId / 10)
///
/// Pass `season: nil` for anything that is always current (live games, odds).
struct TeamLogo: View {
    private let teamID: Int64?
    private let abbreviation: String?
    private let season: Int?
    private let size: CGFloat
    private let showsTextFallback: Bool

    init(teamID: Int64, season: Int?, size: CGFloat = 24, showsTextFallback: Bool = true) {
        self.teamID = teamID
        self.abbreviation = nil
        self.season = season
        self.size = size
        self.showsTextFallback = showsTextFallback
    }

    init(abbreviation: String?, season: Int?, size: CGFloat = 24, showsTextFallback: Bool = true) {
        self.teamID = nil
        self.abbreviation = abbreviation
        self.season = season
        self.size = size
        self.showsTextFallback = showsTextFallback
    }

    private var era: TeamEra? {
        if let teamID {
            return TeamAssets.era(teamID: teamID, season: season)
        }
        if let abbreviation {
            return TeamAssets.era(abbreviation: abbreviation, season: season)
        }
        return nil
    }

    var body: some View {
        if let asset = era?.logoAssetName {
            Image(asset)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: size, height: size)
        } else if showsTextFallback, let code = era?.abbreviation ?? abbreviation, !code.isEmpty {
            Text(code)
                .font(.system(size: max(9, size * 0.38), weight: .semibold, design: .rounded))
                .foregroundColor(.white.opacity(0.65))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(width: size, height: size)
        } else {
            Color.clear.frame(width: size, height: size)
        }
    }
}

// MARK: - String and colour helpers for existing call sites

extension TeamAssets {
    /// Era-correct asset name, falling back to the team's current asset so a view
    /// that already builds `"\(abbr)Logo"` strings can swap in place.
    static func logoName(abbreviation: String, season: Int?) -> String {
        logo(abbreviation: abbreviation, season: season) ?? "\(abbreviation)Logo"
    }

    static func logoName(teamID: Int64, fallbackAbbreviation: String, season: Int?) -> String {
        logo(teamID: teamID, season: season) ?? "\(fallbackAbbreviation)Logo"
    }
}

// MARK: - Colours

extension Color {
    /// Builds a colour from the dataset's "#RRGGBB" strings.
    init?(teamHex: String?) {
        guard let raw = teamHex?.trimmingCharacters(in: .whitespacesAndNewlines) else { return nil }
        let hex = raw.hasPrefix("#") ? String(raw.dropFirst()) : raw
        guard hex.count == 6, let value = Int(hex, radix: 16) else { return nil }
        self.init(
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255
        )
    }

    /// The colour a fan names first, for fills and accents.
    static func teamSignature(teamID: Int64, season: Int?) -> Color? {
        Color(teamHex: TeamAssets.colors(teamID: teamID, season: season)?.signature)
    }

    /// Era colour for a team, falling back to the <ABBR>Color asset so existing
    /// `Color("\(abbr)Color")` call sites can swap in place.
    static func team(_ abbreviation: String, season: Int?) -> Color {
        Color(teamHex: TeamAssets.era(abbreviation: abbreviation, season: season)?.colors?.signature)
            ?? Color("\(abbreviation)Color")
    }

    static func team(teamID: Int64, fallbackAbbreviation: String, season: Int?) -> Color {
        teamSignature(teamID: teamID, season: season) ?? Color("\(fallbackAbbreviation)Color")
    }

    /// Black or white, whichever reads on top of `hex`.
    static func readableText(onHex hex: String) -> Color {
        let raw = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard raw.count == 6, let value = Int(raw, radix: 16) else { return .black }
        let channels = [(value >> 16) & 0xFF, (value >> 8) & 0xFF, value & 0xFF].map { Double($0) / 255 }
        let linear = channels.map { $0 <= 0.03928 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
        let luminance = 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
        return luminance > 0.45 ? .black : .white
    }
}

extension TeamAssets {
    /// Colour for a control sitting on the team fade - the Done button in the
    /// player sheets. Uses the team's own second colour (Lakers gold on purple,
    /// Celtics white on green, Nets black on white) and only falls back to plain
    /// white or black when that pairing would not read against the fade.
    static func headerControlColor(abbreviation: String?, season: Int?, over surface: String = "#1C1C1E") -> Color {
        guard let abbreviation,
              let colors = era(abbreviation: abbreviation, season: season)?.colors,
              let signature = colors.signature else { return .white }

        // The header sits on the fade, not the surface: signature at 60% over it.
        let fade = blendHex(signature, with: surface, amount: 0.6)
        if let complement = colors.complement, contrastBetween(complement, fade) >= 4.0 {
            return Color(teamHex: complement) ?? .white
        }
        return contrastBetween("#FFFFFF", fade) >= contrastBetween("#000000", fade) ? .white : .black
    }

    /// Fill plus a text colour that reads on it, for a small badge in team colours.
    /// Uses the on-dark variant so the badge also separates from a dark cell.
    static func badge(teamID: Int64? = nil, abbreviation: String? = nil, season: Int?) -> (fill: Color, text: Color)? {
        let found: TeamEra?
        if let teamID {
            found = era(teamID: teamID, season: season)
        } else if let abbreviation {
            found = era(abbreviation: abbreviation, season: season)
        } else {
            found = nil
        }
        guard let hex = found?.colors?.onDark ?? found?.colors?.signature,
              let fill = Color(teamHex: hex) else { return nil }
        return (fill, Color.readableText(onHex: hex))
    }
}

// MARK: - Preview

#Preview {
    ZStack {
        Color("BackgroundColor").ignoresSafeArea()
        VStack(spacing: 18) {
            ForEach([1977, 1995, 2005, 2008, 2025], id: \.self) { season in
                HStack(spacing: 14) {
                    Text(String(season)).font(.caption).foregroundColor(.secondary).frame(width: 40)
                    TeamLogo(teamID: 1610612760, season: season, size: 34)   // Sonics -> Thunder
                    TeamLogo(teamID: 1610612746, season: season, size: 34)   // Braves -> Clippers
                    TeamLogo(teamID: 1610612766, season: season, size: 34)   // Hornets/Bobcats gap
                    TeamLogo(abbreviation: "SEA", season: season, size: 34)  // historical code
                    TeamLogo(abbreviation: "TOT", season: season, size: 34)  // not a team
                }
            }
        }
    }
    .preferredColorScheme(.dark)
}

// MARK: - Colour maths

private func hexChannels(_ hex: String) -> (Double, Double, Double)? {
    let raw = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
    guard raw.count == 6, let value = Int(raw, radix: 16) else { return nil }
    return (Double((value >> 16) & 0xFF) / 255,
            Double((value >> 8) & 0xFF) / 255,
            Double(value & 0xFF) / 255)
}

private func relativeLuminance(_ c: (Double, Double, Double)) -> Double {
    let f: (Double) -> Double = { $0 <= 0.03928 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
    return 0.2126 * f(c.0) + 0.7152 * f(c.1) + 0.0722 * f(c.2)
}

/// WCAG contrast between two hex colours; 1 = identical, 21 = black on white.
func contrastBetween(_ a: String, _ b: String) -> Double {
    guard let ca = hexChannels(a), let cb = hexChannels(b) else { return 1 }
    let la = relativeLuminance(ca), lb = relativeLuminance(cb)
    return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
}

/// `amount` of `hex` laid over `base`, matching what the fade gradient does.
func blendHex(_ hex: String, with base: String, amount: Double) -> String {
    guard let c = hexChannels(hex), let b = hexChannels(base) else { return hex }
    let mix = (c.0 * amount + b.0 * (1 - amount),
               c.1 * amount + b.1 * (1 - amount),
               c.2 * amount + b.2 * (1 - amount))
    return String(format: "#%02X%02X%02X",
                  Int((mix.0 * 255).rounded()), Int((mix.1 * 255).rounded()), Int((mix.2 * 255).rounded()))
}
