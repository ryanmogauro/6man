import SwiftUI

struct PlayerPhotoView: View {
    let playerID: Int64?
    let name: String

    private var photoURL: String? {
        guard let playerID = playerID else { return nil }
        return "https://cdn.nba.com/headshots/nba/latest/1040x760/\(playerID).png"
    }

    var body: some View {
        AsyncImage(url: URL(string: photoURL ?? "")) { phase in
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
    }
}

// MARK: - Retired Number Row View

struct RetiredNumberRowView: View {
    let retiredNumber: RetiredJersey

    private func formatYear(_ year: Int) -> String {
        return String(year)
    }

    var body: some View {
        HStack(spacing: 12) {
            PlayerPhotoView(playerID: retiredNumber.playerID, name: retiredNumber.playerName)

            VStack(alignment: .leading, spacing: 4) {
                Text(retiredNumber.playerName)
                    .font(.system(size: 15, weight: .medium, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(formatYear(Int(retiredNumber.year)))
                    .font(.system(size: 12, weight: .regular))
                    .foregroundColor(.secondary)
            }

            Spacer()

            VStack(alignment: .center, spacing: 2) {
                Text(retiredNumber.number ?? "-")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(.white.opacity(0.9))
            }
            .frame(width: 30, alignment: .center)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
    }
}

// MARK: - Retired Numbers Cell View

struct RetiredNumbersCellView: View {
    let retiredNumbers: [RetiredJersey]

    /// Full-width divider, darker than the card rather than lighter, so rows
    /// read as cut apart instead of outlined.
    private var rule: some View {
        Rectangle()
            .fill(Color.black.opacity(0.22))
            .frame(height: 1)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Title (centered, with the "#" column label pinned trailing)
            ZStack {
                Text("Retired Numbers")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)

                HStack {
                    Spacer()
                    Text("#")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.secondary)
                        .frame(width: 30, alignment: .center)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 12)

            if retiredNumbers.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "number.circle")
                        .font(.system(size: 32))
                        .foregroundColor(.secondary)

                    Text("No retired numbers")
                        .font(.system(size: 16))
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 32)
            } else {
                let sortedRetiredNumbers = retiredNumbers.sorted { $0.year > $1.year }
                VStack(spacing: 0) {
                    ForEach(sortedRetiredNumbers.indices, id: \.self) { index in
                        let retiredNumber = sortedRetiredNumbers[index]

                        if let playerID = retiredNumber.playerID {
                            NavigationLink(destination: PlayerView(playerID: playerID)) {
                                RetiredNumberRowView(retiredNumber: retiredNumber)
                            }
                            .buttonStyle(PlainButtonStyle())
                        } else {
                            RetiredNumberRowView(retiredNumber: retiredNumber)
                        }

                        if index < sortedRetiredNumbers.count - 1 {
                            rule
                        }
                    }
                }
                .padding(.bottom, 12)
            }
        }
        .cellSurface()
    }
}

// MARK: - Preview

#Preview {
    let sampleRetiredNumbers = [
        RetiredJersey(playerID: 123, playerName: "Michael Jordan", year: 1994, number: "23"),
        RetiredJersey(playerID: 456, playerName: "Magic Johnson", year: 1996, number: "32"),
    ]
    
    VStack {
        RetiredNumbersCellView(retiredNumbers: sampleRetiredNumbers)
            .padding()
        
        Spacer()
    }
    .background(Color.black)
}
