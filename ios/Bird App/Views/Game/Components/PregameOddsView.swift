import SwiftUI

struct PregameOddsView: View {
    let odds: PregameOdds?
    let homeTeamAbbr: String
    let awayTeamAbbr: String

    /// Small enough to sit inside the 22pt rows beside the numbers.
    private let logoSize: CGFloat = 20

    private var favoredTeam: String {
        guard let odds = odds else { return homeTeamAbbr }
        return odds.moneylineHome < odds.moneylineAway ? homeTeamAbbr : awayTeamAbbr
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Pregame Odds")
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundColor(.white)
                .padding(.horizontal, 16)
                .padding(.top, 16)

            if let odds = odds {
                HStack(alignment: .center, spacing: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 6) {
                            Text("Spread")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(.gray)

                            if odds.spread == 0.0 {
                                Text("Even")
                                    .font(.system(size: 15, weight: .regular))
                                    .foregroundColor(.white)
                            } else {
                                HStack(spacing: 4) {
                                    Image("\(favoredTeam)Logo")
                                        .resizable()
                                        .scaledToFit()
                                        .frame(width: logoSize, height: logoSize)

                                    Text(String(format: "-%.1f", abs(odds.spread)))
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

                            Text(String(format: "±%.1f", odds.total))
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

                            Text(formatMoneyline(odds.moneylineAway))
                                .font(.system(size: 15, weight: .regular))
                                .foregroundColor(.white)
                        }
                        .frame(height: 22)

                        HStack(spacing: 6) {
                            Image("\(homeTeamAbbr)Logo")
                                .resizable()
                                .scaledToFit()
                                .frame(width: logoSize, height: logoSize)

                            Text(formatMoneyline(odds.moneylineHome))
                                .font(.system(size: 15, weight: .regular))
                                .foregroundColor(.white)
                        }
                        .frame(height: 22)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
            } else {
                Text("No odds available")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(.gray)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)
            }
        }
        .cellSurface(cornerRadius: 12)
    }

    private func formatMoneyline(_ value: Int) -> String {
        value > 0 ? "+\(value)" : "\(value)"
    }
}

// MARK: - Preview
#if DEBUG
struct PregameOddsView_Previews: PreviewProvider {
    static var previews: some View {
        VStack(spacing: 20) {
            PregameOddsView(
                odds: PregameOdds(
                    spread: 4.5,
                    total: 218.5,
                    moneylineAway: 160,
                    moneylineHome: -180
                ),
                homeTeamAbbr: "BOS",
                awayTeamAbbr: "LAL"
            )

            PregameOddsView(
                odds: PregameOdds(
                    spread: 6.0,
                    total: 223.0,
                    moneylineAway: -250,
                    moneylineHome: 210
                ),
                homeTeamAbbr: "NYK",
                awayTeamAbbr: "MIL"
            )

            PregameOddsView(
                odds: nil,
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
