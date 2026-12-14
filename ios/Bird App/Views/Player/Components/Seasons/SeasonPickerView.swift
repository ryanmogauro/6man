import SwiftUI

struct SeasonPickerView: View {
    let availableSeasons: [Int]
    @Binding var selectedSeason: Int

    var body: some View {
        Menu {
            ForEach(availableSeasons.sorted(by: >), id: \.self) { season in
                Button(formatSeason(season)) {
                    selectedSeason = season
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text(formatSeason(selectedSeason))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white)

                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white.opacity(0.8))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 20)
                        .fill(Color.white.opacity(0.1))

                    RoundedRectangle(cornerRadius: 20)
                        .stroke(Color.white.opacity(0.2), lineWidth: 0.5)
                }
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20)
                    .stroke(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.3),
                                Color.clear
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.5
                    )
            )
        }
    }

    private func formatSeason(_ season: Int) -> String {
        // Season comes in as 20240 or 20241, extract the year by dividing by 10
        let startYear = season / 10
        let endYear = (startYear + 1) % 100
        return "\(startYear)-\(String(format: "%02d", endYear))"
    }
}
