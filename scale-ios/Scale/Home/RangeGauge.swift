import SwiftUI

/// Home's instrument (Figma 10:1129): a window in the housing whose viewport (well,
/// cover, red average line) never moves, over a ruler that slides and zooms so the
/// average sits under the line and low and high both fit, leaning with tilt.
///
/// A raised plastic lip rings the window and rolls out into the housing. A short,
/// tight swipe on the window turns the ruler a few units either way, clicking as
/// it passes each tick, and springs back when let go. Tapping a bead (or a value
/// in the ledger) turns the ruler to that reading and labels it until the next touch.
struct RangeGauge: View {
    let stats: WeightStats?
    let unit: WeightUnit
    let range: StatsRange
    /// Where the ruler rests when there is nothing in range (in `unit`).
    let restingWeight: Double
    /// The reading turned under the line and labeled, if any. Owned by Home, so a
    /// tap anywhere else can put it away.
    @Binding var focus: Readout?

    @State private var scrub: Double = 0
    @State private var scrubTicks: TickCrossings?
    @State private var scrubbedPastEnd = false
    /// The window's width, for the ruler's scale under the finger.
    @State private var wellWidth: CGFloat = 300
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let wellHeight: CGFloat = 196
    static let wellRadius: CGFloat = 23
    /// The raised lip around the well.
    static let lip: CGFloat = 7
    static var outerRadius: CGFloat { wellRadius + lip }
    static var height: CGFloat { wellHeight + lip * 2 }
    /// Numerals above the ruler line, ticks and markers below.
    static let lineFraction: CGFloat = 0.50

    var body: some View {
        let well = RoundedRectangle(cornerRadius: Self.wellRadius, style: .continuous)
        let target = Target(stats: stats, unit: unit, resting: restingWeight, focus: focus)

        ZStack {
            Lip()

            ZStack {
                // The printed face; the lip above shades its top.
                well.fill(Palette.wellFace)
                    .overlay {
                        LinearGradient(colors: [.black.opacity(0.12), .clear],
                                       startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.4))
                            .clipShape(well)
                    }
                    .plasticGrain(0.03)

                // The only moving layer. No bounce on re-framing (nothing pushed it);
                // a unit change swaps it in place instead of whipping ~90 units across.
                TiltShift(distance: 5) {
                    RulerFace(
                        center: target.center + scrub,
                        logSpread: log(target.spread),
                        low: target.low,
                        high: target.high,
                        showsMarkers: target.showsMarkers,
                        selected: focus,
                        unit: unit,
                        markerLabel: markerAccessibilityLabel,
                        onSelect: select
                    )
                    .animation(Motion.settle(reduceMotion), value: target)
                    .id(unit)
                    .transition(reduceMotion ? AnyTransition.opacity : AnyTransition(.blurReplace))
                }
                .animation(.easeOut(duration: reduceMotion ? 0.2 : 0.3), value: unit)

                labels
                cover(well)
                averageLine

                // The lip's shadow falls across everything, the red line included,
                // seating it under the lip at both ends.
                Color.clear
                    .innerShadow(well, color: .black.opacity(Light.wellOpacity), radius: Light.wellRadius, y: Light.wellY)
                    .innerShadow(well, color: .white.opacity(0.9), radius: 0.8, y: -1.2)

                well.strokeBorder(Palette.faceEdge, lineWidth: 0.5).allowsHitTesting(false)
            }
            .clipShape(well)
            .contentShape(well)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { wellWidth = $0 }
            // Touching the face anywhere but a bead puts a label away.
            .onTapGesture {
                guard focus != nil else { return }
                withAnimation(Motion.reveal(reduceMotion)) { focus = nil }
            }
            .gesture(scrubGesture)
            .padding(Self.lip)
        }
        .frame(height: Self.height)
        .onAppear { TiltSensor.shared.begin() }
        .onDisappear { TiltSensor.shared.end() }
    }

    // MARK: Layers

    private func cover(_ well: RoundedRectangle) -> some View {
        ZStack {
            well.fill(.white.opacity(0.05))
            // Sheen from the key light, strongest at the top.
            well.fill(
                LinearGradient(
                    stops: [
                        .init(color: .white.opacity(0.30), location: 0),
                        .init(color: .white.opacity(0.07), location: 0.32),
                        .init(color: .white.opacity(0), location: 0.6),
                    ],
                    startPoint: .top, endPoint: .bottom
                )
            )
            well.inset(by: 0.5)
                .stroke(
                    LinearGradient(
                        colors: [.white.opacity(0.8), .white.opacity(0)],
                        startPoint: .top, endPoint: .center
                    ),
                    lineWidth: 1
                )
        }
        .allowsHitTesting(false)
    }

    private var averageLine: some View {
        Button {
            select(.average)
        } label: {
            GeometryReader { proxy in
                // Drawn 4 pt past both edges so the well's clip, not the line, decides
                // where it ends: flush with the top and bottom of the window.
                Rectangle()
                    .fill(Palette.index)
                    .frame(width: 3, height: proxy.size.height + 8)
                    // It sits on the cover, a millimeter above the ruler: its shadow
                    // falls straight down onto the face, a hair to either side.
                    .shadow(color: .black.opacity(0.22), radius: 0.8, x: 0, y: 0)
                    .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
            }
            .frame(width: 44)
            // Only the band above the numerals is tappable, so a low or high
            // bead that sits near the average can still be tapped.
            .contentShape(TopBand(fraction: Self.lineFraction, inset: 24))
        }
        .buttonStyle(.plain)
        .disabled(stats == nil)
        .accessibilityLabel("Average")
        .accessibilityValue(stats.map { WeightFormat.spoken($0.average(in: unit), unit) } ?? "")
        .accessibilityHint("Shows the average in the gauge.")
    }

    /// Print on the face that doesn't ride the ruler: the unit in an outlined box and
    /// the range in a soft one at the left; a tapped reading at the right.
    private var labels: some View {
        VStack {
            Spacer(minLength: 0)
            HStack(alignment: .center, spacing: 6) {
                GaugeChip(text: unit.symbol, style: .outlined)
                GaugeChip(text: range.shortTitle.lowercased(), style: .filled)
                    .accessibilityHidden(true)
                Spacer(minLength: 8)
                readoutChips
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 11)
            .accessibilityElement(children: .combine)
        }
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private var readoutChips: some View {
        if stats == nil {
            Text("No weights in the \(range.title.lowercased())")
                .font(.caption2.weight(.medium))
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .foregroundStyle(Palette.gaugePrint)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        } else if let focus, let parts = readoutParts(focus) {
            HStack(spacing: 4) {
                GaugeChip(text: parts.value, style: .filled, emphasized: true)
                if let date = parts.date {
                    GaugeChip(text: date, style: .filled)
                }
            }
            .id(focus)
            .transition(reduceMotion ? AnyTransition.opacity : AnyTransition(.blurReplace))
        }
    }

    // MARK: Readout

    enum Readout: Hashable {
        case low, average, high
    }

    private func readoutParts(_ readout: Readout) -> (value: String, date: String?)? {
        guard let stats else { return nil }
        switch readout {
        case .low:
            return ("Low \(WeightFormat.number(stats.low.value(in: unit)))", TimestampFormat.shortDay(stats.low.date))
        case .high:
            return ("High \(WeightFormat.number(stats.high.value(in: unit)))", TimestampFormat.shortDay(stats.high.date))
        case .average:
            return ("Avg \(WeightFormat.number(stats.average(in: unit)))", nil)
        }
    }

    private func markerAccessibilityLabel(_ readout: Readout) -> (label: String, value: String) {
        guard let stats else { return ("", "") }
        switch readout {
        case .low:
            return ("Lowest", "\(WeightFormat.spoken(stats.low.value(in: unit), unit)), \(TimestampFormat.shortDay(stats.low.date))")
        case .high:
            return ("Highest", "\(WeightFormat.spoken(stats.high.value(in: unit), unit)), \(TimestampFormat.shortDay(stats.high.date))")
        case .average:
            return ("Average", WeightFormat.spoken(stats.average(in: unit), unit))
        }
    }

    /// Tap a marker to turn the ruler to it and read it; tap it again to let go.
    private func select(_ kind: Readout) {
        Feedback.shared.select()
        withAnimation(Motion.reveal(reduceMotion)) {
            focus = focus == kind ? nil : kind
        }
    }

    // MARK: Scrub

    /// How far a swipe can turn the ruler either way, in the current unit.
    private var scrubLimit: Double { unit == .pounds ? 3 : 1.5 }

    /// A tight, limited swipe: the ruler follows the finger at its printed scale,
    /// clicks at every tenth (heavier on halves and whole units), rubber-bands past
    /// the limit, and springs home when released.
    private var scrubGesture: some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { value in
                // From wherever the ruler is turned now (a tapped bead included).
                let target = Target(stats: stats, unit: unit, resting: restingWeight, focus: focus)
                let ppu = RulerFace.pointsPerUnit(width: wellWidth, logSpread: log(target.spread))
                let raw = -Double(value.translation.width) / ppu
                let limit = scrubLimit
                let banded = abs(raw) <= limit
                    ? raw
                    : (raw > 0 ? 1 : -1) * (limit + rubberBand(abs(raw) - limit, reach: limit * 0.25))
                if scrubTicks == nil {
                    scrubTicks = TickCrossings(position: target.center, perUnit: 10) { tenth in
                        if tenth.isMultiple(of: 10) { return .major }
                        if tenth.isMultiple(of: 5) { return .mid }
                        return .minor
                    }
                    Feedback.shared.engage()
                }
                var transaction = Transaction(animation: nil)
                transaction.disablesAnimations = true
                withTransaction(transaction) { scrub = banded }
                // Past the limit the ruler is rubber-banding: no more ticks.
                let clamped = min(max(banded, -limit), limit)
                if let crossing = scrubTicks?.update(position: target.center + clamped), let heaviest = crossing.heaviest {
                    Feedback.shared.tick(heaviest, ticksPerSecond: abs(Double(value.velocity.width)) / ppu * 10)
                }
                let pastEnd = abs(raw) > limit
                if pastEnd, !scrubbedPastEnd { Feedback.shared.boundary() }
                scrubbedPastEnd = pastEnd
            }
            .onEnded { value in
                scrubTicks = nil
                scrubbedPastEnd = false
                let target = Target(stats: stats, unit: unit, resting: restingWeight, focus: focus)
                let ppu = RulerFace.pointsPerUnit(width: wellWidth, logSpread: log(target.spread))
                // Finger speed in units/s; dragging right lowers the reading, as in onChanged.
                let unitsPerSecond = -Double(value.velocity.width) / ppu
                // Relative to the distance home, so the spring starts at the finger's speed.
                let relative = abs(scrub) > 0.01 ? -unitsPerSecond / scrub : 0
                withAnimation(reduceMotion
                              ? Motion.reduced
                              : .interpolatingSpring(duration: 0.45, bounce: 0, initialVelocity: min(max(relative, -20), 20))) {
                    scrub = 0
                    focus = nil
                }
            }
    }

    private func rubberBand(_ overshoot: Double, reach: Double) -> Double {
        let c = 0.55
        return overshoot * reach * c / (reach + c * overshoot)
    }

    // MARK: Target

    /// Where the ruler should come to rest. `spread` is the half-width the
    /// viewport must show, in units; the face turns it into a zoom.
    struct Target: Equatable {
        var center: Double
        var spread: Double
        var low: Double
        var high: Double
        var showsMarkers: Bool

        init(stats: WeightStats?, unit: WeightUnit, resting: Double, focus: Readout? = nil) {
            if let stats {
                let average = unit.fromKilograms(stats.averageKilograms)
                let low = stats.low.value(in: unit)
                let high = stats.high.value(in: unit)
                self.low = low
                self.high = high
                spread = max(average - low, high - average, 0.4)
                // Compare whole tenths: 160.1 − 160.0 is 0.0999… in floating point.
                showsMarkers = WeightUnit.tenths(high) - WeightUnit.tenths(low) >= 1
                // A tapped bead turns the ruler until it sits under the line.
                switch focus {
                case .low: center = low
                case .high: center = high
                case .average, nil: center = average
                }
            } else {
                center = resting
                low = resting
                high = resting
                // A calm resting zoom: one numeral per unit.
                spread = 3
                showsMarkers = false
            }
        }
    }
}

/// A small label printed on the gauge face: the unit in an outlined box, the
/// range and a tapped reading in soft, flat fills. All the same height.
private struct GaugeChip: View {
    enum Style { case outlined, filled }

    let text: String
    let style: Style
    var emphasized = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 5, style: .continuous)
        Text(text)
            .font(.caption2.weight(emphasized ? .semibold : .medium).monospacedDigit())
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .foregroundStyle(emphasized ? Palette.ink : Palette.gaugePrint)
            .lineLimit(1)
            .padding(.horizontal, 6)
            .frame(minHeight: 20)
            .background {
                switch style {
                case .outlined: shape.strokeBorder(Palette.gaugePrint.opacity(0.7), lineWidth: 1)
                case .filled: shape.fill(Palette.ink.opacity(0.07))
                }
            }
    }
}

/// The raised plastic lip around the window, built like the scale sheet's: a lit
/// rim of the housing's plastic (highlight along its top edge, falloff below,
/// form shading, grain) over its darker underside, which shows as a thin shadowed
/// band at its foot where the rim stands off the housing.
private struct Lip: View {
    static let undersideWidth: CGFloat = 1.6
    static let undersideDrop: CGFloat = 1.2

    var body: some View {
        let lip = RoundedRectangle(cornerRadius: RangeGauge.outerRadius, style: .continuous)
        let underside = RoundedRectangle(cornerRadius: RangeGauge.outerRadius + Self.undersideWidth, style: .continuous)
        ZStack {
            underside
                .fill(Palette.underside)
                .plasticGrain(0.025)
                .padding(-Self.undersideWidth)
                .offset(y: Self.undersideDrop)
                .restingShadow()
            lip
                .fill(Palette.body.raised())
                .overlay {
                    // Form shading: the rim rolls away from the light toward the bottom.
                    LinearGradient(
                        stops: [
                            .init(color: .white.opacity(0.02), location: 0),
                            .init(color: .clear, location: 0.5),
                            .init(color: .black.opacity(0.035), location: 1),
                        ],
                        startPoint: .top, endPoint: .bottom
                    )
                    .clipShape(lip)
                }
                .plasticGrain(0.03)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Ruler

/// The moving layer. Animatable so center, zoom and markers glide together
/// under one spring instead of three that could drift apart.
struct RulerFace: View, Animatable {
    var center: Double
    /// log(spread), so zooming feels even in both directions.
    var logSpread: Double
    var low: Double
    var high: Double
    let showsMarkers: Bool
    let selected: RangeGauge.Readout?
    let unit: WeightUnit
    let markerLabel: (RangeGauge.Readout) -> (label: String, value: String)
    let onSelect: (RangeGauge.Readout) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    nonisolated var animatableData: AnimatablePair<AnimatablePair<Double, Double>, AnimatablePair<Double, Double>> {
        get { AnimatablePair(AnimatablePair(center, logSpread), AnimatablePair(low, high)) }
        set {
            center = newValue.first.first
            logSpread = newValue.first.second
            low = newValue.second.first
            high = newValue.second.second
        }
    }

    /// Low and high sit at least this far inside the viewport's edges.
    static let margin: Double = 36
    /// Zoom limits, points per unit.
    static let zoomRange: ClosedRange<Double> = 0.8...60

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let ppu = pointsPerUnit(width: size.width)
            let lineY = size.height * RangeGauge.lineFraction

            ZStack(alignment: .topLeading) {
                // No ink-wear shader here: it is hashed in screen space, so on a moving
                // ruler the "skips" would stay put while the ink slid under them (shimmer).
                Canvas { [center] context, size in
                    RulerDrawing.draw(in: &context, size: size, center: center, ppu: ppu, lineY: lineY)
                }
                .accessibilityHidden(true)

                if showsMarkers {
                    marker(.low, at: x(for: low, width: size.width, ppu: ppu), lineY: lineY)
                    marker(.high, at: x(for: high, width: size.width, ppu: ppu), lineY: lineY)
                }
            }
        }
    }

    private func pointsPerUnit(width: CGFloat) -> Double {
        Self.pointsPerUnit(width: width, logSpread: logSpread)
    }

    static func pointsPerUnit(width: CGFloat, logSpread: Double) -> Double {
        let available = Double(width) / 2 - margin
        let ppu = available / max(exp(logSpread), 0.0001)
        return min(max(ppu, zoomRange.lowerBound), zoomRange.upperBound)
    }

    private func x(for value: Double, width: CGFloat, ppu: Double) -> CGFloat {
        width / 2 + CGFloat((value - center) * ppu)
    }

    // MARK: Markers

    /// Low (blue) and high (green) are glass beads threaded on the line; the red
    /// line marks the average.
    private func marker(_ kind: RangeGauge.Readout, at x: CGFloat, lineY: CGFloat) -> some View {
        let isSelected = selected == kind
        let accessibility = markerLabel(kind)
        let color = kind == .low ? Palette.lowMarker : Palette.highMarker
        return Button {
            onSelect(kind)
        } label: {
            GlassBead(color: color, diameter: 15)
                .scaleEffect(isSelected && !reduceMotion ? 1.15 : 1)  // the label carries the state
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(MarkerPressStyle())
        .position(x: x, y: lineY)
        .animation(.spring(duration: 0.25, bounce: 0), value: isSelected)
        .accessibilityLabel(accessibility.label)
        .accessibilityValue(accessibility.value)
    }
}

/// Draws the ruler. Kept apart from the view, and nonisolated, because a
/// Canvas renderer must not reach back into view state.
private nonisolated enum RulerDrawing {
    /// Nested graduation levels, in tenths: 0.1, 0.5, 1, 5, 10, 50, 100.
    /// Every level divides the next, so a tick's rank is the coarsest level it
    /// lands on, and its look follows how far apart that level is drawn. That
    /// makes zooming continuous: fine ticks fade in as room appears and numerals
    /// cross-fade between levels instead of popping.
    static let levels = [1, 5, 10, 50, 100, 500, 1000]

    static func draw(in context: inout GraphicsContext, size: CGSize, center: Double, ppu: Double, lineY: CGFloat) {
        let width = Double(size.width)

        // The ruler line, edge to edge.
        var line = Path()
        line.move(to: CGPoint(x: 0, y: lineY))
        line.addLine(to: CGPoint(x: size.width, y: lineY))
        context.stroke(line, with: .color(Palette.ink.opacity(0.78)), lineWidth: 1)

        let tenthSpacing = ppu / 10
        guard let finest = levels.first(where: { Double($0) * tenthSpacing >= 2.5 }) else { return }

        let halfSpan = width / 2 / ppu + 0.5
        let firstTenth = Int(((center - halfSpan) * 10).rounded(.down))
        let lastTenth = Int(((center + halfSpan) * 10).rounded(.up))
        var t = Int((Double(firstTenth) / Double(finest)).rounded(.down)) * finest

        while t <= lastTenth {
            defer { t += finest }
            guard t > 0 else { continue }
            let rank = levels.last(where: { t % $0 == 0 }) ?? 1
            let spacing = Double(rank) * tenthSpacing
            let x = width / 2 + (Double(t) / 10 - center) * ppu

            // Fade toward the window's edges, the way a dial curving away from a
            // window darkens; also keeps ticks off the rounded corners.
            let edge = min(x, width - x)
            let edgeFade = smoothstep(4, 34, edge)
            let tickAlpha = smoothstep(2.5, 6, spacing) * edgeFade
            guard tickAlpha > 0.01 else { continue }

            let length = 5 + 11 * smoothstep(8, 70, spacing)
            let weight = 0.9 + 0.5 * smoothstep(20, 80, spacing)
            var tick = Path()
            tick.move(to: CGPoint(x: x, y: Double(lineY) + 1.5))
            tick.addLine(to: CGPoint(x: x, y: Double(lineY) + 1.5 + length))
            context.stroke(tick, with: .color(Palette.ink.opacity(0.9 * tickAlpha)), lineWidth: weight)

            // Numerals only on whole units, once there's room for them.
            let numeralAlpha = smoothstep(34, 48, spacing) * edgeFade
            if rank >= 10, numeralAlpha > 0.01 {
                var label = context
                label.opacity = numeralAlpha
                let text = label.resolve(
                    Text(verbatim: "\(t / 10)")
                        .font(Numerals.font(size: 16, weight: .semibold).monospacedDigit())
                        .foregroundStyle(Palette.ink)
                )
                // Clear of the beads threaded on the line (15 pt, centered on it).
                label.draw(text, at: CGPoint(x: x, y: Double(lineY) - 11), anchor: .bottom)
            }
        }
    }
}

private nonisolated func smoothstep(_ edge0: Double, _ edge1: Double, _ x: Double) -> Double {
    let t = min(max((x - edge0) / (edge1 - edge0), 0), 1)
    return t * t * (3 - 2 * t)
}

/// A marker darkens and settles a hair when pressed, the way a slider knob gives under a finger.
private struct MarkerPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .brightness(configuration.isPressed ? -0.06 : 0)
            .animation(.easeOut(duration: configuration.isPressed ? 0.08 : 0.16), value: configuration.isPressed)
    }
}

// MARK: - Shared pieces

/// Shifts its content by the device's lean. Only this view observes the sensor,
/// so tilting redraws nothing else.
struct TiltShift<Content: View>: View {
    let distance: CGFloat
    @ViewBuilder var content: Content

    var body: some View {
        content.offset(x: CGFloat(TiltSensor.shared.lean) * distance)
    }
}

/// The part of the average line that takes taps: from the top of the well down to
/// `inset` above the ruler line, clear of the numerals and the markers.
private struct TopBand: Shape {
    let fraction: CGFloat
    let inset: CGFloat

    func path(in rect: CGRect) -> Path {
        Path(CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: max(rect.height * fraction - inset, 0)))
    }
}

#Preview("Gauge") {
    let store = WeightStore.preview
    VStack(spacing: 24) {
        RangeGauge(
            stats: WeightStats(entries: store.entries(in: .month)),
            unit: .pounds, range: .month, restingWeight: 160, focus: .constant(.low)
        )
        RangeGauge(stats: nil, unit: .pounds, range: .week, restingWeight: 160, focus: .constant(nil))
    }
    .padding(Housing.windowInset)
    .background(Palette.body)
}
