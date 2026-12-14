import SwiftUI

struct AccoladesCell: View {
    let awards: Awards
    @State private var expandedAwards: Set<String> = []
    
    // Map API award titles to display titles (using exact API format)
    private let awardTitleMapping: [String: String] = [
        "Hall of Fame Inductee": "Hall of Fame Inductee",

        "NBA Most Valuable Player": "NBA Most Valuable Player",
        "NBA Defensive Player of the Year": "NBA Defensive Player of the Year",
        "NBA Sixth Man of the Year": "NBA Sixth Man of the Year",
        "NBA Rookie of the Year": "NBA Rookie of the Year",
        "NBA Most Improved Player": "NBA Most Improved Player",
        "NBA Clutch Player of the Year": "NBA Clutch Player of the Year",
        "NBA Comeback Player of the Year": "NBA Comeback Player of the Year",

        "NBA All-Star": "NBA All-Star",
        "NBA All-Star Most Valuable Player": "NBA All-Star MVP",
        "All-NBA": "All-NBA Team",
        "All-Defensive Team": "All-Defensive Team",
        "All-Rookie Team": "All-Rookie Team",

        "NBA Champion": "NBA Champion",
        "NBA Finals Most Valuable Player": "NBA Finals MVP",

        "NBA In-Season Tournament Most Valuable Player": "NBA IST MVP",
        "NBA In-Season Tournament All-Tournament": "NBA All-Tournament Team",

        "Olympic Gold Medal": "Olympic Gold Medal",
        "Olympic Silver Medal": "Olympic Silver Medal",
        "Olympic Bronze Medal": "Olympic Bronze Medal",
        "Olympic Appearance": "Olympic Appearance"
    ]

    private let awardCategories: [String: [String]] = [
        "Career": [
            "Hall of Fame Inductee"
        ],
        "Regular Season": [
            "NBA Most Valuable Player",
            "NBA Defensive Player of the Year",
            "NBA Sixth Man of the Year",
            "NBA Rookie of the Year",
            "NBA Most Improved Player",
            "NBA Clutch Player of the Year",
            "NBA Comeback Player of the Year",
            "NBA All-Star",
            "NBA All-Star MVP",
            "All-NBA Team",
            "All-Defensive Team",
            "All-Rookie Team"
        ],
        "Playoffs": [
            "NBA Champion",
            "NBA Finals MVP"
        ],
        "In-Season Tournament": [
            "NBA IST MVP",
            "NBA All-Tournament Team"
        ],
        "International": [
            "Olympic Gold Medal",
            "Olympic Silver Medal",
            "Olympic Bronze Medal",
            "Olympic Appearance"
        ]
    ]

    private let categoryOrder = ["Career", "Regular Season", "Playoffs", "In-Season Tournament", "International"]
    
    // Transform awards to include display title and team designation
    private var transformedAwards: [(displayTitle: String, award: Award)] {
        awards.compactMap { award -> (displayTitle: String, award: Award)? in
            guard let baseTitle = awardTitleMapping[award.title] else { return nil }
            
            var displayTitle = baseTitle
            if let teamNumber = award.teamNumber, teamNumber > 0 {
                if baseTitle == "All-NBA Team" {
                    displayTitle = "\(teamNumber)\(getOrdinalSuffix(Int64(teamNumber))) Team All-NBA"
                } else if baseTitle == "All-Defensive Team" {
                    displayTitle = "\(teamNumber)\(getOrdinalSuffix(Int64(teamNumber))) Team All-Defensive"
                } else if baseTitle == "All-Rookie Team" {
                    displayTitle = "\(teamNumber)\(getOrdinalSuffix(Int64(teamNumber))) Team All-Rookie"
                }
            }
            
            return (displayTitle: displayTitle, award: award)
        }
    }
    
    private var categorizedAwards: [(category: String, awards: [(title: String, awards: [Award])])] {
        var result: [(category: String, awards: [(title: String, awards: [Award])])] = []
        
        for category in categoryOrder {
            guard let categoryTitles = awardCategories[category] else { continue }
            
            // Filter transformed awards that belong to this category
            let categoryAwards = transformedAwards.filter { transformedAward in
                categoryTitles.contains { categoryTitle in
                    transformedAward.displayTitle == categoryTitle ||
                    transformedAward.displayTitle.contains(categoryTitle.replacingOccurrences(of: " Team", with: ""))
                }
            }
            
            let grouped = Dictionary(grouping: categoryAwards, by: { $0.displayTitle })
                .map { (title: $0.key, awards: $0.value.map { $0.award }) }
                .sorted { lhs, rhs in
                    let lhsBase = lhs.title.components(separatedBy: " Team ").last ?? lhs.title
                    let rhsBase = rhs.title.components(separatedBy: " Team ").last ?? rhs.title
                    
                    let lhsIndex = categoryTitles.firstIndex(where: { lhsBase.contains($0.replacingOccurrences(of: " Team", with: "")) }) ?? Int.max
                    let rhsIndex = categoryTitles.firstIndex(where: { rhsBase.contains($0.replacingOccurrences(of: " Team", with: "")) }) ?? Int.max
                    
                    if lhsIndex != rhsIndex {
                        return lhsIndex < rhsIndex
                    }
                    
                    // If same base award, sort by team number
                    return lhs.title < rhs.title
                }
            
            if !grouped.isEmpty {
                result.append((category: category, awards: grouped))
            }
        }
        
        return result
    }
    
    var body: some View {
        // Only render if awards exist
        if !awards.isEmpty {
            VStack(alignment: .leading, spacing: 16) {
                Text("Accolades")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 16)

                VStack(spacing: 0) {
                    ForEach(Array(categorizedAwards.enumerated()), id: \.element.category) { index, categoryGroup in
                        VStack(spacing: 0) {
                            Text(categoryGroup.category)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.gray.opacity(0.6))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 16)
                                .padding(.top, index == 0 ? 0 : 20)
                                .padding(.bottom, 8)

                            VStack(spacing: 0) {
                                ForEach(categoryGroup.awards, id: \.title) { awardGroup in
                                    awardRow(for: awardGroup)
                                }
                            }

                            if index < categorizedAwards.count - 1 {
                                Divider()
                                    .padding(.horizontal, 16)
                                    .padding(.top, 16)
                            }
                        }
                    }
                }
                .padding(.bottom, 16)
            }
            .cellSurface(cornerRadius: 12)
        }
    }

    private func awardRow(for awardGroup: (title: String, awards: [Award])) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                    if expandedAwards.contains(awardGroup.title) {
                        expandedAwards.remove(awardGroup.title)
                    } else {
                        expandedAwards.insert(awardGroup.title)
                    }
                }
            }) {
                HStack(spacing: 12) {
                    Text(awardGroup.title)
                        .font(.system(size: 15, weight: .regular))
                        .foregroundColor(.white)

                    Spacer()

                    Text("\(awardGroup.awards.count)×")
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundColor(.gray)

                    Image(systemName: "chevron.down")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.gray.opacity(0.6))
                        .rotationEffect(.degrees(expandedAwards.contains(awardGroup.title) ? 180 : 0))
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .contentShape(Rectangle())
            }
            .buttonStyle(PlainButtonStyle())

            if expandedAwards.contains(awardGroup.title) {
                Text(formatSeasons(awardGroup.awards))
                    .font(.system(size: 14, weight: .regular))
                    .foregroundColor(.gray.opacity(0.8))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 12)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
    
    private func getOrdinalSuffix(_ number: Int64) -> String {
        switch number {
        case 1: return "st"
        case 2: return "nd"
        case 3: return "rd"
        default: return "th"
        }
    }
    
    private func formatSeasons(_ awards: [Award]) -> String {
        // Always comma-separated, wrapping naturally to multiple lines
        // Season is now already formatted as a string (e.g., "2012-13")
        return awards.map { $0.season }.joined(separator: ", ")
    }
}

// MARK: - Preview
#if DEBUG
struct AccoladesCell_Previews: PreviewProvider {
    static var previews: some View {
        AccoladesCell(awards: [
            Award(season: "2016", title: "Hall of Fame Inductee", teamNumber: 0),

            Award(season: "2008-09", title: "NBA Most Valuable Player", teamNumber: 0),
            Award(season: "2009-10", title: "NBA Most Valuable Player", teamNumber: 0),
            Award(season: "2011-12", title: "NBA Most Valuable Player", teamNumber: 0),
            Award(season: "2012-13", title: "NBA Most Valuable Player", teamNumber: 0),
            Award(season: "2007-08", title: "NBA Defensive Player of the Year", teamNumber: 0),
            Award(season: "2003-04", title: "NBA Rookie of the Year", teamNumber: 0),
            Award(season: "2006-07", title: "NBA Most Improved Player", teamNumber: 0),

            Award(season: "2004-05", title: "NBA All-Star", teamNumber: 0),
            Award(season: "2005-06", title: "NBA All-Star", teamNumber: 0),
            Award(season: "2006-07", title: "NBA All-Star", teamNumber: 0),
            Award(season: "2007-08", title: "NBA All-Star", teamNumber: 0),
            Award(season: "2008-09", title: "NBA All-Star", teamNumber: 0),
            Award(season: "2009-10", title: "NBA All-Star", teamNumber: 0),
            Award(season: "2010-11", title: "NBA All-Star", teamNumber: 0),
            Award(season: "2011-12", title: "NBA All-Star", teamNumber: 0),
            Award(season: "2012-13", title: "NBA All-Star", teamNumber: 0),
            Award(season: "2013-14", title: "NBA All-Star", teamNumber: 0),
            Award(season: "2014-15", title: "NBA All-Star", teamNumber: 0),
            Award(season: "2015-16", title: "NBA All-Star", teamNumber: 0),
            Award(season: "2008-09", title: "NBA All-Star Most Valuable Player", teamNumber: 0),
            Award(season: "2005-06", title: "All-NBA", teamNumber: 1),
            Award(season: "2007-08", title: "All-NBA", teamNumber: 1),
            Award(season: "2008-09", title: "All-NBA", teamNumber: 1),
            Award(season: "2018-19", title: "All-NBA", teamNumber: 3),
            Award(season: "2008-09", title: "All-Defensive Team", teamNumber: 1),
            Award(season: "2013-14", title: "All-Defensive Team", teamNumber: 2),
            Award(season: "2003-04", title: "All-Rookie Team", teamNumber: 1),

            Award(season: "2011-12", title: "NBA Champion", teamNumber: 0),
            Award(season: "2012-13", title: "NBA Champion", teamNumber: 0),
            Award(season: "2015-16", title: "NBA Champion", teamNumber: 0),
            Award(season: "2011-12", title: "NBA Finals Most Valuable Player", teamNumber: 0),
            Award(season: "2012-13", title: "NBA Finals Most Valuable Player", teamNumber: 0),

            Award(season: "2023-24", title: "NBA In-Season Tournament Most Valuable Player", teamNumber: 0),

            Award(season: "2008", title: "Olympic Gold Medal", teamNumber: 0),
            Award(season: "2012", title: "Olympic Gold Medal", teamNumber: 0),
            Award(season: "2004", title: "Olympic Bronze Medal", teamNumber: 0)
        ])
        .previewLayout(.sizeThatFits)
        .padding()
        .preferredColorScheme(.dark)
    }
}
#endif
