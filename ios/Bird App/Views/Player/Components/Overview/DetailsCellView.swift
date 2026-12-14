import SwiftUI
import FlagAndCountryCode

struct DetailsCellView: View {
    let playerInfo: PlayerInfo
    
    /// College info extracted separately so it can be rendered as a special cell with a logo.
    private var collegeName: String? {
        playerInfo.college?.name
    }

    private var collegeSubText: String {
        if let college = playerInfo.college {
            return college.is_college ? "College" : "Pre-NBA"
        }
        return "College"
    }

    /// The asset name for the college logo, e.g. "DukeLogo".
    private var collegeLogoName: String? {
        guard let name = collegeName else { return nil }
        let assetName = "\(name)Logo"
        return UIImage(named: assetName) != nil ? assetName : nil
    }

    private var details: [(mainText: String, subText: String, isCountry: Bool, isoCode: String)] {
        var detailsArray: [(mainText: String, subText: String, isCountry: Bool, isoCode: String)] = []

        if let birthDate = playerInfo.birthDate {
            let age = calculateAge(from: birthDate)
            detailsArray.append((mainText: "\(age)", subText: "Age", isCountry: false, isoCode: "US"))
        }

        // College — handled as a special cell in the grid
        detailsArray.append((mainText: collegeName ?? "N/A", subText: collegeSubText, isCountry: false, isoCode: "US"))

        // Height (convert from cm to feet/inches if available)
        if let height = playerInfo.height {
            let heightInches = height / 2.54
            let feet = Int(heightInches / 12)
            let inches = Int(heightInches.truncatingRemainder(dividingBy: 12))
            detailsArray.append((mainText: "\(feet)' \(inches)\"", subText: "Height", isCountry: false, isoCode: "US"))
        }

        if let jersey = playerInfo.jerseyNumber {
            detailsArray.append((mainText: "#\(jersey)", subText: "Jersey", isCountry: false, isoCode: "US"))
        }

        if let country = playerInfo.country {
            detailsArray.append((mainText: country.alpha3, subText: "Country", isCountry: true, isoCode: country.name))
        } else {
            detailsArray.append((mainText: "USA", subText: "Country", isCountry: true, isoCode: "US"))
        }

        // Weight (convert from kg to lbs if available)
        if let weight = playerInfo.weight {
            let weightLbs = Int(weight * 2.20462)
            detailsArray.append((mainText: "\(weightLbs) lbs", subText: "Weight", isCountry: false, isoCode: "US"))
        }

        return detailsArray
    }
    
    var body: some View {
        VStack(alignment: .center, spacing: 16) {
            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 4),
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
                        DetailItemView(
                            mainText: detail.mainText,
                            isoCode: detail.isoCode,
                            subText: detail.subText,
                            isCountry: detail.isCountry
                        )
                    }
                }
            }
            .padding(.horizontal, 0)
            .padding(.vertical, 16)
        }
        .frame(maxWidth: .infinity)
        .cellSurface(cornerRadius: 12)
    }
    
    private func calculateAge(from birthDateString: String) -> Int {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        
        guard let birthDate = formatter.date(from: birthDateString) else {
            return 0
        }
        
        let calendar = Calendar.current
        let now = Date()
        let ageComponents = calendar.dateComponents([.year], from: birthDate, to: now)
        
        return ageComponents.year ?? 0
    }
}

struct DetailItemView: View {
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
                        .font(.system(size: 15, weight: .regular))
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

struct CollegeDetailItemView: View {
    let collegeName: String
    let subText: String
    let logoName: String?

    var body: some View {
        VStack(spacing: 2) {
            ZStack {
                if let logoName = logoName {
                    HStack(alignment: .center, spacing: 6) {
                        Image(logoName)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 20, height: 20)
                        collegeText(size: 13, weight: .medium)
                    }
                } else {
                    collegeText(size: 14, weight: .regular)
                }
            }
            .frame(height: 32, alignment: .center)

            Text(subText)
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(0.5))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
        .frame(maxWidth: .infinity)
    }

    /// Wraps naturally across the column's full width and shrinks as far as it
    /// needs to, so a long name like "St. Vincent-St. Mary" always shows in
    /// full rather than ellipsizing.
    ///
    /// Three things used to prevent that, and all three are gone: the name was
    /// pre-split so every word got its own line (four lines for this school,
    /// while the column had width to spare), a 2-line cap then truncated it,
    /// and .fixedSize(vertical:) pinned the text to its ideal height so the
    /// scale factor could never take effect.
    private func collegeText(size: CGFloat, weight: Font.Weight) -> some View {
        Text(collegeName)
            .font(.system(size: size, weight: weight))
            .foregroundColor(.white)
            .lineLimit(3)
            .minimumScaleFactor(0.25)
            .multilineTextAlignment(.center)
    }
}

// MARK: - Preview
#if DEBUG
struct DetailsCellView_Previews: PreviewProvider {
    static var previews: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            DetailsCellView(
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
                    college: College(college_id: 1, name: "St Vincent St. Marys (HS)", is_college: true),
                    country: Country(country_id: 697, name: "US", alpha3: "USA"),
                    draftYear: 2003,
                    draftNumber: 1,
                    draftRound: "1",
                    countryId: 697,
                    collegeId: 460,
                    active: "true",
                    instaHandle: "kingjames"
                )
            )
            .padding(.horizontal)
        }
        .preferredColorScheme(.dark)
    }
}
#endif
