//  The one switch point for the frosted-header look: Liquid Glass on iOS 26+, a blur material below.
import SwiftUI

struct GlassHeaderBackground: View {
    /// `0` = expanded, showing the base tint; `1` = collapsed, fully frosted.
    var fogProgress: CGFloat

    var baseColor: Color = Color("CellBackground")

    var body: some View {
        ZStack {
            frostedLayer
            baseColor.opacity(1 - clampedFog)
        }
    }

    private var clampedFog: CGFloat { max(0, min(1, fogProgress)) }

    @ViewBuilder
    private var frostedLayer: some View {
        if #available(iOS 26.0, *) {
            Color.clear.glassEffect(.regular, in: Rectangle())
        } else {
            Rectangle().fill(.ultraThinMaterial)
        }
    }
}

// MARK: - Glass surface modifier

/// A glass surface behind a view - pills, fields, cards - and the one place the iOS 26 branch is made.
struct GlassSurface<S: Shape>: ViewModifier {
    let shape: S

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(.regular, in: shape)
        } else {
            content
                .background(.ultraThinMaterial, in: shape)
                .overlay(shape.stroke(Color.white.opacity(0.08), lineWidth: 0.5))
        }
    }
}

extension View {
    /// Applies a frosted glass surface behind this view, clipped to `shape`.
    func glassSurface<S: Shape>(in shape: S) -> some View {
        modifier(GlassSurface(shape: shape))
    }

    /// The app's card surface — see `CellSurface`.
    func cellSurface(cornerRadius: CGFloat = 18) -> some View {
        modifier(CellSurface(cornerRadius: cornerRadius))
    }
}

// MARK: - Cell divider

/// The hairline that cuts a card's rows apart. Darker than the card, so rows read as cut from one surface.
struct CellDivider: View {
    var body: some View {
        Rectangle()
            .fill(Color.black.opacity(0.22))
            .frame(height: 1)
    }
}

// MARK: - Cell surface

/// The standard card backdrop: a translucent wash over black. Deliberately not a material - a blur has only black to sample here.
struct CellSurface: ViewModifier {
    var cornerRadius: CGFloat = 18

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return content
            .background(shape.fill(Color.white.opacity(0.06)))
            .clipShape(shape)
            .overlay(shape.stroke(Color.white.opacity(0.12), lineWidth: 0.5))
    }
}
