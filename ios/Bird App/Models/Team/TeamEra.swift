//  Which name, logo and colours a franchise wore in a given season, back to the
//  1976-77 merger. Reads the bundled team_eras dataset once.
import Foundation
import UIKit

// MARK: - Model

struct TeamEraColors: Decodable {
    /// The brand colour, for fills and gradients.
    let primary: String?
    let secondary: String?
    let tertiary: String?
    /// The colour a fan names first - Lakers purple, Celtics green, Nuggets gold.
    let signature: String?
    /// The other half of the pair - Lakers gold, Celtics white, Bulls black.
    /// White and black appear here only when they really are the team's second
    /// colour, not just because the raw palette listed them.
    let complement: String?
    /// `signature` lightened only as far as it needs to clear 3:1 on the dark cell
    /// background. Use this for text and icons, `signature` for everything else.
    let onDark: String?
}

/// One stretch over which the name, logo and colours all stayed put. Seasons are
/// start years: `from: 2013` is the 2013-14 season, `to == nil` means current.
struct TeamEra: Decodable, Identifiable {
    let from: Int
    let to: Int?
    let city: String
    let nickname: String
    let displayName: String
    let abbreviation: String
    let logo: String
    let colors: TeamEraColors?

    var id: String { "\(from)-\(logo)" }

    func covers(season: Int) -> Bool {
        season >= from && season <= (to ?? Int.max)
    }

    /// The asset name only when the catalog really has it, so a missing file
    /// leaves a gap instead of an empty frame.
    var logoAssetName: String? {
        UIImage(named: logo) != nil ? logo : nil
    }
}

struct TeamEraAlias: Decodable {
    let from: Int
    let to: Int?
}

struct TeamEraFranchise: Decodable {
    let teamId: Int64
    let currentAbbreviation: String
    /// Every code this franchise has appeared under, with the seasons it applied
    /// to - SEA 1967-2007 and OKC 2008 onwards both point here.
    let aliases: [String: TeamEraAlias]
    let eras: [TeamEra]

    var currentEra: TeamEra? { eras.last }
}

// MARK: - Serving

/// The one place that answers "which logo/colour/name does this team get here?".
///
/// Resolve by `teamID` whenever the payload has one: it is stable across every
/// relocation. Abbreviations are a fallback and are only unambiguous together
/// with a season, because the same code can belong to different identities.
enum TeamAssets {
    private struct Document: Decodable {
        let franchises: [TeamEraFranchise]
        let nonTeamCodes: [String]?
    }

    private static let document: Document? = {
        guard let data = NSDataAsset(name: "TeamEras")?.data else {
            assertionFailure("TeamEras data set is missing from Assets.xcassets")
            return nil
        }
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        do {
            return try decoder.decode(Document.self, from: data)
        } catch {
            assertionFailure("TeamEras failed to decode: \(error)")
            return nil
        }
    }()

    private static let byTeamID: [Int64: TeamEraFranchise] = {
        guard let franchises = document?.franchises else { return [:] }
        return Dictionary(uniqueKeysWithValues: franchises.map { ($0.teamId, $0) })
    }()

    private static let byAbbreviation: [String: [(franchise: TeamEraFranchise, alias: TeamEraAlias)]] = {
        var index: [String: [(franchise: TeamEraFranchise, alias: TeamEraAlias)]] = [:]
        for franchise in document?.franchises ?? [] {
            for (code, alias) in franchise.aliases {
                index[code.uppercased(), default: []].append((franchise, alias))
            }
        }
        return index
    }()

    /// Codes that are not teams at all. "TOT" is the multi-team-season total row
    /// that season_averages returns for traded players.
    private static let nonTeamCodes: Set<String> = Set(document?.nonTeamCodes ?? ["TOT"])

    // MARK: Season

    /// The season a date belongs to, as a start year.
    ///
    /// The league year turns over on 1 July. The exception is 2020: the 2019-20
    /// season restarted in the bubble and ran to 11 October, so those games stay
    /// in 2019. Prefer a payload's own season id over this whenever there is one.
    static func season(for date: Date) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York") ?? calendar.timeZone
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        guard let year = parts.year, let month = parts.month, let day = parts.day else { return 0 }

        if year == 2020, month < 10 || (month == 10 && day <= 11) {
            return 2019
        }
        return month >= 7 ? year : year - 1
    }

    // MARK: Era lookup

    /// The era a franchise was in. A nil season means the current era; a season
    /// before the franchise's first returns nil rather than guessing.
    static func era(teamID: Int64, season: Int?) -> TeamEra? {
        guard let franchise = byTeamID[teamID] else { return nil }
        guard let season else { return franchise.currentEra }
        return franchise.eras.first { $0.covers(season: season) }
    }

    /// The era behind an abbreviation. Historical codes resolve through the alias
    /// table, so "SEA" with 1995 finds the SuperSonics and "OKC" finds the Thunder.
    static func era(abbreviation: String, season: Int?) -> TeamEra? {
        let code = abbreviation.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !code.isEmpty, !nonTeamCodes.contains(code) else { return nil }
        guard let candidates = byAbbreviation[code], !candidates.isEmpty else { return nil }

        guard let season else {
            // No season: the identity still using this code, else the only one.
            let open = candidates.first { $0.alias.to == nil } ?? candidates.first
            return open?.franchise.currentEra
        }
        let owner = candidates.first { season >= $0.alias.from && season <= ($0.alias.to ?? Int.max) }
            ?? (candidates.count == 1 ? candidates[0] : nil)
        guard let owner else { return nil }
        return owner.franchise.eras.first { $0.covers(season: season) }
    }

    static func era(teamID: Int64, on date: Date) -> TeamEra? {
        era(teamID: teamID, season: season(for: date))
    }

    static func era(abbreviation: String, on date: Date) -> TeamEra? {
        era(abbreviation: abbreviation, season: season(for: date))
    }

    // MARK: Assets

    /// Logo asset for a season, or nil when there is no era or no artwork - callers
    /// fall back to text rather than showing today's logo for an old season.
    static func logo(teamID: Int64, season: Int?) -> String? {
        era(teamID: teamID, season: season)?.logoAssetName
    }

    static func logo(abbreviation: String, season: Int?) -> String? {
        era(abbreviation: abbreviation, season: season)?.logoAssetName
    }

    /// Era-correct short name, so a 2005 row reads "SuperSonics" rather than "Thunder".
    static func nickname(teamID: Int64, season: Int?) -> String? {
        era(teamID: teamID, season: season)?.nickname
    }

    static func displayName(teamID: Int64, season: Int?) -> String? {
        era(teamID: teamID, season: season)?.displayName
    }

    static func colors(teamID: Int64, season: Int?) -> TeamEraColors? {
        era(teamID: teamID, season: season)?.colors
    }

    /// Every era a franchise has had, oldest first.
    static func eras(forTeamID teamID: Int64) -> [TeamEra] {
        byTeamID[teamID]?.eras ?? []
    }
}

// Keeps the call sites that already used TeamEras working.
typealias TeamEras = TeamAssets
