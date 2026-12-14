//  Side-by-side season comparison for two players. Reached from the More tab.
//  Each player defaults to their most recent season with a dropdown to pick
//  any season (mirrors the player profile's Season tab). For every stat row,
//  the better value is highlighted in that player's team color.
import SwiftUI

struct ComparePlayersView: View {
    @StateObject private var viewModel = ComparePlayersViewModel()

    @State private var showingSearchA = false
    @State private var showingSearchB = false

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                playerHeaders

                comparisonContent
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 100)
        }
        .background(Color("BackgroundColor").ignoresSafeArea())
        .navigationTitle("Compare Players")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingSearchA) {
            ComparePlayerSearchSheet { result in
                viewModel.selectPlayer(result, in: .a)
            }
        }
        .sheet(isPresented: $showingSearchB) {
            ComparePlayerSearchSheet { result in
                viewModel.selectPlayer(result, in: .b)
            }
        }
    }

    // MARK: - Header (two player columns)

    private var playerHeaders: some View {
        HStack(alignment: .top, spacing: 12) {
            PlayerColumnHeader(
                slot: viewModel.slotA,
                onTapPlayer: { showingSearchA = true },
                onSelectSeason: { viewModel.selectSeason($0, in: .a) }
            )

            PlayerColumnHeader(
                slot: viewModel.slotB,
                onTapPlayer: { showingSearchB = true },
                onSelectSeason: { viewModel.selectSeason($0, in: .b) }
            )
        }
    }

    // MARK: - Comparison body

    @ViewBuilder
    private var comparisonContent: some View {
        let a = viewModel.slotA
        let b = viewModel.slotB

        if a.player == nil || b.player == nil {
            emptyPrompt
        } else if a.isLoadingOverview || b.isLoadingOverview || a.isLoadingSeason || b.isLoadingSeason {
            ProgressView()
                .progressViewStyle(CircularProgressViewStyle(tint: Color("AccentColor")))
                .scaleEffect(1.2)
                .padding(.top, 60)
        } else if let sta = a.currentStats, let stb = b.currentStats {
            comparisonTable(statsA: sta, statsB: stb,
                            colorA: teamColor(a.teamAbbr),
                            colorB: teamColor(b.teamAbbr))
        } else if let error = a.error ?? b.error {
            Text(error)
                .font(.system(size: 14))
                .foregroundColor(.gray)
                .multilineTextAlignment(.center)
                .padding(.top, 40)
        } else {
            Text("No stats available for this season")
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(.gray)
                .padding(.top, 40)
        }
    }

    private var emptyPrompt: some View {
        VStack(spacing: 12) {
            Image(systemName: "person.2")
                .font(.system(size: 52))
                .foregroundColor(.gray.opacity(0.5))
            Text("Select two players to compare")
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(.gray)
            Text("Tap a slot above to search for a player")
                .font(.system(size: 14))
                .foregroundColor(.gray.opacity(0.7))
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 60)
    }

    private func comparisonTable(statsA: PlayerSeasonStats,
                                 statsB: PlayerSeasonStats,
                                 colorA: Color,
                                 colorB: Color) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(Self.statSpecs.enumerated()), id: \.offset) { index, spec in
                let left = spec.value(statsA)
                let right = spec.value(statsB)
                let winner = Self.winner(left: left, right: right, lowerIsBetter: spec.lowerIsBetter)

                ComparisonStatRow(
                    label: spec.label,
                    leftText: left.map(spec.format),
                    rightText: right.map(spec.format),
                    leftWins: winner == .left,
                    rightWins: winner == .right,
                    leftColor: colorA,
                    rightColor: colorB
                )

                if index < Self.statSpecs.count - 1 {
                    Divider()
                        .background(Color.white.opacity(0.06))
                        .padding(.horizontal, 16)
                }
            }
        }
        .padding(.vertical, 6)
        .background(Color("CellBackground"))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.white.opacity(0.12), lineWidth: 0.5)
        )
    }

    // MARK: - Helpers

    private func teamColor(_ abbr: String?) -> Color {
        guard let abbr = abbr, !abbr.isEmpty else { return Color("AccentColor") }
        return Color("\(abbr)Color")
    }

    // MARK: - Stat specs

    private enum WinningSide {
        case left
        case right
        case none
    }

    private static func winner(left: Double?, right: Double?, lowerIsBetter: Bool) -> WinningSide {
        guard let l = left, let r = right, l != r else { return .none }
        let leftBetter = lowerIsBetter ? (l < r) : (l > r)
        return leftBetter ? .left : .right
    }

    private struct StatSpec {
        let label: String
        let value: (PlayerSeasonStats) -> Double?
        let format: (Double) -> String
        let lowerIsBetter: Bool

        init(_ label: String,
             _ value: @escaping (PlayerSeasonStats) -> Double?,
             _ format: @escaping (Double) -> String,
             lowerIsBetter: Bool = false) {
            self.label = label
            self.value = value
            self.format = format
            self.lowerIsBetter = lowerIsBetter
        }
    }

    private static let oneDecimal: (Double) -> String = { String(format: "%.1f", $0) }
    private static let percent: (Double) -> String = { String(format: "%.1f", $0 * 100) }
    private static let whole: (Double) -> String = { String(Int($0)) }

    private static let statSpecs: [StatSpec] = [
        StatSpec("PTS",  { $0.pts },           oneDecimal),
        StatSpec("REB",  { $0.reb },           oneDecimal),
        StatSpec("OREB", { $0.oreb },          oneDecimal),
        StatSpec("DREB", { $0.dreb },          oneDecimal),
        StatSpec("AST",  { $0.ast },           oneDecimal),
        StatSpec("STL",  { $0.stl },           oneDecimal),
        StatSpec("BLK",  { $0.blk },           oneDecimal),
        StatSpec("MIN",  { $0.min },           oneDecimal),
        StatSpec("TO",   { $0.turnover },      oneDecimal, lowerIsBetter: true),
        StatSpec("PF",   { $0.pf },            oneDecimal, lowerIsBetter: true),
        StatSpec("FG%",  { $0.fgPct },         percent),
        StatSpec("3P%",  { $0.fg3Pct },        percent),
        StatSpec("FT%",  { $0.ftPct },         percent),
        StatSpec("GP",   { Double($0.gp) },    whole),
        StatSpec("GS",   { Double($0.gs) },    whole)
    ]
}

// MARK: - Player column header

private struct PlayerColumnHeader: View {
    let slot: ComparePlayersViewModel.PlayerSlot
    let onTapPlayer: () -> Void
    let onSelectSeason: (Int) -> Void

    private var headshotURL: URL? {
        guard let id = slot.player?.id else { return nil }
        return URL(string: "https://cdn.nba.com/headshots/nba/latest/1040x760/\(id).png")
    }

    var body: some View {
        VStack(spacing: 10) {
            if slot.player == nil {
                Button(action: onTapPlayer) {
                    VStack(spacing: 10) {
                        Circle()
                            .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [5]))
                            .foregroundColor(.gray.opacity(0.5))
                            .frame(width: 72, height: 72)
                            .overlay(
                                Image(systemName: "plus")
                                    .font(.system(size: 24, weight: .semibold))
                                    .foregroundColor(.gray.opacity(0.6))
                            )
                        Text("Add Player")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(.gray)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 150)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PlainButtonStyle())
            } else {
                Button(action: onTapPlayer) {
                    VStack(spacing: 8) {
                        AsyncImage(url: headshotURL) { phase in
                            switch phase {
                            case .success(let image):
                                image.resizable().aspectRatio(contentMode: .fill)
                            default:
                                Circle().fill(Color.gray.opacity(0.3))
                                    .overlay(
                                        Image(systemName: "person.fill")
                                            .foregroundColor(.gray)
                                    )
                            }
                        }
                        .frame(width: 72, height: 72)
                        .clipShape(Circle())

                        Text(slot.player?.fullName ?? "")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.white)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .minimumScaleFactor(0.85)

                        if let abbr = slot.teamAbbr {
                            Image("\(abbr)Logo")
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(width: 20, height: 20)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PlainButtonStyle())

                if !slot.availableSeasons.isEmpty, let selected = slot.selectedSeason {
                    SeasonPickerView(
                        availableSeasons: slot.availableSeasons,
                        selectedSeason: Binding(
                            get: { selected },
                            set: { onSelectSeason($0) }
                        )
                    )
                } else if slot.isLoadingOverview {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .gray))
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .padding(.horizontal, 8)
        .background(Color("CellBackground"))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.white.opacity(0.12), lineWidth: 0.5)
        )
    }
}

// MARK: - Comparison stat row

private struct ComparisonStatRow: View {
    let label: String
    let leftText: String?
    let rightText: String?
    let leftWins: Bool
    let rightWins: Bool
    let leftColor: Color
    let rightColor: Color

    var body: some View {
        HStack(spacing: 8) {
            valueText(leftText, wins: leftWins, color: leftColor, alignment: .leading)

            Text(label)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.gray)
                .frame(width: 56)

            valueText(rightText, wins: rightWins, color: rightColor, alignment: .trailing)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 16)
    }

    private func valueText(_ text: String?, wins: Bool, color: Color, alignment: Alignment) -> some View {
        Text(text ?? "—")
            .font(.system(size: 16, weight: wins ? .bold : .regular))
            .foregroundColor(wins ? color : .white.opacity(0.85))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(
                Capsule().fill(wins ? color.opacity(0.18) : Color.clear)
            )
            .frame(maxWidth: .infinity, alignment: alignment)
    }
}

// MARK: - Search sheet (reuses PlayerSearchViewModel + PlayerSearchResultRow)

private struct ComparePlayerSearchSheet: View {
    @StateObject private var viewModel = PlayerSearchViewModel()
    @Environment(\.dismiss) private var dismiss
    let onSelect: (PlayerSearchResult) -> Void

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.gray)
                        .padding(.leading, 12)

                    TextField("Search players...", text: $viewModel.searchQuery)
                        .textFieldStyle(PlainTextFieldStyle())
                        .foregroundColor(.white)
                        .padding(.vertical, 12)
                        .autocorrectionDisabled()

                    if !viewModel.searchQuery.isEmpty {
                        Button(action: { viewModel.clearSearch() }) {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.gray)
                                .padding(.trailing, 12)
                        }
                    }
                }
                .background(Color("CellBackground"))
                .cornerRadius(12)
                .padding()

                if viewModel.searchQuery.isEmpty {
                    emptyState(icon: "magnifyingglass",
                               title: "Search for a player",
                               subtitle: "Enter a player's name to get started")
                } else if viewModel.isLoading {
                    VStack {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: Color("AccentColor")))
                            .scaleEffect(1.5)
                            .padding(.top, 100)
                        Text("Searching...")
                            .foregroundColor(.gray)
                            .padding(.top, 20)
                    }
                    Spacer()
                } else if let error = viewModel.errorMessage {
                    emptyState(icon: "exclamationmark.triangle",
                               title: "Error",
                               subtitle: error,
                               tint: .red)
                } else if viewModel.searchResults.isEmpty {
                    emptyState(icon: "person.slash",
                               title: "No players found",
                               subtitle: "Try adjusting your search")
                } else {
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(viewModel.searchResults) { player in
                                PlayerSearchResultRow(player: player)
                                    .onTapGesture {
                                        onSelect(player)
                                        dismiss()
                                    }

                                if player.id != viewModel.searchResults.last?.id {
                                    Divider()
                                        .background(Color.gray.opacity(0.3))
                                        .padding(.horizontal, 16)
                                }
                            }
                        }
                        .padding(.vertical, 8)
                    }
                }
            }
            .background(Color.black)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("Player Search")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(.white)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Cancel") { dismiss() }
                        .foregroundColor(Color("AccentColor"))
                }
            }
            .toolbarBackground(Color("CellBackground"), for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
        }
        .preferredColorScheme(.dark)
    }

    private func emptyState(icon: String, title: String, subtitle: String, tint: Color = .gray) -> some View {
        VStack(spacing: 16) {
            Image(systemName: icon)
                .font(.system(size: 60))
                .foregroundColor(tint.opacity(0.6))
                .padding(.top, 100)

            Text(title)
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(tint == .red ? .red : .gray)

            Text(subtitle)
                .font(.system(size: 16))
                .foregroundColor(.gray.opacity(0.7))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)

            Spacer()
        }
    }
}
