//  Uses *your* existing `GameScoreLine` model
import SwiftUI

struct GameScoreBoxView: View {
    // MARK: – Public inputs --------------------------------------------------
    let scoreLine: GameScoreLine          // ← YOUR MODEL
    let awayLogo: String
    let homeLogo: String
    /// Rendered beside each logo in the team's accent color. Empty draws nothing.
    var awayAbbr: String = ""
    var homeAbbr: String = ""
    var status: String = ""
    
    // MARK: – Layout constants ----------------------------------------------
    private let sideInset: CGFloat   = 8
    private let topInset: CGFloat    = 2
    private let headerDividerGap: CGFloat = 2
    
    private let logoLeading: CGFloat = 8
    private let teamLogoSize: CGFloat = 22
    private let abbrGap: CGFloat     = 5      // logo→abbr gap
    private let abbrWidth: CGFloat   = 30     // fits a three-letter NBA abbr
    private let gapReg: CGFloat      = 26     // abbr→column gap (quarters only)
    private let gapOT: CGFloat       =  8     // abbr→column gap (with OT)
    
    private let headerH: CGFloat     = 28
    private let rowH: CGFloat        = 36
    private let dividerH: CGFloat    = 1
    
    private let columnGap: CGFloat   = 2
    private let totalGap: CGFloat    = 4      // tighter: T sits nearer the scores
    private let totalW: CGFloat      = 56
    private let totalH: CGFloat      = 32
    private var totalBleed: CGFloat { sideInset }
    private let awayHighlightRise: CGFloat = 2
    
    // MARK: – Period / header helpers ---------------------------------------
    
    /// How many overtime periods actually have any score (both `nil` = not played).
    private var playedOTCount: Int {
        let pairs: [(Int?, Int?)] = [
            (scoreLine.a_ot1, scoreLine.h_ot1),
            (scoreLine.a_ot2, scoreLine.h_ot2),
            (scoreLine.a_ot3, scoreLine.h_ot3),
            (scoreLine.a_ot4, scoreLine.h_ot4)
        ]
        var count = 0
        for (a, h) in pairs {
            if a == nil && h == nil { break }   // stop at first empty OT
            count += 1
        }
        return count            // 0…4
    }
    
    /// Total columns rendered (always Q1-Q4, plus any played OTs).
    private var periods: Int { 4 + playedOTCount }
    
    /// Column headers: "1 2 3 4 [OT OT2 …]".
    private var headers: [String] {
        var h = ["1","2","3","4"]
        if playedOTCount > 0 {
            for i in 1...playedOTCount { h.append(i == 1 ? "OT" : "OT\(i)") }
        }
        return h
    }
    
    // MARK: – Fonts ----------------------------------------------------------
    private var hdrFont: Font {
        periods > 6 ? .system(size: 10, weight: .medium, design: .rounded)
                    : .system(size: 11, weight: .medium, design: .rounded)
    }
    private var scrFont: Font {
        periods > 6 ? .system(size: 12, weight: .medium, design: .rounded)
                    : periods > 5 ? .system(size: 13, weight: .medium, design: .rounded)
                                  : .system(size: 14, weight: .medium, design: .rounded)
    }
    
    // MARK: – Geometry helpers ----------------------------------------------
    private var gapLogoToCol: CGFloat { periods == 4 ? gapReg : gapOT }
    
    /// Everything left of the first score column: inset, logo, abbr, gap.
    private var leadWidth: CGFloat {
        logoLeading + teamLogoSize + abbrGap + abbrWidth + gapLogoToCol
    }

    private func columnWidth(totalW available: CGFloat) -> CGFloat {
        let lead  = leadWidth
        let trail = totalGap + totalW - totalBleed
        let gaps  = CGFloat(periods - 1) * columnGap
        return (available - lead - trail - gaps) / CGFloat(periods)
    }
    
    private var cellHeight: CGFloat {
        topInset + headerH + headerDividerGap + dividerH + rowH * 2
    }
    
    // MARK: – Body -----------------------------------------------------------
    var body: some View {
        GeometryReader { geo in
            let usableW = geo.size.width - 2 * sideInset
            let colW    = columnWidth(totalW: usableW)
            let divLead = leadWidth
            
            VStack(spacing: 0) {
                headerRow(columnW: colW)
                    .padding(.top, topInset)
                
                Rectangle()
                    .fill(Color.white.opacity(0.15))
                    .frame(height: dividerH)
                    .padding(.top, headerDividerGap)
                    .padding(.leading, divLead + sideInset)
                    .padding(.trailing, -sideInset)
                
                teamRow(logo: awayLogo,
                        scores: scoreLine.trimmedAwayScores,
                        total:  scoreLine.a_total,
                        isAway: true,
                        columnW: colW)
                
                teamRow(logo: homeLogo,
                        scores: scoreLine.trimmedHomeScores,
                        total:  scoreLine.h_total,
                        isAway: false,
                        columnW: colW)
            }
            .padding(.horizontal, sideInset)
        }
        .frame(height: cellHeight)        // clamps GeometryReader height
    }
    
    // MARK: – Sub-views ------------------------------------------------------
    private func headerRow(columnW: CGFloat) -> some View {
        HStack(spacing: 0) {
            Color.clear.frame(width: leadWidth)
            
            ForEach(headers.indices, id: \.self) { i in
                Text(headers[i])
                    .font(hdrFont)
                    .foregroundColor(.gray)
                    .frame(width: columnW, height: headerH)
                if i < headers.count - 1 { Color.clear.frame(width: columnGap) }
            }
            
            Color.clear.frame(width: totalGap)
            Text("T")
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundColor(.white.opacity(0.7))
                .frame(width: totalW, height: headerH)
                .padding(.trailing, -totalBleed)
        }
    }
    
    private func teamRow(logo: String,
                         scores: [Int?],
                         total: Int?,
                         isAway: Bool,
                         columnW: CGFloat) -> some View {
        HStack(spacing: 0) {
            Color.clear.frame(width: logoLeading)
            Image(logo)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: teamLogoSize, height: teamLogoSize)
            Color.clear.frame(width: abbrGap)
            Text(isAway ? awayAbbr : homeAbbr)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundColor(.gray)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(width: abbrWidth, alignment: .leading)
            Color.clear.frame(width: gapLogoToCol)
            
            ForEach(0..<periods, id: \.self) { idx in
                let txt = (idx < 4)
                            ? ((idx < scores.count ? scores[idx].map(String.init) : nil) ?? "–")
                            : ((idx < scores.count ? scores[idx].map(String.init) : nil) ?? "–")
                
                Text(txt)
                    .font(scrFont)
                    .foregroundColor(.white.opacity(0.9))
                    .frame(width: columnW, height: rowH)
                
                if idx < periods - 1 { Color.clear.frame(width: columnGap) }
            }
            
            Color.clear.frame(width: totalGap)
            let isWinner = shouldHighlight(isAway: isAway)
            Text(total.map(String.init) ?? "–")
                .font(.system(size: 15, weight: isWinner ? .bold : .medium, design: .rounded))
                .monospacedDigit()
                .foregroundColor(.white)
                .frame(width: totalW, height: totalH)
                .background {
                    if isWinner {
                        let rise = isAway ? awayHighlightRise : 0
                        UnevenRoundedRectangle(
                            topLeadingRadius: 6,
                            bottomLeadingRadius: 6,
                            bottomTrailingRadius: 0,
                            topTrailingRadius: 0
                        )
                        .fill(Color.white.opacity(0.12))
                        .frame(height: totalH + rise)
                        .offset(y: -rise / 2)
                    }
                }
                .padding(.trailing, -totalBleed)
        }
    }
    
    /// Only a final game has a winner. `GameStatus.isFinal` also catches "Final/OT".
    private func shouldHighlight(isAway: Bool) -> Bool {
        guard GameStatus.isFinal(status) else { return false }
        guard let a = scoreLine.a_total,
              let h = scoreLine.h_total,
              a != h else { return false }
        return isAway ? a > h : h > a
    }
}

//─────────────────────────────────────────────────────────
// Preview
//─────────────────────────────────────────────────────────
#if DEBUG
struct GameScoreBoxView_Previews: PreviewProvider {
    static var previews: some View {
        VStack(spacing: 20) {
            // REGULATION ONLY
            GameScoreBoxView(
                scoreLine: .init(
                    h_q1: 24, h_q2: 26, h_q3: 28, h_q4: 21,
                    h_ot1: nil, h_ot2: nil, h_ot3: nil, h_ot4: nil, h_total: 99,
                    a_q1: 26, a_q2: 20, a_q3: 28, a_q4: 21,
                    a_ot1: nil, a_ot2: nil, a_ot3: nil, a_ot4: nil, a_total: 95),
                awayLogo: "MEMLogo",
                homeLogo: "MIALogo",
                awayAbbr: "MEM",
                homeAbbr: "MIA",
                status: "Final"
            )
            .background(Color(white: 0.15))
            .cornerRadius(12)
            
            GameScoreBoxView(
                scoreLine: .init(
                    h_q1: 27, h_q2: 25, h_q3: 29, h_q4: 25, h_ot1: 12,
                    h_ot2: nil, h_ot3: nil, h_ot4: nil, h_total: 118,
                    a_q1: 26, a_q2: 28, a_q3: 24, a_q4: 28, a_ot1: 14,
                    a_ot2: nil, a_ot3: nil, a_ot4: nil, a_total: 120),
                awayLogo: "GSWLogo",
                homeLogo: "BKNLogo",
                awayAbbr: "GSW",
                homeAbbr: "BKN",
                status: "Final/OT"
            )
            .background(Color(white: 0.15))
            .cornerRadius(12)

            GameScoreBoxView(
                scoreLine: .init(
                    h_q1: 31, h_q2: 24, h_q3: 18, h_q4: nil,
                    h_ot1: nil, h_ot2: nil, h_ot3: nil, h_ot4: nil, h_total: 73,
                    a_q1: 22, a_q2: 27, a_q3: 15, a_q4: nil,
                    a_ot1: nil, a_ot2: nil, a_ot3: nil, a_ot4: nil, a_total: 64),
                awayLogo: "LALLogo",
                homeLogo: "BOSLogo",
                awayAbbr: "LAL",
                homeAbbr: "BOS",
                status: "Live"
            )
            .background(Color(white: 0.15))
            .cornerRadius(12)
        }
        .padding()
        .background(Color.black)
        .previewLayout(.sizeThatFits)
    }
}
#endif
