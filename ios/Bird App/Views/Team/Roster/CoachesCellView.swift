import SwiftUI

// MARK: - Coach Row View

/// One coach's name and role, filling its half of a row and aligned to the
/// outer edge so the right column mirrors the left column's inset.
struct CoachRowView: View {
    let coach: TeamCoach
    var alignment: HorizontalAlignment = .leading

    var body: some View {
        VStack(alignment: alignment, spacing: 4) {
            Text(coach.coachName)
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(coach.displayType)
                .font(.system(size: 12, weight: .regular))
                .foregroundColor(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(
            maxWidth: .infinity,
            alignment: alignment == .trailing ? .trailing : .leading
        )
    }
}

/// Two coaches side by side — the first hugs the leading edge, the second the
/// trailing edge, so both sit the same distance from the card's sides.
private struct CoachPairRow: View {
    let pair: [TeamCoach]

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            if let first = pair.first {
                CoachRowView(coach: first, alignment: .leading)
            }

            if pair.count > 1 {
                CoachRowView(coach: pair[1], alignment: .trailing)
            } else {
                // Keeps a lone trailing coach in the left half
                Color.clear.frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}

/// Splits the coach list into rows of two, preserving the API's order.
private func coachPairs(_ coaches: [TeamCoach]) -> [[TeamCoach]] {
    stride(from: 0, to: coaches.count, by: 2).map {
        Array(coaches[$0..<min($0 + 2, coaches.count)])
    }
}

// MARK: - Overview Coaches Cell (first 3 + show more)

struct CoachesCellView: View {
    let coaches: [TeamCoach]

    @State private var isExpanded = false

    /// Order comes from the API and is displayed as-is. Collapsed shows two
    /// full rows of two rather than leaving a half-empty third row.
    private var displayedCoaches: [TeamCoach] {
        isExpanded ? coaches : Array(coaches.prefix(4))
    }

    private var hasMore: Bool {
        coaches.count > 4
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Coaches")
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 12)

            VStack(spacing: 0) {
                ForEach(Array(coachPairs(displayedCoaches).enumerated()), id: \.offset) { _, pair in
                    CoachPairRow(pair: pair)
                }
            }

            if hasMore {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        isExpanded.toggle()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(isExpanded ? "Show Less" : "Show More")
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundColor(.secondary)
                        Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }
                .buttonStyle(PlainButtonStyle())
            } else {
                Spacer().frame(height: 12)
            }
        }
        .cellSurface()
    }
}

// MARK: - Roster Coaches Cell (all coaches)

struct CoachesRosterCellView: View {
    /// Order comes from the API and is displayed as-is.
    let coaches: [TeamCoach]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Coaches")
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 12)

            VStack(spacing: 0) {
                ForEach(Array(coachPairs(coaches).enumerated()), id: \.offset) { _, pair in
                    CoachPairRow(pair: pair)
                }
            }
            .padding(.bottom, 12)
        }
        .cellSurface()
    }
}
