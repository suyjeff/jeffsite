import SwiftUI

/// The fasting timer, after the owner's kitchen timer: a cream face printed 0–24
/// hours in green, which never moves; a raised disc in its middle; and on the
/// disc a long fin of a knob whose tip points at the time set. Only the disc and
/// knob turn (owner, round 5). As a fast runs, the knob turns back toward 0, the
/// way a wind-up timer runs down.
nonisolated enum TimerGeometry {
    static let degreesPerHour = 15.0

    /// The knob's turn, clockwise from 0 at the top, with `hours` set.
    static func rotation(hours: Double) -> Double {
        hours * degreesPerHour * .pi / 180
    }

    // Proportions of the reference, as fractions of the face's radius.
    static let discRadius: CGFloat = 0.63
    static let tickInner: CGFloat = 0.645
    static let numeralRadius: CGFloat = 0.85
}

/// The whole timer. Shared by the fast sheet, where it turns, and Fast home,
/// where it reads only.
struct TimerDial: View {
    /// Hours the knob points at, continuous.
    let hours: Double
    /// False while the turning part is away on its flight to Fast home.
    var showsRotor = true

    var body: some View {
        GeometryReader { proxy in
            // Every shadow scales with the timer (340 pt is the reference), so the
            // small timer on Fast home is lit like the big one and the flight lands
            // without its shadows jumping.
            let k = min(proxy.size.width, proxy.size.height) / 340
            ZStack {
                TimerFace()
                    .shadow(color: Palette.timerShade.opacity(0.22), radius: k, x: 0.36 * k, y: k)
                    .shadow(color: Palette.timerShade.opacity(0.20), radius: 12 * k, x: 3.6 * k, y: 10 * k)
                TimerRotor(hours: hours)
                    .opacity(showsRotor ? 1 : 0)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

/// The part that turns: the raised disc and the knob. Drawn on its own for the
/// flight from the sheet to Fast home.
struct TimerRotor: View {
    let hours: Double

    var body: some View {
        ZStack {
            CenterDisc()
                .scaleEffect(TimerGeometry.discRadius)
            Knob(rotation: TimerGeometry.rotation(hours: hours))
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

// MARK: - Face

/// The fixed, printed face: cream plastic lit from above, a rim that catches the
/// light, ticks every quarter hour on a ring just outside the disc, and upright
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
        let cream = Palette.timerCream

        // Glossy cream, brightest where the light lands (upper left), falling off below.
        context.fill(face, with: .radialGradient(
            Gradient(stops: [
                .init(color: cream.mix(with: .white, by: 0.42), location: 0),
                .init(color: cream.mix(with: .white, by: 0.12), location: 0.45),
                .init(color: cream, location: 0.8),
                .init(color: cream.mix(with: Palette.timerShade, by: 0.1), location: 1),
            ]),
            center: CGPoint(x: c.x - r * 0.25, y: c.y - r * 0.35), startRadius: 0, endRadius: r * 1.45
        ))
        // The rim rolls over: lit along the top left, shaded along the bottom right.
        context.stroke(
            Path(ellipseIn: CGRect(x: c.x - r + 0.8, y: c.y - r + 0.8, width: 2 * r - 1.6, height: 2 * r - 1.6)),
            with: .linearGradient(
                Gradient(colors: [.white.opacity(0.95), .white.opacity(0), Palette.timerShade.opacity(0.25)]),
                startPoint: CGPoint(x: c.x - r * 0.7, y: c.y - r * 0.7),
                endPoint: CGPoint(x: c.x + r * 0.7, y: c.y + r * 0.7)
            ),
            lineWidth: 1.6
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
                majors.addLine(to: point(degrees, r * 0.735))
            } else if quarter.isMultiple(of: 4) {
                hours.move(to: point(degrees, inner))
                hours.addLine(to: point(degrees, r * 0.71))
            } else if r > 90 {
                // Quarter hours only where there's room to tell them apart.
                quarters.move(to: point(degrees, inner))
                quarters.addLine(to: point(degrees, r * 0.685))
            }
        }
        let ink = Palette.timerInk
        context.stroke(quarters, with: .color(ink.opacity(0.85)), lineWidth: max(1.0 * s, 0.6))
        context.stroke(hours, with: .color(ink), lineWidth: max(1.8 * s, 0.9))
        context.stroke(majors, with: .color(ink), lineWidth: max(2.6 * s, 1.2))

        // Never smaller than legible print, even on Fast home's small timer.
        let size = max(18 * s, 8.5)
        let font = Font.system(size: size, weight: .medium, design: .rounded)
        for hour in stride(from: 0, to: 24, by: 2) {
            let at = point(Double(hour) * TimerGeometry.degreesPerHour, r * TimerGeometry.numeralRadius)
            context.draw(context.resolve(Text(verbatim: "\(hour)").font(font).foregroundStyle(ink)), at: at, anchor: .center)
        }
        // "0 ▶": the way the knob is turned to set it.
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

/// The raised disc the knob sits on: a slightly lighter cream, lifted off the face
/// by a short warm shadow, with a molded edge lit at the top left. It's round, so
/// turning it changes nothing you can see; the knob shows the turn.
private struct CenterDisc: View {
    var body: some View {
        GeometryReader { proxy in
            let d = min(proxy.size.width, proxy.size.height) / TimerGeometry.discRadius
            disc
                .shadow(color: Palette.timerShade.opacity(0.32), radius: d * 0.009, x: d * 0.0032, y: d * 0.009)
        }
    }

    private var disc: some View {
        Circle()
            .fill(
                LinearGradient(
                    colors: [
                        Palette.timerDisc.mix(with: .white, by: 0.35),
                        Palette.timerDisc,
                        Palette.timerDisc.mix(with: Palette.timerShade, by: 0.06),
                    ],
                    startPoint: .top, endPoint: .bottom
                )
            )
            .overlay {
                Circle()
                    .inset(by: 0.75)
                    .stroke(
                        LinearGradient(
                            stops: [
                                .init(color: .white.opacity(0.95), location: 0),
                                .init(color: .white.opacity(0), location: 0.45),
                                .init(color: Palette.timerShade.opacity(0), location: 0.6),
                                .init(color: Palette.timerShade.opacity(0.3), location: 1),
                            ],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.5
                    )
            }
    }
}

// MARK: - Knob

/// The fin: narrow at its tip, swelling down to a round end beyond the center.
/// Its outline turns; its light doesn't. Along its upper length a raised spine
/// splits it into two faces, one turned toward the light and one away, which trade
/// places as it turns. The gloss and the shadow stay fixed to the light.
private struct Knob: View {
    let rotation: Double

    /// The key light, toward the upper left.
    private static let light = CGVector(dx: -0.34, dy: -0.94)

    var body: some View {
        let outline = KnobShape(rotation: rotation, part: .outline)
        GeometryReader { proxy in
            let d = min(proxy.size.width, proxy.size.height)
            ZStack {
                outline.fill(
                    LinearGradient(
                        colors: [
                            Palette.timerKnob.mix(with: .white, by: 0.4),
                            Palette.timerKnob,
                            Palette.timerKnob.mix(with: Palette.timerShade, by: 0.14),
                        ],
                        startPoint: .top, endPoint: .bottom
                    )
                )
                // The two faces either side of the spine, softly divided, fading out
                // along the fin where the spine settles into it.
                ZStack {
                    KnobShape(rotation: rotation, part: .face(-1)).fill(faceFill(-1))
                    KnobShape(rotation: rotation, part: .face(1)).fill(faceFill(1))
                }
                .blur(radius: d * 0.008)
                .clipShape(outline)
                // The spine: a lit edge on the side facing the light, a soft crease on the other.
                ZStack {
                    KnobShape(rotation: rotation, part: .spine(-1))
                        .stroke(edgeTone(-1), style: StrokeStyle(lineWidth: max(d * 0.005, 1), lineCap: .round))
                    KnobShape(rotation: rotation, part: .spine(1))
                        .stroke(edgeTone(1), style: StrokeStyle(lineWidth: max(d * 0.005, 1), lineCap: .round))
                }
                .blur(radius: d * 0.0022)
                .clipShape(outline)
                // The gloss: a bright spot where the light hits the spine, fixed to the light.
                outline.fill(
                    RadialGradient(
                        colors: [.white.opacity(0.85), .white.opacity(0)],
                        center: sheenCenter, startRadius: 0, endRadius: d * 0.1
                    )
                )
                // The molded edge: lit along the top, rolling into shade underneath.
                outline.stroke(
                    LinearGradient(
                        colors: [.white.opacity(0.85), .white.opacity(0.1), Palette.timerShade.opacity(0.35)],
                        startPoint: .top, endPoint: .bottom
                    ),
                    lineWidth: max(d * 0.0035, 0.8)
                )
            }
            // Everything is inside the square; flattening it also caches the blurs.
            .drawingGroup()
            // Cast down and to the right, away from the light, onto the disc, in
            // proportion to the timer's size.
            .shadow(color: Palette.timerShade.opacity(0.30), radius: d * 0.003, x: d * 0.0015, y: d * 0.0045)
            .shadow(color: Palette.timerShade.opacity(0.30), radius: d * 0.018, x: d * 0.012, y: d * 0.024)
        }
    }

    /// A point `y` along the fin's axis (radius 1 = the face's edge), as a unit
    /// point of the dial's square.
    private func along(_ y: CGFloat) -> UnitPoint {
        UnitPoint(x: 0.5 - sin(rotation) * y / 2, y: 0.5 + cos(rotation) * y / 2)
    }

    private func faceFill(_ side: Double) -> LinearGradient {
        LinearGradient(
            colors: [faceTone(side), faceTone(side).opacity(0)],
            startPoint: along(KnobShape.spineEnd - 0.12),
            endPoint: along(KnobShape.spineEnd + 0.05)
        )
    }

    /// How a face of the fin, on `side` of the spine, is lit: its normal turned
    /// with the knob, against the light (-1…1).
    private func lit(_ side: Double) -> Double {
        side * cos(rotation) * Self.light.dx + side * sin(rotation) * Self.light.dy
    }

    private func faceTone(_ side: Double) -> Color {
        let l = lit(side)
        return l >= 0 ? .white.opacity(0.30 * l) : Palette.timerShade.opacity(0.16 * -l)
    }

    private func edgeTone(_ side: Double) -> Color {
        lit(side) >= 0 ? .white.opacity(0.9) : Palette.timerShade.opacity(0.24)
    }

    /// A third of the way down the spine, nudged toward the light; a unit point
    /// of the dial's square.
    private var sheenCenter: UnitPoint {
        let along: CGFloat = -0.28  // (0, along) on the knob, turned with it
        let x = -sin(rotation) * along
        let y = cos(rotation) * along
        return UnitPoint(x: 0.5 + (x - 0.05) / 2, y: 0.5 + (y - 0.05) / 2)
    }
}

/// The knob and its parts, in the face's space (radius 1 = the face's edge),
/// turned by `rotation`. From the reference: the tip just inside the numerals,
/// the round end as far below the center, the widest point well below it.
private struct KnobShape: Shape {
    enum Part {
        case outline
        /// The face on one side of the spine, over the upper part of the fin.
        case face(Double)
        /// One edge of the spine.
        case spine(Double)
    }

    var rotation: Double
    let part: Part

    var animatableData: Double {
        get { rotation }
        set { rotation = newValue }
    }

    static let tip: CGFloat = -0.775
    static let bulb: CGFloat = 0.505
    static let bulbRadius: CGFloat = 0.25
    /// The sides bow out past straight, like the molded fin.
    static let swell: CGFloat = 0.11
    /// The spine runs from the tip to here, widest about a third of the way down.
    static let spineEnd: CGFloat = 0.2
    static let spineWidth: CGFloat = 0.09

    func path(in rect: CGRect) -> Path {
        let r = min(rect.width, rect.height) / 2
        var p = Path()
        switch part {
        case .outline:
            p = Self.outline()
        case let .face(side):
            p.addRect(CGRect(x: side < 0 ? -0.5 : 0, y: Self.tip - 0.1, width: 0.5, height: Self.spineEnd + 0.15 - Self.tip))
        case let .spine(side):
            let steps = 20
            p.move(to: CGPoint(x: 0, y: Self.tip + 0.01))
            for i in 1...steps {
                let t = CGFloat(i) / CGFloat(steps)
                let y = Self.tip + (Self.spineEnd - Self.tip) * t
                // Widest a third of the way down, closing back into the fin at both ends.
                let w = Self.spineWidth * sin(.pi * pow(t, 0.631))
                p.addLine(to: CGPoint(x: CGFloat(side) * w, y: y))
            }
        }
        let transform = CGAffineTransform(translationX: rect.midX, y: rect.midY)
            .rotated(by: rotation)
            .scaledBy(x: r, y: r)
        return p.applying(transform)
    }

    private static func outline() -> Path {
        let distance = bulb - tip
        let theta = acos(bulbRadius / distance)
        // Where the sides meet the round end, as angles on it (y down from +x).
        let right = atan2(-cos(theta), sin(theta))
        let left = atan2(-cos(theta), -sin(theta)) + 2 * .pi
        func end(_ a: CGFloat) -> CGPoint {
            CGPoint(x: bulbRadius * cos(a), y: bulb + bulbRadius * sin(a))
        }
        /// A point `t` of the way down a straight side to `to`, pushed out by `bow`.
        /// At t = 0.67 with no bow it's on the round end's tangent: no shoulder.
        func side(_ to: CGPoint, _ t: CGFloat, _ bow: CGFloat) -> CGPoint {
            CGPoint(x: to.x * t + bow, y: tip + (to.y - tip) * t)
        }

        let rightStart = end(right)
        let leftEnd = end(left)
        var p = Path()
        // A tip rounded off, not a needle.
        p.move(to: CGPoint(x: -0.02, y: tip + 0.022))
        p.addQuadCurve(to: CGPoint(x: 0.02, y: tip + 0.022), control: CGPoint(x: 0, y: tip - 0.023))
        p.addCurve(to: rightStart, control1: side(rightStart, 0.33, swell), control2: side(rightStart, 0.67, 0))
        for i in 1...40 {
            p.addLine(to: end(right + (left - right) * CGFloat(i) / 40))
        }
        p.addCurve(to: CGPoint(x: -0.02, y: tip + 0.022), control1: side(leftEnd, 0.67, 0), control2: side(leftEnd, 0.33, -swell))
        p.closeSubpath()
        return p
    }
}

#Preview {
    VStack(spacing: 30) {
        TimerDial(hours: 16).frame(width: 340)
        TimerDial(hours: 6.5).frame(width: 126)
    }
    .padding()
    .background(PlasticSurface())
}
