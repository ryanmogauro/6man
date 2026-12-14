import SwiftUI
import UIKit

// MARK: - Model

struct DraftPick: Codable, Identifiable {
    let id: Int
    /// Null for picks with no linked NBA player record — common outside the
    /// most recent drafts. Those rows render but aren't tappable.
    let player_id: Int?
    let season: String
    let round_number: Int
    let round_pick: Int
    let overall_pick: Int
    let team_id: String
    let player_name: String
    let abbreviation: String
    /// College, club or national team the pick came from. Null for picks
    /// with no recorded origin — the row simply omits the line.
    let organization: String?
}

// MARK: - View Model

@MainActor
final class DraftViewModel: ObservableObject {
    @Published var picks: [DraftPick] = []
    @Published var selectedYear: Int = NBASeason.latestDraftYear
    @Published var isLoading = false
    @Published var errorMessage: String?

    /// Picks grouped by round, in draft order.
    var rounds: [(number: Int, picks: [DraftPick])] {
        Dictionary(grouping: picks, by: \.round_number)
            .sorted { $0.key < $1.key }
            .map { (number: $0.key, picks: $0.value.sorted { $0.overall_pick < $1.overall_pick }) }
    }

    func fetchDraft() {
        Task {
            isLoading = true
            errorMessage = nil
            do {
                picks = try await APIService.shared.fetchDraft(season: selectedYear)
            } catch {
                errorMessage = error.localizedDescription
            }
            isLoading = false
        }
    }
}

// MARK: - Header geometry

/// Shared geometry for the pinned draft header.
private enum HeaderMetrics {
    static let maxHeight: CGFloat = 220
    static let minHeight: CGFloat = 120
}

/// Scroll-tracking state isolated from the main view tree. Only the pinned
/// chrome observes it, so the per-frame scroll updates re-render just the
/// header — never the pick list — keeping vertical scrolling smooth.
private final class HeaderCollapseModel: ObservableObject {
    @Published var headerHeight: CGFloat = HeaderMetrics.maxHeight
}

// MARK: - Draft View

struct DraftView: View {
    @StateObject private var vm = DraftViewModel()
    /// Held here without observing: writes to it don't re-evaluate this
    /// view's body; only DraftHeaderChrome subscribes.
    @State private var collapseModel = HeaderCollapseModel()

    var body: some View {
        // Outer reader captures the real top safe-area inset before the
        // ZStack extends under it — the year pill sits just below it.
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
                        draftContent
                    }
                    .padding(.top, 12)
                    // Constant top padding (not headerHeight-linked): content
                    // and the shrinking header track the finger 1:1, with no
                    // layout feedback while scrolling.
                    .padding(.top, HeaderMetrics.maxHeight)
                }
                .coordinateSpace(name: "scroll")

                // Pinned chrome: collapsible header with the year pill.
                DraftHeaderChrome(
                    collapse: collapseModel,
                    vm: vm,
                    topInset: outer.safeAreaInsets.top
                )
            }
            .ignoresSafeArea(edges: .top)
        }
        .background(Color.black.ignoresSafeArea())
        // The header draws its own glass back button in the top row, so the
        // system bar (whose empty regions swallow touches) goes away.
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { if vm.picks.isEmpty { vm.fetchDraft() } }
        .onChange(of: vm.selectedYear) { _, _ in vm.fetchDraft() }
    }

    private func updateHeaderHeight(with offset: CGFloat) {
        let proposed = HeaderMetrics.maxHeight + offset
        let clamped = max(HeaderMetrics.minHeight, min(HeaderMetrics.maxHeight, proposed))
        if abs(clamped - collapseModel.headerHeight) > 0.5 {
            collapseModel.headerHeight = clamped
        }
    }

    // MARK: Content

    @ViewBuilder
    private var draftContent: some View {
        if vm.isLoading {
            ProgressView("Loading Draft...")
                .progressViewStyle(CircularProgressViewStyle())
                .padding(.top, 60)
        } else if let err = vm.errorMessage {
            Text(err).foregroundColor(.red).padding()
        } else if vm.picks.isEmpty {
            Text("No draft data available for this year.")
                .foregroundColor(.secondary)
                .padding(.top, 60)
        } else {
            ForEach(vm.rounds, id: \.number) { round in
                roundSection(round.number, picks: round.picks)
            }

            Color.clear.frame(height: 100)
        }
    }

    private func roundSection(_ number: Int, picks: [DraftPick]) -> some View {
        VStack(spacing: 0) {
            Text("Round \(number)")
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundColor(.primary)
                .frame(maxWidth: .infinity)
                .padding(.top, 16)
                .padding(.bottom, 8)

            VStack(spacing: 0) {
                ForEach(Array(picks.enumerated()), id: \.element.id) { index, pick in
                    pickRow(pick, isLast: index == picks.count - 1)
                }
            }
        }
        .cellSurface()
        .padding(.horizontal, 8)
        .padding(.bottom, 20)
    }

    // MARK: Pick Row

    /// Only picks with a player record push to the player page.
    @ViewBuilder
    private func pickRow(_ pick: DraftPick, isLast: Bool) -> some View {
        if let playerID = pick.player_id {
            NavigationLink(destination: PlayerView(playerID: Int64(playerID))) {
                pickRowContent(pick, isLast: isLast)
            }
            .buttonStyle(.plain)
        } else {
            pickRowContent(pick, isLast: isLast)
        }
    }

    private func pickRowContent(_ pick: DraftPick, isLast: Bool) -> some View {
        HStack(spacing: 12) {
            Text("\(pick.overall_pick)")
                .font(.system(size: 14, weight: .semibold, design: .rounded).monospacedDigit())
                .foregroundColor(.white.opacity(0.45))
                .frame(width: 28, alignment: .center)

            headshot(for: pick.player_id)

            VStack(alignment: .leading, spacing: 2) {
                Text(pick.player_name)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                if let organization = pick.organization?
                    .trimmingCharacters(in: .whitespacesAndNewlines),
                   !organization.isEmpty {
                    Text(organization)
                        .font(.system(size: 12, weight: .regular))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }

            Spacer(minLength: 4)

            teamBadge(pick.abbreviation)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .overlay(
            Rectangle()
                .fill(Color.white.opacity(0.05))
                .frame(height: isLast ? 0 : 0.5),
            alignment: .bottom
        )
    }

    private func headshot(for playerID: Int?) -> some View {
        AsyncImage(url: playerID.flatMap {
            URL(string: "https://cdn.nba.com/headshots/nba/latest/1040x760/\($0).png")
        }) { phase in
            if let image = phase.image {
                image
                    .resizable()
                    .scaledToFill()
            } else {
                Image("DefaultPlayerPhoto")
                    .resizable()
                    .scaledToFill()
            }
        }
        .frame(width: 36, height: 36)
        .background(Color.white.opacity(0.06))
        .clipShape(Circle())
    }

    /// Team logo above its abbreviation. Defunct franchises from old drafts
    /// may have no bundled logo, so the abbreviation stands alone.
    private func teamBadge(_ abbreviation: String) -> some View {
        VStack(spacing: 3) {
            if UIImage(named: "\(abbreviation)Logo") != nil {
                Image("\(abbreviation)Logo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 22, height: 22)
            }

            Text(abbreviation)
                .font(.system(size: 10, weight: .regular, design: .rounded))
                .foregroundColor(.white.opacity(0.9))
        }
    }
}

// MARK: - Pinned Header Chrome

/// The collapsible draft header, isolated in its own view. This is the only
/// subscriber to HeaderCollapseModel, so the scroll-driven per-frame updates
/// re-render this chrome alone.
private struct DraftHeaderChrome: View {
    @ObservedObject var collapse: HeaderCollapseModel
    @ObservedObject var vm: DraftViewModel
    let topInset: CGFloat

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        collapsibleHeader
            .frame(height: collapse.headerHeight)
            .frame(maxWidth: .infinity)
    }

    private var collapsibleHeader: some View {
        let frac = collapseFraction
        let collapseAmount = 1 - frac // 0 = expanded, 1 = fully collapsed
        // Collapsed cluster: [logo + title] 8pt gap [pill], centered as a
        // group on the screen. Both offsets are relative to screen center,
        // derived from the estimated rendered widths below.
        let pillWidth: CGFloat = 82
        let titleWidth: CGFloat = 70
        let pillSlide = (titleWidth + 8) / 2
        let titleOffset = -(pillWidth + 8) / 2
        return ZStack(alignment: .bottom) {
            // Expanded, the header wears the same surface as the cells; real
            // frosted glass fades in over it as the header collapses and
            // content slides underneath. (GlassHeaderBackground fades a solid
            // tint out over the glass, so it's pinned frosted and faded in.)
            ZStack {
                Color.white.opacity(0.06)

                GlassHeaderBackground(fogProgress: 1)
                    .opacity(collapseAmount)
            }

            // Top row, right under the status bar: back button leading,
            // year pill centered. On collapse the pill slides right while a
            // small title pops up just left of it.
            VStack(spacing: 0) {
                ZStack {
                    yearPicker
                        .offset(x: collapseAmount * collapseAmount * pillSlide)
                    HStack {
                        backButton
                        Spacer()
                    }
                    .padding(.leading, 16)

                    HStack(spacing: 6) {
                        Image("NBALogo").resizable().scaledToFit().frame(height: 22)
                        Text("Draft").font(.system(size: 15, weight: .bold)).foregroundColor(.white)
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
                    Image("NBALogo").resizable().scaledToFit().frame(height: 34)
                    Text("Draft").font(.system(size: 35, weight: .bold)).foregroundColor(.white)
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

    /// Liquid Glass draft-year pill, matching the other headers.
    private var yearPicker: some View {
        Menu {
            ForEach(NBASeason.draftYearsDescending(from: 1947), id: \.self) { year in
                // String(), not interpolation — SwiftUI localizes an
                // interpolated Int and renders "2,022".
                Button(String(year)) { vm.selectedYear = year }
            }
        } label: {
            HStack(spacing: 6) {
                Text(String(vm.selectedYear))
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
}
