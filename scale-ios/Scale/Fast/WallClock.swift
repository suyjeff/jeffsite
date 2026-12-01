import SwiftUI

/// The wall clock on Fast home, after the owner's Junghans reference and printed
/// to match the timer below it: a warm white face in a polished chrome bezel
/// with a raised lip, green ticks and rounded numerals, two slender dark hands,
/// and a red-orange seconds hand that ticks once a second. A 12- or 24-hour dial
/// (set in the menu).
///
/// A running fast shades the face (owner): the stretch already done a faint teal,
/// the stretch still to go a step darker, the rest plain white. When a fast
/// starts, the shading sweeps round from the hour hand (`reveal`).
struct WallClock: View {
    let now: Date
    let fast: FastEntry?
    let is24Hour: Bool
    /// 0…1: how far round the fast's shading has swept in.
    var reveal: Double = 1
    /// The sweep steps with the wind-up's ticks; a fast ending retracts smoothly.
    var revealSteps = true
    /// The shading's opacity: Reduce Motion fades it out instead of retracting it.
    var shading: Double = 1

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Seconds since the clock appeared, plus the second it appeared on: only ever
    /// counts up, so the seconds hand never spins back at the top of the minute.
    var secondsTick: Int

    var body: some View {
        GeometryReader { proxy in
            let d = min(proxy.size.width, proxy.size.height)
            // A slim chrome ring, as on the reference (owner, round 6).
            let bezel = d * 0.042
            let face = d - bezel * 2
            ZStack {
                ChromeBezel(width: bezel)
                ClockFace(
                    // The face only changes by the minute; the hands move every second.
                    minute: Calendar.current.dateInterval(of: .minute, for: now)?.start ?? now,
                    fast: fast, is24Hour: is24Hour, reveal: reveal, steps: revealSteps, shading: shading
                )
                // Switching 12 / 24 hours crossfades the print instead of reprinting it.
                .id(is24Hour)
                .transition(.opacity)
                .frame(width: face, height: face)
                // The face sits down inside the lip, which shades its edge.
                .innerShadow(Circle(), color: .black.opacity(0.35), radius: d * 0.012, y: d * 0.008)
                Hands(now: now, is24Hour: is24Hour, radius: face / 2)
                    // …and the hour hand turns to its place on the new dial.
                    .animation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0), value: is24Hour)
                TickingSecondsHand(tick: secondsTick, radius: face / 2)
                CenterCap(radius: face / 2)
            }
            .frame(width: d, height: d)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(Motion.easeOut(0.2), value: is24Hour)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement()
        .accessibilityLabel("Clock")
        .accessibilityValue(accessibilityValue)
    }

    private var accessibilityValue: String {
        var parts = [now.formatted(date: .omitted, time: .shortened)]
        if let fast, fast.end == nil {
            parts.append("Fasting: \(DurationFormat.spoken(fast.elapsed(at: now))) done, \(DurationFormat.spoken(fast.plannedEnd.timeIntervalSince(now))) to go")
        }
        return parts.joined(separator: ". ")
    }
}

/// The red-orange hand, stepping once a second with a quartz tick. Only a real
/// one-second step animates: after the clock has been out of sight (another tab,
/// the background) it jumps to the time instead of spinning round to catch up.
private struct TickingSecondsHand: View {
    let tick: Int
    let radius: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown: Int?

    var body: some View {
        SecondsHand(radius: radius)
            .rotationEffect(.degrees(Double(shown ?? tick) * 6))
            .onChange(of: tick, initial: true) { old, new in
                if !reduceMotion, shown != nil, (1...2).contains(new - old) {
                    // A quick step that lands with a tiny overshoot.
                    withAnimation(.spring(duration: 0.18, bounce: 0.3)) { shown = new }
                } else {
                    shown = new
                }
            }
    }
}

// MARK: - Bezel

/// Polished chrome, not brushed aluminum. A mirror-polished ring reflects the
/// room by the direction its surface faces: its outer slope shows the bright
/// room above, its inner slope shows it upside down, and a sharp dark horizon
/// band runs between them. Its profile is rounded, a raised lip, darker at both
/// edges with a specular line along the crown.
private struct ChromeBezel: View {
    let width: CGFloat

    /// What the chrome reflects, top to bottom: a bright, white room with one thin,
    /// soft horizon. Mostly light, so it reads polished, not dark or brushed.
    private static let room = Gradient(stops: [
        .init(color: Color(white: 1.00), location: 0),
        .init(color: Color(white: 0.95), location: 0.36),
        .init(color: Color(white: 0.62), location: 0.48),
        .init(color: Color(white: 0.82), location: 0.53),
        .init(color: Color(white: 0.97), location: 0.78),
        .init(color: Color(white: 0.90), location: 1),
    ])

    var body: some View {
        ZStack {
            ZStack {
                Circle().fill(LinearGradient(gradient: Self.room, startPoint: .top, endPoint: .bottom))
                // The inner slope faces back toward the center: the room, upside down.
                Circle()
                    .inset(by: width * 0.5)
                    .fill(LinearGradient(gradient: Self.room, startPoint: .bottom, endPoint: .top))
            }
            .overlay {
                // The rounded profile: falling off toward the inner and outer edges.
                    GeometryReader { proxy in
                        let r = min(proxy.size.width, proxy.size.height) / 2
                        let inner = (r - width) / r
                        Circle().fill(
                            RadialGradient(
                                stops: [
                                    .init(color: .black.opacity(0.16), location: inner),
                                    .init(color: .black.opacity(0), location: inner + (1 - inner) * 0.35),
                                    .init(color: .black.opacity(0), location: inner + (1 - inner) * 0.7),
                                    .init(color: .black.opacity(0.2), location: 1),
                                ],
                                center: .center, startRadius: 0, endRadius: r
                            )
                        )
                    }
                }
            // The crown's specular line, brightest where it faces the light.
            Circle()
                .inset(by: width * 0.5)
                .stroke(
                    // Bright at the upper left (with the glint) and lower right.
                    AngularGradient(colors: [.white, .white.opacity(0.3), .white, .white.opacity(0.25), .white],
                                    center: .center, angle: .degrees(50)),
                    lineWidth: max(width * 0.12, 1)
                )
            // A glint: the key light caught on the upper left of the ring.
            Circle()
                .inset(by: width * 0.5)
                .trim(from: 0.56, to: 0.70)
                .stroke(.white, style: StrokeStyle(lineWidth: width * 0.5, lineCap: .round))
                .blur(radius: width * 0.25)
            Circle().strokeBorder(.white.opacity(0.85), lineWidth: 0.8)
            Circle().inset(by: width - 0.5).stroke(.black.opacity(0.28), lineWidth: 0.8)
        }
        .compositingGroup()
        // Cast away from the light, down and a little to the right, like the hands'.
        .shadow(color: .black.opacity(0.22), radius: 1, x: 0.36, y: 1)
        .shadow(color: .black.opacity(0.18), radius: 9, x: 2.5, y: 7)
    }
}

// MARK: - Face

/// The face: the fast's shading, then ticks and numerals printed like the timer's.
private struct ClockFace: View, Animatable {
    let minute: Date
    let fast: FastEntry?
    let is24Hour: Bool
    var reveal: Double
    let steps: Bool
    var shading: Double

    nonisolated var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(reveal, shading) }
        set {
            reveal = newValue.first
            shading = newValue.second
        }
    }

    var body: some View {
        Canvas { context, size in
            let r = min(size.width, size.height) / 2
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let face = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
            context.fill(face, with: .radialGradient(
                Gradient(colors: [Palette.clockFace.mix(with: .white, by: 0.5), Palette.clockFace]),
                center: CGPoint(x: c.x - r * 0.3, y: c.y - r * 0.4), startRadius: 0, endRadius: r * 1.4
            ))

            if let fast, fast.end == nil {
                // Both shades meet at the hour hand. Within one turn of the dial, the
                // time still to go comes first; what's done fills whatever is left.
                let span: TimeInterval = (is24Hour ? 24 : 12) * 3600 - 60
                let edge = min(minute, fast.plannedEnd)
                let leftEnd = min(fast.plannedEnd, edge.addingTimeInterval(span))
                let doneStart = max(fast.start, edge.addingTimeInterval(-(span - leftEnd.timeIntervalSince(edge))))
                // Sweeping in, both shades grow out from the hand, a step per wind-up tick.
                let p = steps ? FeedbackTuning.windUpProgress(at: reveal) : reveal
                let shownLeftEnd = edge.addingTimeInterval(leftEnd.timeIntervalSince(edge) * p)
                let shownDoneStart = edge.addingTimeInterval(-edge.timeIntervalSince(doneStart) * p)
                var shade = context
                shade.opacity = shading
                wedge(&shade, c, r, from: shownDoneStart, to: edge, Palette.fastDone)
                wedge(&shade, c, r, from: edge, to: shownLeftEnd, Palette.fastLeft)
                // A fine teal arc along the rim marks the fast's extent, so it reads
                // even where the faint shades sit close to white.
                if shownLeftEnd > shownDoneStart {
                    var rim = Path()
                    rim.addArc(center: c, radius: r - 1.5, startAngle: angle(of: shownDoneStart), endAngle: angle(of: shownLeftEnd), clockwise: false)
                    shade.stroke(rim, with: .color(Palette.teal.opacity(0.7)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                }
            }

            let s = r / 150
            let ink = Palette.timerInk
            let marks = is24Hour ? 24 : 12
            let minor = is24Hour ? 96 : 60  // quarter hours on a 24-hour dial, minutes on 12
            var fine = Path(), bold = Path()
            for i in 0..<minor {
                let a = Double(i) / Double(minor) * 2 * .pi
                let isHour = i.isMultiple(of: minor / marks)
                let inner = r * (isHour ? 0.85 : 0.91)
                let p0 = CGPoint(x: c.x + sin(a) * inner, y: c.y - cos(a) * inner)
                let p1 = CGPoint(x: c.x + sin(a) * r * 0.955, y: c.y - cos(a) * r * 0.955)
                if isHour { bold.move(to: p0); bold.addLine(to: p1) } else { fine.move(to: p0); fine.addLine(to: p1) }
            }
            context.stroke(fine, with: .color(ink.opacity(0.85)), style: StrokeStyle(lineWidth: max(1.0 * s, 0.7), lineCap: .round))
            context.stroke(bold, with: .color(ink), style: StrokeStyle(lineWidth: 2.6 * s, lineCap: .round))

            // The timer's rounded numerals, in its green.
            let font = Font.system(size: (is24Hour ? 17 : 22) * s, weight: .medium, design: .rounded)
            let step = is24Hour ? 2 : 1
            for hour in stride(from: step, through: marks, by: step) {
                let a = Double(hour) / Double(marks) * 2 * .pi
                let at = CGPoint(x: c.x + sin(a) * r * 0.70, y: c.y - cos(a) * r * 0.70)
                context.draw(context.resolve(Text(verbatim: "\(hour)").font(font).foregroundStyle(ink)), at: at, anchor: .center)
            }
        }
    }

    private func wedge(_ context: inout GraphicsContext, _ c: CGPoint, _ r: CGFloat, from: Date, to: Date, _ color: Color) {
        guard to > from else { return }
        var p = Path()
        p.move(to: c)
        p.addArc(center: c, radius: r, startAngle: angle(of: from), endAngle: angle(of: to), clockwise: false)
        p.closeSubpath()
        context.fill(p, with: .color(color))
    }

    /// The angle of a time on this dial, in the drawing's terms (0 = 3 o'clock).
    private func angle(of date: Date) -> Angle {
        .radians(ClockMath.fraction(of: date, is24Hour: is24Hour) * 2 * .pi - .pi / 2)
    }
}

nonisolated enum ClockMath {
    /// How far round the dial the hour hand is, 0…1 from the top.
    static func fraction(of date: Date, is24Hour: Bool, calendar: Calendar = .current) -> Double {
        let parts = calendar.dateComponents([.hour, .minute, .second], from: date)
        let hours = Double(parts.hour ?? 0) + Double(parts.minute ?? 0) / 60 + Double(parts.second ?? 0) / 3600
        let cycle = is24Hour ? 24.0 : 12.0
        return hours.truncatingRemainder(dividingBy: cycle) / cycle
    }

    static func minuteFraction(of date: Date, calendar: Calendar = .current) -> Double {
        let parts = calendar.dateComponents([.minute, .second], from: date)
        return (Double(parts.minute ?? 0) + Double(parts.second ?? 0) / 60) / 60
    }
}

// MARK: - Hands

/// Hour and minute hands: slim, tapered, dark satin metal with a fine grain, each
/// throwing a soft shadow down and to the right that grows with its height above
/// the face.
private struct Hands: View {
    let now: Date
    let is24Hour: Bool
    let radius: CGFloat

    var body: some View {
        let hour = ClockMath.fraction(of: now, is24Hour: is24Hour) * 360
        let minute = ClockMath.minuteFraction(of: now) * 360
        ZStack {
            HandShape(length: 0.56, tail: 0.10, width: 0.055)
                .fill(LinearGradient(colors: [Palette.clockHand.mix(with: .white, by: 0.12), Palette.clockHand], startPoint: .leading, endPoint: .trailing))
                .plasticGrain(0.05)
                .rotationEffect(.degrees(hour))
                .shadow(color: .black.opacity(0.28), radius: radius * 0.012, x: radius * 0.012, y: radius * 0.024)
            HandShape(length: 0.86, tail: 0.12, width: 0.038)
                .fill(LinearGradient(colors: [Palette.clockHand.mix(with: .white, by: 0.12), Palette.clockHand], startPoint: .leading, endPoint: .trailing))
                .plasticGrain(0.05)
                .rotationEffect(.degrees(minute))
                .shadow(color: .black.opacity(0.26), radius: radius * 0.016, x: radius * 0.016, y: radius * 0.032)
        }
        .frame(width: radius * 2, height: radius * 2)
        .accessibilityHidden(true)
    }
}

/// The red-orange seconds hand: a fine needle with a round counterweight, highest
/// above the face, so its shadow falls furthest.
private struct SecondsHand: View {
    let radius: CGFloat

    var body: some View {
        ZStack {
            Capsule()
                .fill(Palette.signal)
                .frame(width: max(radius * 0.014, 1.4), height: radius * 1.10)
                // The tip reaches into the minute track.
                .offset(y: -radius * 0.385)
            Circle()
                .fill(Palette.signal)
                .frame(width: radius * 0.085, height: radius * 0.085)
                .offset(y: radius * 0.17)
        }
        .frame(width: radius * 2, height: radius * 2)
        .shadow(color: .black.opacity(0.24), radius: radius * 0.016, x: radius * 0.022, y: radius * 0.04)
        .accessibilityHidden(true)
    }
}

/// The cap over the pivot: red-orange, the seconds hand's own hub, with a gloss.
private struct CenterCap: View {
    let radius: CGFloat

    var body: some View {
        Circle()
            .fill(
                RadialGradient(colors: [Palette.signal.mix(with: .white, by: 0.45), Palette.signal],
                               center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: radius * 0.05)
            )
            .frame(width: radius * 0.09, height: radius * 0.09)
            .shadow(color: .black.opacity(0.3), radius: radius * 0.01, x: radius * 0.01, y: radius * 0.02)
            .accessibilityHidden(true)
    }
}

/// A hand pointing up from the center: a short tail behind the pivot, tapering to
/// a fine tip. Sizes are fractions of the frame's radius.
private struct HandShape: Shape {
    let length: CGFloat
    let tail: CGFloat
    let width: CGFloat

    func path(in rect: CGRect) -> Path {
        let r = min(rect.width, rect.height) / 2
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let w = width * r / 2
        var p = Path()
        p.move(to: CGPoint(x: c.x - w, y: c.y + tail * r))
        p.addLine(to: CGPoint(x: c.x - w * 0.55, y: c.y - length * r))
        p.addQuadCurve(to: CGPoint(x: c.x + w * 0.55, y: c.y - length * r), control: CGPoint(x: c.x, y: c.y - length * r - w))
        p.addLine(to: CGPoint(x: c.x + w, y: c.y + tail * r))
        p.closeSubpath()
        return p
    }
}

#Preview {
    WallClock(now: .now, fast: FastStore.preview.active, is24Hour: false, secondsTick: 12)
        .frame(width: 300)
        .padding()
        .background(Palette.plastic)
}
