import SwiftUI

struct ShotChartView: View {
    let shots: [Shot]

    private let scale: CGFloat = 7.0
    
    private let courtWidthFeet: CGFloat = 50.0
    private let hoopDistanceFromBaselineFeet: CGFloat = 5.25
    private let threePointRadiusFeet: CGFloat = 23.75

    // Extra space left below the farthest shot when the view is extended
    private let bottomBufferFeet: CGFloat = 3.0
    // Slight space kept above the top of the 3-point arc at minimum height
    private let minTopBufferFeet: CGFloat = 2.0

    var body: some View {
        let courtWidth = courtWidthFeet * scale
        let hoopX = courtWidth / 2
        let hoopY = hoopDistanceFromBaselineFeet * scale

        // How deep the farthest shot is from the baseline.
        let farthestShotY = shots
            .map { hoopY + (CGFloat($0.locY) / 10.0) * scale }
            .max() ?? 0

        // Minimum height sits just above the top of the 3-point arc, so the
        // chart never shrinks into the 3-point line. From there it expands
        // dynamically to fit the deepest shot, keeping a small buffer below it.
        let minCourtLength = hoopY + (threePointRadiusFeet + minTopBufferFeet) * scale
        let courtLength = max(minCourtLength, farthestShotY + bottomBufferFeet * scale)

        ZStack {
            CourtView(scale: scale, displayLength: courtLength)

            ForEach(shots) { shot in
                // Map shot coordinates to the screen (rotated 90 degrees clockwise)
                let shotX = hoopX - (CGFloat(shot.locX) / 10.0) * scale
                let shotY = hoopY + (CGFloat(shot.locY) / 10.0) * scale

                ZStack {
                    if shot.made {
                        Circle()
                            .fill(Color(.sRGB, red: 72/255, green: 187/255, blue: 120/255))
                            .frame(width: 10, height: 10)
                            .overlay(Circle().stroke(Color.white.opacity(0.6), lineWidth: 1))
                    } else {
                        Circle()
                            .stroke(Color(.sRGB, red: 230/255, green: 86/255, blue: 86/255), lineWidth: 1.5)
                            .frame(width: 10, height: 10)
                    }
                }
                .position(x: shotX, y: shotY)
                .shadow(color: .black.opacity(0.4), radius: 2, x: 1, y: 1)
            }
        }
        .frame(width: courtWidth, height: courtLength)
        .clipped()
    }
}

#if DEBUG
struct ShotChartView_Previews: PreviewProvider {
    static var previews: some View {
        ShotChartView(shots: [
            Shot(period: 1, minutesRemaining: 7, secondsRemaining: 38, shotDistance: 12.0, locX: -60.0, locY: 104.0, shotMadeFlag: 0),
            Shot(period: 1, minutesRemaining: 5, secondsRemaining: 37, shotDistance: 6.0, locX: 5.0, locY: 62.0, shotMadeFlag: 0),
            Shot(period: 1, minutesRemaining: 1, secondsRemaining: 29, shotDistance: 4.0, locX: 12.0, locY: 43.0, shotMadeFlag: 1),
            Shot(period: 1, minutesRemaining: 0, secondsRemaining: 44, shotDistance: 19.0, locX: -5.0, locY: 196.0, shotMadeFlag: 0),
            Shot(period: 2, minutesRemaining: 11, secondsRemaining: 47, shotDistance: 0.0, locX: -4.0, locY: 6.0, shotMadeFlag: 1),
            Shot(period: 2, minutesRemaining: 10, secondsRemaining: 59, shotDistance: 12.0, locX: 53.0, locY: 118.0, shotMadeFlag: 0),
            Shot(period: 2, minutesRemaining: 10, secondsRemaining: 18, shotDistance: 1.0, locX: 11.0, locY: 12.0, shotMadeFlag: 1),
            Shot(period: 2, minutesRemaining: 1, secondsRemaining: 57, shotDistance: 1.0, locX: 0.0, locY: 15.0, shotMadeFlag: 1),
            Shot(period: 2, minutesRemaining: 0, secondsRemaining: 1, shotDistance: 7.0, locX: -23.0, locY: 74.0, shotMadeFlag: 0),
            Shot(period: 3, minutesRemaining: 11, secondsRemaining: 43, shotDistance: 15.0, locX: -141.0, locY: 53.0, shotMadeFlag: 1),
            Shot(period: 3, minutesRemaining: 10, secondsRemaining: 57, shotDistance: 0.0, locX: 4.0, locY: -2.0, shotMadeFlag: 1),
            Shot(period: 3, minutesRemaining: 7, secondsRemaining: 52, shotDistance: 2.0, locX: 10.0, locY: 24.0, shotMadeFlag: 1),
            Shot(period: 3, minutesRemaining: 0, secondsRemaining: 50, shotDistance: 25.0, locX: -179.0, locY: 184.0, shotMadeFlag: 0),
            Shot(period: 3, minutesRemaining: 0, secondsRemaining: 34, shotDistance: 6.0, locX: -53.0, locY: 37.0, shotMadeFlag: 0),
            Shot(period: 4, minutesRemaining: 8, secondsRemaining: 54, shotDistance: 22.0, locX: -221.0, locY: -8.0, shotMadeFlag: 0),
            Shot(period: 4, minutesRemaining: 5, secondsRemaining: 46, shotDistance: 11.0, locX: -36.0, locY: 109.0, shotMadeFlag: 0),
            Shot(period: 4, minutesRemaining: 5, secondsRemaining: 14, shotDistance: 14.0, locX: 147.0, locY: 13.0, shotMadeFlag: 0),
            Shot(period: 4, minutesRemaining: 4, secondsRemaining: 28, shotDistance: 26.0, locX: -168.0, locY: 208.0, shotMadeFlag: 0),
            Shot(period: 4, minutesRemaining: 3, secondsRemaining: 8, shotDistance: 23.0, locX: -230.0, locY: -7.0, shotMadeFlag: 1),
            Shot(period: 4, minutesRemaining: 2, secondsRemaining: 9, shotDistance: 25.0, locX: -175.0, locY: 183.0, shotMadeFlag: 0),
            Shot(period: 4, minutesRemaining: 0, secondsRemaining: 33, shotDistance: 0.0, locX: -1.0, locY: 6.0, shotMadeFlag: 1)
        ])
        .padding()
        .previewLayout(.sizeThatFits)
    }
}
#endif
