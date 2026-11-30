import SwiftUI

/// The printed dial, in the window's Figma space (358 × 211). A disc whose center
/// sits below the window, as on a mechanical bathroom scale, graduated like the
/// owner's reference photo: a numeral every 20 lb (10 kg), a long tick every 10 lb
/// (5 kg), a short tick every 2 lb (1 kg), about 21° between numerals.
nonisolated enum DialGeometry {
    static let radius: CGFloat = 300
    /// Where the rim crosses the index line, from the window's top edge.
    static let rimTop: CGFloat = 23
    static let degreesPerNumeral = 21.0

    /// Finger travel per unit. The swipe is geared: it sets tenths at 6 pt each while
    /// the printed dial creeps, the way a real scale's dial does (owner, round 4:
    /// 9 pt was too slow, the old 1:1 rim too fast).
    static let fingerPointsPerUnit: Double = 60

    static let longLength: CGFloat = 36
    static let shortLength: CGFloat = 22
    static let longWidth: CGFloat = 3
    static let shortWidth: CGFloat = 2

    /// Numeral center, measured in from the rim.
    static let numeralInset: CGFloat = 93
    static let numeralSize: CGFloat = 58
    /// Taller than the face draws them, like the reference's tall, narrow figures.
    static let numeralStretch: CGFloat = 1.12

    /// How far a full sideways lean turns the dial, in rim points (Figma: "a huge
    /// tilt should only barely shift the scale").
    static let maxTiltTravel: Double = 3

    static func radiansPerUnit(_ unit: WeightUnit) -> Double {
        degreesPerNumeral * .pi / 180 / Double(unit.graduation.label)
    }
}

/// The printed disc: short and long ticks and numerals. Ink only; the face it's
/// printed on is drawn underneath by `ScaleGauge`.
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
        Canvas { context, size in
            Self.draw(in: &context, size: size, position: position, unit: unit, lean: lean)
        }
        .accessibilityHidden(true)
    }

    private nonisolated static func draw(
        in context: inout GraphicsContext, size: CGSize,
        position: Double, unit: WeightUnit, lean: Double
    ) {
        let s = size.width / ScaleShell.windowRect.width
        let radius = DialGeometry.radius * s
        let center = CGPoint(x: size.width / 2, y: (DialGeometry.rimTop + DialGeometry.radius) * s)
        let perUnit = DialGeometry.radiansPerUnit(unit)
        let tiltAngle = lean * DialGeometry.maxTiltTravel / Double(DialGeometry.radius)
        let g = unit.graduation

        // The rim leaves through the window's sides; the numerals, on a smaller circle,
        // leave through its bottom corners at a wider angle (the photo's half-cut ones).
        let numeralRadius = radius - DialGeometry.numeralInset * s
        let rimHalfAngle = asin(min(Double(size.width / 2) / Double(radius), 1))
        let numeralHalfAngle = acos(min(max(Double((center.y - size.height) / numeralRadius), -1), 1))
        let span = (max(rimHalfAngle, numeralHalfAngle) + 0.15) / perUnit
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

        var short = Path()
        var long = Path()
        let first = Int((low / Double(g.short)).rounded(.up)) * g.short
        let last = Int((high / Double(g.short)).rounded(.down)) * g.short
        if first <= last {
            for value in stride(from: first, through: last, by: g.short) {
                let a = angle(of: Double(value))
                let isLong = value.isMultiple(of: g.long)
                let length = (isLong ? DialGeometry.longLength : DialGeometry.shortLength) * s
                if isLong {
                    long.move(to: point(a, radius))
                    long.addLine(to: point(a, radius - length))
                } else {
                    short.move(to: point(a, radius))
                    short.addLine(to: point(a, radius - length))
                }
            }
        }
        let ink = Palette.ink
        context.stroke(short, with: .color(ink.opacity(0.62)), style: StrokeStyle(lineWidth: DialGeometry.shortWidth * s))
        context.stroke(long, with: .color(ink), style: StrokeStyle(lineWidth: DialGeometry.longWidth * s))

        // Numerals, set radially like the reference, so they lean as they roll away.
        let font = Numerals.font(size: DialGeometry.numeralSize * s, weight: .bold)
        let firstLabel = Int((low / Double(g.label)).rounded(.up)) * g.label
        let lastLabel = Int((high / Double(g.label)).rounded(.down)) * g.label
        guard firstLabel <= lastLabel else { return }
        for value in stride(from: firstLabel, through: lastLabel, by: g.label) {
            let text = context.resolve(Text(verbatim: "\(value)").font(font).foregroundStyle(ink))
            var numeral = context
            numeral.translateBy(x: center.x, y: center.y)
            numeral.rotate(by: .radians(angle(of: Double(value))))
            numeral.translateBy(x: 0, y: -numeralRadius)
            numeral.scaleBy(x: 1, y: DialGeometry.numeralStretch)
            numeral.draw(text, at: .zero, anchor: .center)
        }
    }
}
