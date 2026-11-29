import SwiftUI

/// The home screen's instrument: a horizontal version of the inset radio-dial
/// gauge from the inspo, with a single ruler line (Figma 10:1129).
///
/// Two layers, like the scale (Figma 10:1146):
/// - the **viewport** — bezel, recessed well, frosted cover and the red average
///   line printed on the cover — never moves;
/// - the **ruler** underneath slides and zooms so the average sits under the red
///   line and the lowest and highest readings both fit, and leans a few points
///   with the device's tilt.
struct RangeGauge: View {
    let stats: WeightStats?
    let unit: WeightUnit
    let range: StatsRange
    /// Where the ruler rests when there is nothing in range (in `unit`).
    let restingWeight: Double

    @State private var readout: Readout?
    @State private var dismissal: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // Geometry (points). The bezel is 7 pt of plastic around the well; the
    // radii are concentric (30 = 23 + 7) and rounder than the sketch, as asked.
    /// 1.25× the first version's 176 (owner, round 2).
    static let height: CGFloat = 220
    static let bezelRadius: CGFloat = 30
    static let bezelWidth: CGFloat = 7
    static var wellRadius: CGFloat { bezelRadius - bezelWidth }
    /// The ruler line sits at the middle: numerals above it, ticks and
    /// markers hang below, labels at the bottom.
    static let lineFraction: CGFloat = 0.50

    var body: some View {
        let well = RoundedRectangle(cornerRadius: Self.wellRadius, style: .continuous)
        let target = Target(stats: stats, unit: unit, resting: restingWeight)

        ZStack {
            bezel

            ZStack {
                // 1. The printed face.
                well.fill(Palette.wellFace).plasticGrain(0.022)

                // 2. The ruler: the only layer that moves. No bounce: nothing physical
                // pushed it, it is re-framing. A unit change is a re-label, not a move,
                // so the ruler is swapped in place instead of whipping ~90 units across.
                // 5 pt at a full lean (was 3): slightly more pronounced, still subtle.
                TiltShift(distance: 5) {
                    RulerFace(
                        center: target.center,
                        logSpread: log(target.spread),
                        low: target.low,
                        high: target.high,
                        showsMarkers: target.showsMarkers,
                        selected: readout,
                        unit: unit,
                        markerLabel: markerAccessibilityLabel,
                        onSelect: select
                    )
                    .animation(reduceMotion ? nil : .spring(duration: 0.5, bounce: 0), value: target)
                    .id(unit)
                    .transition(reduceMotion ? AnyTransition.opacity : AnyTransition(.blurReplace))
                }
                .animation(.easeOut(duration: reduceMotion ? 0.2 : 0.3), value: unit)

                // 3. Print on the face that doesn't ride the ruler.
                labels

                // 4. The clear cover.
                cover(well)

                // 5. The red line, printed on the cover. Never moves. It runs the full
                // height of the window and disappears under the bezel at both ends.
                averageLine

                // 6. The bezel's shadow falls across everything inside the window,
                // the cover and its red line included, which seats the line under the
                // lip top and bottom. Same single-light inner shadow as the scale window.
                Color.clear
                    .innerShadow(well, color: .black.opacity(0.34), radius: 5, y: 5)
                    .innerShadow(well, color: .white.opacity(0.9), radius: 0.8, y: -1.2)
            }
            .clipShape(well)
            .padding(Self.bezelWidth)
        }
        .frame(height: Self.height)
        .onAppear { TiltSensor.shared.begin() }
        .onDisappear {
            TiltSensor.shared.end()
            dismissal?.cancel()
        }
        .onChange(of: target) { _, _ in
            // The thing a label described may have moved or vanished.
            if readout != nil { show(nil) }
        }
    }

    // MARK: Layers

    private var bezel: some View {
        RoundedRectangle(cornerRadius: Self.bezelRadius, style: .continuous)
            .fill(Palette.body.raised())
            .plasticGrain(0.03)
            // Light.contact and Light.ambient as view shadows, so the grain stays off them.
            .restingShadow()
    }

    private func cover(_ well: RoundedRectangle) -> some View {
        ZStack {
            // A frosted film: the face reads as slightly behind something.
            well.fill(.white.opacity(0.05))
            // Sheen from the key light above, strongest at the top edge.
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
            // The cover's polished top edge catching the light.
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

    private var labels: some View {
        VStack {
            Spacer(minLength: 0)
            HStack(alignment: .lastTextBaseline) {
                // The unit and the range the low / avg / high describe.
                Text(verbatim: "\(unit.symbol) · \(range.shortTitle)")
                    .font(.caption2.weight(.semibold))
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    .tracking(0.6)
                    .foregroundStyle(Palette.inkSecondary)
                    .accessibilityLabel("\(unit.spokenName.capitalized), \(range.title.lowercased())")
                Spacer(minLength: 12)
                readoutChip
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 11)
        }
    }

    @ViewBuilder
    private var readoutChip: some View {
        if stats == nil {
            Text("No weights in the \(range.title.lowercased())")
                .font(.caption2.weight(.medium))
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .foregroundStyle(Palette.inkSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        } else if let readout, let text = readoutText(readout) {
            Text(text)
                .font(.caption2.weight(.medium).monospacedDigit())
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .foregroundStyle(Palette.ink)
                .lineLimit(1)
                .padding(.horizontal, 7)
                .frame(height: 21)
                .background {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Palette.body.raised())
                        .shadow(color: .black.opacity(0.12), radius: 0.6, x: 0, y: 0.8)
                }
                .id(readout)
                .transition(reduceMotion ? AnyTransition.opacity : AnyTransition(.blurReplace))
        }
    }

    // MARK: Readout

    enum Readout: Hashable {
        case low, average, high
    }

    private func readoutText(_ readout: Readout) -> String? {
        guard let stats else { return nil }
        switch readout {
        case .low:
            return "Low \(WeightFormat.number(stats.low.value(in: unit))) · \(TimestampFormat.shortDay(stats.low.date))"
        case .high:
            return "High \(WeightFormat.number(stats.high.value(in: unit))) · \(TimestampFormat.shortDay(stats.high.date))"
        case .average:
            return "Avg \(WeightFormat.number(stats.average(in: unit)))"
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

    /// Tap a marker to read it; tap it again to put the label away.
    private func select(_ kind: Readout) {
        Feedback.shared.select()
        show(readout == kind ? nil : kind)
    }

    private func show(_ kind: Readout?) {
        dismissal?.cancel()
        withAnimation(.spring(duration: 0.3, bounce: 0)) {
            readout = kind
        }
        guard kind != nil else { return }
        dismissal = Task {
            try? await Task.sleep(for: .seconds(6))
            guard !Task.isCancelled else { return }
            withAnimation(.spring(duration: 0.3, bounce: 0)) {
                readout = nil
            }
        }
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

        init(stats: WeightStats?, unit: WeightUnit, resting: Double) {
            if let stats {
                let average = unit.fromKilograms(stats.averageKilograms)
                let low = stats.low.value(in: unit)
                let high = stats.high.value(in: unit)
                center = average
                self.low = low
                self.high = high
                spread = max(average - low, high - average, 0.4)
                // Compare whole tenths: 160.1 − 160.0 is 0.0999… in floating point.
                showsMarkers = WeightUnit.tenths(high) - WeightUnit.tenths(low) >= 1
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

// MARK: - Ruler

/// The moving layer. Animatable so center, zoom and markers glide together
/// under one spring instead of three that could drift apart.
private struct RulerFace: View, Animatable {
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
    /// Zoom limits, points per unit. 60 matches the scale's dial (6 pt per tenth).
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
        let available = Double(width) / 2 - Self.margin
        let ppu = available / max(exp(logSpread), 0.0001)
        return min(max(ppu, Self.zoomRange.lowerBound), Self.zoomRange.upperBound)
    }

    private func x(for value: Double, width: CGFloat, ppu: Double) -> CGFloat {
        width / 2 + CGFloat((value - center) * ppu)
    }

    // MARK: Markers

    /// Low and high are glass beads threaded on the ruler line, like the colored
    /// pins on the Braun scale: blue for low, green for high (owner, round 2).
    /// The average has none; the red line marks it.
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
            .animation(.spring(duration: 0.15, bounce: 0), value: configuration.isPressed)
    }
}

// MARK: - Shared pieces

/// Shifts its content by the device's lean. Only this view observes the sensor,
/// so tilting redraws the ruler layer and nothing else.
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
            unit: .pounds, range: .month, restingWeight: 160
        )
        RangeGauge(stats: nil, unit: .pounds, range: .week, restingWeight: 160)
    }
    .padding(16)
    .background(Palette.surround)
}
