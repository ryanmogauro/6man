import SwiftUI

struct GameArenaCellView: View {
    let arenaName: String
    let city: String
    let state: String
    let address: String?
    let capacity: Int32?
    let yearOpened: Int32?
    let yearClosed: Int32?
    let attendance: Int32?
    let abbr: String
    

    
    private var details: [(mainText: String, subText: String, suffix: String?)] {
        var detailsArray: [(mainText: String, subText: String, suffix: String?)] = []
        
        // Attendance on its own; capacity only decides the sell-out marker.
        // Falls back to capacity when the gate wasn't reported.
        if let att = attendance {
            let soldOut = capacity.map { att >= $0 } ?? false
            detailsArray.append((
                mainText: formatNumber(att),
                subText: "Attendance",
                suffix: soldOut ? "(S/O)" : nil
            ))
        } else if let capacityStr = capacity {
            detailsArray.append((
                mainText: formatNumber(capacityStr),
                subText: "Capacity",
                suffix: nil
            ))
        }
        
        if let opened = yearOpened {
            if let closed = yearClosed {
                detailsArray.append((
                    mainText: "\(opened) - \(closed)",
                    subText: "Opened",
                    suffix: nil
                ))
            } else {
                detailsArray.append((
                    mainText: "\(opened)",
                    subText: "Opened",
                    suffix: nil
                ))
            }
        }
        
        return detailsArray
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header with "ARENA" title, arena name, city/state subtitle, and map pin
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(arenaName)
                        // .callout is 1pt above .subheadline at the default
                        // type size, and still scales with Dynamic Type.
                        .font(.callout)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    
                    Text("\(city), \(state)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                
                Spacer()
                
                if address != nil {
                    Button(action: {
                        openInAppleMaps()
                    }) {
                        Image(systemName: "mappin.circle.fill")
                            .foregroundColor(Color("\(abbr)Color"))
                            .font(.system(size: 21))
                    }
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
                        GameArenaDetailItemView(
                            mainText: detail.mainText,
                            subText: detail.subText,
                            suffix: detail.suffix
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
        guard let addr = address else { return "\(city), \(state)" }
        return "\(addr), \(city), \(state)"
    }
    
    private func formatNumber(_ number: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return formatter.string(from: NSNumber(value: number)) ?? "\(number)"
    }
    
    private func formatNumber(_ number: Int32) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return formatter.string(from: NSNumber(value: number)) ?? "\(number)"
    }
    
    private func openInAppleMaps() {
        let addressStr = arenaFormattedAddress.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        if let url = URL(string: "http://maps.apple.com/?q=\(addressStr)") {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
        }
    }
}

struct GameArenaDetailItemView: View {
    let mainText: String
    let subText: String
    /// Trailing marker such as "(S/O)", styled like the label rather than
    /// the value so it doesn't compete with the number.
    var suffix: String? = nil

    /// An HStack rather than a concatenated Text run: concatenation pins the
    /// marker to the number's baseline, leaving it sitting low. This centres
    /// it against the number instead.
    private var valueText: some View {
        HStack(alignment: .center, spacing: 4) {
            Text(mainText)
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .foregroundColor(.white)

            if let suffix {
                Text(suffix)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.gray)
            }
        }
    }
    
    var body: some View {
        VStack(alignment: .center, spacing: 6) {
            valueText
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .multilineTextAlignment(.center)

            // Left as-is: the strings already arrive sentence-cased
            // ("Attendance", "Opened", "Capacity").
            Text(subText)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(.gray)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: 60)
    }
}

// MARK: - Preview
struct GameArenaCellView_Previews: PreviewProvider {
    static var previews: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            VStack(spacing: 16) {
                GameArenaCellView(
                    arenaName: "Chase Center",
                    city: "San Francisco",
                    state: "California",
                    address: "1 Warriors Way",
                    capacity: 18064,
                    yearOpened: 2019,
                    yearClosed: nil,
                    attendance: 18024,
                    abbr: "GSW"
                )
                .padding(.horizontal)
                
                // Without attendance
                GameArenaCellView(
                    arenaName: "Madison Square Garden",
                    city: "New York",
                    state: "New York",
                    address: "4 Pennsylvania Plaza",
                    capacity: 19812,
                    yearOpened: 1968,
                    yearClosed: nil,
                    attendance: nil,
                    abbr: "NYK"
                )
                .padding(.horizontal)
                
                GameArenaCellView(
                    arenaName: "The Omni",
                    city: "Atlanta",
                    state: "Georgia",
                    address: nil,
                    capacity: 16378,
                    yearOpened: 1972,
                    yearClosed: 1997,
                    attendance: nil,
                    abbr: "ATL"
                )
                .padding(.horizontal)
            }
        }
    }
}
