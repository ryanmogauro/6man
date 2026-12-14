import SwiftUI

private extension Color {
    static let courtLine = Color.white.opacity(0.45)
    static let courtBoundary = Color.white.opacity(0.32)
}

struct FullCourtView: View {
    private let courtWidthFeet: CGFloat = 50.0
    private let courtLengthFeet: CGFloat = 94.0 // Full-court length
    private let hoopDistanceFromBaselineFeet: CGFloat = 5.25
    private let keyWidthFeet: CGFloat = 16.0
    private let keyLengthFeet: CGFloat = 19.0
    private let threePointRadiusFeet: CGFloat = 23.75
    private let threePointLineFromSidelineFeet: CGFloat = 3.0
    private let freeThrowCircleRadiusFeet: CGFloat = 6.0
    private let restrictedZoneRadiusFeet: CGFloat = 4.0

    let scale: CGFloat
    var showHoop: Bool = true
    var homeTeamAbbr: String? = nil
    var awayTeamAbbr: String? = nil

    var body: some View {
        let courtWidth = courtWidthFeet * scale
        let courtLength = courtLengthFeet * scale
        let halfCourtLength = (courtLengthFeet / 2) * scale

        ZStack {
            Rectangle()
                .fill(Color.clear)
                .frame(width: courtWidth, height: courtLength)

            Rectangle()
                .stroke(Color.courtBoundary, lineWidth: 1)
                .frame(width: courtWidth, height: courtLength)

            Path { path in
                path.move(to: CGPoint(x: 0, y: halfCourtLength))
                path.addLine(to: CGPoint(x: courtWidth, y: halfCourtLength))
            }
            .stroke(Color.courtBoundary, lineWidth: 1)

            // Bottom half (Home team) - basket at bottom
            HalfCourtElements(
                scale: scale,
                courtWidthFeet: courtWidthFeet,
                hoopDistanceFromBaselineFeet: hoopDistanceFromBaselineFeet,
                keyWidthFeet: keyWidthFeet,
                keyLengthFeet: keyLengthFeet,
                threePointRadiusFeet: threePointRadiusFeet,
                threePointLineFromSidelineFeet: threePointLineFromSidelineFeet,
                freeThrowCircleRadiusFeet: freeThrowCircleRadiusFeet,
                restrictedZoneRadiusFeet: restrictedZoneRadiusFeet,
                isFlipped: false,
                showHoop: showHoop,
                teamAbbr: homeTeamAbbr
            )

            // Top half (Away team) - basket at top
            HalfCourtElements(
                scale: scale,
                courtWidthFeet: courtWidthFeet,
                hoopDistanceFromBaselineFeet: hoopDistanceFromBaselineFeet,
                keyWidthFeet: keyWidthFeet,
                keyLengthFeet: keyLengthFeet,
                threePointRadiusFeet: threePointRadiusFeet,
                threePointLineFromSidelineFeet: threePointLineFromSidelineFeet,
                freeThrowCircleRadiusFeet: freeThrowCircleRadiusFeet,
                restrictedZoneRadiusFeet: restrictedZoneRadiusFeet,
                isFlipped: true,
                showHoop: showHoop,
                teamAbbr: awayTeamAbbr
            )
        }
        .frame(width: courtWidth, height: courtLength)
        .clipped()
    }
}

struct HalfCourtElements: View {
    let scale: CGFloat
    let courtWidthFeet: CGFloat
    let hoopDistanceFromBaselineFeet: CGFloat
    let keyWidthFeet: CGFloat
    let keyLengthFeet: CGFloat
    let threePointRadiusFeet: CGFloat
    let threePointLineFromSidelineFeet: CGFloat
    let freeThrowCircleRadiusFeet: CGFloat
    let restrictedZoneRadiusFeet: CGFloat
    let isFlipped: Bool
    var showHoop: Bool = true
    var teamAbbr: String? = nil

    var body: some View {
        let courtWidth = courtWidthFeet * scale
        let fullCourtLength = 94.0 * scale
        let halfCourtLength = (94.0 / 2) * scale
        let hoopX = courtWidth / 2

        // For bottom half: baseline at courtLength, hoop at courtLength - hoopDistance
        // For top half: baseline at 0, hoop at 0 + hoopDistance
        let baselineY = isFlipped ? 0.0 : fullCourtLength
        let hoopY = isFlipped ? hoopDistanceFromBaselineFeet * scale : fullCourtLength - hoopDistanceFromBaselineFeet * scale
        let keyStartY = isFlipped ? 0.0 : fullCourtLength - keyLengthFeet * scale
        let ftCircleY = isFlipped ? keyLengthFeet * scale : fullCourtLength - keyLengthFeet * scale

        // Calculate where the 3-point arc meets the straight lines
        let threePointLineX = (courtWidthFeet / 2 - threePointLineFromSidelineFeet) * scale
        let threePointArcStartY = sqrt(pow(threePointRadiusFeet * scale, 2) - pow(threePointLineX, 2))

        ZStack {
            Path { path in
                let keyOrigin = CGPoint(x: hoopX - (keyWidthFeet * scale / 2), y: keyStartY)
                path.addRect(CGRect(origin: keyOrigin, size: CGSize(width: keyWidthFeet * scale, height: keyLengthFeet * scale)))
            }
            .stroke(Color.courtLine, lineWidth: 2)

            // Free Throw Circle (Solid part inside the key)
            Path { path in
                let center = CGPoint(x: hoopX, y: ftCircleY)
                if isFlipped {
                    // Top basket: solid arc curves downward (toward baseline at top)
                    path.addArc(center: center, radius: freeThrowCircleRadiusFeet * scale, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
                } else {
                    // Bottom basket: solid arc curves downward (toward baseline at bottom)
                    path.addArc(center: center, radius: freeThrowCircleRadiusFeet * scale, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: true)
                }
            }
            .stroke(Color.courtLine, lineWidth: 2)

            // Free Throw Circle (Dashed part outside the key)
            Path { path in
                let center = CGPoint(x: hoopX, y: ftCircleY)
                if isFlipped {
                    // Top basket: dashed arc curves upward (away from baseline)
                    path.addArc(center: center, radius: freeThrowCircleRadiusFeet * scale, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
                } else {
                    // Bottom basket: dashed arc curves upward (toward center court)
                    path.addArc(center: center, radius: freeThrowCircleRadiusFeet * scale, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: true)
                }
            }
            .stroke(Color.courtLine, style: StrokeStyle(lineWidth: 2, dash: [6]))

            if let teamAbbr, !teamAbbr.isEmpty {
                let ftRadius = freeThrowCircleRadiusFeet * scale
                let logoSize = ftRadius * 0.6

                Image("\(teamAbbr)Logo")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: logoSize, height: logoSize)
                    .position(
                        x: hoopX,
                        y: ftCircleY + (isFlipped ? 1 : -1) * ftRadius * 0.45
                    )
            }

            Path { path in
                let angle = Darwin.acos(threePointArcStartY / (threePointRadiusFeet * scale)) * 180 / .pi
                if isFlipped {
                    // Top half - lines go up from baseline, arc curves down/inward
                    path.move(to: CGPoint(x: hoopX - threePointLineX, y: baselineY))
                    path.addLine(to: CGPoint(x: hoopX - threePointLineX, y: hoopY + threePointArcStartY))
                    path.addArc(center: CGPoint(x: hoopX, y: hoopY), radius: threePointRadiusFeet * scale, startAngle: .degrees(90 + angle), endAngle: .degrees(90 - angle), clockwise: true)
                    path.addLine(to: CGPoint(x: hoopX + threePointLineX, y: baselineY))
                } else {
                    // Bottom half - lines go up from baseline, arc curves up/inward
                    path.move(to: CGPoint(x: hoopX - threePointLineX, y: baselineY))
                    path.addLine(to: CGPoint(x: hoopX - threePointLineX, y: hoopY - threePointArcStartY))
                    path.addArc(center: CGPoint(x: hoopX, y: hoopY), radius: threePointRadiusFeet * scale, startAngle: .degrees(270 - angle), endAngle: .degrees(270 + angle), clockwise: false)
                    path.addLine(to: CGPoint(x: hoopX + threePointLineX, y: baselineY))
                }
            }
            .stroke(Color.courtLine, lineWidth: 2)

            if showHoop {
                Path { path in
                    let center = CGPoint(x: hoopX, y: hoopY)
                    if isFlipped {
                        path.addArc(center: center, radius: restrictedZoneRadiusFeet * scale, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
                    } else {
                        path.addArc(center: center, radius: restrictedZoneRadiusFeet * scale, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: true)
                    }
                }
                .stroke(Color.courtLine, lineWidth: 2)

                Circle()
                    .strokeBorder(Color.white, lineWidth: 1.5)
                    .background(Circle().fill(Color.clear))
                    .frame(width: 1.5 * scale, height: 1.5 * scale)
                    .position(x: hoopX, y: hoopY)
            }
        }
        .frame(width: courtWidth, height: fullCourtLength)
    }
}
