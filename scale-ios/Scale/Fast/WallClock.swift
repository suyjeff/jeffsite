import SwiftUI

/// The wall clock on Fast home, after the owner's reference: a white face in a
/// chrome trim, slim numerals, fine minute ticks, two slender dark hands on a
/// cream center cap. A 12- or 24-hour dial (set in the menu).
///
/// A running fast shades the face (owner): the stretch already done a faint teal,
/// the stretch still to go a step darker, the rest plain white.
struct WallClock: View {
    let now: Date
    let fast: FastEntry?
    let is24Hour: Bool

    var body: some View {
        GeometryReader { proxy in
            let d = min(proxy.size.width, proxy.size.height)
            let trim = d * 0.04
            ZStack {
                ChromeTrim(width: trim)
                // The face only changes by the minute; the hands move every second.
                ClockFace(now: Calendar.current.dateInterval(of: .minute, for: now)?.start ?? now,
                          fast: fast, is24Hour: is24Hour)
                    .padding(trim)
                Hands(now: now, is24Hour: is24Hour, radius: d / 2 - trim)
            }
            .frame(width: d, height: d)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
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

/// Polished chrome ring: bright where it faces the light at the top left, dark
/// where it turns away, with a fine dark line at each edge.
private struct ChromeTrim: View {
    let width: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    AngularGradient(
                        stops: [
                            .init(color: Color(white: 0.96), location: 0.00),
                            .init(color: Color(white: 0.62), location: 0.12),
                            .init(color: Color(white: 0.86), location: 0.30),
                            .init(color: Color(white: 0.50), location: 0.50),
                            .init(color: Color(white: 0.80), location: 0.68),
                            .init(color: Color(white: 0.99), location: 0.86),
                            .init(color: Color(white: 0.96), location: 1.00),
                        ],
                        center: .center, angle: .degrees(-120)
                    )
                )
            Circle().strokeBorder(.black.opacity(0.28), lineWidth: 0.6)
            Circle().strokeBorder(.black.opacity(0.22), lineWidth: 0.6).padding(width - 0.3)
            // A thin specular line along the ring's crown.
            Circle()
                .strokeBorder(
                    LinearGradient(colors: [.white.opacity(0.95), .white.opacity(0)], startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: 0.8
                )
                .padding(width * 0.35)
        }
        .shadow(color: .black.opacity(0.22), radius: 1, x: 0, y: 1)
        .shadow(color: .black.opacity(0.16), radius: 10, x: 0, y: 8)
    }
}

/// The face: the fast's shading, ticks and numerals. Static between minutes.
private struct ClockFace: View {
    let now: Date
    let fast: FastEntry?
    let is24Hour: Bool

    var body: some View {
        Canvas { context, size in
            let r = min(size.width, size.height) / 2
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let face = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
            context.fill(face, with: .color(Palette.clockFace))

            if let fast, fast.end == nil {
                // Both shades meet at the hour hand. Within one turn of the dial, the
                // time still to go comes first; what's done fills whatever is left.
                let span: TimeInterval = (is24Hour ? 24 : 12) * 3600 - 60
                let edge = min(now, fast.plannedEnd)
                let leftEnd = min(fast.plannedEnd, edge.addingTimeInterval(span))
                let doneStart = max(fast.start, edge.addingTimeInterval(-(span - leftEnd.timeIntervalSince(edge))))
                wedge(&context, c, r, from: doneStart, to: edge, Palette.fastDone)
                wedge(&context, c, r, from: edge, to: leftEnd, Palette.fastLeft)
                // A fine teal arc along the rim marks the fast's extent, so it reads
                // even where the faint shades sit close to white.
                if leftEnd > doneStart {
                    var rim = Path()
                    rim.addArc(center: c, radius: r - 1.5, startAngle: angle(of: doneStart), endAngle: angle(of: leftEnd), clockwise: false)
                    context.stroke(rim, with: .color(Palette.teal.opacity(0.7)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                }
            }

            // The trim's shadow on the face, and a cool falloff toward the edge.
            context.fill(face, with: .radialGradient(
                Gradient(stops: [.init(color: .clear, location: 0.82), .init(color: .black.opacity(0.06), location: 1)]),
                center: c, startRadius: 0, endRadius: r
            ))

            let s = r / 150
            let marks = is24Hour ? 24 : 12
            let minor = is24Hour ? 96 : 60  // quarter hours on a 24-hour dial, minutes on 12
            var fine = Path(), bold = Path()
            for i in 0..<minor {
                let a = Double(i) / Double(minor) * 2 * .pi
                let isHour = i.isMultiple(of: minor / marks)
                let inner = r * (isHour ? 0.84 : 0.905)
                let p0 = CGPoint(x: c.x + sin(a) * inner, y: c.y - cos(a) * inner)
                let p1 = CGPoint(x: c.x + sin(a) * r * 0.955, y: c.y - cos(a) * r * 0.955)
                if isHour { bold.move(to: p0); bold.addLine(to: p1) } else { fine.move(to: p0); fine.addLine(to: p1) }
            }
            context.stroke(fine, with: .color(Palette.ink.opacity(0.75)), lineWidth: 1.0 * s)
            context.stroke(bold, with: .color(Palette.ink), lineWidth: 2.4 * s)

            let font = Font.system(size: (is24Hour ? 17 : 22) * s, weight: .regular).width(.condensed)
            let step = is24Hour ? 2 : 1
            for hour in stride(from: step, through: marks, by: step) {
                let a = Double(hour) / Double(marks) * 2 * .pi
                let at = CGPoint(x: c.x + sin(a) * r * 0.70, y: c.y - cos(a) * r * 0.70)
                context.draw(context.resolve(Text(verbatim: "\(hour)").font(font).foregroundStyle(Palette.ink)), at: at, anchor: .center)
            }
        }
        .plasticGrain(0.015)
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
        let parts = calendar.dateComponents([.hour, .minute, .second, .nanosecond], from: date)
        let hours = Double(parts.hour ?? 0) + Double(parts.minute ?? 0) / 60
            + (Double(parts.second ?? 0) + Double(parts.nanosecond ?? 0) / 1e9) / 3600
        let cycle = is24Hour ? 24.0 : 12.0
        return hours.truncatingRemainder(dividingBy: cycle) / cycle
    }

    static func minuteFraction(of date: Date, calendar: Calendar = .current) -> Double {
        let parts = calendar.dateComponents([.minute, .second], from: date)
        return (Double(parts.minute ?? 0) + Double(parts.second ?? 0) / 60) / 60
    }
}

/// Hour and minute hands: slim, tapered, dark satin metal with a fine grain, each
/// throwing a soft shadow down and to the right that grows with its height above
/// the face. A cream cap holds them.
private struct Hands: View {
    let now: Date
    let is24Hour: Bool
    let radius: CGFloat

    var body: some View {
        let hour = ClockMath.fraction(of: now, is24Hour: is24Hour) * 360
        let minute = ClockMath.minuteFraction(of: now) * 360
        ZStack {
            HandShape(length: 0.56, tail: 0.10, width: 0.052)
                .fill(Palette.clockHand.gradient)
                .plasticGrain(0.05)
                .rotationEffect(.degrees(hour))
                .shadow(color: .black.opacity(0.28), radius: radius * 0.012, x: radius * 0.012, y: radius * 0.024)
            HandShape(length: 0.86, tail: 0.12, width: 0.036)
                .fill(Palette.clockHand.gradient)
                .plasticGrain(0.05)
                .rotationEffect(.degrees(minute))
                .shadow(color: .black.opacity(0.26), radius: radius * 0.016, x: radius * 0.016, y: radius * 0.032)
            Circle()
                .fill(
                    RadialGradient(colors: [Palette.timerCream.mix(with: .white, by: 0.5), Palette.timerCream, Palette.timerPlate],
                                   center: UnitPoint(x: 0.38, y: 0.32), startRadius: 0, endRadius: radius * 0.07)
                )
                .frame(width: radius * 0.13, height: radius * 0.13)
                .shadow(color: .black.opacity(0.3), radius: radius * 0.012, x: radius * 0.01, y: radius * 0.02)
        }
        .frame(width: radius * 2, height: radius * 2)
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
        p.addLine(to: CGPoint(x: c.x + w * 0.55, y: c.y - length * r))
        p.addLine(to: CGPoint(x: c.x + w, y: c.y + tail * r))
        p.closeSubpath()
        return p
    }
}

#Preview {
    WallClock(now: .now, fast: FastStore.preview.active, is24Hour: false)
        .frame(width: 300)
        .padding()
        .background(Palette.body)
}
