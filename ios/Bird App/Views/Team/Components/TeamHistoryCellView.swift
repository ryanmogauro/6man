//  The franchise's names and logos across its eras, at the top of the History tab.
import SwiftUI
import UIKit

/// One logo as the cell draws it. Eras that run back to back on the same artwork
/// collapse into a single entry, so a logo never appears twice in a row just
/// because the dataset splits a refresh the eye cannot see.
private struct TeamHistoryEntry: Identifiable {
    let logo: String
    let from: Int
    let to: Int?

    var id: String { "\(from)-\(logo)" }

    /// Calendar span: a season starting in 2009 finishes in 2010. Abbreviated so a
    /// current era stays on one line in a narrow grid column.
    var activeYears: String {
        guard let to else { return "\(from)–pres" }
        return "\(from)–\(to + 1)"
    }

    /// Only returns a name the catalog actually has, so a missing file leaves a
    /// gap rather than an empty frame.
    var logoAssetName: String? {
        UIImage(named: logo) != nil ? logo : nil
    }
}

/// Consecutive eras sharing a name, so "Los Angeles Clippers" is written once no
/// matter how many times the logo changed underneath it.
private struct TeamNameSpan: Identifiable {
    let name: String
    let entries: [TeamHistoryEntry]

    var id: String { "\(name)-\(entries.first?.from ?? 0)" }
}

struct TeamHistoryCellView: View {
    let teamID: Int64

    @State private var showsCoverageNote = false

    private var spans: [TeamNameSpan] {
        var built: [(name: String, entries: [TeamHistoryEntry])] = []

        for era in TeamEras.eras(forTeamID: teamID) {
            let entry = TeamHistoryEntry(logo: era.logo, from: era.from, to: era.to)
            let span = built.count - 1

            guard span >= 0, built[span].name == era.displayName else {
                built.append((era.displayName, [entry]))
                continue
            }

            // Same name: extend the run if the logo repeats, otherwise add a logo.
            let last = built[span].entries.count - 1
            if last >= 0, built[span].entries[last].logo == entry.logo {
                let previous = built[span].entries[last]
                built[span].entries[last] =
                    TeamHistoryEntry(logo: previous.logo, from: previous.from, to: entry.to)
            } else {
                built[span].entries.append(entry)
            }
        }

        return built.map { TeamNameSpan(name: $0.name, entries: $0.entries) }
    }

    /// The cell title, with the button that explains how far back the data goes.
    /// The pair is centred as a unit, so the icon reads as part of the title
    /// rather than as something pinned to the cell's edge.
    private var header: some View {
        HStack(spacing: 5) {
            Text("Team History")
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundColor(.white)

            Button {
                showsCoverageNote = true
            } label: {
                Image(systemName: "info.circle")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.white.opacity(0.5))
                    // Widens the tap target without the glyph claiming more of
                    // the header: contentShape takes the padded area, then the
                    // negative padding hands the layout size back.
                    .padding(10)
                    .contentShape(Rectangle())
                    .padding(-10)
            }
            .buttonStyle(PlainButtonStyle())
            .accessibilityLabel("About team history coverage")
            .popover(isPresented: $showsCoverageNote) {
                coverageNote
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .padding(.bottom, 12)
    }

    private var coverageNote: some View {
        Text("Team history data is supported from the 1976-77 season onwards. "
             + "Distinct names, branding, and assets from before 1976 may be omitted.")
            .font(.system(size: 14))
            .foregroundColor(.white.opacity(0.85))
            .lineSpacing(4)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .frame(width: 280)
            // Without this the popover becomes a full sheet on iPhone; with it
            // the bubble stays anchored to the button it came from.
            .presentationCompactAdaptation(.popover)
            .presentationBackground(Color("CellBackground"))
            .preferredColorScheme(.dark)
    }

    /// Full-width divider, darker than the card rather than lighter, matching the
    /// other cells on this tab.
    private var rule: some View {
        Rectangle()
            .fill(Color.black.opacity(0.22))
            .frame(height: 1)
    }

    var body: some View {
        let nameSpans = spans
        if !nameSpans.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                header

                VStack(spacing: 0) {
                    ForEach(Array(nameSpans.enumerated()), id: \.element.id) { index, span in
                        TeamHistorySpanRow(span: span)

                        if index < nameSpans.count - 1 {
                            rule
                        }
                    }
                }
                .padding(.bottom, 12)
            }
            .cellSurface()
        }
    }
}

// MARK: - Span Row

private struct TeamHistorySpanRow: View {
    let span: TeamNameSpan

    private let logoSize: CGFloat = 56

    /// Three equal columns across the full width of the cell. The grid fills row
    /// by row, so a name with four logos wraps and the leftover sits in the first
    /// column rather than drifting to the middle.
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 3)

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(span.name)
                .font(.system(size: 15, weight: .medium, design: .rounded))
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            LazyVGrid(columns: columns, alignment: .leading, spacing: 16) {
                ForEach(span.entries) { entry in
                    VStack(spacing: 6) {
                        if let asset = entry.logoAssetName {
                            Image(asset)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(width: logoSize, height: logoSize)
                        }

                        Text(entry.activeYears)
                            .font(.system(size: 12, weight: .regular))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }
}

// MARK: - Preview

#Preview {
    ZStack {
        Color("BackgroundColor").ignoresSafeArea()
        ScrollView {
            VStack(spacing: 16) {
                TeamHistoryCellView(teamID: 1610612746)   // Clippers: Braves -> San Diego -> LA
                TeamHistoryCellView(teamID: 1610612764)   // Wizards: four logos, so the name wraps a row
            }
            .padding(.horizontal, 8)
        }
    }
    .preferredColorScheme(.dark)
}
