import SwiftUI

// Draws the elbow links between two adjacent bracket columns in the
// horizontal (FotMob-style) layout. For each pair of source cards a stub
// leaves the right edge of each card, the stubs join on a vertical line,
// and a single stub continues into the center of the destination card.
struct BracketConnectorColumn: View {
    /// Number of series in the destination (next) round.
    let pairCount: Int
    /// Slot height of the source round's column; the destination round's
    /// slots are twice as tall, so output centers fall between each pair.
    let sourceSlotHeight: CGFloat
    var width: CGFloat = 22

    private let lineColor = Color.white.opacity(0.22)
    private let lineWidth: CGFloat = 1.5
    private let cornerRadius: CGFloat = 6

    var body: some View {
        Canvas { context, size in
            let midX = size.width / 2
            let radius = min(cornerRadius, midX)
            var path = Path()
            for pair in 0..<pairCount {
                let yTop = sourceSlotHeight * (CGFloat(pair * 2) + 0.5)
                let yBottom = sourceSlotHeight * (CGFloat(pair * 2) + 1.5)
                let yOut = (yTop + yBottom) / 2

                // Elbow with rounded corners: in from the top card, down the
                // joining line, and back out to the bottom card.
                path.move(to: CGPoint(x: 0, y: yTop))
                path.addLine(to: CGPoint(x: midX - radius, y: yTop))
                path.addQuadCurve(
                    to: CGPoint(x: midX, y: yTop + radius),
                    control: CGPoint(x: midX, y: yTop)
                )
                path.addLine(to: CGPoint(x: midX, y: yBottom - radius))
                path.addQuadCurve(
                    to: CGPoint(x: midX - radius, y: yBottom),
                    control: CGPoint(x: midX, y: yBottom)
                )
                path.addLine(to: CGPoint(x: 0, y: yBottom))

                path.move(to: CGPoint(x: midX, y: yOut))
                path.addLine(to: CGPoint(x: size.width, y: yOut))
            }
            context.stroke(
                path,
                with: .color(lineColor),
                style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)
            )
        }
        .frame(width: width, height: sourceSlotHeight * CGFloat(pairCount * 2))
    }
}

// MARK: - Playoff Series Detail Sheet

struct PlayoffSeriesDetailSheet: View {
    let series: PlayoffSeries
    let seasonEndYear: Int

    private var sortedGames: [PlayoffGame] {
        series.games.sorted { $0.game_num < $1.game_num }
    }

    private func abbr(for teamName: String) -> String {
        if teamName == series.highSeedName { return series.highSeedAbbr }
        if teamName == series.lowSeedName { return series.lowSeedAbbr }
        return ""
    }

    private var modalTitle: String {
        "\(seasonEndYear) \(series.seriesDesc)"
    }

    var body: some View {
        VStack(spacing: 0) {
            Text(modalTitle)
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(.white)
                .padding(.top, 16)
                .padding(.bottom, 12)

            // Game rows — scroll only when needed
            ViewThatFits(in: .vertical) {
                gameList
                ScrollView { gameList }
            }
        }
        .background(Color("CellBackground"))
    }

    private var gameList: some View {
        VStack(spacing: 0) {
            ForEach(Array(sortedGames.enumerated()), id: \.element.id) { idx, game in
                playoffGameRow(game, gameNum: game.game_num, isLast: idx == sortedGames.count - 1)
            }
        }
        .padding(.horizontal, 16)
    }

    // MARK: - Game Row

    private func playoffGameRow(_ game: PlayoffGame, gameNum: Int, isLast: Bool) -> some View {
        let isFinal = game.game_status.lowercased().contains("final")
        let awayAbbr = abbr(for: game.away_team_name)
        let homeAbbr = abbr(for: game.home_team_name)

        let awayWon: Bool? = isFinal ? (game.away_team_score ?? 0) > (game.home_team_score ?? 0) : nil
        let homeWon: Bool? = isFinal ? (game.home_team_score ?? 0) > (game.away_team_score ?? 0) : nil

        return VStack(spacing: 0) {
            HStack {
                Text(formatDate(game.game_date))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.white.opacity(0.5))
                Spacer()
                Text("Game \(gameNum)")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(.white.opacity(0.5))
            }
            .padding(.top, 12)
            .padding(.bottom, 4)

            HStack(spacing: 6) {
                HStack(spacing: 4) {
                    Text(game.away_team_name)
                        .font(.system(size: 15, weight: .regular))
                        .foregroundColor(awayWon == false ? .white.opacity(0.4) : .white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Image("\(awayAbbr)Logo")
                        .resizable().aspectRatio(contentMode: .fit)
                        .frame(width: 24, height: 24)
                        .clipShape(Circle())
                }
                .frame(maxWidth: .infinity, alignment: .trailing)

                if isFinal {
                    HStack(spacing: 4) {
                        Text("\(game.away_team_score ?? 0)")
                            .font(.system(size: 15, weight: .medium).monospacedDigit())
                            .foregroundColor(awayWon == true ? .white : .white.opacity(0.4))
                            .frame(width: 32, alignment: .trailing)
                        Text("-")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.white.opacity(0.3))
                        Text("\(game.home_team_score ?? 0)")
                            .font(.system(size: 15, weight: .medium).monospacedDigit())
                            .foregroundColor(homeWon == true ? .white : .white.opacity(0.4))
                            .frame(width: 32, alignment: .leading)
                    }
                    .fixedSize()
                } else {
                    Text(game.game_status)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.white.opacity(0.6))
                        .frame(minWidth: 55)
                        .fixedSize()
                }

                HStack(spacing: 4) {
                    Image("\(homeAbbr)Logo")
                        .resizable().aspectRatio(contentMode: .fit)
                        .frame(width: 24, height: 24)
                        .clipShape(Circle())
                    Text(game.home_team_name)
                        .font(.system(size: 15, weight: .regular))
                        .foregroundColor(homeWon == false ? .white.opacity(0.4) : .white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 12)
        }
        .overlay(alignment: .bottom) {
            if !isLast {
                Rectangle()
                    .fill(Color.white.opacity(0.05))
                    .frame(height: 0.5)
            }
        }
    }

    private func formatDate(_ str: String) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        guard let d = f.date(from: String(str.prefix(10))) else { return str }
        f.dateFormat = "MMM d, yyyy"
        return f.string(from: d)
    }
}

// MARK: - Floating Overlay Wrapper

struct PlayoffSeriesDetailOverlay: View {
    let series: PlayoffSeries
    let seasonEndYear: Int
    let onDismiss: () -> Void

    @State private var cardOffset: CGFloat = UIScreen.main.bounds.height
    @State private var backdropOpacity: Double = 0
    @State private var dragOffset: CGFloat = 0

    private func dismiss() {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
            cardOffset = UIScreen.main.bounds.height
            backdropOpacity = 0
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            onDismiss()
        }
    }

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .opacity(backdropOpacity * (1.0 - min(abs(dragOffset) / 300.0, 1.0)))
                .ignoresSafeArea()
                .onTapGesture { dismiss() }

            VStack(spacing: 0) {
                PlayoffSeriesDetailSheet(series: series, seasonEndYear: seasonEndYear)

                Button("Done") { dismiss() }
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .overlay(
                        Rectangle()
                            .fill(Color.white.opacity(0.05))
                            .frame(height: 0.5),
                        alignment: .top
                    )
            }
            .background(Color("CellBackground"))
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color.white.opacity(0.12), lineWidth: 0.5)
            )
            .shadow(color: .black.opacity(0.5), radius: 20, y: 8)
            .padding(.horizontal, 20)
            .offset(y: cardOffset + dragOffset)
            .gesture(
                DragGesture()
                    .onChanged { value in
                        let translation = value.translation.height
                        if translation < 0 {
                            dragOffset = translation * 0.3
                        } else {
                            dragOffset = translation
                        }
                    }
                    .onEnded { value in
                        if value.translation.height > 100 || value.predictedEndTranslation.height > 200 {
                            dismiss()
                        } else {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
                                dragOffset = 0
                            }
                        }
                    }
            )
        }
        .ignoresSafeArea(.all)
        .onAppear {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                cardOffset = 0
                backdropOpacity = 1
            }
        }
    }
}
