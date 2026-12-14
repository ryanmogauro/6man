import SwiftUI

struct InjuryStatusCell: View {
    let injury: CurrentInjury
    @State private var showDescriptionModal = false

    private var formattedReturnDate: String {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"

        guard let date = dateFormatter.date(from: injury.returnDate) else {
            return injury.returnDate
        }

        let outputFormatter = DateFormatter()
        outputFormatter.dateFormat = "MMM d, yyyy"
        return outputFormatter.string(from: date)
    }

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(Color.red.opacity(0.15))
                    .frame(width: 40, height: 40)

                Image(systemName: "cross.case.fill")
                    .font(.system(size: 18))
                    .foregroundColor(.red)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(injury.status)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)
                    .lineLimit(1)

                Text("Expected return: \(formattedReturnDate)")
                    .font(.system(size: 13, weight: .regular))
                    .foregroundColor(.white.opacity(0.6))
                    .lineLimit(1)
            }

            Spacer()

            Image(systemName: "info.circle")
                .font(.system(size: 20))
                .foregroundColor(.white.opacity(0.6))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .cellSurface(cornerRadius: 12)
        .contentShape(Rectangle())
        .onTapGesture { showDescriptionModal = true }
        .sheet(isPresented: $showDescriptionModal) {
            InjuryDescriptionModal(injury: injury)
        }
    }
}

struct InjuryDescriptionModal: View {
    let injury: CurrentInjury

    private var formattedReturnDate: String {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"

        guard let date = dateFormatter.date(from: injury.returnDate) else {
            return injury.returnDate
        }

        let outputFormatter = DateFormatter()
        outputFormatter.dateFormat = "MMMM d, yyyy"
        return outputFormatter.string(from: date)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header

            CellDivider()
                .padding(.top, 18)

            ScrollView {
                Text(injury.description)
                    .font(.system(size: 15))
                    .foregroundColor(.white.opacity(0.85))
                    .lineSpacing(5)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 18)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color("CellBackground"))
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .preferredColorScheme(.dark)
    }

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(Color.red.opacity(0.15))
                    .frame(width: 40, height: 40)

                Image(systemName: "cross.case.fill")
                    .font(.system(size: 18))
                    .foregroundColor(.red)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(injury.status)
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundColor(.white)
                    .fixedSize(horizontal: false, vertical: true)

                Text("Expected return \(formattedReturnDate)")
                    .font(.system(size: 13))
                    .foregroundColor(.white.opacity(0.6))
            }

            Spacer(minLength: 0)
        }
    }
}

// MARK: - Preview
#if DEBUG
struct InjuryStatusCell_Previews: PreviewProvider {
    static var previews: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 16) {
                InjuryStatusCell(
                    injury: CurrentInjury(
                        status: "Out For Season",
                        returnDate: "2026-10-01",
                        description: "Collins has not played since sustaining the injury against the Bucks on Dec. 27. He was recently reevaluated by medical staff, who determined that season-ending surgery was the best course of action for the veteran big man. Collins was limited to just 10 regular-season games due to injury and averaged 9.7 points, 5.6 rebounds, 1.5 assists and 0.9 threes over 18.4 minutes per game. He will enter the offseason as an unrestricted free agent."
                    )
                )
                .padding(.horizontal)

                InjuryStatusCell(
                    injury: CurrentInjury(
                        status: "Hernia",
                        returnDate: "2026-04-01",
                        description: "The player is recovering from hernia surgery and is expected to return in early April 2026."
                    )
                )
                .padding(.horizontal)
            }
        }
    }
}
#endif
