import SwiftUI
import UIKit

/// Fast home (owner's sketch, Figma 23:232): the white plastic housing comes
/// down from the top and closes in a teardrop around a wall clock and, below it,
/// the timer, like the Junghans kitchen clock in the reference. The black mat
/// below carries the log of past fasts, in the scale's log card.
///
/// The clock shades the running fast; the timer is the sheet's own dial, read
/// only here: it shows the time left, and tapping it reopens the sheet to change it.
struct FastHome: View {
    @Environment(FastStore.self) private var store
    @Environment(AppModel.self) private var app
    @Environment(DialFlight.self) private var flight
    @Environment(\.zoomNamespace) private var zoom
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("clock24") private var is24Hour = false

    @State private var showsHistory = false

    var body: some View {
        NavigationStack {
            GeometryReader { proxy in
                let metrics = FastHousing.Metrics(width: proxy.size.width, height: proxy.size.height)
                ScrollView {
                    VStack(spacing: 0) {
                        housing(metrics)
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
                        .animation(reduceMotion ? nil : .spring(duration: 0.45, bounce: 0), value: store.finished)
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
                // Over the dark log, the bars get a solid edge so the status bar stays legible.
                .scrollEdgeEffectStyle(.hard, for: .top)
                .tucksTabBar(app)
            }
            .background { BlackMat() }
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
    }

    private func housing(_ m: FastHousing.Metrics) -> some View {
        ZStack(alignment: .top) {
            // Static: only the clock and timer redraw as time passes.
            FastHousing(metrics: m)

            TimelineView(.periodic(from: .now, by: 1)) { timeline in
                let now = timeline.date
                let active = store.active
                ZStack(alignment: .top) {
                    WallClock(now: now, fast: active, is24Hour: is24Hour)
                        .frame(width: m.clock, height: m.clock)
                        .position(x: m.width / 2, y: m.clockCenter)

                    timer(hours: active?.remainingHours(at: now) ?? 0, metrics: m)
                        .position(x: m.width / 2, y: m.dialCenter)
                }
            }
        }
        .frame(width: m.width, height: m.height)
    }

    private func timer(hours: Double, metrics m: FastHousing.Metrics) -> some View {
        Button {
            app.sheet = .fast(store.active == nil ? .new : .edit, fromDial: true)
        } label: {
            ZStack {
                // The recess the timer sits in, and its fixed index.
                Circle()
                    .fill(Palette.body.recessed())
                    .plasticGrain(Housing.grain)
                    .frame(width: m.dial + 16, height: m.dial + 16)
                TimerIndex()
                    .frame(width: 10, height: 7)
                    .offset(y: -(m.dial / 2 + 4))
                TimerDisc(hours: hours)
                    .frame(width: m.dial, height: m.dial)
                    .opacity(flight.isFlying ? 0 : 1)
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
            // reference, and shrinks on short screens so the log still shows.
            clock = min(width - 96, max(height * 0.40, 220), 320)
            dial = (clock * 0.44).rounded()
            clockCenter = 14 + clock / 2
            dialCenter = clockCenter + clock / 2 + 22 + dial / 2
            tail = dial / 2 + 26
            self.height = dialCenter + tail
        }
    }

    let metrics: Metrics

    var body: some View {
        let shape = TeardropShape(metrics: metrics)
        shape
            .fill(Palette.body.raised())
            .overlay {
                // The body rolls away from the light toward its tail.
                LinearGradient(stops: [.init(color: .clear, location: 0.55), .init(color: .black.opacity(0.05), location: 1)],
                               startPoint: .top, endPoint: .bottom)
                    .clipShape(shape)
            }
            .innerShadow(shape, color: .black.opacity(0.08), radius: 3)
            .plasticGrain(Housing.grain)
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
