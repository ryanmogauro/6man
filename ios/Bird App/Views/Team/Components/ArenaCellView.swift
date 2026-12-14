import SwiftUI
import MapKit

struct ArenaCellView: View {
    let arena: ArenaInfo
    let abbr: String
    @State private var showingMapOptions = false
    
    private var details: [(mainText: String, subText: String)] {
        var detailsArray: [(mainText: String, subText: String)] = []

        detailsArray.append((mainText: formatCapacity(arena.capacity), subText: "Capacity"))

        // Omitted entirely when unknown, matching the game detail cell — it
        // shows no row rather than an "N/A" placeholder.
        if let opened = arena.opened {
            detailsArray.append((mainText: "\(opened)", subText: "Opened"))
        }

        return detailsArray
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Name and city stacked at the leading edge, pin pushed trailing.
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(arena.name)
                        .font(.callout)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)

                    Text("\(arena.city), \(arena.state)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }

                Spacer()

                Button(action: {
                    showingMapOptions.toggle()
                }) {
                    Image(systemName: "mappin.circle.fill")
                        .foregroundColor(Color("\(abbr)Color"))
                        .font(.system(size: 21))
                }
                .actionSheet(isPresented: $showingMapOptions) {
                    ActionSheet(
                        title: Text("Open in Maps"),
                        buttons: [
                            .default(Text("Apple Maps")) { openInMaps(app: .apple) },
                            .default(Text("Google Maps")) { openInMaps(app: .google) },
                            .cancel()
                        ]
                    )
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 12)

            Divider()
                .background(Color.gray.opacity(0.3))
                .padding(.horizontal, 16)

            if !details.isEmpty {
                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: 16),
                        GridItem(.flexible(), spacing: 16)
                    ],
                    spacing: 16
                ) {
                    ForEach(details, id: \.subText) { detail in
                        // Shared with the game detail cell so the two can't drift.
                        GameArenaDetailItemView(
                            mainText: detail.mainText,
                            subText: detail.subText
                        )
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 8)
            }
        }
        .cellSurface(cornerRadius: 12)
    }

    private var arenaFormattedAddress: String {
        return "\(arena.address), \(arena.city), \(arena.state)"
    }
    
    private func formatCapacity(_ capacity: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return formatter.string(from: NSNumber(value: capacity)) ?? "\(capacity)"
    }
    
    private enum MapApp {
        case apple, google
    }
    
    private func openInMaps(app: MapApp) {
        let address = arenaFormattedAddress.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        
        switch app {
        case .apple:
            if let url = URL(string: "http://maps.apple.com/?q=\(address)") {
                UIApplication.shared.open(url, options: [:], completionHandler: nil)
            }
            
        case .google:
            if let url = URL(string: "comgooglemaps://?q=\(address)") {
                if UIApplication.shared.canOpenURL(url) {
                    UIApplication.shared.open(url, options: [:], completionHandler: nil)
                } else {
                    // Fallback to Apple Maps if Google Maps isn't installed
                    openInMaps(app: .apple)
                }
            }
        }
    }
}
