import SwiftUI

/// The fasting timer, after the owner's kitchen timer: a cream dial printed 0–24
/// hours in teal, turned by a raised teardrop knob. The index is fixed at the
/// top; dial and knob turn together, so the knob points at the dial's 0 and the
/// wedge from its tip round to the index is the time left. As a fast runs, the
/// dial turns back toward 0, the way a wind-up timer runs down.
nonisolated enum TimerGeometry {
    static let degreesPerHour = 15.0
    /// The dial's turn with `hours` under the index (counterclockwise, so later
    /// hours come round to the top).
    static func rotation(hours: Double) -> Double {
        -hours * degreesPerHour * .pi / 180
    }
}

/// The part that turns: printed dial and knob. Shared by the sheet, where it sits
/// in the timer's body, and Fast home, where it's set into the housing.
struct TimerDisc: View {
    /// Hours under the index, continuous.
    let hours: Double

    var body: some View {
        let rotation = TimerGeometry.rotation(hours: hours)
        ZStack {
            // The lit plastic stays put; only the print turns, as a cached layer.
            DiscBase()
                .plasticGrain(0.022)
                .shadow(color: .black.opacity(0.22), radius: 0.8, x: 0, y: 0.8)
                .shadow(color: .black.opacity(0.16), radius: 5, x: 0, y: 4)
            DiscPrint()
                .rotationEffect(.radians(rotation))
            Knob(rotation: rotation)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

/// The dial's plastic: cream, lit from above, with a molded edge. Never turns.
private struct DiscBase: View {
    var body: some View {
        Canvas { context, size in
            let r = min(size.width, size.height) / 2
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let disc = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
            // A touch brighter at the top, cooler at the bottom.
            context.fill(disc, with: .linearGradient(
                Gradient(colors: [Palette.timerCream.mix(with: .white, by: 0.25), Palette.timerCream, Palette.timerPlate]),
                startPoint: CGPoint(x: c.x, y: c.y - r), endPoint: CGPoint(x: c.x, y: c.y + r)
            ))
            // The molded edge catches the light along the top and falls off below.
            context.stroke(disc, with: .linearGradient(
                Gradient(colors: [.white.opacity(0.9), .white.opacity(0), .black.opacity(0.10)]),
                startPoint: CGPoint(x: c.x, y: c.y - r), endPoint: CGPoint(x: c.x, y: c.y + r)
            ), lineWidth: 1)
        }
    }
}

/// The print on the dial, drawn at rest (0 at the top); `TimerDisc` turns it.
private struct DiscPrint: View {
    var body: some View {
        Canvas { context, size in
            Self.draw(in: &context, size: size)
        }
    }

    static func draw(in context: inout GraphicsContext, size: CGSize) {
        let r = min(size.width, size.height) / 2
        var layer = context
        layer.translateBy(x: size.width / 2, y: size.height / 2)
        let s = r / 150
        func point(_ degrees: Double, _ radius: CGFloat) -> CGPoint {
            let a = degrees * .pi / 180
            return CGPoint(x: sin(a) * radius, y: -cos(a) * radius)
        }

        // Ticks on an inner ring, numerals outside them, as on the reference.
        var quarters = Path(), hours = Path(), numeralTicks = Path()
        for quarter in 0..<96 {
            let degrees = Double(quarter) * TimerGeometry.degreesPerHour / 4
            if quarter.isMultiple(of: 8) {
                numeralTicks.move(to: point(degrees, r * 0.565))
                numeralTicks.addLine(to: point(degrees, r * 0.695))
            } else if quarter.isMultiple(of: 4) {
                hours.move(to: point(degrees, r * 0.585))
                hours.addLine(to: point(degrees, r * 0.675))
            } else if r > 90 {
                // Quarter hours only where there's room to tell them apart.
                quarters.move(to: point(degrees, r * 0.605))
                quarters.addLine(to: point(degrees, r * 0.655))
            }
        }
        let ink = Palette.timerInk
        layer.stroke(quarters, with: .color(ink.opacity(0.55)), lineWidth: 1.1 * s)
        layer.stroke(hours, with: .color(ink.opacity(0.9)), lineWidth: max(1.8 * s, 0.9))
        layer.stroke(numeralTicks, with: .color(ink), style: StrokeStyle(lineWidth: max(2.6 * s, 1.2), lineCap: .round))

        // Never smaller than legible print, even on Fast home's small timer.
        let size = max(19 * s, 8.5)
        let font = Font.system(size: size, weight: .semibold, design: .rounded)
        for hour in stride(from: 0, to: 24, by: 2) {
            let at = point(Double(hour) * TimerGeometry.degreesPerHour, r * 0.83)
            layer.draw(layer.resolve(Text(verbatim: "\(hour)").font(font).foregroundStyle(ink)), at: at, anchor: .center)
        }
        // "0 ▶": the way the dial runs.
        let zero = point(0, r * 0.83)
        var arrow = Path()
        arrow.move(to: CGPoint(x: zero.x + size * 0.47, y: zero.y - size * 0.26))
        arrow.addLine(to: CGPoint(x: zero.x + size * 0.89, y: zero.y))
        arrow.addLine(to: CGPoint(x: zero.x + size * 0.47, y: zero.y + size * 0.26))
        arrow.closeSubpath()
        layer.fill(arrow, with: .color(ink))
    }
}

// MARK: - Knob

/// The raised teardrop knob. Its outline turns with the dial; its light doesn't:
/// the sheen stays put while the fin's two faces trade light and shade as it turns.
private struct Knob: View {
    let rotation: Double

    /// The key light, toward the upper left.
    private static let light = CGVector(dx: -0.34, dy: -0.94)

    var body: some View {
        let shape = KnobShape(rotation: rotation, half: nil)
        let left = KnobShape(rotation: rotation, half: .left)
        let right = KnobShape(rotation: rotation, half: .right)

        GeometryReader { proxy in
            let d = min(proxy.size.width, proxy.size.height)
            ZStack {
                shape.fill(Palette.timerCream)
                left.fill(shade(for: -1))
                right.fill(shade(for: 1))
                // Specular sheen: on the knob's middle, nudged toward the light, and
                // fixed to the light as the knob turns under it.
                shape.fill(
                    RadialGradient(
                        colors: [.white.opacity(0.75), .white.opacity(0)],
                        center: sheenCenter, startRadius: 0, endRadius: d * 0.2
                    )
                )
                // The ridge down the fin's spine.
                RidgeShape(rotation: rotation)
                    .stroke(.white.opacity(0.55), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
                    .blur(radius: 0.4)
                // A molded edge: lit along the top, rolling into shade underneath.
                shape.stroke(
                    LinearGradient(colors: [.white.opacity(0.8), .black.opacity(0.16)], startPoint: .top, endPoint: .bottom),
                    lineWidth: 0.8
                )
            }
        }
        .compositingGroup()
        .plasticGrain(0.02)
        .shadow(color: .black.opacity(0.22), radius: 1.2, x: 0, y: 1.5)
        .shadow(color: .black.opacity(0.20), radius: 7, x: 0, y: 7)
    }

    /// The knob's middle (a little above the dial's center, turned with it),
    /// moved toward the light, as a unit point of the dial's square.
    private var sheenCenter: UnitPoint {
        let mx = -sin(rotation) * -0.12  // (0, -0.12) turned by `rotation`
        let my = cos(rotation) * -0.12
        return UnitPoint(x: 0.5 + (mx - 0.07) / 2, y: 0.5 + (my - 0.09) / 2)
    }

    /// How much one face of the fin is lit: its normal turned with the knob,
    /// against the light. Lit faces brighten a little, faces turned away darken.
    private func shade(for side: Double) -> Color {
        let nx = side * cos(rotation)
        let ny = side * sin(rotation)
        let lit = nx * Self.light.dx + ny * Self.light.dy  // -1…1
        return lit >= 0 ? Color.white.opacity(0.22 * lit) : Color.black.opacity(0.10 * -lit)
    }
}

/// The knob's outline in the dial's space (radius 1 = the dial's edge): a tip at
/// the top running into a round bulb below the center, turned by `rotation`.
private struct KnobShape: Shape {
    enum Half { case left, right }

    var rotation: Double
    let half: Half?

    var animatableData: Double {
        get { rotation }
        set { rotation = newValue }
    }

    static let tip = CGPoint(x: 0, y: -0.64)
    static let bulb = CGPoint(x: 0, y: 0.15)
    static let bulbRadius: CGFloat = 0.29

    func path(in rect: CGRect) -> Path {
        let r = min(rect.width, rect.height) / 2
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let rb = Self.bulbRadius
        let distance = Self.bulb.y - Self.tip.y
        let theta = acos(rb / distance)
        // Tangent points where the sides meet the bulb, as angles on the bulb.
        let rightAngle = atan2(-cos(theta), sin(theta))
        let leftAngle = atan2(-cos(theta), -sin(theta)) + 2 * .pi
        let bottom = CGFloat.pi / 2

        func bulbPoint(_ a: CGFloat) -> CGPoint {
            CGPoint(x: Self.bulb.x + rb * cos(a), y: Self.bulb.y + rb * sin(a))
        }

        let swell: CGFloat = 0.035  // the sides bow out a little, like a molded fin
        /// A point `t` of the way from the tip to `end` along the straight side,
        /// pushed out by `bow`. At t = 0.67 with no bow it lies on the bulb's tangent,
        /// so the side meets the bulb without a shoulder.
        func side(_ end: CGPoint, _ t: CGFloat, _ bow: CGFloat) -> CGPoint {
            CGPoint(x: end.x * t + bow, y: Self.tip.y + (end.y - Self.tip.y) * t)
        }

        var p = Path()
        switch half {
        case nil:
            p.move(to: Self.tip)
            let rightStart = bulbPoint(rightAngle)
            p.addCurve(to: rightStart, control1: side(rightStart, 0.33, swell), control2: side(rightStart, 0.67, 0))
            for step in 1...32 {
                p.addLine(to: bulbPoint(rightAngle + (leftAngle - rightAngle) * CGFloat(step) / 32))
            }
            let leftEnd = bulbPoint(leftAngle)
            p.addCurve(to: Self.tip, control1: side(leftEnd, 0.67, 0), control2: side(leftEnd, 0.33, -swell))
        case .right:
            p.move(to: Self.tip)
            let rightStart = bulbPoint(rightAngle)
            p.addCurve(to: rightStart, control1: side(rightStart, 0.33, swell), control2: side(rightStart, 0.67, 0))
            for step in 1...16 {
                p.addLine(to: bulbPoint(rightAngle + (bottom - rightAngle) * CGFloat(step) / 16))
            }
        case .left:
            p.move(to: Self.tip)
            let leftEnd = bulbPoint(leftAngle)
            p.addCurve(to: leftEnd, control1: side(leftEnd, 0.33, -swell), control2: side(leftEnd, 0.67, 0))
            for step in 1...16 {
                p.addLine(to: bulbPoint(leftAngle + (bottom - leftAngle) * CGFloat(step) / 16))
            }
        }
        p.closeSubpath()

        let transform = CGAffineTransform(translationX: c.x, y: c.y)
            .rotated(by: rotation)
            .scaledBy(x: r, y: r)
        return p.applying(transform)
    }
}

/// The fin's spine, from the tip down to the bulb's crown.
private struct RidgeShape: Shape {
    var rotation: Double

    var animatableData: Double {
        get { rotation }
        set { rotation = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let r = min(rect.width, rect.height) / 2
        var p = Path()
        p.move(to: CGPoint(x: 0, y: KnobShape.tip.y + 0.06))
        p.addLine(to: CGPoint(x: 0, y: KnobShape.bulb.y - 0.02))
        return p.applying(
            CGAffineTransform(translationX: rect.midX, y: rect.midY).rotated(by: rotation).scaledBy(x: r, y: r)
        )
    }
}

// MARK: - Housings

/// The timer on the fast sheet: the dial in a cream plate with a teal rim, like
/// the reference, with the index fixed at the top.
struct TimerBody: View {
    let hours: Double
    /// False while the dial is away on its flight to Fast home.
    var showsDisc = true

    /// The dial's inset from the body's edge, as a fraction of its side.
    static let discInset: CGFloat = 0.085

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            let rim = RoundedRectangle(cornerRadius: side * 0.30, style: .continuous)
            let plate = RoundedRectangle(cornerRadius: side * 0.27, style: .continuous)
            ZStack {
                rim
                    .fill(Palette.teal.raised())
                    .overlay {
                        LinearGradient(colors: [.white.opacity(0.18), .clear, .black.opacity(0.12)],
                                       startPoint: .top, endPoint: .bottom)
                            .clipShape(rim)
                    }
                    .plasticGrain(0.03)
                    .restingShadow()
                plate
                    .fill(Palette.timerPlate.recessed())
                    .plasticGrain(0.03)
                    .padding(side * 0.035)
                TimerIndex()
                    .frame(width: side * 0.05, height: side * 0.035)
                    .position(x: side / 2, y: side * 0.058)
                TimerDisc(hours: hours)
                    .padding(side * Self.discInset)
                    .opacity(showsDisc ? 1 : 0)
            }
            .frame(width: side, height: side)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

/// The fixed pointer above the dial: a small teal wedge pointing down.
struct TimerIndex: View {
    var body: some View {
        Triangle()
            .fill(Palette.teal)
            .shadow(color: .black.opacity(0.18), radius: 0.5, x: 0, y: 0.6)
            .accessibilityHidden(true)
    }

    private struct Triangle: Shape {
        func path(in rect: CGRect) -> Path {
            var p = Path()
            p.move(to: CGPoint(x: rect.minX, y: rect.minY))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
            p.closeSubpath()
            return p
        }
    }
}

#Preview {
    VStack(spacing: 30) {
        TimerBody(hours: 16).frame(width: 300)
        TimerDisc(hours: 6.5).frame(width: 130)
    }
    .padding()
    .background(LeatherSurface())
}
