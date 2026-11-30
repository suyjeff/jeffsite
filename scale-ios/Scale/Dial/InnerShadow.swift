import SwiftUI

/// A true inner shadow for any shape, drawn as an overlay so it falls on top
/// of whatever is inside the shape (the lip's shadow lands on the dial's ink too).
///
/// Technique: fill everything *outside* the shape (even-odd hole), offset it,
/// blur it, then keep only the part that lands inside the shape.
struct InnerShadow<S: Shape>: View {
    let shape: S
    let color: Color
    let radius: CGFloat
    var x: CGFloat = 0
    var y: CGFloat = 0

    var body: some View {
        ShapeHole(shape: shape, outset: radius * 3 + abs(x) + abs(y))
            .fill(color, style: FillStyle(eoFill: true))
            .offset(x: x, y: y)
            .blur(radius: radius)
            .mask(shape)
            .allowsHitTesting(false)
    }
}

/// A rect larger than the shape, with the shape cut out of it.
private struct ShapeHole<S: Shape>: Shape {
    let shape: S
    let outset: CGFloat

    func path(in rect: CGRect) -> Path {
        let inner = shape.path(in: rect)
        // Around the shape's own bounds, not just the frame: a housing drawn far
        // above its frame would otherwise have that part filled with shadow.
        var path = Path(rect.union(inner.boundingRect).insetBy(dx: -outset, dy: -outset))
        path.addPath(inner)
        return path
    }
}

extension View {
    /// Inner shadow matching a `ShadowStyle.inner` from `Light`, expressed as an overlay.
    func innerShadow<S: Shape>(_ shape: S, color: Color, radius: CGFloat, x: CGFloat = 0, y: CGFloat = 0) -> some View {
        overlay(InnerShadow(shape: shape, color: color, radius: radius, x: x, y: y))
    }
}
