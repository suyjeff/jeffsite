import SwiftUI

/// Home's white plastic housing (owner, Figma 20:38): a band across the top that
/// comes down as a U-shaped collar around the gauge window, the way the amber
/// scale's body wraps its display. Where the arms leave the band, concave fillets
/// curve away from the light and catch a sheen. Outside the collar is the black mat.
enum Housing {
    /// Screen edge to the gauge's lip.
    static let windowInset: CGFloat = 30
    /// Plastic beside, above and below the gauge: the same all the way round
    /// (owner, round 4: "even margin around the entire gauge").
    static let side: CGFloat = 16
    static let top: CGFloat = 16
    static let bottom: CGFloat = 16
    /// The band meets the arms this far below the window's top edge.
    static let bandDepth: CGFloat = 26
    /// Concave fillet radius: the whole strip of mat beside the arm.
    static var fillet: CGFloat { windowInset - side }
    /// White plastic is grained a little more strongly than the gauge face.
    static let grain = 0.055
}

/// The collar, in the coordinate space of the padded gauge container: full width,
/// window inset by `Housing` on every side. The band reaches well above the top,
/// behind the status bar and toolbar, so they always sit on white plastic.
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
        p.move(to: CGPoint(x: rect.minX, y: rect.minY - 400))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY - 400))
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
                    // The arms roll away from the light toward the bottom; the fillets
                    // face up into it and each holds a soft highlight.
                    ZStack {
                        LinearGradient(stops: [.init(color: .clear, location: 0.5),
                                               .init(color: .black.opacity(0.04), location: 1)],
                                       startPoint: .top, endPoint: .bottom)
                        // Centered on the plastic where each fillet turns into its arm.
                        sheen.position(x: leftArm, y: band)
                        sheen.position(x: rightArm, y: band)
                    }
                    .clipShape(shape)
                }
                // The edges roll off slightly, so the white sheen has something to read against.
                .innerShadow(shape, color: .black.opacity(0.08), radius: 3)
                .plasticGrain(Housing.grain)
                .restingShadow()
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var sheen: some View {
        Ellipse()
            .fill(RadialGradient(colors: [.white.opacity(0.9), .white.opacity(0)],
                                 center: .center, startRadius: 0, endRadius: 28))
            .frame(width: 56, height: 44)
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
