import SwiftUI

struct CareerHighsView: View {
    let careerHighs: [CareerHigh]
    /// Passes the whole high so the caller can build the game popup's header.
    let onGameTap: (CareerHigh) -> Void
    
    private var sortedStats: [CareerHigh] {
        let order = ["pts", "reb", "ast", "stl", "blk"]
        let mainStats = order.compactMap { statName in
            careerHighs.first { $0.statName == statName }
        }
        let otherStats = careerHighs.filter { !order.contains($0.statName) }
            .sorted { $0.displayStatName < $1.displayStatName }
        return mainStats + otherStats
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Career Highs")
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 16)
                .padding(.top, 16)
            
            LazyVGrid(
                columns: [
                    GridItem(.flexible()),
                    GridItem(.flexible())
                ],
                spacing: 12
            ) {
                ForEach(sortedStats) { stat in
                    CareerHighCell(stat: stat, onTap: onGameTap)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
        }
        .cellSurface(cornerRadius: 12)
    }
}

struct CareerHighCell: View {
    let stat: CareerHigh
    let onTap: (CareerHigh) -> Void

    private let logoSize: CGFloat = 17
    
    var body: some View {
        Button(action: {
            onTap(stat)
        }) {
            VStack(spacing: 0) {
                HStack {
                    Text(GameDate.shortDisplay(stat.gameDate))
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(.gray)
                    
                    Spacer()
                    
                    HStack(spacing: 4) {
                        TeamLogo(
                            abbreviation: stat.awayTeamAbbr,
                            season: stat.season,
                            size: logoSize
                        )

                        Text("@")
                            .font(.system(size: 9, weight: .regular))
                            .foregroundColor(.gray.opacity(0.7))

                        TeamLogo(
                            abbreviation: stat.homeTeamAbbr,
                            season: stat.season,
                            size: logoSize
                        )
                    }
                }
                .padding(.horizontal, 10)
                .padding(.top, 8)
                
                Spacer()
                
                VStack(spacing: 4) {
                    Text("\(stat.careerHigh)")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(.white)
                    
                    Text(stat.displayStatName)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.gray)
                }
                
                Spacer()
            }
            .frame(maxWidth: .infinity)
            .frame(height: 110)
            .background(Color("CellBackground").opacity(0.5))
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.black.opacity(0.22), lineWidth: 1)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
    }

#if DEBUG
struct CareerHighsView_Previews: PreviewProvider {
    static let sampleHighs: [CareerHigh] = [
        CareerHigh(statName: "pts", careerHigh: 81, gameDate: "2006-01-22", gameId: 20500591, homeTeamAbbr: "LAL", awayTeamAbbr: "TOR"),
        CareerHigh(statName: "reb", careerHigh: 16, gameDate: "2010-01-24", gameId: 20900648, homeTeamAbbr: "TOR", awayTeamAbbr: "LAL"),
        CareerHigh(statName: "ast", careerHigh: 17, gameDate: "2015-01-15", gameId: 21400586, homeTeamAbbr: "LAL", awayTeamAbbr: "CLE")
    ]
    
    static var previews: some View {
        CareerHighsView(careerHighs: sampleHighs) { _ in }
            .preferredColorScheme(.dark)
            .padding()
    }
}
#endif
