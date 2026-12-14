import SwiftUI
import UIKit

struct MorePlayerInfoCell: View {
    let playerInfo: PlayerInfo
    let isActive: Bool

    private var hasAnyData: Bool {
        if isActive {
            return hasDraftInfo || playerInfo.birthDate != nil || hasCareerYears || playerInfo.instaHandle != nil
        } else {
            return hasDraftInfo || playerInfo.instaHandle != nil
        }
    }

    private var hasDraftInfo: Bool {
        // Show draft info if we have draft year OR if draft round is "Undrafted"
        if playerInfo.draftRound?.lowercased() == "undrafted" {
            return true
        }
        // Otherwise, only show if we have both year and round
        return playerInfo.draftYear != nil && playerInfo.draftRound != nil
    }

    private var hasCareerYears: Bool {
        let startYear = seasonIdToYear(playerInfo.debut_season_id)
        let endYear = seasonIdToYear(playerInfo.final_season_id)
        return startYear != nil && endYear != nil
    }

    var body: some View {
        if hasAnyData {
            VStack(alignment: .leading, spacing: 0) {
                if hasDraftInfo {
                    MetadataRow(
                        icon: "chart.bar.doc.horizontal",
                        text: draftText
                    )
                }

                // Birth Date (only for active players)
                if isActive, let birthDate = playerInfo.birthDate {
                    MetadataRow(
                        icon: "gift.fill",
                        text: formatBirthDate(birthDate)
                    )
                }

                // Career Years (only for active players)
                if isActive, hasCareerYears {
                    MetadataRow(
                        icon: "calendar.badge.clock",
                        text: careerYearsText
                    )
                }

                if let handle = playerInfo.instaHandle {
                    Button(action: { openInstagram(handle: handle) }) {
                        MetadataRow(
                            icon: "InstagramLogo",
                            text: "@\(handle)",
                            isSystemIcon: false,
                            useTemplate: false
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .cellSurface(cornerRadius: 12)
        }
    }

    private var draftText: String {
        if playerInfo.draftRound?.lowercased() == "undrafted" {
            return "Undrafted"
        }

        // Otherwise, format as "Drafted #1 overall (2003 1st round)"
        guard let year = playerInfo.draftYear,
              let round = playerInfo.draftRound,
              let pick = playerInfo.draftNumber else {
            return "Draft information unavailable"
        }

        let roundSuffix = ordinalSuffix(for: Int(round) ?? 0)
        return "Drafted #\(pick) overall (\(year) \(round)\(roundSuffix) round)"
    }

    private func formatBirthDate(_ dateString: String) -> String {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"

        guard let date = dateFormatter.date(from: dateString) else {
            return "Born \(dateString)"
        }

        let outputFormatter = DateFormatter()
        outputFormatter.dateFormat = "MMMM d, yyyy"

        return "Born \(outputFormatter.string(from: date))"
    }

    private var careerYearsText: String {
        guard let startYear = seasonIdToYear(playerInfo.debut_season_id),
              let endYear = seasonIdToYear(playerInfo.final_season_id) else {
            return ""
        }

        return "\(startYear) - \(endYear)"
    }

    private func seasonIdToYear(_ seasonId: Int64?) -> Int? {
        guard let seasonId else { return nil }
        // Season IDs are formatted like 20250 for 2024-25 season
        // We want to extract the first 4 digits and convert to actual year
        let seasonIdString = String(seasonId)
        guard seasonIdString.count == 5 else { return nil }

        let yearString = String(seasonIdString.prefix(4))
        guard let year = Int(yearString) else { return nil }

        // Convert from season format (e.g., 2024 for 2024-25) to actual start year
        return year
    }

    private func ordinalSuffix(for round: Int) -> String {
        switch round {
        case 1: return "st"
        case 2: return "nd"
        case 3: return "rd"
        default: return "th"
        }
    }

    private func openInstagram(handle: String) {
        let appURL = URL(string: "instagram://user?username=\(handle)")!
        let webURL = URL(string: "https://www.instagram.com/\(handle)")!
        if UIApplication.shared.canOpenURL(appURL) {
            UIApplication.shared.open(appURL)
        } else {
            UIApplication.shared.open(webURL)
        }
    }
}

// MARK: - Preview
struct MorePlayerInfoCell_Previews: PreviewProvider {
    static var previews: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 16) {
                MorePlayerInfoCell(
                    playerInfo: PlayerInfo(
                        id: 2544,
                        firstName: "LeBron",
                        lastName: "James",
                        fullName: "LeBron James",
                        jerseyNumber: 23,
                        position: "Forward",
                        height: 205.7,
                        weight: 113.4,
                        birthDate: "1984-12-30",
                        debut_season_id: 20030,
                        final_season_id: 20250,
                        college: nil,
                        country: nil,
                        draftYear: 2003,
                        draftNumber: 1,
                        draftRound: "1",
                        countryId: 697,
                        collegeId: 460,
                        active: "true",
                        instaHandle: "kingjames"
                    ),
                    isActive: true
                )
                .padding(.horizontal)

                MorePlayerInfoCell(
                    playerInfo: PlayerInfo(
                        id: 1234,
                        firstName: "John",
                        lastName: "Doe",
                        fullName: "John Doe",
                        jerseyNumber: 10,
                        position: "Guard",
                        height: 190.0,
                        weight: 90.0,
                        birthDate: "1995-06-15",
                        debut_season_id: 20180,
                        final_season_id: 20230,
                        college: nil,
                        country: nil,
                        draftYear: nil,
                        draftNumber: nil,
                        draftRound: "Undrafted",
                        countryId: 697,
                        collegeId: nil,
                        active: "false",
                        instaHandle: nil
                    ),
                    isActive: false
                )
                .padding(.horizontal)

                MorePlayerInfoCell(
                    playerInfo: PlayerInfo(
                        id: 5678,
                        firstName: "Jane",
                        lastName: "Smith",
                        fullName: "Jane Smith",
                        jerseyNumber: 15,
                        position: "Forward",
                        height: 195.0,
                        weight: 85.0,
                        birthDate: "1997-03-22",
                        debut_season_id: 20190,
                        final_season_id: 20240,
                        college: nil,
                        country: nil,
                        draftYear: nil,
                        draftNumber: nil,
                        draftRound: nil,
                        countryId: 697,
                        collegeId: nil,
                        active: "true",
                        instaHandle: nil
                    ),
                    isActive: true
                )
                .padding(.horizontal)
            }
        }
    }
}
