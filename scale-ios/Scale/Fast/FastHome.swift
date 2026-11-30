import SwiftUI
import UIKit

/// Fast home (owner's sketch, Figma 23:232): glossy white plastic comes down
/// from the top and closes in a teardrop around a wall clock and, below it, the
/// timer, like the Junghans kitchen clock in the reference. The housing stays put,
/// so the bars always sit on plastic; the log of past fasts scrolls below it on
/// the black mat, in the scale's log card.
///
/// The clock shades the running fast and its seconds hand ticks. The timer is the
/// sheet's own, read only here: its knob shows the time left, ticking down each
/// second, and tapping it reopens the sheet to change the fast. When a fast starts
/// the clock's shading sweeps in to a run of fast ticks.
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
    /// The start of the minute the clock appeared in: the seconds hand counts whole
    /// seconds from there, so it only ever moves forward.
    @State private var epoch = Calendar.current.dateInterval(of: .minute, for: .now)?.start ?? .now

    var body: some View {
        NavigationStack {
            GeometryReader { proxy in
                let metrics = FastHousing.Metrics(width: proxy.size.width, height: proxy.size.height)
                VStack(spacing: 0) {
                    housing(metrics)
                        .zIndex(1)  // its shadow falls on the log below
                    ScrollView {
                        LogCard(
                            items: Array(store.finished.prefix(HomeView.recentCount)),
                            emptyText: "No fasts yet. Tap + to start your first.",
                            onDelete: { store.delete($0) }
                        ) { fast in
                            LogRow(fast: fast, primary: Palette.ledgerInk, secondary: Palette.ledgerInkSecondary)
                        }
                        .padding(.horizontal, Housing.windowInset - Housing.side)
                        .padding(.top, 20)
                        .padding(.bottom, 24)
                        .animation(reduceMotion ? nil : .spring(duration: 0.45, bounce: 0), value: store.finished)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    // Rows fade as they scroll up past the tail, instead of being cut
                    // along a line across the open mat.
                    .mask {
                        VStack(spacing: 0) {
                            LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                                .frame(height: 20)
                            Color.black
                        }
                    }
                }
            }
            .background { BlackMat() }
            // Things sit on the plastic itself: no bar backgrounds, no edge effects.
            .scrollEdgeEffectHidden(true, for: .top)
            .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .sheet(isPresented: $showsHistory) {
                HistorySheet(kind: .fasts)
            }
        }
        // A running timer ends its fast the moment it runs out.
        .task(id: store.active?.plannedEnd) {
            guard let end = store.active?.plannedEnd else { return }
            try? await Task.sleep(for: .seconds(max(end.timeIntervalSinceNow, 0) + 0.5))
            guard !Task.isCancelled else { return }
            withAnimation(reduceMotion ? nil : .spring(duration: 0.5, bounce: 0)) { store.settle() }
        }
        // Confirmed: hide the new fast's shading while the sheet still covers it…
        .onChange(of: app.fastStarts) { _, _ in
            if !reduceMotion { reveal = 0 }
        }
        // …and as the sheet goes, sweep it round from the hour hand to the ticks.
        .onChange(of: app.fastWindUps) { _, _ in
            guard reveal < 1 else { return }
            withAnimation(.timingCurve(0.22, 0.8, 0.3, 1, duration: FeedbackTuning.windUpDuration)) {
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
                    WallClock(now: now, fast: active, is24Hour: is24Hour, reveal: reveal, secondsTick: second)
                        .frame(width: m.clock, height: m.clock)
                        .position(x: m.width / 2, y: m.clockCenter)

                    timer(hours: active?.remainingHours(at: now) ?? 0, second: active == nil ? 0 : second, metrics: m)
                        .position(x: m.width / 2, y: m.dialCenter)
                }
            }
        }
        .frame(width: m.width, height: m.height)
    }

    private func timer(hours: Double, second: Int, metrics m: FastHousing.Metrics) -> some View {
        Button {
            app.sheet = .fast(store.active == nil ? .new : .edit, fromDial: true)
        } label: {
            ZStack {
                // While a fast runs, the knob ticks back each second, like an escapement.
                KeyframeAnimator(initialValue: 0.0, trigger: reduceMotion ? 0 : second) { kick in
                    TimerDial(hours: hours + kick, showsRotor: !flight.isFlying)
                } keyframes: { _ in
                    CubicKeyframe(-0.2, duration: 0.04)  // 3°: about 2 pt at the tip
                    SpringKeyframe(0, duration: 0.22, spring: .init(duration: 0.22, bounce: 0.15))
                }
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
            .animation(.spring(duration: 0.2, bounce: 0), value: configuration.isPressed)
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

        init(width: CGFloat, height: CGFloat) {
            self.width = width
            // The clock leaves a generous plastic margin at its widest, like the
            // reference, and shrinks on short screens so a few log rows still show.
            clock = min(width - 96, max(height * 0.40, 200), 300)
            dial = (clock * 0.46).rounded()
            clockCenter = 10 + clock / 2
            dialCenter = clockCenter + clock / 2 + 22 + dial / 2
            tail = dial / 2 + 24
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
