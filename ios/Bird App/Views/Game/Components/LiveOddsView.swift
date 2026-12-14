import SwiftUI

enum OddsType: String, CaseIterable {
    case live = "Live"
    case pregame = "Pregame"
}

struct LiveOddsView: View {
    let liveOdds: LiveOdds?
    let pregameOdds: PregameOdds?
    let homeTeamAbbr: String
    let awayTeamAbbr: String

    /// Small enough to sit inside the 22pt rows beside the numbers.
    private let logoSize: CGFloat = 20

    @State private var selectedOddsType: OddsType = .live

    private var hasLiveOdds: Bool { liveOdds != nil }
    private var hasPregameOdds: Bool { pregameOdds != nil }
    private var hasBothOdds: Bool { hasLiveOdds && hasPregameOdds }

    private var titleText: String {
        if hasBothOdds {
            return "Odds"
        } else if hasLiveOdds {
            return "Live Odds"
        } else if hasPregameOdds {
            return "Pregame Odds"
        }
        return "Odds"
    }

    private var currentSpread: Float {
        if hasBothOdds {
            return selectedOddsType == .live ? liveOdds!.spread : pregameOdds!.spread
        } else if hasLiveOdds {
            return liveOdds!.spread
        } else if hasPregameOdds {
            return pregameOdds!.spread
        }
        return 0.0
    }

    private var currentTotal: Float {
        if hasBothOdds {
            return selectedOddsType == .live ? liveOdds!.total : pregameOdds!.total
        } else if hasLiveOdds {
            return liveOdds!.total
        } else if hasPregameOdds {
            return pregameOdds!.total
        }
        return 0.0
    }

    private var currentMoneylineAway: Int {
        if hasBothOdds {
            return selectedOddsType == .live ? liveOdds!.moneylineAway : pregameOdds!.moneylineAway
        } else if hasLiveOdds {
            return liveOdds!.moneylineAway
        } else if hasPregameOdds {
            return pregameOdds!.moneylineAway
        }
        return 0
    }

    private var currentMoneylineHome: Int {
        if hasBothOdds {
            return selectedOddsType == .live ? liveOdds!.moneylineHome : pregameOdds!.moneylineHome
        } else if hasLiveOdds {
            return liveOdds!.moneylineHome
        } else if hasPregameOdds {
            return pregameOdds!.moneylineHome
        }
        return 0
    }

    private var favoredTeam: String {
        return currentMoneylineHome < currentMoneylineAway ? homeTeamAbbr : awayTeamAbbr
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Text(titleText)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)

                if hasBothOdds {
                    Spacer()

                    HStack(spacing: 0) {
                        ForEach(OddsType.allCases, id: \.self) { type in
                            Text(type.rawValue)
                                .font(.system(size: 12, weight: .medium, design: .rounded))
                                .foregroundColor(selectedOddsType == type ? .white : .white.opacity(0.5))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(
                                    selectedOddsType == type ?
                                    Color.white.opacity(0.15) : Color.clear
                                )
                                .cornerRadius(6)
                                .onTapGesture {
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        selectedOddsType = type
                                    }
                                }
                        }
                    }
                    .background(Color.white.opacity(0.05))
                    .cornerRadius(8)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)

            HStack(alignment: .center, spacing: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 6) {
                        Text("Spread")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(.gray)

                        if currentSpread == 0.0 {
                            Text("Even")
                                .font(.system(size: 15, weight: .regular))
                                .foregroundColor(.white)
                        } else {
                            HStack(spacing: 4) {
                                Image("\(favoredTeam)Logo")
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: logoSize, height: logoSize)

                                Text(String(format: "-%.1f", abs(currentSpread)))
                                    .font(.system(size: 15, weight: .regular))
                                    .foregroundColor(.white)
                            }
                        }
                    }
                    .frame(height: 22)

                    HStack(spacing: 6) {
                        Text("Over/Under")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(.gray)

                        Text(String(format: "±%.1f", currentTotal))
                            .font(.system(size: 15, weight: .regular))
                            .foregroundColor(.white)
                    }
                    .frame(height: 22)
                }

                Spacer()

                VStack(spacing: 10) {
                    HStack(spacing: 6) {
                        Image("\(awayTeamAbbr)Logo")
                            .resizable()
                            .scaledToFit()
                            .frame(width: logoSize, height: logoSize)

                        Text(formatMoneyline(currentMoneylineAway))
                            .font(.system(size: 15, weight: .regular))
                            .foregroundColor(.white)
                    }
                    .frame(height: 22)

                    HStack(spacing: 6) {
                        Image("\(homeTeamAbbr)Logo")
                            .resizable()
                            .scaledToFit()
                            .frame(width: logoSize, height: logoSize)

                        Text(formatMoneyline(currentMoneylineHome))
                            .font(.system(size: 15, weight: .regular))
                            .foregroundColor(.white)
                    }
                    .frame(height: 22)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
        }
        .cellSurface(cornerRadius: 12)
    }

    private func formatMoneyline(_ value: Int) -> String {
        value > 0 ? "+\(value)" : "\(value)"
    }
}

// MARK: - Preview
#if DEBUG
struct LiveOddsView_Previews: PreviewProvider {
    static var previews: some View {
        VStack(spacing: 20) {
            LiveOddsView(
                liveOdds: LiveOdds(
                    spread: 3.5,
                    total: 215.5,
                    moneylineAway: 140,
                    moneylineHome: -160
                ),
                pregameOdds: PregameOdds(
                    spread: 4.5,
                    total: 218.5,
                    moneylineAway: 160,
                    moneylineHome: -180
                ),
                homeTeamAbbr: "BOS",
                awayTeamAbbr: "LAL"
            )

            // Only live odds
            LiveOddsView(
                liveOdds: LiveOdds(
                    spread: 3.5,
                    total: 215.5,
                    moneylineAway: 140,
                    moneylineHome: -160
                ),
                pregameOdds: nil,
                homeTeamAbbr: "NYK",
                awayTeamAbbr: "MIL"
            )

            // Only pregame odds
            LiveOddsView(
                liveOdds: nil,
                pregameOdds: PregameOdds(
                    spread: 6.0,
                    total: 223.0,
                    moneylineAway: -250,
                    moneylineHome: 210
                ),
                homeTeamAbbr: "GSW",
                awayTeamAbbr: "SAC"
            )
        }
        .padding()
        .background(Color.black)
        .preferredColorScheme(.dark)
    }
}
#endif
