import SwiftUI
import FlagAndCountryCode

struct InactivePlayerDetailCell: View {
    let playerInfo: PlayerInfo

    private var collegeName: String? {
        playerInfo.college?.name
    }

    private var collegeLogoName: String? {
        guard let name = collegeName else { return nil }
        let assetName = "\(name)Logo"
        return UIImage(named: assetName) != nil ? assetName : nil
    }

    private var details: [(mainText: String, subText: String, isCountry: Bool, isoCode: String)] {
        var detailsArray: [(mainText: String, subText: String, isCountry: Bool, isoCode: String)] = []

        if let college = playerInfo.college {
            let subText = college.is_college ? "College" : "Pre-NBA"
            detailsArray.append((mainText: college.name, subText: subText, isCountry: false, isoCode: "US"))
        } else {
            detailsArray.append((mainText: "N/A", subText: "College", isCountry: false, isoCode: "US"))
        }

        if let country = playerInfo.country {
            detailsArray.append((mainText: country.alpha3, subText: "Country", isCountry: true, isoCode: country.name))
        } else {
            detailsArray.append((mainText: "USA", subText: "Country", isCountry: true, isoCode: "US"))
        }

        let debutYear = seasonIdToYear(playerInfo.debut_season_id)
        if let year = debutYear {
            let nextYear = String(year + 1).suffix(2)
            detailsArray.append((mainText: "\(year)-\(nextYear)", subText: "Debut", isCountry: false, isoCode: "US"))
        }

        let finalYear = seasonIdToYear(playerInfo.final_season_id)
        if let year = finalYear {
            let nextYear = String(year + 1).suffix(2)
            detailsArray.append((mainText: "\(year)-\(nextYear)", subText: "Final Season", isCountry: false, isoCode: "US"))
        }

        return detailsArray
    }

    var body: some View {
        VStack(alignment: .center, spacing: 16) {
            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 4),
                    GridItem(.flexible(), spacing: 4)
                ],
                spacing: 16
            ) {
                ForEach(details, id: \.subText) { detail in
                    let isCollegeCell = detail.subText == "College" || detail.subText == "Pre-NBA"

                    if isCollegeCell {
                        CollegeDetailItemView(
                            collegeName: detail.mainText,
                            subText: detail.subText,
                            logoName: collegeLogoName
                        )
                    } else {
                        InactiveDetailItemView(
                            mainText: detail.mainText,
                            isoCode: detail.isoCode,
                            subText: detail.subText,
                            isCountry: detail.isCountry
                        )
                    }
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 16)
        }
        .frame(maxWidth: .infinity)
        .cellSurface(cornerRadius: 12)
    }

    private func seasonIdToYear(_ seasonId: Int64?) -> Int? {
        guard let seasonId else { return nil }
        let seasonIdString = String(seasonId)
        guard seasonIdString.count == 5 else { return nil }

        let yearString = String(seasonIdString.prefix(4))
        guard let year = Int(yearString) else { return nil }

        return year
    }
}

struct InactiveDetailItemView: View {
    let mainText: String
    let isoCode: String
    let subText: String
    let isCountry: Bool

    var body: some View {
        VStack(spacing: 2) {
            // Fixed height container for main text to ensure alignment
            ZStack {
                if isCountry, let countryInfo = CountryFlagInfo.all.first(where: { $0.code == isoCode }) {
                    HStack(spacing: 6) {
                        countryInfo.getCountryImage(with: .circle)

                        Text(mainText)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(.white)
                    }
                } else {
                    Text(mainText)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .multilineTextAlignment(.center)
                }
            }
            .frame(height: 32, alignment: .center) // Fixed height for alignment

            Text(subText)
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(0.5))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
        .frame(maxWidth: .infinity)
    }
}
