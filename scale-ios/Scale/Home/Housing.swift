import SwiftUI

/// Home's white plastic housing (owner, Figma 20:38): a band across the top that
/// comes down as a U-shaped collar around the gauge window, the way the amber
/// scale's body wraps its display. Where the arms leave the band, concave fillets
/// curve away from the light and catch a sheen. Outside the collar is the black mat.
enum Housing {
    /// Screen edge to the gauge window.
    static let windowInset: CGFloat = 34
    /// Plastic beside, above and below the window.
    static let side: CGFloat = 14
    static let top: CGFloat = 14
    static let bottom: CGFloat = 20
    /// The band meets the arms this far below the window's top edge.
    static let bandDepth: CGFloat = 26
    /// Concave fillet radius: the whole strip of mat beside the arm.
    static var fillet: CGFloat { windowInset - side }
    /// White plastic is grained a little more strongly than the gauge face.
    static let grain = 0.045
}

/// The collar, in the coordinate space of the padded gauge container: full width,
/// window inset by `Housing` on every side. The band reaches far above the top so
/// pulling the scroll view down never shows mat behind it.
struct HousingCollarShape: Shape {
    var windowRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        let window = CGRect(
            x: rect.minX + Housing.windowInset,
            y: rect.minY + Housing.top,
            width: rect.width - Housing.windowInset * 2,
            height: rect.height - Housing.top - Housing.bottom
        )
        let left = window.minX - Housing.side
        let right = window.maxX + Housing.side
        let floor = window.maxY + Housing.bottom
        let band = window.minY + Housing.bandDepth
        let f = Housing.fillet
        let r = windowRadius + Housing.side

        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY - 2000))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY - 2000))
        p.addLine(to: CGPoint(x: rect.maxX, y: band))
        p.addArc(center: CGPoint(x: right + f, y: band + f), radius: f,
                 startAngle: .degrees(-90), endAngle: .degrees(180), clockwise: true)
        p.addLine(to: CGPoint(x: right, y: floor - r))
        p.addArc(center: CGPoint(x: right - r, y: floor - r), radius: r,
                 startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false)
        p.addLine(to: CGPoint(x: left + r, y: floor))
        p.addArc(center: CGPoint(x: left + r, y: floor - r), radius: r,
                 startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false)
        p.addLine(to: CGPoint(x: left, y: band + f))
        p.addArc(center: CGPoint(x: left - f, y: band + f), radius: f,
                 startAngle: .degrees(0), endAngle: .degrees(-90), clockwise: true)
        p.addLine(to: CGPoint(x: rect.minX, y: band))
        p.closeSubpath()
        return p
    }
}

/// The collar, lit like everything else: raised edges, a sheen in each fillet,
/// grain, and a soft shadow onto the mat.
struct HousingCollar: View {
    var windowRadius: CGFloat

    var body: some View {
        let shape = HousingCollarShape(windowRadius: windowRadius)
        GeometryReader { proxy in
            let band = Housing.top + Housing.bandDepth
            let leftArm = Housing.windowInset - Housing.side
            let rightArm = proxy.size.width - leftArm
            shape
                .fill(Palette.body.raised())
                .overlay {
                    // The fillets face up toward the light: each holds a soft highlight.
                    ZStack {
                        sheen.position(x: leftArm - Housing.fillet * 0.25, y: band + Housing.fillet * 0.3)
                        sheen.position(x: rightArm + Housing.fillet * 0.25, y: band + Housing.fillet * 0.3)
                    }
                    .clipShape(shape)
                }
                .plasticGrain(Housing.grain)
                .restingShadow()
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var sheen: some View {
        Ellipse()
            .fill(RadialGradient(colors: [.white.opacity(0.75), .white.opacity(0)],
                                 center: .center, startRadius: 0, endRadius: 22))
            .frame(width: 44, height: 34)
    }
}

/// The black mat below the housing: near-black with a just-visible pebbled leather.
struct BlackMat: View {
    var body: some View {
        Rectangle()
            .fill(Palette.mat)
            .leatherTexture(0.05, cellSize: 3.2)
            .ignoresSafeArea()
    }
}
