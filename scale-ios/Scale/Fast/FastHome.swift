import SwiftUI
import UIKit

/// Fast home (owner's sketch, Figma 23:232): glossy white plastic comes down
/// from the top and closes in a teardrop around a wall clock and, below it, the
/// timer, like the Junghans kitchen clock in the reference, both as wide as the
/// scale's gauge. The log of past fasts follows on the black mat, in the scale's
/// log card; the page scrolls, and once it has, a cap of the housing's plastic
/// keeps the bars on plastic.
///
/// The clock shades the running fast and its seconds hand ticks. The timer is the
/// sheet's own, read only here: its pointer shows the time left, creeping slowly
/// back toward 0, and tapping it reopens the sheet to change the fast. When a fast
/// starts the clock's shading sweeps in to a run of fast ticks.
struct FastHome: View {
    @Environment(FastStore.self) private var store
    @Environment(AppModel.self) private var app
    @Environment(DialFlight.self) private var flight
    @Environment(\.zoomNamespace) private var zoom
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("clock24") private var is24Hour = false

    @State private var showsHistory = false
    /// The fast's shading, 0…1; sweeps in when a fast starts.
    @State private var reveal: Double = 1
    @State private var revealSteps = true
    @State private var shading: Double = 1
    /// A fast that just ended, still drawn while its shading retracts into the hand.
    @State private var ending: FastEntry?
    /// The start of the minute the clock appeared in: the seconds hand counts whole
    /// seconds from there, so it only ever moves forward.
    @State private var epoch = Calendar.current.dateInterval(of: .minute, for: .now)?.start ?? .now

    /// The page has scrolled: a cap of the same plastic keeps the bars on plastic.
    @State private var isScrolled = false

    var body: some View {
        NavigationStack {
            GeometryReader { proxy in
                let metrics = FastHousing.Metrics(width: proxy.size.width)
                ScrollView {
                    VStack(spacing: 0) {
                        housing(metrics)
                            .zIndex(1)  // its shadow falls on the log below
                        LogCard(
                            items: Array(store.finished.prefix(HomeView.recentCount)),
                            emptyText: "No fasts yet. Tap + to start your first.",
                            onDelete: { store.delete($0) }
                        ) { fast in
                            LogRow(fast: fast, primary: Palette.ledgerInk, secondary: Palette.ledgerInkSecondary)
                        }
                        .padding(.horizontal, Housing.windowInset - Housing.side)
                        .padding(.top, 24)
                        .padding(.bottom, 24)
                        .animation(Motion.settling(reduceMotion), value: store.finished)
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
                // The housing reaches up behind the bars; don't clip it at the top.
                .scrollClipDisabled()
                .tucksTabBar(app, tab: .fast)
                .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 2 } action: { _, scrolled in
                    isScrolled = scrolled
                }
                // Under the status bar and the buttons, once the housing has scrolled
                // up: the housing's own top color, so the bars stay on plastic.
                .overlay(alignment: .top) {
                    // Zero height at the scroll view's top edge, reaching up behind the bars.
                    Color.clear
                        .frame(height: 0)
                        .background(alignment: .bottom) {
                            PlasticCap()
                                .frame(height: 300)
                                .opacity(isScrolled ? 1 : 0)
                                .animation(.easeOut(duration: 0.15), value: isScrolled)
                        }
                        .allowsHitTesting(false)
                }
            }
            .background { BlackMat() }
            // Things sit on the plastic itself: no bar backgrounds, no edge effects.
            .scrollEdgeEffectHidden(true, for: .top)
            .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            // Fast's own accent on its buttons (the scale keeps its red-orange).
            .tint(Palette.teal)
            .sheet(isPresented: $showsHistory) {
                HistorySheet(kind: .fasts)
            }
        }
        // A running timer ends its fast the moment it runs out.
        .task(id: store.active?.plannedEnd) {
            guard let end = store.active?.plannedEnd else { return }
            try? await Task.sleep(for: .seconds(max(end.timeIntervalSinceNow, 0) + 0.5))
            guard !Task.isCancelled else { return }
            withAnimation(Motion.settling(reduceMotion)) { store.settle() }
        }
        // Confirmed: hide the new fast's shading while the sheet still covers it…
        .onChange(of: app.fastStarts) { _, _ in
            if !reduceMotion { reveal = 0 }
        }
        // A fast ending (its timer ran out, or it was turned to 0) retracts its
        // shading into the hour hand instead of vanishing: the wind-up, reversed.
        .onChange(of: store.active?.id) { old, new in
            guard let old, new == nil, var ended = store.entries.first(where: { $0.id == old }) else { return }
            ended.end = nil  // drawn as it was while running
            ending = ended
            revealSteps = false
            withAnimation(reduceMotion ? Motion.reduced : Motion.easeOut(0.3)) {
                if reduceMotion { shading = 0 } else { reveal = 0 }
            } completion: {
                ending = nil
                reveal = 1
                shading = 1
                revealSteps = true
            }
        }
        // …and as the sheet goes, sweep it round from the hour hand to the ticks.
        .onChange(of: app.fastWindUps) { _, _ in
            guard reveal < 1 else { return }
            revealSteps = true
            // Linear in time: `ClockFace` steps the sweep with the ticks themselves.
            withAnimation(.linear(duration: FeedbackTuning.windUpDuration)) {
                reveal = 1
            }
        }
    }

    private func housing(_ m: FastHousing.Metrics) -> some View {
        ZStack(alignment: .top) {
            // Static: only the clock and the timer redraw as time passes.
            FastHousing(metrics: m)
            TimerWell(diameter: m.dial + 14)
                .position(x: m.width / 2, y: m.dialCenter)

            // On the whole second, so the red hand ticks with the real clock.
            TimelineView(.periodic(from: epoch, by: 1)) { timeline in
                let now = timeline.date
                let active = store.active
                let second = Int(now.timeIntervalSince(epoch).rounded(.down))
                ZStack(alignment: .top) {
                    WallClock(now: now, fast: ending ?? active, is24Hour: is24Hour, reveal: reveal,
                              revealSteps: revealSteps, shading: shading, secondsTick: second)
                        .frame(width: m.clock, height: m.clock)
                        .position(x: m.width / 2, y: m.clockCenter)

                }
            }

            // The timer moves as a wind-up timer does: a slow creep back toward 0, a
            // quarter degree a minute, under a pixel at the tip. So it's simply set
            // once a minute: no ticking, and nothing redrawing in between.
            TimelineView(.everyMinute) { timeline in
                timer(hours: store.active?.remainingHours(at: timeline.date) ?? 0, metrics: m)
                    .position(x: m.width / 2, y: m.dialCenter)
            }
        }
        .frame(width: m.width, height: m.height)
    }

    private func timer(hours: Double, metrics m: FastHousing.Metrics) -> some View {
        Button {
            app.sheet = .fast(store.active == nil ? .new : .edit, fromDial: true)
        } label: {
            ZStack {
                TimerDial(hours: hours, showsRotor: !flight.isFlying)
                    .frame(width: m.dial, height: m.dial)
                .background(ZoneProbe { flight.targetView = $0 }.allowsHitTesting(false))
            }
            .contentShape(.circle)
        }
        .buttonStyle(DialPressStyle())
        .modifier(ZoomSource(id: "fastDial", namespace: zoom))
        .accessibilityLabel("Timer")
        .accessibilityValue(hours > 0 ? "\(DurationFormat.spoken(hours * 3600)) left" : "Not running")
        .accessibilityHint(store.active == nil ? "Opens the timer to start a fast." : "Opens the timer to change this fast.")
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button {
                showsHistory = true
            } label: {
                Label("Fast log", systemImage: "clock.arrow.circlepath")
            }
            .accessibilityHint("Shows every fast you've finished.")
        }
        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                Section("Clock") {
                    Picker("Clock", selection: $is24Hour) {
                        Text("12-hour").tag(false)
                        Text("24-hour").tag(true)
                    }
                    .pickerStyle(.inline)
                }
            } label: {
                Label("Options", systemImage: "ellipsis")
            }
        }
    }
}

/// The housing's own top color, flat, for behind the bars once the page scrolls,
/// with a soft shadow along its bottom edge onto whatever passes under it.
private struct PlasticCap: View {
    var body: some View {
        Rectangle()
            .fill(Palette.plastic.mix(with: .white, by: 0.45))
            .shadow(color: .black.opacity(0.18), radius: 6, x: 0, y: 3)
    }
}

/// The well the timer sits in: a recess molded into the housing, shaded along its
/// top inside edge and catching the light along its bottom one.
private struct TimerWell: View {
    let diameter: CGFloat

    var body: some View {
        Circle()
            .fill(Palette.plastic.mix(with: .black, by: 0.05))
            .innerShadow(Circle(), color: .black.opacity(0.3), radius: 4, x: 1.4, y: 3)
            .overlay {
                Circle().strokeBorder(
                    LinearGradient(colors: [.clear, .white.opacity(0.9)], startPoint: .top, endPoint: .bottom),
                    lineWidth: 1.2
                )
            }
            .frame(width: diameter, height: diameter)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// The timer gives a little under the finger, like pressing a knob before turning it.
private struct DialPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: configuration.isPressed ? 0.08 : 0.16), value: configuration.isPressed)
    }
}

/// `matchedTransitionSource`, when the zoom namespace is available.
private struct ZoomSource: ViewModifier {
    let id: String
    let namespace: Namespace.ID?

    func body(content: Content) -> some View {
        if let namespace {
            content.matchedTransitionSource(id: id, in: namespace)
        } else {
            content
        }
    }
}

// MARK: - Housing

/// The fast housing: full width at the top, behind the bars, narrowing below the
/// clock into a rounded tail around the timer: the reference clock's teardrop
/// without its rounded top, since the whole top of the screen is this plastic.
struct FastHousing: View {
    struct Metrics {
        let width: CGFloat
        let clock: CGFloat
        let dial: CGFloat
        let clockCenter: CGFloat
        let dialCenter: CGFloat
        /// The tail's radius around the timer.
        let tail: CGFloat
        let height: CGFloat

        init(width: CGFloat) {
            self.width = width
            // As wide as the scale's gauge (owner: "fill similarly to the scale
            // gauge"), with the timer half its size below it.
            clock = width - Housing.windowInset * 2
            dial = (clock * 0.5).rounded()
            clockCenter = 14 + clock / 2
            dialCenter = clockCenter + clock / 2 + 24 + dial / 2
            tail = dial / 2 + 26
            self.height = dialCenter + tail
        }
    }

    let metrics: Metrics

    var body: some View {
        GlossyPlastic(shape: TeardropShape(metrics: metrics), glare: UnitPoint(x: 0.22, y: 0.12))
            .restingShadow()
            .frame(width: metrics.width, height: metrics.height)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// Straight sides from far above down to the clock's middle, then curving in to
/// meet the circle around the timer along the tangent, round the timer's bottom,
/// and back up the other side.
struct TeardropShape: Shape {
    let metrics: FastHousing.Metrics

    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let cx = w / 2
        let wallBottom = metrics.clockCenter
        let tailCenter = metrics.dialCenter
        let rt = metrics.tail
        // Where each side meets the tail circle: the tangent from the side's foot,
        // on the outside (angles y-down from +x, so increasing runs clockwise).
        let foot = CGPoint(x: w, y: wallBottom)
        let distance = hypot(foot.x - cx, foot.y - tailCenter)
        let toFoot = atan2(foot.y - tailCenter, foot.x - cx)
        let rightAngle = toFoot + acos(min(rt / distance, 1))
        let leftAngle = .pi - rightAngle
        let right = CGPoint(x: cx + rt * cos(rightAngle), y: tailCenter + rt * sin(rightAngle))
        let left = CGPoint(x: w - right.x, y: right.y)

        var p = Path()
        p.move(to: CGPoint(x: 0, y: -400))
        p.addLine(to: CGPoint(x: w, y: -400))
        p.addLine(to: foot)
        // Bow out a little past the straight tangent, like the reference's swelling body.
        let span = hypot(right.x - foot.x, right.y - foot.y)
        p.addCurve(
            to: right,
            control1: CGPoint(x: w, y: wallBottom + span * 0.42),
            // Arrive along the circle's own direction, so the join is smooth.
            control2: CGPoint(x: right.x + sin(rightAngle) * span * 0.28, y: right.y - cos(rightAngle) * span * 0.28)
        )
        // Round the tail's bottom, from the right tangent to the left one.
        let steps = 40
        for i in 1...steps {
            let t = rightAngle + (leftAngle - rightAngle) * CGFloat(i) / CGFloat(steps)
            p.addLine(to: CGPoint(x: cx + rt * cos(t), y: tailCenter + rt * sin(t)))
        }
        p.addCurve(
            to: CGPoint(x: 0, y: wallBottom),
            control1: CGPoint(x: left.x - sin(rightAngle) * span * 0.28, y: left.y - cos(rightAngle) * span * 0.28),
            control2: CGPoint(x: 0, y: wallBottom + span * 0.42)
        )
        p.closeSubpath()
        return p
    }
}

#Preview {
    FastHome()
        .environment(FastStore.preview)
        .environment(AppModel())
        .environment(DialFlight())
}
