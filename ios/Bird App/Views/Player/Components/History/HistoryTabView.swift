import SwiftUI

struct HistoryTabView: View {
    @ObservedObject var viewModel: PlayerViewModel
    @State private var selectedType: PlayerViewModel.HistoryType = .movement
    
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // Outside the loading/error switch on purpose: the picker used
                // to live in the loaded branch, so choosing a new type tore it
                // down along with the content and rebuilt it when data landed.
                HStack {
                    HistoryTypePickerView(selectedType: $selectedType) {
                        viewModel.loadHistoryForType(selectedType)
                    }
                    Spacer()
                }
                .padding(.horizontal, 8)
                .padding(.top, 12)

                historyContent
            }
            .padding(.bottom, 100)
        }
    }

    /// Only this swaps while a type loads; the picker above stays put.
    @ViewBuilder
    private var historyContent: some View {
        if viewModel.isLoadingHistory {
            VStack {
                ProgressView("Loading history...")
                    .progressViewStyle(CircularProgressViewStyle())
                    .padding(.top, 50)
                Spacer()
            }
        } else if let error = viewModel.historyError {
            VStack {
                Text("Error loading history")
                    .font(.headline)
                    .foregroundColor(.red)
                    .padding(.top, 50)

                Text(error)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 20)

                Button("Retry") {
                    viewModel.loadHistoryData()
                }
                .buttonStyle(.borderedProminent)
                .padding(.top, 16)

                Spacer()
            }
        } else {
            switch selectedType {
            case .movement:
                MovementListView(movements: viewModel.movements, trades: viewModel.trades)
                    .padding(.horizontal, 8)
            case .injuries:
                InjuryListView(injuries: viewModel.injuries)
                    .padding(.horizontal, 8)
            case .disciplinary:
                DisciplineListView(discipline: viewModel.disciplinary)
                    .padding(.horizontal, 8)
            }
        }
    }
}

// MARK: - Movement List View with Timeline
struct MovementListView: View {
    let movements: [PlayerMovement]
    let trades: [PlayerTrade]
    
    private var timelineItems: [TimelineItem] {
        var items: [TimelineItem] = []
        
        items += movements.map { TimelineItem.movement($0) }
        items += trades.map { TimelineItem.trade($0) }
        
        // Sort by date (earliest first), with trades occurring after movements on the same day
        return items.sorted { item1, item2 in
            let date1 = String(item1.date.prefix(10))
            let date2 = String(item2.date.prefix(10))
            
            if date1 == date2 {
                let item1IsTrade = if case .trade = item1 { true } else { false }
                let item2IsTrade = if case .trade = item2 { true } else { false }
                
                if item1IsTrade && !item2IsTrade {
                    return false // item1 (trade) comes after item2 (movement)
                } else if !item1IsTrade && item2IsTrade {
                    return true // item1 (movement) comes before item2 (trade)
                } else {
                    return false // same type, maintain order
                }
            }
            
            return date1 < date2
        }
    }
    
    private var processedTimeline: [(item: TimelineItem, isFirstInTeamSequence: Bool, isLastInTeamSequence: Bool, isTrade: Bool)] {
        var result: [(TimelineItem, Bool, Bool, Bool)] = []
        
        for (index, item) in timelineItems.enumerated() {
            let isTrade = if case .trade = item { true } else { false }

            // Trades always mark the start of a new team sequence
            var isFirst = isTrade
            var isLast = false

            if isTrade {
                // For trades, check if it's the last item overall
                if index == timelineItems.count - 1 {
                    isLast = true
                } else {
                    let nextItem = timelineItems[index + 1]
                    // Last if: next is different team OR next is a trade
                    if case .trade = nextItem {
                        isLast = true // Next trade marks end of current team
                    } else {
                        isLast = nextItem.teamAbbr != item.teamAbbr
                    }
                }
            } else {
                // For movements, check if it's the first in sequence
                if index == 0 {
                    isFirst = true
                } else {
                    let prevItem = timelineItems[index - 1]
                    // First if: previous was different team OR previous was a trade
                    if case .trade = prevItem {
                        isFirst = false // Trade already marked the team start
                    } else {
                        isFirst = prevItem.teamAbbr != item.teamAbbr
                    }
                }

                if index == timelineItems.count - 1 {
                    isLast = true
                } else {
                    let nextItem = timelineItems[index + 1]
                    // Last if: next is different team OR next is a trade
                    if case .trade = nextItem {
                        isLast = true // Trade marks end of current team
                    } else {
                        isLast = nextItem.teamAbbr != item.teamAbbr
                    }
                }
            }

            result.append((item, isFirst, isLast, isTrade))
        }
        
        return result
    }
    
    var body: some View {
        VStack(spacing: 0) {
            if timelineItems.isEmpty {
                EmptyStateView(
                    icon: "arrow.left.arrow.right",
                    title: "No Movement History",
                    subtitle: "No team movements recorded for this player"
                )
                .padding(.top, 50)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(processedTimeline.enumerated()), id: \.offset) { index, item in
                        TimelineItemRowView(
                            item: item.item,
                            isFirstInTeamSequence: item.isFirstInTeamSequence,
                            isLastInTeamSequence: item.isLastInTeamSequence,
                            isTrade: item.isTrade,
                            isVeryFirstItem: index == 0
                        )
                    }
                }
                .cellSurface(cornerRadius: 12)
            }
        }
    }
}

// MARK: - Sleek Timeline Movement Row View
struct TimelineItemRowView: View {
    let item: TimelineItem
    let isFirstInTeamSequence: Bool
    let isLastInTeamSequence: Bool
    let isTrade: Bool
    let isVeryFirstItem: Bool

    private let timelineWidth: CGFloat = 70
    private let logoSize: CGFloat = 28
    private let dotSize: CGFloat = 6
    /// Sits the dot on the first line of the row's text (8pt content padding
    /// plus half a line), rather than up near the row's top edge.
    private let dotTopInset: CGFloat = 14
    private let teamTransitionSpacing: CGFloat = 4

    /// A sequence's last dot has no line continuing below it, so it sits a
    /// little lower to stay visually centered on its row.
    private var topInset: CGFloat {
        isLastInTeamSequence ? dotTopInset + 4 : dotTopInset
    }

    /// Clearance under the abbreviation before the edge begins. The logo
    /// stack sets the row's minimum height, so this is what decides how much
    /// blank space a short first entry ends up with. No edge follows a
    /// sequence's last row, so it needs almost none.
    private var logoBottomPadding: CGFloat {
        isLastInTeamSequence ? 8 : 12
    }

    /// A logo row that has entries beneath it centers its first line of text
    /// on the logo itself, rather than on the taller logo-plus-abbr stack:
    /// the logo's own 8pt inset plus half of it, less half a 14pt line.
    private var contentTopPadding: CGFloat {
        let isLogoRow = isFirstInTeamSequence || isTrade
        guard isLogoRow, !isVeryFirstItem, !isLastInTeamSequence else { return 8 }
        return 8 + logoSize / 2 - 8.5
    }
    
    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            VStack(spacing: 0) {
                // Add spacing at the top for team transitions
                if isFirstInTeamSequence && !isVeryFirstItem {
                    Spacer()
                        .frame(height: teamTransitionSpacing)
                }

                // Top connecting line (only if not first item and not a trade).
                // Fixed height, not flexible: it holds the dot at a constant
                // offset from the row's top so it stays level with the text
                // instead of drifting to the row's center.
                if !isFirstInTeamSequence && !isTrade {
                    Rectangle()
                        .fill(Color.white.opacity(0.3))
                        .frame(width: 1.5, height: topInset)
                }
                
                if isFirstInTeamSequence || isTrade {
                    VStack(spacing: 2) {
                        Image("\(item.teamAbbr)Logo")
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: logoSize, height: logoSize)

                        Text(item.teamAbbr)
                            .font(.system(size: 9, weight: .semibold, design: .rounded))
                            .foregroundColor(.white.opacity(0.5))
                    }
                    .padding(.top, 8)
                    .padding(.bottom, logoBottomPadding)
                } else {
                    // No padding, so the connecting lines meet the dot
                    Circle()
                        .fill(Color.white.opacity(0.6))
                        .frame(width: dotSize, height: dotSize)
                }

                // Bottom connecting line (only if not last item)
                if !isLastInTeamSequence {
                    Rectangle()
                        .fill(Color.white.opacity(0.3))
                        .frame(width: 1.5)
                        .frame(maxHeight: .infinity)
                } else {
                    Spacer(minLength: 0)
                }
            }
            // No minimum height: the row sizes to whichever column is taller,
            // so short first entries stay tight while long descriptions size
            // to their text. The edge continues in the next row regardless.
            .frame(width: timelineWidth)

            VStack(alignment: .leading, spacing: 4) {
                // Add spacing at the top for team transitions
                if isFirstInTeamSequence && !isVeryFirstItem {
                    Spacer()
                        .frame(height: teamTransitionSpacing)
                }

                Text(itemDescription)
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                
                    .foregroundColor(.white)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)

                Text(formatShortDate(item.date))
                    .font(.system(size: 13, weight: .regular))
                    .foregroundColor(.gray)
            }
            .padding(.trailing, 16)
            .padding(.bottom, 8)
            .padding(.top, contentTopPadding)
            // The opening entry's logo is taller than its text, so drop the
            // text a little to sit better against it.
            .padding(.top, isVeryFirstItem ? 8 : 0)

            Spacer()
        }
        .padding(.top, isVeryFirstItem ? 12 : 0)
        .padding(.bottom, isLastInTeamSequence ? 6 : 0)
        .background(Color.clear)
    }
    
    private var itemDescription: String {
        switch item {
        case .movement(let movement):
            return movement.notes
        case .trade(let trade):
            return "Traded to \(trade.teamNickname)"
        }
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
// MARK: - History Type Picker
struct HistoryTypePickerView: View {
    @Binding var selectedType: PlayerViewModel.HistoryType
    let onTypeChange: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            ForEach(PlayerViewModel.HistoryType.allCases, id: \.self) { type in
                chip(type)
            }
        }
    }

    /// Floating Liquid Glass pill; the selected type gets a brighter wash.
    /// Same treatment as the playoffs round chips — with only three fixed
    /// options they all fit, so none is hidden behind a menu.
    private func chip(_ type: PlayerViewModel.HistoryType) -> some View {
        let isSelected = selectedType == type
        return Button {
            selectedType = type
            onTypeChange()
        } label: {
            Text(type.title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background {
                    if isSelected {
                        Capsule().fill(Color.white.opacity(0.16))
                    }
                }
                .glassSurface(in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Injury List View
struct InjuryListView: View {
    let injuries: [PlayerInjury]
    
    var body: some View {
        VStack(spacing: 0) {
            if injuries.isEmpty {
                EmptyStateView(
                    icon: "bandage",
                    title: "No Injury History",
                    subtitle: "No injuries recorded for this player"
                )
                .padding(.top, 50)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(injuries.enumerated()), id: \.offset) { index, injury in
                        InjuryRowView(
                            injury: injury,
                            showDate: shouldShowDate(at: index, in: injuries),
                            isVeryFirstItem: index == 0,
                            isLastItem: index == injuries.count - 1,
                            connectsToPrevious: connectsToNext(at: index - 1, in: injuries),
                            connectsToNext: connectsToNext(at: index, in: injuries)
                        )
                    }
                }
                .cellSurface(cornerRadius: 12)
            }
        }
    }
    
    /// An entry that ends a stint links down to the entry that began it:
    /// "Activated from IL" to an IL entry, "Returned to lineup" to a DTD one.
    private func connectsToNext(at index: Int, in injuries: [PlayerInjury]) -> Bool {
        guard injuries.indices.contains(index),
              injuries.indices.contains(index + 1) else { return false }

        let current = injuries[index].notes.lowercased()
        let next = injuries[index + 1].notes.lowercased()

        if current.contains("activated from il") && next.contains("il") { return true }
        if current.contains("returned to lineup") && next.contains("dtd") { return true }
        return false
    }

    private func shouldShowDate(at index: Int, in injuries: [PlayerInjury]) -> Bool {
        // Show date for first injury or when date changes
        if index == 0 { return true }
        
        let currentDate = String(injuries[index].date.prefix(10))
        let previousDate = String(injuries[index - 1].date.prefix(10))
        
        return currentDate != previousDate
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

// MARK: - Injury Row View
// MARK: - Injury Row View
struct InjuryRowView: View {
    let injury: PlayerInjury
    let showDate: Bool
    let isVeryFirstItem: Bool
    let isLastItem: Bool
    var connectsToPrevious: Bool = false
    var connectsToNext: Bool = false

    private let dotSize: CGFloat = 6
    private let dotColumnWidth: CGFloat = 30
    private let dotTopInset: CGFloat = 10

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            // Dot column. The segments above and below are fixed/flexible
            // rather than padding, so a linked stint's dots join up while
            // every dot keeps the same offset from the row's top.
            VStack(spacing: 0) {
                Rectangle()
                    .fill(connectsToPrevious ? Color.white.opacity(0.3) : Color.clear)
                    .frame(width: 1.5, height: dotTopInset)

                Circle()
                    .fill(Color.white.opacity(0.6))
                    .frame(width: dotSize, height: dotSize)

                Rectangle()
                    .fill(connectsToNext ? Color.white.opacity(0.3) : Color.clear)
                    .frame(width: 1.5)
                    .frame(maxHeight: .infinity)
            }
            // No bottom padding: the line has to reach the row's edge to meet
            // the next row's segment.
            .frame(width: dotColumnWidth)

            VStack(alignment: .leading, spacing: 4) {
                Text(capitalizeFirstLetter(injury.notes))
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)

                if showDate {
                    Text(formatShortDate(injury.date))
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

// MARK: - Empty State View
struct EmptyStateView: View {
    let icon: String
    let title: String
    let subtitle: String
    
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 40))
                .foregroundColor(.gray)
            
            Text(title)
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(.gray)
            
            Text(subtitle)
                .font(.system(size: 14))
                .foregroundColor(.gray.opacity(0.8))
                .multilineTextAlignment(.center)
        }
        .padding(.vertical, 40)
        .frame(maxWidth: .infinity)
        .cellSurface(cornerRadius: 12)
    }
}
