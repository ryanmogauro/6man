import SwiftUI

/// Wrapper that owns the overlay state so it renders outside any NavigationView.
struct PlayoffsTab: View {
    @State private var selectedSeries: PlayoffSeries?
    @State private var overlaySeasonYear: Int = NBASeason.currentPlayoffStartYear

    var body: some View {
        ZStack {
            PlayoffsView(
                selectedSeries: $selectedSeries,
                overlaySeasonYear: $overlaySeasonYear
            )

            if let series = selectedSeries {
                PlayoffSeriesDetailOverlay(
                    series: series,
                    seasonEndYear: overlaySeasonYear,
                    onDismiss: { selectedSeries = nil }
                )
            }
        }
        // The header draws its own glass back button in the top row, so the
        // system bar (whose empty regions swallow touches) goes away.
        .toolbar(.hidden, for: .navigationBar)
    }
}

/// Shared geometry for the pinned header + chip bar.
private enum HeaderMetrics {
    static let maxHeight: CGFloat = 240
    static let minHeight: CGFloat = 120
    static let chipBarHeight: CGFloat = 48
}

/// Scroll-tracking state isolated from the main view tree. Only the pinned
/// chrome observes it, so the per-frame scroll updates re-render just the
/// header — never the bracket pager — keeping vertical scrolling smooth.
private final class HeaderCollapseModel: ObservableObject {
    @Published var headerHeight: CGFloat = HeaderMetrics.maxHeight
}

struct PlayoffsView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var vm = PlayoffsViewModel()
    /// Held here without observing: writes to it don't re-evaluate this
    /// view's body; only PlayoffsHeaderChrome subscribes.
    @State private var collapseModel = HeaderCollapseModel()
    /// Round the pager is settled on — drives layout, offset and chips.
    @State private var selectedRound: Int = 0
    /// Live horizontal drag translation while paging.
    @State private var dragOffset: CGFloat = 0
    /// Axis lock for the current pager drag: nil until the first movement
    /// picks a direction; only horizontal-dominant drags page rounds.
    @State private var isDraggingHorizontally: Bool?
    @Binding var selectedSeries: PlayoffSeries?
    @Binding var overlaySeasonYear: Int

    // MARK: - Bracket geometry

    /// Height of one card slot in the active round's column; each column to
    /// the right doubles it so its cards center on the pair that feeds them.
    private static let baseSlotHeight: CGFloat = 96
    private let connectorWidth: CGFloat = 22
    private let sideMargin: CGFloat = 16

    var body: some View {
        // Outer reader captures the real top safe-area inset (status bar and,
        // when pushed, the nav-bar row) before the ZStack extends under it —
        // the season pill uses it to sit clear of system chrome.
        GeometryReader { outer in
            ZStack(alignment: .top) {
                ScrollView {
                    GeometryReader { geo in
                        Color.clear.onChange(of: geo.frame(in: .named("scroll")).minY) { _, y in
                            updateHeaderHeight(with: y)
                        }
                    }
                    .frame(height: 0)

                    VStack(spacing: 0) {
                        // Space between the chip bar and the tab bar with the
                        // header expanded — the last two rounds center in it.
                        bracketContent(
                            availableBodyHeight: outer.size.height + outer.safeAreaInsets.top
                                - HeaderMetrics.maxHeight - HeaderMetrics.chipBarHeight - 49
                        )
                    }
                    // Constant top padding (not headerHeight-linked): content
                    // and the shrinking header track the finger 1:1, with no
                    // layout feedback while scrolling.
                    .padding(.top, HeaderMetrics.maxHeight + HeaderMetrics.chipBarHeight)
                    // Give every page enough scroll runway to fully collapse
                    // the header — short rounds just leave empty space below,
                    // FotMob-style.
                    .frame(
                        minHeight: outer.size.height + outer.safeAreaInsets.top
                            + (HeaderMetrics.maxHeight - HeaderMetrics.minHeight),
                        alignment: .top
                    )
                }
                .coordinateSpace(name: "scroll")

                // Pinned chrome: collapsible header with the round chips below it.
                PlayoffsHeaderChrome(
                    collapse: collapseModel,
                    vm: vm,
                    topInset: outer.safeAreaInsets.top,
                    selectedRound: selectedRound,
                    onSelectRound: { index in
                        withAnimation(pageSpring) {
                            selectedRound = index
                            dragOffset = 0
                        }
                    }
                )
            }
            .ignoresSafeArea(edges: .top)
        }
        .background(Color.black.ignoresSafeArea())
        .onAppear { if vm.allSeries.isEmpty { vm.fetchPlayoffs() } }
        .onChange(of: vm.selectedYear) { _, _ in
            vm.fetchPlayoffs()
            selectedRound = 0
            dragOffset = 0
        }
    }

    /// Quick, decisive settle for round changes.
    private var pageSpring: Animation {
        .spring(response: 0.25, dampingFraction: 0.9)
    }

    private func updateHeaderHeight(with offset: CGFloat) {
        let proposed = HeaderMetrics.maxHeight + offset
        let clamped = max(HeaderMetrics.minHeight, min(HeaderMetrics.maxHeight, proposed))
        if abs(clamped - collapseModel.headerHeight) > 0.5 {
            collapseModel.headerHeight = clamped
        }
    }

    // MARK: - Bracket Content

    @ViewBuilder
    private func bracketContent(availableBodyHeight: CGFloat) -> some View {
        if vm.isLoading {
            ProgressView("Loading Playoffs...")
                .progressViewStyle(CircularProgressViewStyle())
                .padding(.top, 60)
        } else if let err = vm.errorMessage {
            Text(err).foregroundColor(.red).padding()
        } else if vm.allSeries.isEmpty {
            Text("No playoff data available.")
                .foregroundColor(.secondary)
                .padding(.top, 60)
        } else {
            bracketPager
                // Conf Finals and Finals pages are short — center them in
                // the body instead of hugging the chip bar.
                .frame(
                    minHeight: selectedRound >= 2 ? max(availableBodyHeight, pagerHeight) : nil,
                    alignment: .center
                )
                .padding(.top, 12)
                .padding(.bottom, 100)
        }
    }

    // MARK: - Horizontal Pager

    /// One page per round: the round's column plus its trailing connector.
    /// Two pages fit on screen, so the next round is always visible
    /// FotMob-style. Offset-driven rather than a ScrollView so a decisive
    /// flick locks one round over with a fast spring, and the incoming
    /// round's cards animate up into compact position as the page settles.
    private var bracketPager: some View {
        GeometryReader { geo in
            let columnWidth = (geo.size.width - sideMargin * 2 - connectorWidth) / 2
            let pageWidth = columnWidth + connectorWidth
            let columns = vm.bracketColumns

            HStack(alignment: .top, spacing: 0) {
                ForEach(columns.indices, id: \.self) { round in
                    // The Finals page has no next-round preview beside it, so
                    // its showcase card takes the full content width.
                    roundColumn(
                        columns[round],
                        round: round,
                        width: round == 3 ? geo.size.width - sideMargin * 2 : columnWidth
                    )
                    if round < columns.count - 1 {
                        BracketConnectorColumn(
                            pairCount: columns[round + 1].count,
                            sourceSlotHeight: slotHeight(forColumn: round),
                            width: connectorWidth
                        )
                        // Columns left of the active round re-compact, so
                        // their bracket geometry no longer holds — hide.
                        .opacity(round >= selectedRound ? 1 : 0)
                    }
                }
            }
            .contentShape(Rectangle())
            .offset(x: sideMargin - CGFloat(selectedRound) * pageWidth + dragOffset)
            // Simultaneous so the outer ScrollView always keeps receiving
            // vertical drags — paging never steals a scroll gesture.
            .simultaneousGesture(pagerDrag(pageWidth: pageWidth, lastPage: columns.count - 1))
        }
        .frame(height: pagerHeight)
    }

    /// The active round's column height; later pages are much shorter, so
    /// the pager shrinks as rounds progress.
    private var pagerHeight: CGFloat {
        activeSlotHeight(for: selectedRound) * CGFloat(8 >> min(max(selectedRound, 0), 3))
    }

    /// Base slot of the active column. The second round and Conf Finals
    /// breathe more so their cards don't bunch up together; the Finals slot
    /// fits its taller showcase card.
    private func activeSlotHeight(for round: Int) -> CGFloat {
        switch round {
        case 1, 2: return 128
        case 3: return FinalsSeriesCard.cardHeight + 20
        default: return Self.baseSlotHeight
        }
    }

    private func pagerDrag(pageWidth: CGFloat, lastPage: Int) -> some Gesture {
        DragGesture(minimumDistance: 15)
            .onChanged { value in
                // Lock to an axis on the first movement: a drag that starts
                // vertically stays a scroll for its whole duration.
                if isDraggingHorizontally == nil {
                    isDraggingHorizontally =
                        abs(value.translation.width) > abs(value.translation.height)
                }
                guard isDraggingHorizontally == true else { return }

                var translation = value.translation.width
                if (selectedRound == 0 && translation > 0) ||
                    (selectedRound == lastPage && translation < 0) {
                    translation *= 0.3
                }
                dragOffset = translation
            }
            .onEnded { value in
                defer { isDraggingHorizontally = nil }
                guard isDraggingHorizontally == true else { return }

                let flickVelocity: CGFloat = 100
                var destination = selectedRound
                if value.velocity.width < -flickVelocity || value.translation.width < -pageWidth / 2 {
                    destination += 1
                } else if value.velocity.width > flickVelocity || value.translation.width > pageWidth / 2 {
                    destination -= 1
                }
                // A back-swipe past the first round pops to the previous
                // screen, standing in for the hidden system back gesture.
                if destination < 0 {
                    dismiss()
                    withAnimation(pageSpring) { dragOffset = 0 }
                    return
                }
                withAnimation(pageSpring) {
                    selectedRound = min(lastPage, destination)
                    dragOffset = 0
                }
            }
    }

    private func roundColumn(_ slots: [PlayoffSeries?], round: Int, width: CGFloat) -> some View {
        let isFinalsColumn = round == 3
        return VStack(spacing: 0) {
            ForEach(slots.indices, id: \.self) { index in
                seriesSlot(slots[index], isFinals: isFinalsColumn)
                    .frame(width: width, height: slotHeight(forColumn: round))
                    .overlay(alignment: .topLeading) {
                        // Conference markers above each conference's first
                        // series in the first round.
                        if round == 0, index % 4 == 0 {
                            Text(index == 0 ? "East" : "West")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.white.opacity(0.4))
                                .padding(.leading, 2)
                                .offset(y: -4)
                        }
                    }
            }
        }
    }

    /// Finals gets the full-width showcase card (trophy included), every
    /// other round the compact bracket card.
    @ViewBuilder
    private func seriesSlot(_ series: PlayoffSeries?, isFinals: Bool) -> some View {
        Group {
            if isFinals {
                FinalsSeriesCard(series: series, playoffYear: vm.selectedYear + 1)
            } else {
                BracketSeriesCard(series: series)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: isFinals ? 16 : 12))
        .onTapGesture {
            guard let series else { return }
            overlaySeasonYear = vm.selectedYear
            selectedSeries = series
        }
    }

    /// Slot height relative to the active round: the active column uses its
    /// base slot, and each column to its right doubles so cards line up with
    /// the feeding pair. Columns left of the active round compact again
    /// (their connectors are hidden while they re-flow).
    private func slotHeight(forColumn column: Int) -> CGFloat {
        activeSlotHeight(for: selectedRound) * CGFloat(1 << min(max(column - selectedRound, 0), 3))
    }
}

// MARK: - Pinned Header Chrome

/// The collapsible header and round chip bar, isolated in their own view.
/// This is the only subscriber to HeaderCollapseModel, so the scroll-driven
/// per-frame updates re-render this chrome alone.
private struct PlayoffsHeaderChrome: View {
    @ObservedObject var collapse: HeaderCollapseModel
    @ObservedObject var vm: PlayoffsViewModel
    let topInset: CGFloat
    let selectedRound: Int
    let onSelectRound: (Int) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            collapsibleHeader
                .frame(height: collapse.headerHeight)
            roundChipBar
                .frame(height: HeaderMetrics.chipBarHeight)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Season Logo

    /// Official playoffs logo asset for the selected season's postseason,
    /// or nil for years without one (header falls back to logo + text).
    /// `selectedYear` is the season start year; the playoffs land in the
    /// following calendar year, so the asset year is offset by one. Era
    /// marks with no year in the artwork cover every season they ran for:
    /// the white-letter swoosh mark for 2010–2016, and the wordmark
    /// introduced in 2017 for every season since.
    private var seasonLogoAsset: String? {
        let playoffYear = vm.selectedYear + 1
        switch playoffYear {
        case 1982...1991, 1995, 1996, 2003, 2004, 2006, 2007, 2008, 2009:
            return "Playoffs\(playoffYear)Logo"
        case 2010...2016:
            return "Playoffs2010Logo"
        case 2017...:
            return "Playoffs2017Logo"
        default:
            return nil
        }
    }

    /// The 2017 wordmark's heavy condensed letterforms read bulkier than
    /// the other era marks at equal height, so it renders a step smaller.
    private var expandedLogoHeight: CGFloat {
        seasonLogoAsset == "Playoffs2017Logo" ? 56 : 64
    }

    private var collapsedLogoHeight: CGFloat {
        seasonLogoAsset == "Playoffs2017Logo" ? 24 : 28
    }

    // MARK: Collapsible Header

    private var collapsibleHeader: some View {
        let frac = collapseFraction
        let collapseAmount = 1 - frac // 0 = expanded, 1 = fully collapsed
        // Collapsed cluster: [logo + title] 8pt gap [pill], centered as a
        // group on the screen. Both offsets are relative to screen center,
        // derived from the estimated rendered widths below.
        let pillWidth: CGFloat = 82
        // Logo-only season marks render a bit narrower at 28pt tall than
        // the NBA-logo + "Playoffs" text combo.
        let titleWidth: CGFloat = seasonLogoAsset != nil ? 80 : 92
        let pillSlide = (titleWidth + 8) / 2
        let titleOffset = -(pillWidth + 8) / 2
        return ZStack(alignment: .bottom) {
            // Solid CellBackground when expanded; fogs into Liquid Glass as
            // it collapses, blurring the bracket scrolling beneath.
            GlassHeaderBackground(fogProgress: collapseAmount)

            // Top row, right under the status bar: back button leading,
            // season pill centered. On collapse the pill slides out to the
            // trailing edge while a small title pops up just left of it —
            // the squared ramp makes the slide trail the title's pop.
            VStack(spacing: 0) {
                ZStack {
                    seasonPicker
                        .offset(x: collapseAmount * collapseAmount * pillSlide)
                    HStack {
                        backButton
                        Spacer()
                    }
                    .padding(.leading, 16)

                    HStack(spacing: 6) {
                        if let asset = seasonLogoAsset {
                            Image(asset).resizable().scaledToFit().frame(height: collapsedLogoHeight)
                        } else {
                            Image("NBALogo").resizable().scaledToFit().frame(height: 22)
                            Text("Playoffs").font(.system(size: 15, weight: .bold)).foregroundColor(.white)
                        }
                    }
                    .opacity(collapseAmount)
                    .scaleEffect(0.9 + 0.1 * collapseAmount)
                    .offset(x: titleOffset, y: frac * 6)
                    .allowsHitTesting(false)
                }
                .padding(.top, topInset + 2)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            VStack(spacing: 0) {
                Spacer()
                HStack(spacing: 12) {
                    if let asset = seasonLogoAsset {
                        // Optical nudge: the marks sit a touch high against
                        // the row's bottom padding. Offset keeps the header
                        // and row heights untouched.
                        Image(asset)
                            .resizable()
                            .scaledToFit()
                            .frame(height: expandedLogoHeight)
                            .offset(y: 6)
                    } else {
                        Image("NBALogo").resizable().scaledToFit().frame(height: 34)
                        Text("Playoffs").font(.system(size: 35, weight: .bold)).foregroundColor(.white)
                    }
                    Spacer()
                }
                .padding(.leading, 20)
                .padding(.bottom, 38)
                .opacity(frac)
            }
        }
    }

    private var collapseFraction: CGFloat {
        let range = HeaderMetrics.maxHeight - HeaderMetrics.minHeight
        guard range > 0 else { return 0 }
        return max(0, min(1, (collapse.headerHeight - HeaderMetrics.minHeight) / range))
    }

    // MARK: Season Picker

    /// Replaces the hidden system bar's chevron so navigation still works.
    private var backButton: some View {
        Button { dismiss() } label: {
            Image(systemName: "chevron.left")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(.white)
                .frame(width: 44, height: 44)
                .glassSurface(in: Circle())
        }
        .buttonStyle(.plain)
    }

    /// Liquid Glass season pill, FotMob-style.
    private var seasonPicker: some View {
        Menu {
            ForEach(NBASeason.startYearsDescending(from: 2003), id: \.self) { year in
                Button(vm.formatSeason(year)) { vm.selectedYear = year }
            }
        } label: {
            HStack(spacing: 6) {
                Text(vm.formatSeason(vm.selectedYear))
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)
                Image(systemName: "chevron.down")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white.opacity(0.8))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 9)
            .glassSurface(in: Capsule())
        }
    }

    // MARK: Round Chips

    private var roundChipBar: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(0..<PlayoffsViewModel.roundNames.count, id: \.self) { index in
                        roundChip(index)
                    }
                }
                .padding(.horizontal, 16)
                .frame(height: HeaderMetrics.chipBarHeight)
            }
            .onChange(of: selectedRound) { _, newValue in
                withAnimation(.easeInOut(duration: 0.2)) {
                    proxy.scrollTo(newValue, anchor: .center)
                }
            }
        }
    }

    /// Floating Liquid Glass pill; the selected round gets a brighter wash.
    private func roundChip(_ index: Int) -> some View {
        let isSelected = selectedRound == index
        return Button {
            onSelectRound(index)
        } label: {
            Text(PlayoffsViewModel.roundNames[index])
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
        .id(index)
    }
}
