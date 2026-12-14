import SwiftUI

/// Highlights the top-rated player of a completed game, driven by `6man_rating`.
struct PlayerOfTheGameView: View {
    let player: PlayerLog
    let rating: Double
    let teamAbbr: String
    let teamName: String
    var season: Int? = nil
    /// Fired by the headshot or the name.
    let onTap: () -> Void

    private let photoSize: CGFloat = 40

    private var photoURL: URL? {
        URL(string: "https://cdn.nba.com/headshots/nba/latest/1040x760/\(player.player_id).png")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Top Rated Player")
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundColor(.white)

            HStack(spacing: 12) {
                headshot

                VStack(alignment: .leading, spacing: 6) {
                    Text(player.player_name)
                        .font(.system(size: 16, weight: .medium, design: .rounded))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .contentShape(Rectangle())
                        .onTapGesture { onTap() }

                    HStack(spacing: 6) {
                        Image("\(teamAbbr)Logo")
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 18, height: 18)

                        Text(teamName)
                            .font(.system(size: 13, weight: .regular))
                            .foregroundColor(.gray)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cellSurface(cornerRadius: 12)
    }

    // MARK: - Sub-views

    private var headshot: some View {
        ZStack(alignment: .topTrailing) {
            AsyncImage(url: photoURL) { phase in
                switch phase {
                case .success(let image):
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                case .failure, .empty:
                    Image("DefaultPlayerPhoto")
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                @unknown default:
                    Image("DefaultPlayerPhoto")
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                }
            }
            .frame(width: photoSize, height: photoSize)
            .background(Color.white.opacity(0.06))
            .clipShape(Circle())

            // Overhangs the top-right of the circle; the padding below reserves the room.
            ratingBadge
                .offset(x: 17, y: -4)
        }
        // The photo is the tap target, not the padding reserved for the pill.
        .contentShape(Circle())
        .onTapGesture { onTap() }
        .padding(.trailing, 17)
        .padding(.top, 4)
    }

    private var ratingBadge: some View {
        PlayerRatingPill(rating: rating, teamAbbr: teamAbbr, season: season)
    }
}

// MARK: - Shared

/// The `6man_rating` capsule, filled with the player's team colour. Also used by
/// the lineup tab's starter markers. Falls back to blue when the team is unknown.
struct PlayerRatingPill: View {
    let rating: Double
    var teamID: Int64? = nil
    var teamAbbr: String? = nil
    var season: Int? = nil
    var fontSize: CGFloat = 10
    /// Off for a row that shows both teams, where a team colour would claim a side.
    var usesTeamColor: Bool = true

    private static let fallbackFill = Color(red: 0.25, green: 0.58, blue: 1.0)
    /// The same neutral chip `LineupTagPill` wears.
    private static let neutralFill = Color(white: 0.34)

    var body: some View {
        let scheme = usesTeamColor
            ? TeamAssets.badge(teamID: teamID, abbreviation: teamAbbr, season: season)
            : nil
        Text(String(format: "%.1f", rating))
            .font(.system(size: fontSize, weight: .bold, design: .rounded))
            .lineLimit(1)
            // A badge is never the thing that gives: without this an HStack may
            // offer it less than "10.0" needs and the text breaks at the point.
            .fixedSize(horizontal: true, vertical: false)
            .foregroundColor(usesTeamColor ? (scheme?.text ?? .black) : Color.white)
            .padding(.horizontal, 6)
            .padding(.vertical, 1)
            .background(
                Capsule()
                    .fill(usesTeamColor ? (scheme?.fill ?? Self.fallbackFill) : Self.neutralFill)
            )
    }
}
