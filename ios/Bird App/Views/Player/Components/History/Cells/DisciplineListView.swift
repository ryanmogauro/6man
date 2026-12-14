import SwiftUI

struct DisciplineListView: View {
    let discipline: [PlayerDiscipline]
    
    var body: some View {
        VStack(spacing: 0) {
            if discipline.isEmpty {
                EmptyStateView(
                    icon: "exclamationmark.triangle",
                    title: "No Disciplinary History",
                    subtitle: "No disciplinary actions recorded for this player"
                )
                .padding(.top, 50)
            } else {
                VStack(spacing: 0) {
                    Spacer()
                    ForEach(Array(discipline.enumerated()), id: \.offset) { index, playerDiscipline in
                        DisciplineRowView(
                            discipline: playerDiscipline,
                            showDate: shouldShowDate(at: index, in: discipline),
                            isVeryFirstItem: index == 0,
                            isLastItem: index == discipline.count - 1
                        )
                    }
                }
                .cellSurface(cornerRadius: 12)
            }
        }
    }
    
    private func shouldShowDate(at index: Int, in discipline: [PlayerDiscipline]) -> Bool {
        // Show date for first injury or when date changes
        if index == 0 { return true }
        
        let currentDate = String(discipline[index].date.prefix(10))
        let previousDate = String(discipline[index - 1].date.prefix(10))
        
        return currentDate != previousDate
    }
    
}
