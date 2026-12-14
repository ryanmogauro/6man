import SwiftUI

struct TeamInfoCellView: View {
    let teamInfo: TeamInfo
    
    private var details: [(mainText: String, subText: String)] {
        var detailsArray: [(mainText: String, subText: String)] = []

        detailsArray.append((mainText: teamInfo.conference, subText: "Conference"))

        detailsArray.append((mainText: teamInfo.division, subText: "Division"))

        detailsArray.append((mainText: "\(teamInfo.firstYear)", subText: "Established"))

        return detailsArray
    }
    
    var body: some View {
        VStack(alignment: .center, spacing: 0) {
            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 8),
                    GridItem(.flexible(), spacing: 8),
                    GridItem(.flexible(), spacing: 8)
                ],
                spacing: 20
            ) {
                ForEach(details, id: \.subText) { detail in
                    TeamDetailItemView(
                        mainText: detail.mainText,
                        subText: detail.subText
                    )
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 12)
        }
        .frame(maxWidth: .infinity)
        .cellSurface(cornerRadius: 12)
    }
}

struct TeamDetailItemView: View {
    let mainText: String
    let subText: String
    
    var body: some View {
        VStack(spacing: 4) {
            Text(mainText)
                .font(.custom("SFProRounded-Medium", size: 15))
                .fontWeight(.bold)
                .foregroundColor(.white)
                .lineLimit(subText == "Team Name" ? 2 : 1) // Allow 2 lines for team names
                .minimumScaleFactor(0.3) // Allow aggressive scaling
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true) // Better height adjustment
            
            Text(subText)
                .font(.caption)
                .fontWeight(.regular)
                .foregroundColor(.gray)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
        .frame(maxWidth: .infinity) // Ensure consistent width
    }
}
