import SwiftUI
import FlagAndCountryCode

// MARK: - Roster Player Row View

struct RosterPlayerRowView: View {
    let player: TeamRosterEntry
    let isCurrentSeason: Bool

    var body: some View {
        HStack(spacing: 12) {
            AsyncImage(url: URL(string: "https://cdn.nba.com/headshots/nba/latest/1040x760/\(player.playerID).png")) { phase in
                switch phase {
                case .success(let image):
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 40, height: 40)
                        .clipShape(Circle())
                case .failure, .empty:
                    Image("DefaultPlayerPhoto")
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 40, height: 40)
                        .clipShape(Circle())
                @unknown default:
                    EmptyView()
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    // Jersey number (only for the current season)
                    if isCurrentSeason, let jersey = player.jersey {
                        Text("\(jersey)")
                            .font(.system(size: 14, weight: .regular))
                            .foregroundColor(.secondary)
                    }

                    Text(player.fullName)
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundColor(.white)
                        .lineLimit(1)
                }

                if let countryName = player.countryName,
                   let countryIso2 = player.countryIso2 {
                    HStack(spacing: 4) {
                        // Use USA asset for United States, FlagKit for all others
                        if countryIso2 == "US" {
                            Image("USA")
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                                .frame(width: 15, height: 15)
                                .clipShape(Circle())
                        } else if let countryInfo = CountryFlagInfo.all.first(where: { $0.code == countryIso2 }) {
                            countryInfo.getCountryImage(with: .circle)
                                .frame(width: 15, height: 15)
                        }

                        Text(countryName == "United States of America" ? "USA" : countryName)
                            .font(.system(size: 0, weight: .regular))
                            .foregroundColor(.secondary)
                    }
                }
            }

            Spacer()

            VStack(alignment: .center, spacing: 2) {
                Text("\(isCurrentSeason ? calculateAge() : calculateAgeForSeason())")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(.white.opacity(0.9))
            }
            .frame(width: 30, alignment: .center)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
    
    private func calculateAge() -> Int {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"

        guard let birthDate = dateFormatter.date(from: player.birthDate) else {
            return 0
        }

        let calendar = Calendar.current
        let currentDate = Date()
        let components = calendar.dateComponents([.year], from: birthDate, to: currentDate)

        return components.year ?? 0
    }

    private func calculateAgeForSeason() -> Int {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"

        guard let birthDate = dateFormatter.date(from: player.birthDate) else {
            return 0
        }

        // Extract season year from seasonID (e.g., 20240 -> 2024)
        let seasonYear = Int(player.seasonID / 10)

        // Calculate age at the start of the season (October 1st of the season year)
        let calendar = Calendar.current
        var seasonStartComponents = DateComponents()
        seasonStartComponents.year = seasonYear
        seasonStartComponents.month = 10
        seasonStartComponents.day = 1

        guard let seasonStartDate = calendar.date(from: seasonStartComponents) else {
            return 0
        }

        let components = calendar.dateComponents([.year], from: birthDate, to: seasonStartDate)
        return components.year ?? 0
    }
}

// MARK: - Roster Position Cell View

struct RosterPositionCellView: View {
    let position: String?
    let players: [TeamRosterEntry]
    let isCurrentSeason: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Title with position name
            // Baseline-aligned so "Age" sits on the same line as the position.
            HStack(alignment: .firstTextBaseline) {
                Text(position ?? "Other")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)
                Spacer()
                // For past seasons the age is as of that season, marked with
                // an asterisk and keyed below the last cell.
                (
                    Text("Age")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                    + Text(isCurrentSeason ? "" : "*")
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                )
                .foregroundColor(.secondary)
                .frame(width: 30, alignment: .center)
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 12)

            VStack(spacing: 0) {
                ForEach(Array(players.enumerated()), id: \.offset) { index, player in
                    RosterPlayerNavRow(player: player, isCurrentSeason: isCurrentSeason)
                }
            }
            .padding(.bottom, 12)
        }
        .cellSurface()
    }
}

/// Row that pushes via a tap gesture (which cancels on finger movement) so
/// horizontal tab swipes that start on a row can't open a player.
private struct RosterPlayerNavRow: View {
    let player: TeamRosterEntry
    let isCurrentSeason: Bool
    @State private var isNavigating = false

    var body: some View {
        ZStack {
            NavigationLink(
                destination: PlayerView(playerID: player.playerID),
                isActive: $isNavigating
            ) {
                EmptyView()
            }
            .opacity(0)

            RosterPlayerRowView(player: player, isCurrentSeason: isCurrentSeason)
                .contentShape(Rectangle())
                .onTapGesture { isNavigating = true }
        }
    }
}

// MARK: - Roster Container View

struct RosterCellView: View {
    let players: [TeamRosterEntry]
    let coaches: [TeamCoach]
    let isCurrentSeason: Bool
    /// Season being shown, e.g. "2024-25" — used by the age footnote.
    let seasonLabel: String

    private let positionOrder = [
        "Guard",
        "Guard-Forward",
        "Forward-Guard",
        "Forward",
        "Forward-Center",
        "Center-Forward",
        "Center"
    ]

    private var groupedPlayers: [(position: String?, players: [TeamRosterEntry])] {
        var groups: [(String?, [TeamRosterEntry])] = []

        for position in positionOrder {
            let playersInPosition = players.filter { player in
                guard let playerPos = player.position else { return false }
                return playerPos.lowercased() == position.lowercased()
            }
            .sorted { $0.fullName < $1.fullName }

            if !playersInPosition.isEmpty {
                groups.append((position, playersInPosition))
            }
        }

        // Add players with null/unknown positions at the end
        let nullPositionPlayers = players.filter { player in
            guard let pos = player.position else { return true }
            let trimmedPos = pos.trimmingCharacters(in: .whitespaces)
            return trimmedPos.isEmpty || !positionOrder.contains { $0.lowercased() == pos.lowercased() }
        }
        .sorted { $0.fullName < $1.fullName }

        if !nullPositionPlayers.isEmpty {
            groups.append((nil, nullPositionPlayers))
        }

        return groups
    }

    var body: some View {
        VStack(spacing: 12) {
            if players.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "person.3")
                        .font(.system(size: 32))
                        .foregroundColor(.secondary)

                    Text("No roster available")
                        .font(.system(size: 16))
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 32)
                .cellSurface()
            } else {
                ForEach(Array(groupedPlayers.enumerated()), id: \.offset) { index, group in
                    RosterPositionCellView(
                        position: group.position,
                        players: group.players,
                        isCurrentSeason: isCurrentSeason
                    )
                }

                // Key for the asterisk on the Age column, sitting on the
                // backdrop below the last cell.
                if !isCurrentSeason {
                    HStack {
                        Text("* Age during \(seasonLabel) season")
                            .font(.system(size: 11, weight: .regular, design: .rounded))
                            .foregroundColor(.white)
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                }
            }

            if !coaches.isEmpty {
                CoachesRosterCellView(coaches: coaches)
            }
        }
    }
}

// MARK: - Roster Tab View

struct RosterTabView: View {
    @ObservedObject var viewModel: TeamViewModel
    @State private var selectedSeason: Int = NBASeason.currentStartYear

    private let availableSeasons = NBASeason.startYearsDescending(from: 2000)
    private let currentSeason = NBASeason.currentStartYear
    
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Menu {
                    ForEach(availableSeasons, id: \.self) { season in
                        Button(seasonLabel(season)) {
                            selectedSeason = season
                            viewModel.loadRosterForSeason(season)
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Text(seasonLabel(selectedSeason))
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.white)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.white.opacity(0.8))
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 20)
                            .fill(Color.white.opacity(0.1))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 20)
                            .stroke(Color.white.opacity(0.2), lineWidth: 0.5)
                    )
                }

                Spacer()
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            
            if viewModel.isLoadingRoster {
                VStack {
                    ProgressView("Loading roster...")
                        .progressViewStyle(CircularProgressViewStyle())
                        .padding(.top, 50)
                    Spacer()
                }
            } else if let error = viewModel.rosterError {
                VStack {
                    Text("Error loading roster")
                        .font(.headline)
                        .foregroundColor(.red)
                        .padding(.top, 50)
                    
                    Text(error)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 20)
                    
                    Button("Retry") {
                        viewModel.loadRosterForSeason(selectedSeason)
                    }
                    .buttonStyle(.borderedProminent)
                    .padding(.top, 16)
                    
                    Spacer()
                }
            } else {
                ScrollView {
                    LazyVStack(spacing: 16) {
                        RosterCellView(
                            players: viewModel.rosterPlayers,
                            coaches: viewModel.coaches,
                            isCurrentSeason: selectedSeason == currentSeason,
                            seasonLabel: seasonLabel(selectedSeason)
                        )
                        .padding(.horizontal, 8)

                        Spacer(minLength: 100)
                    }
                    .padding(.top, 16)
                }
            }
        }
        .onAppear {
            viewModel.loadRosterIfNeeded(season: selectedSeason)
        }
    }

    private func seasonLabel(_ season: Int) -> String {
        let nextYear = season + 1
        let yearSuffix = String(nextYear).suffix(2)
        return "\(season)-\(yearSuffix)"
    }
}

// MARK: - Preview

#Preview {
    let samplePlayers = [
        TeamRosterEntry(seasonID: 20240, playerID: 203999, fullName: "Nikola Jokic", birthDate: "1995-02-19", position: "Center", countryName: "Serbia", countryIso2: "RS", jersey: 15),
        TeamRosterEntry(seasonID: 20240, playerID: 203507, fullName: "Giannis Antetokounmpo", birthDate: "1994-12-06", position: "Forward", countryName: "Greece", countryIso2: "GR", jersey: 34),
        TeamRosterEntry(seasonID: 20240, playerID: 203076, fullName: "Anthony Davis", birthDate: "1993-03-11", position: "Forward-Center", countryName: "USA", countryIso2: "US", jersey: 3),
        TeamRosterEntry(seasonID: 20240, playerID: 2544, fullName: "LeBron James", birthDate: "1984-12-30", position: "Forward", countryName: "USA", countryIso2: "US", jersey: 23)
    ]

    VStack {
        RosterCellView(players: samplePlayers, coaches: [], isCurrentSeason: false, seasonLabel: "2024-25")
            .padding()

        Spacer()
    }
    .background(Color.black)
}
