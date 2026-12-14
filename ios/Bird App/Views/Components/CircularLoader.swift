import Foundation
import SwiftUI

struct SweepLoadingBar: View {
    var tint: Color = Color("AccentColor")

    @State private var sweeping = false

    private let segmentFraction: CGFloat = 0.38
    private let thickness: CGFloat = 2

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let segment = width * segmentFraction

            Capsule()
                .fill(
                    LinearGradient(
                        colors: [.clear, tint, .clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .frame(width: segment, height: thickness)
                .offset(x: sweeping ? width : -segment)
                .animation(
                    .easeInOut(duration: 1.05).repeatForever(autoreverses: false),
                    value: sweeping
                )
                .onAppear { sweeping = true }
        }
        .frame(height: thickness)
        .allowsHitTesting(false)
    }
}
