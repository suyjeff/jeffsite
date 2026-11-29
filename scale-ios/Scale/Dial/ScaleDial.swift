import SwiftUI

/// Proportions of the printed dial, in the window's Figma space (358 × 211).
///
/// The dial is a large printed disc whose center sits far below the window, as in
/// a mechanical bathroom scale: only the top of its rim shows, so the ticks hang
/// from an arc that falls away toward both sides of the window.
nonisolated enum DialGeometry {
    /// Disc radius. Large enough that the rim sags ~39 pt across the window.
    static let radius: CGFloat = 430
    /// Where the rim crosses the index line, from the window's top edge.
    /// 66 fills the window: the Figma index line (ending at 109.5) points at the top
    /// of the current numeral instead of cutting through it.
    static let rimTop: CGFloat = 66
    /// Rim travel per unit (6 pt per tenth). The finger moves the rim at this rate.
    static let rimPointsPerUnit: Double = 60

    static let majorLength: CGFloat = 25
    static let midLength: CGFloat = 16
    static let minorLength: CGFloat = 9.5
    static let majorWidth: CGFloat = 2.2
    static let midWidth: CGFloat = 1.5
    static let minorWidth: CGFloat = 1.05
    static let rimWidth: CGFloat = 1.1

    /// Numeral center, measured in from the rim.
    static let numeralInset: CGFloat = 58
    static let numeralSize: CGFloat = 31

    /// How far a full sideways lean turns the dial, in rim points (Figma: "a huge
    /// tilt should only barely shift the scale"). Half a minor tick.
    static let maxTiltTravel: Double = 3

    /// Radians the disc turns per unit.
    static var radiansPerUnit: Double { rimPointsPerUnit / Double(radius) }
}

/// The printed disc: rim, three tick lengths, whole-unit numerals. Ink only;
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

        // Visible half-angle of the window plus a margin so ticks don't pop at the edges.
        let halfAngle = asin(min(Double(size.width / 2) / Double(radius), 1)) + 0.06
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
        // The rim line the ticks hang from, only as far as the dial's travel reaches.
        var rim = Path()
        rim.addArc(
            center: center, radius: radius,
            startAngle: .radians(angle(of: low) - .pi / 2),
            endAngle: .radians(angle(of: high) - .pi / 2),
            clockwise: false
        )
        context.stroke(rim, with: .color(ink.opacity(0.82)), lineWidth: DialGeometry.rimWidth * s)
        context.stroke(minor, with: .color(ink.opacity(0.78)), style: StrokeStyle(lineWidth: DialGeometry.minorWidth * s, lineCap: .butt))
        context.stroke(mid, with: .color(ink.opacity(0.86)), style: StrokeStyle(lineWidth: DialGeometry.midWidth * s, lineCap: .butt))
        context.stroke(major, with: .color(ink), style: StrokeStyle(lineWidth: DialGeometry.majorWidth * s, lineCap: .butt))

        // Numerals, set radially like the inspo scale, so they lean as they roll away.
        let font = Font.system(size: DialGeometry.numeralSize * s, weight: .bold).width(.condensed)
        let numeralRadius = radius - DialGeometry.numeralInset * s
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
