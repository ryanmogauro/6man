import SwiftUI

struct DisciplineRowView: View{
    let discipline: PlayerDiscipline
    let showDate: Bool
    let isVeryFirstItem: Bool
    let isLastItem: Bool

    private let dotSize: CGFloat = 6
    private let dotColumnWidth: CGFloat = 30

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            Circle()
                .fill(Color.white.opacity(0.6))
                .frame(width: dotSize, height: dotSize)
                .frame(width: dotColumnWidth)
                .padding(.top, 10)
                .padding(.bottom, 6)

            VStack(alignment: .leading, spacing: 4) {
                Text(capitalizeFirstLetter(discipline.notes))
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)

                if showDate {
                    Text(formatShortDate(discipline.date))
                        .font(.system(size: 13, weight: .regular))
                        .foregroundColor(.gray)
                }
            }
            .padding(.trailing, 16)
            .padding(.top, 6)
            .padding(.bottom, 10)

            Spacer()
        }
        .padding(.leading, 16)
        .padding(.top, isVeryFirstItem ? 12 : 0)
        .padding(.bottom, isLastItem ? 12 : 0)
    }
    
    private func capitalizeFirstLetter(_ text: String) -> String {
        guard !text.isEmpty else { return text }
        return text.prefix(1).uppercased() + text.dropFirst()
    }
    
    private func formatShortDate(_ dateString: String) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        
        if let date = formatter.date(from: String(dateString.prefix(10))) {
            formatter.dateFormat = "MMM d, yyyy"
            return formatter.string(from: date)
        }
        
        return dateString
    }
}
