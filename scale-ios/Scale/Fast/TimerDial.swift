import SwiftUI

/// The fasting timer, after the owner's kitchen timer: a cream face printed 0–24
/// hours in green, which never moves; a raised disc in its middle; and on the
/// disc a rounded pointer whose tip points at the time set. Only the disc and
/// pointer turn (owner, rounds 5 and 6). As a fast runs, the pointer turns back toward 0, the
/// way a wind-up timer runs down.
nonisolated enum TimerGeometry {
    static let degreesPerHour = 15.0

    /// The pointer's turn, clockwise from 0 at the top, with `hours` set.
    static func rotation(hours: Double) -> Double {
        hours * degreesPerHour * .pi / 180
    }

    // Proportions of the reference, as fractions of the face's radius.
    static let discRadius: CGFloat = 0.62
    static let tickInner: CGFloat = 0.655
    static let numeralRadius: CGFloat = 0.855
}

/// The whole timer. Shared by the fast sheet, where it turns, and Fast home,
/// where it reads only.
struct TimerDial: View {
    /// Hours the pointer points at, continuous.
    let hours: Double
    /// False while the turning part is away on its flight to Fast home.
    var showsRotor = true

    var body: some View {
        GeometryReader { proxy in
            // Every shadow scales with the timer (360 pt is the reference), so the
            // small timer on Fast home is lit like the big one and the flight lands
            // without its shadows jumping.
            let k = min(proxy.size.width, proxy.size.height) / 360
            ZStack {
                TimerFace()
                    .plasticGrain(0.014)
                    // Soft and wide, so the timer settles into the plastic around it.
                    .shadow(color: Palette.timerShade.opacity(0.12), radius: 2 * k, x: 0.5 * k, y: 2 * k)
                    .shadow(color: Palette.timerShade.opacity(0.16), radius: 16 * k, x: 3 * k, y: 16 * k)
                TimerRotor(hours: hours)
                    .opacity(showsRotor ? 1 : 0)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

/// The part that turns: the raised disc and the pointer. Drawn on its own for the
/// flight from the sheet to Fast home.
struct TimerRotor: View {
    let hours: Double

    var body: some View {
        ZStack {
            CenterDisc()
            Pointer(rotation: TimerGeometry.rotation(hours: hours))
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

// MARK: - Face

/// The fixed, printed face: glossy cream lit from the upper left, a soft rounded
/// rim, ticks every quarter hour on a ring just outside the disc, and upright
/// numerals every two hours with "0 ▶" at the top.
private struct TimerFace: View {
    var body: some View {
        Canvas { context, size in
            Self.draw(in: &context, size: size)
        }
    }

    static func draw(in context: inout GraphicsContext, size: CGSize) {
        let r = min(size.width, size.height) / 2
        let c = CGPoint(x: size.width / 2, y: size.height / 2)
        let face = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))

        context.fill(face, with: .radialGradient(
            Gradient(stops: [
                .init(color: Palette.timerFaceLight, location: 0),
                .init(color: Palette.timerCream, location: 0.55),
                .init(color: Palette.timerFaceEdge, location: 1),
            ]),
            center: CGPoint(x: c.x - r * 0.2, y: c.y - r * 0.4), startRadius: 0, endRadius: r * 1.7
        ))
        // The rim rounds over into the light: a soft glow just inside the edge.
        var rim = context
        rim.addFilter(.blur(radius: max(r * 0.006, 0.6)))
        rim.stroke(
            Path(ellipseIn: CGRect(x: c.x - r + 1.5, y: c.y - r + 1.5, width: 2 * r - 3, height: 2 * r - 3)),
            with: .color(.white.opacity(0.55)), lineWidth: max(r * 0.016, 1.5)
        )

        let s = r / 150
        func point(_ degrees: Double, _ radius: CGFloat) -> CGPoint {
            let a = degrees * .pi / 180
            return CGPoint(x: c.x + sin(a) * radius, y: c.y - cos(a) * radius)
        }
        var quarters = Path(), hours = Path(), majors = Path()
        let inner = r * TimerGeometry.tickInner
        for quarter in 0..<96 {
            let degrees = Double(quarter) * TimerGeometry.degreesPerHour / 4
            if quarter.isMultiple(of: 8) {
                majors.move(to: point(degrees, inner))
                majors.addLine(to: point(degrees, r * 0.74))
            } else if quarter.isMultiple(of: 4) {
                hours.move(to: point(degrees, inner))
                hours.addLine(to: point(degrees, r * 0.715))
            } else if r > 90 {
                // Quarter hours only where there's room to tell them apart.
                quarters.move(to: point(degrees, inner))
                quarters.addLine(to: point(degrees, r * 0.69))
            }
        }
        let ink = Palette.timerInk
        let round = { (w: CGFloat) in StrokeStyle(lineWidth: w, lineCap: .round) }
        context.stroke(quarters, with: .color(ink.opacity(0.85)), style: round(max(1.0 * s, 0.6)))
        context.stroke(hours, with: .color(ink), style: round(max(1.7 * s, 0.9)))
        context.stroke(majors, with: .color(ink), style: round(max(2.4 * s, 1.2)))

        // Never smaller than legible print, even on Fast home's small timer.
        let size = max(17.5 * s, 8.5)
        let font = Font.system(size: size, weight: .medium, design: .rounded)
        for hour in stride(from: 0, to: 24, by: 2) {
            let at = point(Double(hour) * TimerGeometry.degreesPerHour, r * TimerGeometry.numeralRadius)
            context.draw(context.resolve(Text(verbatim: "\(hour)").font(font).foregroundStyle(ink)), at: at, anchor: .center)
        }
        // "0 ▶": the way the pointer is turned to set it.
        let zero = point(0, r * TimerGeometry.numeralRadius)
        var arrow = Path()
        arrow.move(to: CGPoint(x: zero.x + size * 0.5, y: zero.y - size * 0.3))
        arrow.addLine(to: CGPoint(x: zero.x + size * 0.95, y: zero.y))
        arrow.addLine(to: CGPoint(x: zero.x + size * 0.5, y: zero.y + size * 0.3))
        arrow.closeSubpath()
        context.fill(arrow, with: .color(ink))
    }
}

// MARK: - Disc

/// The raised disc the pointer sits on: the same glossy cream, lifted off the face
/// by a short, soft shadow, its rounded edge catching the light along the top.
/// It's round, so turning it changes nothing you can see; the pointer shows the turn.
private struct CenterDisc: View {
    var body: some View {
        GeometryReader { proxy in
            let d = min(proxy.size.width, proxy.size.height)
            let k = d / 360
            Circle()
                .fill(
                    RadialGradient(
                        stops: [
                            .init(color: Palette.timerFaceLight, location: 0),
                            .init(color: Palette.timerDisc, location: 0.7),
                            .init(color: Palette.timerFaceEdge, location: 1),
                        ],
                        center: UnitPoint(x: 0.42, y: 0.3), startRadius: 0, endRadius: d * TimerGeometry.discRadius * 0.8
                    )
                )
                .overlay {
                    // The rounded edge: a soft highlight just inside it, along the top.
                    Circle()
                        .inset(by: 2 * k)
                        .stroke(
                            LinearGradient(colors: [.white.opacity(0.75), .white.opacity(0.15), .white.opacity(0)],
                                           startPoint: .top, endPoint: .bottom),
                            lineWidth: 2.5 * k
                        )
                        .blur(radius: k)
                }
                .plasticGrain(0.014)
                .shadow(color: Palette.timerShade.opacity(0.18), radius: 3.5 * k, x: k, y: 3 * k)
                .frame(width: d * TimerGeometry.discRadius * 2, height: d * TimerGeometry.discRadius * 2)
                .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
    }
}

// MARK: - Pointer

/// The pointer: a smooth, rounded wedge of glossy cream plastic, narrow at its
/// round tip and full at its round end. Its outline turns; its light doesn't: a
/// long soft sheen lies along it on the side toward the light, its far edges roll
/// into shade, and it casts its shadow down and to the right.
private struct Pointer: View {
    let rotation: Double

    var body: some View {
        let shape = PointerShape(rotation: rotation)
        GeometryReader { proxy in
            let d = min(proxy.size.width, proxy.size.height)
            let k = d / 360
            ZStack {
                shape.fill(
                    RadialGradient(
                        stops: [
                            .init(color: Palette.timerFaceLight.mix(with: .white, by: 0.3), location: 0),
                            .init(color: Palette.timerKnob, location: 0.6),
                            .init(color: Palette.timerKnob.mix(with: Palette.timerShade, by: 0.18), location: 1),
                        ],
                        center: along(-0.05, nudge: CGPoint(x: -0.08, y: -0.1)),
                        startRadius: 0, endRadius: d * 0.38
                    )
                )
                // The far edges roll away from the light.
                Color.clear
                    .innerShadow(shape, color: Palette.timerShade.opacity(0.24), radius: 3 * k, x: -1.5 * k, y: -3 * k)
                // The sheen: long and soft, lying along the pointer, fixed to the light.
                Ellipse()
                    .fill(EllipticalGradient(colors: [.white.opacity(0.8), .white.opacity(0.28), .white.opacity(0)],
                                             center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5))
                    .frame(width: d * 0.11, height: d * 0.40)
                    .rotationEffect(.radians(rotation))
                    .position(sheenCenter(in: proxy.size, d: d))
                    .blur(radius: 6 * k)
                    .clipShape(shape)
                // The molded edge catches the light only on the side facing it, inside the outline.
                shape
                    .stroke(LinearGradient(colors: [.white.opacity(0.7), .white.opacity(0)],
                                           startPoint: .topLeading, endPoint: UnitPoint(x: 0.6, y: 0.6)),
                            lineWidth: 2 * max(k, 0.6))
                    .clipShape(shape)
            }
            .drawingGroup()
            .shadow(color: Palette.timerShade.opacity(0.25), radius: 1.2 * k, x: 0.6 * k, y: 1.5 * k)
            .shadow(color: Palette.timerShade.opacity(0.28), radius: 6 * k, x: 3 * k, y: 7 * k)
        }
    }

    /// A point `y` along the pointer's axis (radius 1 = the face's edge), turned
    /// with it, plus a fixed `nudge`, as a unit point of the dial's square.
    private func along(_ y: CGFloat, nudge: CGPoint = .zero) -> UnitPoint {
        UnitPoint(x: 0.5 + (-sin(rotation) * y + nudge.x) / 2, y: 0.5 + (cos(rotation) * y + nudge.y) / 2)
    }

    /// The sheen sits on the pointer's upper middle, shifted toward the light.
    private func sheenCenter(in size: CGSize, d: CGFloat) -> CGPoint {
        let r = d / 2
        let y: CGFloat = -0.12
        return CGPoint(x: size.width / 2 - sin(rotation) * y * r - 0.045 * r,
                       y: size.height / 2 + cos(rotation) * y * r - 0.03 * r)
    }
}

/// The pointer's outline, in the face's space (radius 1 = the face's edge): two
/// circles, a small one at the tip and a large one at the end, joined by their
/// tangents, turned by `rotation`.
private struct PointerShape: Shape {
    var rotation: Double

    var animatableData: Double {
        get { rotation }
        set { rotation = newValue }
    }

    static let tip: CGFloat = -0.70
    static let tipRadius: CGFloat = 0.075
    static let end: CGFloat = 0.40
    static let endRadius: CGFloat = 0.25

    func path(in rect: CGRect) -> Path {
        let r = min(rect.width, rect.height) / 2
        // The sides lean out by `a` from vertical; each side's outward normal is
        // (±cos a, -sin a) on both circles.
        let a = asin((Self.endRadius - Self.tipRadius) / (Self.end - Self.tip))
        let right = -a                 // the right side's normal, as an angle (y down)
        let left = CGFloat.pi + a      // the left side's normal
        var p = Path()
        p.addArc(center: CGPoint(x: 0, y: Self.tip), radius: Self.tipRadius,
                 startAngle: .radians(left), endAngle: .radians(right + 2 * .pi), clockwise: false)
        p.addArc(center: CGPoint(x: 0, y: Self.end), radius: Self.endRadius,
                 startAngle: .radians(right), endAngle: .radians(left), clockwise: false)
        p.closeSubpath()
        let transform = CGAffineTransform(translationX: rect.midX, y: rect.midY)
            .rotated(by: rotation)
            .scaledBy(x: r, y: r)
        return p.applying(transform)
    }
}

#Preview {
    VStack(spacing: 30) {
        TimerDial(hours: 16).frame(width: 360)
        TimerDial(hours: 6.5).frame(width: 160)
    }
    .padding()
    .background(PlasticSurface())
}
