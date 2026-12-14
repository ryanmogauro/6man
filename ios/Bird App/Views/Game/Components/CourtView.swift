import SwiftUI

struct CourtView: View {
    private let courtWidthFeet: CGFloat = 50.0
    private let courtLengthFeet: CGFloat = 47.0 // Half-court length
    private let hoopDistanceFromBaselineFeet: CGFloat = 5.25
    private let keyWidthFeet: CGFloat = 16.0
    private let keyLengthFeet: CGFloat = 19.0
    private let threePointRadiusFeet: CGFloat = 23.75
    private let threePointLineFromSidelineFeet: CGFloat = 3.0
    private let freeThrowCircleRadiusFeet: CGFloat = 6.0
    private let restrictedZoneRadiusFeet: CGFloat = 4.0

    let scale: CGFloat

    var displayLength: CGFloat? = nil

    var body: some View {
        // Derived sizes in points (rotated 90 degrees clockwise)
        let courtWidth = courtWidthFeet * scale
        let halfCourtLength = courtLengthFeet * scale
        let courtLength = displayLength ?? halfCourtLength
        let hoopX = courtWidth / 2
        let hoopY = hoopDistanceFromBaselineFeet * scale

        // Calculate where the 3-point arc meets the straight lines
        let threePointLineX = (courtWidthFeet / 2 - threePointLineFromSidelineFeet) * scale
        let threePointArcStartY = sqrt(pow(threePointRadiusFeet * scale, 2) - pow(threePointLineX, 2))

        ZStack {
            Rectangle()
                .fill(Color("CellBackground"))
                .frame(width: courtWidth, height: courtLength)

            Rectangle()
                .stroke(Color.white.opacity(0.3), lineWidth: 1.5)
                .frame(width: courtWidth, height: courtLength)

            Path { path in
                let keyOrigin = CGPoint(x: hoopX - (keyWidthFeet * scale / 2), y: 0)
                path.addRect(CGRect(origin: keyOrigin, size: CGSize(width: keyWidthFeet * scale, height: keyLengthFeet * scale)))
            }
            .stroke(Color.gray.opacity(0.5), lineWidth: 2)

            // Free Throw Circle (Solid part inside the key)
            Path { path in
                let center = CGPoint(x: hoopX, y: keyLengthFeet * scale)
                path.addArc(center: center, radius: freeThrowCircleRadiusFeet * scale, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            }
            .stroke(Color.gray.opacity(0.5), lineWidth: 2)

            // Free Throw Circle (Dashed part outside the key)
            Path { path in
                let center = CGPoint(x: hoopX, y: keyLengthFeet * scale)
                path.addArc(center: center, radius: freeThrowCircleRadiusFeet * scale, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
            }
            .stroke(Color.gray.opacity(0.5), style: StrokeStyle(lineWidth: 2, dash: [6]))

            Path { path in
                let angle = Darwin.acos(threePointArcStartY / (threePointRadiusFeet * scale)) * 180 / .pi
                path.move(to: CGPoint(x: hoopX - threePointLineX, y: 0))
                path.addLine(to: CGPoint(x: hoopX - threePointLineX, y: hoopY + threePointArcStartY))
                path.addArc(center: CGPoint(x: hoopX, y: hoopY), radius: threePointRadiusFeet * scale, startAngle: .degrees(90 + angle), endAngle: .degrees(90 - angle), clockwise: true)
                path.addLine(to: CGPoint(x: hoopX + threePointLineX, y: 0))
            }
            .stroke(Color.gray.opacity(0.5), lineWidth: 2)

            Path { path in
                let center = CGPoint(x: hoopX, y: hoopY)
                path.addArc(center: center, radius: restrictedZoneRadiusFeet * scale, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
            }
            .stroke(Color.gray.opacity(0.5), lineWidth: 2)

            // Half-court line (always at the true half-court distance)
            Path { path in
                path.move(to: CGPoint(x: 0, y: halfCourtLength))
                path.addLine(to: CGPoint(x: courtWidth, y: halfCourtLength))
            }
            .stroke(Color.gray.opacity(0.4), lineWidth: 1)

            Circle()
                .strokeBorder(Color.white, lineWidth: 1.5)
                .background(Circle().fill(Color.clear))
                .frame(width: 1.5 * scale, height: 1.5 * scale) // 18-inch diameter
                .position(x: hoopX, y: hoopY)
        }
        .frame(width: courtWidth, height: courtLength)
        .clipped()
    }
}
