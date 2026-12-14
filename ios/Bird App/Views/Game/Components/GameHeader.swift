import SwiftUI

struct GameHeader: View {
    /// progress: 0 = collapsed, 1 = expanded
    let progress: CGFloat
    let awayLogo: String
    let homeLogo: String
    let awayName: String
    let homeName: String
    let awayScore: Int
    let homeScore: Int
    let awayRecord: String?
    let homeRecord: String?
    let status: String
    let clock: String?
    var gameDate: String? = nil
    let network: String?
    var seriesScoreText: String? = nil
    /// The current header height (includes safe-area)
    let height: CGFloat

    /// Dark gray like FotMob
    var background: Color = Color("CellBackground")

    /// Given by a host that can navigate: without them the crests stay inert.
    var onTapAwayTeam: (() -> Void)? = nil
    var onTapHomeTeam: (() -> Void)? = nil

    var body: some View {
        let safeTop = getSafeAreaTop()
        Rectangle()
            .fill(background)
            .frame(height: height)
            // Before the overlay, so it covers the backdrop alone: a drag
            // anywhere but a crest is the header's to pass along.
            .allowsHitTesting(false)
            .overlay(
                VStack(spacing: 0) {
                    Spacer().frame(height: safeTop)
                    headerContent
                        .frame(height: max(0, height - safeTop))
                        .padding(.horizontal, 16)
                    Spacer(minLength: 0)
                }
            )
            .clipped()
            .ignoresSafeArea(edges: .top)
    }

    private var headerContent: some View {
        GeometryReader { geo in
            let w = max(1, geo.size.width)
            let h = max(1, geo.size.height)

            let p = smoothstep(progress)

            let logoExpanded = min(50, w * 0.17, h * 0.42)
            let logoCollapsed = min(44, h * 0.33)

            let logoSize = interpolate(from: logoExpanded, to: logoCollapsed, progress: p)

            // Match GameCell font sizes with slight scaling on collapse
            let scoreExpanded: CGFloat = 28
            let scoreCollapsed: CGFloat = 16
            let scoreFont = interpolate(from: scoreExpanded, to: scoreCollapsed, progress: p)

            let statusExpanded: CGFloat = 13
            let statusCollapsed: CGFloat = 13
            let statusSize = interpolate(from: statusExpanded, to: statusCollapsed, progress: p)

            let tipOffExpanded: CGFloat = 24
            let tipOffCollapsed: CGFloat = 15
            let tipOffSize = interpolate(from: tipOffExpanded, to: tipOffCollapsed, progress: p)

            let nameSize: CGFloat = 10
            let nameOpacity = clamp01((p - 0.15) / 0.85) // Fade out earlier

            // Interpolate top padding - more padding when expanded, less when collapsed
            let contentTopPadding = interpolate(from: 28, to: 0, progress: p)

            VStack(spacing: 0) {
                Spacer()

                Group {
                if isLiveOrFinal {
                    // Live/Final layout: Logos on edges, score/status in center
                    // Logos fade towards center as header collapses
                    let edgePadding = interpolate(from: 12, to: 100, progress: p)
                    let logoOffset = interpolate(from: 0, to: -3, progress: p)

                    HStack(alignment: .center, spacing: 0) {
                        // AWAY team logo - align to center when collapsed
                        teamColumn(logo: awayLogo,
                                   name: awayName,
                                   record: nil,
                                   logoSize: logoSize,
                                   nameSize: nameSize,
                                   nameOpacity: nameOpacity,
                                   onTap: onTapAwayTeam)
                            .padding(.leading, edgePadding)
                            .offset(y: logoOffset)

                        Spacer()

                        VStack(spacing: 4) {
                            HStack(spacing: 8) {
                                Text("\(awayScore)")
                                    .font(.system(size: scoreFont, weight: .semibold))
                                    .foregroundColor(.white)
                                    .opacity(scoreOpacity(for: awayScore))

                                Text("-")
                                    .font(.system(size: scoreFont, weight: .medium))
                                    .foregroundColor(.gray.opacity(0.6))

                                Text("\(homeScore)")
                                    .font(.system(size: scoreFont, weight: .semibold))
                                    .foregroundColor(.white)
                                    .opacity(scoreOpacity(for: homeScore))
                            }

                            Text(centerText)
                                .font(.system(size: statusSize, weight: .semibold))
                                .foregroundColor(.white.opacity(0.7))
                                .lineLimit(1)

                            if let seriesScoreText, !seriesScoreText.isEmpty {
                                Text(seriesScoreText)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(.white.opacity(0.5))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                            }

                            // Show network if available and status is Live
                            if !isFinal, let network = network, !network.isEmpty {
                                Text(network)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(.white.opacity(0.5))
                                    .lineLimit(1)
                            }
                        }

                        Spacer()

                        // HOME team logo - align to center when collapsed
                        teamColumn(logo: homeLogo,
                                   name: homeName,
                                   record: nil,
                                   logoSize: logoSize,
                                   nameSize: nameSize,
                                   nameOpacity: nameOpacity,
                                   onTap: onTapHomeTeam)
                            .padding(.trailing, edgePadding)
                            .offset(y: logoOffset)
                    }
                    .frame(maxWidth: .infinity)

                } else {
                    let edgePadding = interpolate(from: 12, to: 100, progress: p)
                    let logoOffset = interpolate(from: 0, to: -3, progress: p)

                    HStack(alignment: .center, spacing: 0) {
                        teamColumn(logo: awayLogo,
                                   name: awayName,
                                   record: awayRecord,
                                   logoSize: logoSize,
                                   nameSize: nameSize,
                                   nameOpacity: nameOpacity,
                                   onTap: onTapAwayTeam)
                            .padding(.leading, edgePadding)
                            .offset(y: logoOffset)

                        Spacer()

                        VStack(spacing: 4) {
                            if let tipOff = upcomingTimeLabel {
                                Text(tipOff)
                                    .font(.system(size: tipOffSize, weight: .medium))
                                    .foregroundColor(.white)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.6)
                                    .multilineTextAlignment(.center)
                            }

                            if let network = network, !network.isEmpty {
                                Text(network)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(.white.opacity(0.6))
                                    .lineLimit(1)
                            }
                        }

                        Spacer()

                        teamColumn(logo: homeLogo,
                                   name: homeName,
                                   record: homeRecord,
                                   logoSize: logoSize,
                                   nameSize: nameSize,
                                   nameOpacity: nameOpacity,
                                   onTap: onTapHomeTeam)
                            .padding(.trailing, edgePadding)
                            .offset(y: logoOffset)
                    }
                    .frame(maxWidth: .infinity)
                }
                }
                .padding(.top, contentTopPadding)

                Spacer()
            }
        }
    }

    // MARK: - Sub-views

    @ViewBuilder
    private func teamColumn(logo: String,
                            name: String,
                            record: String?,
                            logoSize: CGFloat,
                            nameSize: CGFloat,
                            nameOpacity: CGFloat,
                            onTap: (() -> Void)? = nil) -> some View {
        VStack(spacing: 6) {
            Image(logo)
                .resizable()
                .scaledToFit()
                .frame(width: logoSize, height: logoSize)

            if nameOpacity > 0.01 {
                Text(name)
                    .font(.system(size: nameSize, weight: .medium))
                    .foregroundColor(.white.opacity(0.85))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .opacity(Double(nameOpacity))
                    .scaleEffect(nameOpacity, anchor: .top)

                if let record, !record.isEmpty {
                    Text(record)
                        .font(.system(size: nameSize, weight: .medium))
                        .foregroundColor(.white.opacity(0.6))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .opacity(Double(nameOpacity))
                }
            }
        }
        .frame(width: logoSize + 8)
        .contentShape(Rectangle())
        // A tap gesture rather than a button, so a swipe that starts on a
        // crest can't open the team.
        .onTapGesture { onTap?() }
        .allowsHitTesting(onTap != nil)
    }

    // MARK: - Helpers

    private var isLiveOrFinal: Bool {
        GameStatus.isFinal(status) || GameStatus.isLive(status)
    }

    private var isFinal: Bool {
        GameStatus.isFinal(status)
    }

    private func scoreOpacity(for score: Int) -> Double {
        if isFinal {
            return score < max(awayScore, homeScore) ? 0.5 : 1.0
        }
        return 1.0
    }

    private var centerText: String {
        if GameStatus.isFinal(status) {
            return GameStatus.finalLabel(for: status)
        }
        return clock ?? ""
    }

    private var upcomingTimeLabel: String? {
        GameDate.upcomingTimeLabel(gameDate: gameDate, clock: clock)
    }

    private func interpolate(from expandedValue: CGFloat, to collapsedValue: CGFloat, progress: CGFloat) -> CGFloat {
        expandedValue + (collapsedValue - expandedValue) * (1 - progress)
    }
    
    private func clamp01(_ v: CGFloat) -> CGFloat {
        max(0, min(1, v))
    }
    
    private func smoothstep(_ t: CGFloat) -> CGFloat {
        let x = clamp01(t); return x * x * (3 - 2 * x)
    }
    
    private func getSafeAreaTop() -> CGFloat {
        guard
            let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
            let window = scene.windows.first
        else { return 0 }
        return window.safeAreaInsets.top
    }
}

private struct GameHeaderPreviewWrapper: View {
    @State private var progress: CGFloat = 1.0

    private let collapsedHeight: CGFloat = 120  // Was 90
    private let expandedHeight: CGFloat = 180

    private var height: CGFloat {
        collapsedHeight + (expandedHeight - collapsedHeight) * progress
    }

    var body: some View {
        VStack(spacing: 0) {
            GameHeader(
                progress: progress,
                awayLogo: "BOSLogo",   // use any logo asset names you have
                homeLogo: "LALLogo",
                awayName: "Boston Celtics",
                homeName: "Los Angeles Lakers",
                awayScore: 88,
                homeScore: 92,
                awayRecord: nil,
                homeRecord: nil,
                status: "Live",
                clock: "2:43",
                network: "ESPN",
                height: height
            )
            .background(Color.black)
            .ignoresSafeArea(edges: .top)

            VStack {
                Text("progress: \(String(format: "%.2f", Double(progress)))  •  height: \(Int(height))")
                    .font(.system(.footnote, design: .monospaced))
                    .foregroundColor(.white.opacity(0.8))

                Slider(
                    value: Binding(
                        get: { Double(progress) },
                        set: { progress = CGFloat($0) }
                    ),
                    in: 0...1
                )
            }
            .padding()
            .background(Color.black)
        }
        .background(Color.black)
    }
}

struct GameHeader_Previews: PreviewProvider {
    static var previews: some View {
        Group {
            GameHeaderPreviewWrapper()
                .previewDisplayName("Interactive")
                .environment(\.colorScheme, .dark)
                .previewDevice("iPhone 15 Pro")

            GameHeader(
                progress: 1,
                awayLogo: "BOSLogo",
                homeLogo: "LALLogo",
                awayName: "Celtics",
                homeName: "Lakers",
                awayScore: 88,
                homeScore: 92,
                awayRecord: "30-12",
                homeRecord: "28-14",
                status: "Upcoming",
                clock: nil,
                gameDate: "2026-11-05T00:30:00Z",
                network: "TNT",
                height: 180
            )
            .background(Color.black)
            .previewLayout(.sizeThatFits)
            .previewDisplayName("Expanded")

            GameHeader(
                progress: 0,
                awayLogo: "BOSLogo",
                homeLogo: "LALLogo",
                awayName: "Celtics",
                homeName: "Lakers",
                awayScore: 102,
                homeScore: 104,
                awayRecord: nil,
                homeRecord: nil,
                status: "Final",
                clock: "",
                network: nil,
                height: 120  // FIXED: Updated to match new collapsed height
            )
            .background(Color.black)
            .previewLayout(.sizeThatFits)
            .previewDisplayName("Collapsed")
        }
    }
}
