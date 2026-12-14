import SwiftUI

struct GameMetadataView: View {
    let metadata: GameMetadata?
    /// Straight from the server. Nothing is shown when it's absent — the
    /// season type used to be hardcoded here, which labelled every game
    /// "Regular Season" regardless of what it actually was.
    var gameDescription: String? = nil

    private var hasAnyData: Bool {
        metadata?.dateString != nil ||
        metadata?.nationalNetwork != nil ||
        metadata?.attendance != nil ||
        metadata?.referees != nil ||
        gameDescription != nil
    }
    
    var body: some View {
        if hasAnyData {
            VStack(alignment: .leading, spacing: 0) {
                if let network = metadata?.nationalNetwork {
                    MetadataRow(
                        icon: "tv",
                        text: network
                    )
                }
                
                if let dateString = metadata?.dateString {
                    MetadataRow(
                        icon: "calendar",
                        text: dateString
                    )
                }
                
                // Game description, exactly as the server sent it
                if let gameDescription {
                    MetadataRow(
                        icon: "NBALogo",
                        text: gameDescription,
                        isSystemIcon: false,
                        useTemplate: false
                    )
                }
                
                
                if let referees = metadata?.referees {
                    MetadataRow(
                        icon: "WhistleIcon",
                        text: referees,
                        isSystemIcon: false
                    )
                }
            }
            .cellSurface(cornerRadius: 12)
        }
    }
    
}

struct MetadataRow: View {
    let icon: String
    let text: String
    var isSystemIcon: Bool = true
    var useTemplate: Bool = true

    var body: some View {
        HStack(spacing: 10) {
            if isSystemIcon {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(.white.opacity(0.7))
                    .frame(width: 24)
            } else {
                if useTemplate {
                    Image(icon)
                        .resizable()
                        .renderingMode(.template)
                        .foregroundColor(.white.opacity(0.7))
                        .frame(width: 24, height: 24)
                } else {
                    Image(icon)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 24, height: 24)
                }
            }

            Text(text)
                .font(.system(size: 14, weight: .regular))
                .foregroundColor(.white)

            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(
            Rectangle()
                .fill(Color.white.opacity(0.0))
        )
    }
}

// MARK: - Preview
struct GameMetadataView_Previews: PreviewProvider {
    static var previews: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            VStack(spacing: 16) {
                GameMetadataView(
                    metadata: GameMetadata(
                        attendance: 18624,
                        nationalNetwork: "ESPN",
                        dateString: "Fri, Oct 17 2:45 PM",
                        referees: "John Smith, Jane Doe",
                        arenaName: nil,
                        city: nil,
                        state: nil,
                        capacity: nil,
                        yearOpened: 1945,
                        yearClosed: nil,
                        address: "fake address",
                        highlightLink: nil
                    )
                )
                .padding(.horizontal)
                
                GameMetadataView(
                    metadata: GameMetadata(
                        attendance: nil,
                        nationalNetwork: "TNT",
                        dateString: "Sat, Oct 18 7:30 PM",
                        referees: nil,
                        arenaName: nil,
                        city: nil,
                        state: nil,
                        capacity: nil,
                        yearOpened: 1945,
                        yearClosed: nil,
                        address: "fake address",
                        highlightLink: nil
                    )
                )
                .padding(.horizontal)
                
                // No data (won't display)
                GameMetadataView(
                    metadata: GameMetadata(
                        attendance: nil,
                        nationalNetwork: nil,
                        dateString: nil,
                        referees: nil,
                        arenaName: nil,
                        city: nil,
                        state: nil,
                        capacity: nil,
                        yearOpened: 1945,
                        yearClosed: nil,
                        address: "fake address",
                        highlightLink: nil
                    )
                )
                .padding(.horizontal)
            }
        }
    }
}
