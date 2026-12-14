import SwiftUI

enum CareerStatsMode: String, CaseIterable {
    case totals = "Totals"
    case averages = "Averages"
}

struct CareerTotalsView: View {
    let totals: CareerTotals
    @State private var selectedMode: CareerStatsMode = .totals
    @Namespace private var animation
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Career Stats")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)

                
                Spacer()
                
                HStack(spacing: 0) {
                    ForEach(CareerStatsMode.allCases, id: \.self) { mode in
                        Button(action: {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                selectedMode = mode
                            }
                        }) {
                            Text(mode.rawValue)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(selectedMode == mode ? .white : .gray)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 7)
                                .background(
                                    ZStack {
                                        if selectedMode == mode {
                                            Capsule()
                                                .fill(Color.white.opacity(0.2))
                                                .matchedGeometryEffect(id: "picker", in: animation)
                                        }
                                    }
                                )
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                    }
                }
                .background(Color.white.opacity(0.05))
                .clipShape(Capsule())
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            
            if selectedMode == .averages {
                HStack(spacing: 20) {
                    CareerAvgStat(value: totals.careerPpg, label: "PPG")
                    CareerAvgStat(value: totals.careerRpg, label: "RPG")
                    CareerAvgStat(value: totals.careerApg, label: "APG")
                    CareerAvgStat(value: totals.careerSpg, label: "SPG")
                    CareerAvgStat(value: totals.careerBpg, label: "BPG")
                }
                .padding(.horizontal, 16)
            } else {
                LazyVGrid(
                    columns: [
                        GridItem(.flexible()),
                        GridItem(.flexible()),
                        GridItem(.flexible())
                    ],
                    spacing: 16
                ) {
                    CareerTotalStat(value: totals.totalPts, label: "Points")
                    CareerTotalStat(value: totals.totalReb, label: "Rebounds")
                    CareerTotalStat(value: totals.totalAst, label: "Assists")
                    CareerTotalStat(value: totals.totalStl, label: "Steals")
                    CareerTotalStat(value: totals.totalBlk, label: "Blocks")
                    CareerTotalStat(value: totals.totalMin, label: "Minutes")
                }
                .padding(.horizontal, 16)
            }
            
            // Full-width divider, darker than the card rather than lighter,
            // matching the app's other cells
            Rectangle()
                .fill(Color.black.opacity(0.22))
                .frame(height: 1)
            
            VStack(spacing: 8) {
                CareerInfoRow(label: "Seasons", value: "\(totals.seasonsPlayed)")
                CareerInfoRow(label: "Games Played", value: "\(totals.totalGp)")
                if let gamesStarted = totals.totalGs {
                    CareerInfoRow(label: "Games Started", value: "\(gamesStarted)")
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
        }
        .cellSurface(cornerRadius: 12)
    }
}

struct CareerAvgStat: View {
    let value: Double
    let label: String
    
    var body: some View {
        VStack(spacing: 4) {
            Text(String(format: "%.1f", value))
                .font(.system(size: 24, weight: .medium))
                .foregroundColor(.white)
            
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(.gray)
        }
        .frame(maxWidth: .infinity)
    }
}

struct CareerTotalStat: View {
    let value: Int
    let label: String
    
    var body: some View {
        VStack(spacing: 4) {
            Text(formatNumber(value))
                .font(.system(size: 17, weight: .regular))
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(.gray)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }
    
    private func formatNumber(_ number: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = ","
        return formatter.string(from: NSNumber(value: number)) ?? "\(number)"
    }
}

struct CareerInfoRow: View {
    let label: String
    let value: String
    
    var body: some View {
        HStack {
            Text(label)
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(.gray)
            
            Spacer()
            
            Text(value)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(.white)
        }
    }
}

#if DEBUG
struct CareerTotalsView_Previews: PreviewProvider {
    static let sampleTotals = CareerTotals(
        playerId: 977,
        seasonsPlayed: 20,
        totalTeamSeasons: 20,
        totalGp: 1346,
        totalGs: 1198,
        totalMin: 48643,
        totalPts: 33643,
        totalReb: 7047,
        totalAst: 6306,
        totalStl: 1944,
        totalBlk: 640,
        totalTov: 4010,
        totalPf: 3353,
        totalOreb: 1499,
        totalDreb: 5548,
        careerPpg: 25.0,
        careerRpg: 5.2,
        careerApg: 4.7,
        careerSpg: 1.4,
        careerBpg: 0.5
    )
    
    static var previews: some View {
        CareerTotalsView(totals: sampleTotals)
            .preferredColorScheme(.dark)
            .padding()
    }
}
#endif
