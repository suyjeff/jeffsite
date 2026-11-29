import SwiftUI

/// Proportions of the printed dial, in the window's Figma space (358 × 211).
///
/// The dial is a printed disc whose center sits below the window, as in a mechanical
/// bathroom scale: only the top of it shows, so the ticks hang from an arc that falls
/// steeply away toward both sides of the window.
///
/// Measured from the owner's reference photo (the amber scale) and checked against it
/// in a side-by-side render: five numerals in view with the outer two cut by the
/// window's lower corners, numerals 20° apart about 93 pt below the rim, ~36 ticks in
/// view, and the rim falling ~60 pt by the window's sides.
nonisolated enum DialGeometry {
    /// Disc radius: the photo's rim curvature, and its numeral row (±2 sits at the
    /// window's lower corners, as in the photo).
    static let radius: CGFloat = 300
    /// Where the rim crosses the index line, from the window's top edge.
    static let rimTop: CGFloat = 23
    /// Rim travel per unit: ~20° between numerals, as in the photo (10.7 pt per tenth).
    /// The finger moves the rim at this rate, so a tick stays under the finger.
    static let rimPointsPerUnit: Double = 107

    static let majorLength: CGFloat = 36
    static let midLength: CGFloat = 27
    static let minorLength: CGFloat = 19
    static let majorWidth: CGFloat = 3.2
    static let midWidth: CGFloat = 2.4
    static let minorWidth: CGFloat = 1.7

    /// Numeral center, measured in from the rim. The Figma index line (ending
    /// 109.5 pt down) runs into the top of the current numeral, as in the photo.
    static let numeralInset: CGFloat = 93
    /// Cap height ≈ 40 pt in SF Pro Compressed: tall and narrow, like the photo, with
    /// clear space between neighbours at 20° apart.
    static let numeralSize: CGFloat = 56

    /// How far a full sideways lean turns the dial, in rim points (Figma: "a huge
    /// tilt should only barely shift the scale"). Under a third of a tick.
    static let maxTiltTravel: Double = 3

    /// Radians the disc turns per unit.
    static var radiansPerUnit: Double { rimPointsPerUnit / Double(radius) }
}

/// The printed disc: three tick lengths and whole-unit numerals. Ink only;
/// the face it is printed on is drawn underneath by `ScaleGauge`.
struct ScaleDial: View {
    /// Continuous position in `unit`.
    let position: Double
    let unit: WeightUnit
    /// -1…1 from `TiltSensor`.
    let lean: Double

    var body: some View {
        let position = position
        let unit = unit
        let lean = lean
        Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            Self.draw(in: &context, size: size, position: position, unit: unit, lean: lean)
        }
        // No ink-wear texture here: a screen-fixed wear pattern over moving ink shimmers.
        .accessibilityHidden(true)
    }

    private nonisolated static func draw(
        in context: inout GraphicsContext, size: CGSize,
        position: Double, unit: WeightUnit, lean: Double
    ) {
        let s = size.width / ScaleShell.windowRect.width
        let radius = DialGeometry.radius * s
        let center = CGPoint(x: size.width / 2, y: (DialGeometry.rimTop + DialGeometry.radius) * s)
        let perUnit = DialGeometry.radiansPerUnit
        let tiltAngle = lean * DialGeometry.maxTiltTravel / Double(DialGeometry.radius)

        // Visible half-angle, plus a margin so nothing pops at the edges. The rim leaves
        // through the window's sides; the numerals, on a smaller circle, leave through
        // its bottom corners at a wider angle (the photo's half-cut "120" and "200").
        let numeralRadius = radius - DialGeometry.numeralInset * s
        let rimHalfAngle = asin(min(Double(size.width / 2) / Double(radius), 1))
        let numeralHalfAngle = acos(min(max(Double((center.y - size.height) / numeralRadius), -1), 1))
        let halfAngle = max(rimHalfAngle, numeralHalfAngle) + 0.12
        let span = halfAngle / perUnit
        let bounds = unit.dialRange
        let low = max(bounds.lowerBound, position - span)
        let high = min(bounds.upperBound, position + span)
        guard low <= high else { return }

        func point(_ angle: Double, _ r: CGFloat) -> CGPoint {
            CGPoint(x: center.x + r * CGFloat(sin(angle)), y: center.y - r * CGFloat(cos(angle)))
        }
        func angle(of value: Double) -> Double {
            (value - position) * perUnit + tiltAngle
        }

        var minor = Path()
        var mid = Path()
        var major = Path()
        let firstTenth = Int((low / WeightUnit.resolution).rounded(.up))
        let lastTenth = Int((high / WeightUnit.resolution).rounded(.down))
        if firstTenth <= lastTenth {
            for tenth in firstTenth...lastTenth {
                let a = angle(of: Double(tenth) * WeightUnit.resolution)
                switch TickWeight(tenths: tenth) {
                case .major:
                    major.move(to: point(a, radius))
                    major.addLine(to: point(a, radius - DialGeometry.majorLength * s))
                case .mid:
                    mid.move(to: point(a, radius))
                    mid.addLine(to: point(a, radius - DialGeometry.midLength * s))
                case .minor:
                    minor.move(to: point(a, radius))
                    minor.addLine(to: point(a, radius - DialGeometry.minorLength * s))
                }
            }
        }

        let ink = Palette.ink
        // No rim line: as on the reference dial, the ticks hang free.
        context.stroke(minor, with: .color(ink.opacity(0.78)), style: StrokeStyle(lineWidth: DialGeometry.minorWidth * s, lineCap: .butt))
        context.stroke(mid, with: .color(ink.opacity(0.86)), style: StrokeStyle(lineWidth: DialGeometry.midWidth * s, lineCap: .butt))
        context.stroke(major, with: .color(ink), style: StrokeStyle(lineWidth: DialGeometry.majorWidth * s, lineCap: .butt))

        // Numerals, set radially like the inspo scale, so they lean as they roll away.
        let font = Numerals.font(size: DialGeometry.numeralSize * s, weight: .heavy)
        let firstWhole = Int(low.rounded(.up))
        let lastWhole = Int(high.rounded(.down))
        guard firstWhole <= lastWhole else { return }
        for whole in firstWhole...lastWhole {
            let a = angle(of: Double(whole))
            let text = context.resolve(
                Text(verbatim: "\(whole)").font(font).monospacedDigit().foregroundStyle(ink)
            )
            var numeralContext = context
            numeralContext.translateBy(x: center.x, y: center.y)
            numeralContext.rotate(by: .radians(a))
            numeralContext.draw(text, at: CGPoint(x: 0, y: -numeralRadius), anchor: .center)
        }
    }
}
