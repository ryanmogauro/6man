import SwiftUI

// MARK: - Season Rank Cell View
struct SeasonRankCell: View {
    let seasonRanks: [TeamSeasonRank]
    
    private let nodeSize: CGFloat = 32
    private let horizontalSpacing: CGFloat = 80
    private let maxRank: Int = 16
    private let chartHeight: CGFloat = 140
    
    // Calculate vertical position based on rank (rank 1 = top, higher ranks = lower)
    private func yPosition(for rank: Int) -> CGFloat {
        let rankFloat = CGFloat(rank - 1)
        let maxRankFloat = CGFloat(maxRank - 1)
        let verticalRange = chartHeight - nodeSize - 30 // Leave padding
        return 15 + (rankFloat / maxRankFloat) * verticalRange
    }
    
    private func xPosition(for index: Int) -> CGFloat {
        return CGFloat(index) * horizontalSpacing
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                Image("NBALogo")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 18, height: 18)

                Text("Past Conference Finishes")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.top, 12)
            .padding(.bottom, 8)
            
            ScrollView(.horizontal, showsIndicators: false) {
                ZStack(alignment: .topLeading) {
                    if seasonRanks.count > 1 {
                        Path { path in
                            for i in 0..<(seasonRanks.count - 1) {
                                let currentRank = seasonRanks[i]
                                let nextRank = seasonRanks[i + 1]

                                let x1 = xPosition(for: i) + nodeSize / 2
                                let y1 = yPosition(for: currentRank.confRank) + nodeSize / 2

                                let x2 = xPosition(for: i + 1) + nodeSize / 2
                                let y2 = yPosition(for: nextRank.confRank) + nodeSize / 2

                                path.move(to: CGPoint(x: x1, y: y1))
                                path.addLine(to: CGPoint(x: x2, y: y2))
                            }
                        }
                        .stroke(Color.gray.opacity(0.3), lineWidth: 2)
                    }

                    ForEach(Array(seasonRanks.enumerated()), id: \.element.id) { index, rank in
                        RankNode(
                            rank: rank.confRank,
                            season: rank.displaySeason,
                            isLatest: index == 0,
                            nodeSize: nodeSize
                        )
                        .offset(
                            x: xPosition(for: index),
                            y: yPosition(for: rank.confRank)
                        )
                    }
                }
                .frame(width: max(CGFloat(seasonRanks.count - 1) * horizontalSpacing + nodeSize + 24, UIScreen.main.bounds.width - 32), height: chartHeight)
                .padding(.leading, 24)
                .padding(.trailing, 8)
                .padding(.bottom, 12)
            }
            .defaultScrollAnchor(.trailing)
            // Horizontal drags here scroll the chart rather than switching
            // TeamView's tabs.
            .horizontalScrollRegion()
        }
        .cellSurface(cornerRadius: 12)
        .padding(.horizontal, 8)
    }
}

// MARK: - Rank Node Component
struct RankNode: View {
    let rank: Int
    let season: String
    let isLatest: Bool
    let nodeSize: CGFloat
    
    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                Circle()
                    .fill(Color(white: 0.25))
                    .frame(width: nodeSize, height: nodeSize)
                
                Text("\(rank)")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white)
            }
            
            Text(season)
                .font(.system(size: 11))
                .foregroundColor(Color.gray)
        }
    }
}

// MARK: - Preview
struct SeasonRankCell_Previews: PreviewProvider {
    static var previews: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            // Newest seasons first (will appear on the right)
            SeasonRankCell(seasonRanks: [
                TeamSeasonRank(seasonId: 20250, confRank: 2),
                TeamSeasonRank(seasonId: 20240, confRank: 3),
                TeamSeasonRank(seasonId: 20230, confRank: 1),
                TeamSeasonRank(seasonId: 20220, confRank: 1),
                TeamSeasonRank(seasonId: 20210, confRank: 5),
                TeamSeasonRank(seasonId: 20200, confRank: 2),
                TeamSeasonRank(seasonId: 20190, confRank: 8),
                TeamSeasonRank(seasonId: 20180, confRank: 12),
                TeamSeasonRank(seasonId: 20170, confRank: 4),
                TeamSeasonRank(seasonId: 20160, confRank: 1),
                TeamSeasonRank(seasonId: 20150, confRank: 2),
                TeamSeasonRank(seasonId: 20140, confRank: 6)
            ])
        }
        .preferredColorScheme(.dark)
    }
}
