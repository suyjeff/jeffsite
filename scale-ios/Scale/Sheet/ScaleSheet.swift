import SwiftUI

/// The scale sheet (Figma 10:1037): spawned by Log on the home screen.
///
/// Top to bottom: Liquid Glass close and confirm; the scale; the swipe hint;
/// the plain reading; the clock display and the unit keys side by side.
/// The weight is set by swiping: directly on the dial, or anywhere after a
/// slight hold (`ScrubRecognizer`).
struct ScaleSheet: View {
    /// Hands the chosen weight back to Home, which adds it once the sheet has
    /// zoomed away, so the new row, the stats and the gauge animate in view.
    let onLog: (_ kilograms: Double, _ date: Date) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("unit") private var unitRaw = WeightUnit.pounds.rawValue
    /// How many sessions have turned the dial. The hint retires after three.
    @AppStorage("scrubSessions") private var scrubSessions = 0

    @State private var dial: DialModel
    @State private var tilt = TiltSensor.shared
    @State private var date = Date.now
    @State private var dateEdited = false
    /// Confirmed while the dial was still turning: waiting for it to seat.
    @State private var isLogging = false
    @State private var pendingLog: Task<Void, Never>?
    @State private var showsHint: Bool
    /// Touch zones for `ScrubRecognizer`: the housing, and the band below it (hint
    /// and reading) where a swipe also engages at once — the hint says "Swipe", so
    /// swiping on it has to work without the hold.
    @State private var zones = TouchZones()

    init(latest: WeightEntry?, unit: WeightUnit, onLog: @escaping (_ kilograms: Double, _ date: Date) -> Void) {
        self.onLog = onLog
        let start = latest.map { $0.value(in: unit) } ?? unit.firstRunWeight
        _dial = State(initialValue: DialModel(unit: unit, weight: start, kilograms: latest?.kilograms))
        _showsHint = State(initialValue: UserDefaults.standard.integer(forKey: "scrubSessions") < 3)
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .top) {
                scrubSurface

                VStack(spacing: 0) {
                    ScaleGauge(dial: dial, tilt: tilt)
                        // Measured before padding: only the housing counts as "on the dial".
                        .background(ZoneProbe { zones.dial = $0 }.allowsHitTesting(false))
                        .padding(.horizontal, 16)
                        .padding(.top, 36)
                        .accessibilityElement()
                        .accessibilityLabel("Scale")
                        .modifier(DialValue(dial: dial))
                        .accessibilityHint("Swipe up or down to change the weight by a tenth. More steps are in the actions rotor.")
                        .accessibilityAdjustableAction { direction in
                            switch direction {
                            case .increment: dial.adjust(byTenths: 1)
                            case .decrement: dial.adjust(byTenths: -1)
                            @unknown default: break
                            }
                        }
                        // Bigger steps, so assistive tech can reach any weight quickly.
                        .accessibilityAction(named: "Up 1 \(dial.unit.symbol)") { dial.adjust(byTenths: 10) }
                        .accessibilityAction(named: "Down 1 \(dial.unit.symbol)") { dial.adjust(byTenths: -10) }
                        .accessibilityAction(named: "Up 10 \(dial.unit.symbol)") { dial.adjust(byTenths: 100) }
                        .accessibilityAction(named: "Down 10 \(dial.unit.symbol)") { dial.adjust(byTenths: -100) }

                    // The space between the scale and the controls. The reading is
                    // centered in it; the hint floats at its top without pushing the
                    // reading off center (and the reading never moves when it leaves).
                    ZStack(alignment: .top) {
                        LiveReadout(dial: dial)
                            .padding(.horizontal, 24)
                            .allowsHitTesting(false)
                            .background(ZoneProbe { zones.readout = $0 }.allowsHitTesting(false))
                            .frame(maxWidth: .infinity, maxHeight: .infinity)

                        ZStack {
                            if showsHint {
                                SwipeHint()
                                    .transition(
                                        .asymmetric(
                                            insertion: reduceMotion ? .opacity : .opacity.combined(with: .offset(y: -6)),
                                            removal: reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96))
                                        )
                                    )
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .padding(.top, 16)
                        .allowsHitTesting(false)
                        .background(ZoneProbe { zones.hint = $0 }.allowsHitTesting(false))
                    }
                    .frame(maxHeight: .infinity)

                    HStack(alignment: .top) {
                        ClockDisplay(date: $date, isLive: !dateEdited) {
                            dateEdited = true
                        }
                        Spacer(minLength: 16)
                        UnitKeys(selection: dial.unit) { unit in
                            select(unit)
                        }
                    }
                    .padding(.horizontal, 18)  // two displays + keys fit a 375-pt phone
                    .padding(.bottom, 28)
                }
            }
            // One leather pass (the presentation background), not two: fewer full-screen
            // shader fills during the morph back into Log.
            .containerBackground(.clear, for: .navigation)
            .toolbar { toolbar }
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground { LeatherSurface() }
        .interactiveDismissDisabled(dial.isHeld)
        .onAppear { tilt.begin() }
        .onDisappear {
            tilt.end()
            pendingLog?.cancel()  // closed or swiped away first: log nothing
        }
        .onChange(of: dial.completedScrubs) { old, new in
            guard old == 0, new > 0 else { return }
            scrubSessions += 1
            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.35, bounce: 0)) {
                showsHint = false
            }
        }
    }

    // MARK: Pieces

    /// The whole sheet behind the controls: a hold anywhere here arms the dial;
    /// a horizontal swipe starting on the dial engages it at once.
    private var scrubSurface: some View {
        Color.clear
            .contentShape(Rectangle())
            .gesture(ScrubGesture(dial: dial, zones: zones))
            .accessibilityHidden(true)
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Close", systemImage: "xmark", role: .close) {
                pendingLog?.cancel()
                dismiss()
            }
        }
        ToolbarItem(placement: .confirmationAction) {
            Button("Log weight", systemImage: "checkmark", role: .confirm) {
                log()
            }
            // Not `.disabled(isLogging)`: that greys the check out at the very moment
            // the sheet starts morphing back into Log. `log()` ignores repeat taps.
            .buttonStyle(.glassProminent)
            .tint(Palette.signal)
        }
    }

    // MARK: Actions

    private func select(_ unit: WeightUnit) {
        withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .snappy(duration: 0.28)) {
            dial.setUnit(unit)
        }
        unitRaw = unit.rawValue
    }

    /// Logs what the scale shows. Confirmed mid-spin, it lets the dial seat first
    /// (at most a second or so), so the weight logged is the one on the readout.
    private func log() {
        guard !isLogging else { return }
        isLogging = true
        // The usual case: the dial is at rest, so the sheet starts morphing back into
        // Log on this very frame, with the commit's clunk.
        guard dial.isMoving || dial.isHeld else { return commitAndDismiss() }
        pendingLog = Task { @MainActor in
            // A finger still on the dial is still choosing: wait for it to lift
            // (no deadline), then give the dial up to 2 s to seat.
            while dial.isHeld, !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(16))
            }
            let deadline = ContinuousClock.now + .seconds(2)
            while dial.isMoving, ContinuousClock.now < deadline, !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(16))
            }
            guard !Task.isCancelled else { return }
            commitAndDismiss()
        }
    }

    private func commitAndDismiss() {
        onLog(dial.kilograms, dateEdited ? min(date, .now) : .now)
        Feedback.shared.commit()
        dismiss()
    }
}

#Preview {
    Color.clear.sheet(isPresented: .constant(true)) {
        ScaleSheet(latest: WeightStore.preview.latest, unit: .pounds) { _, _ in }
    }
}

/// The reading, observed in its own view so a detent re-renders only the number,
/// not the whole sheet (a fast spin crosses up to ~70 detents a second).
private struct LiveReadout: View {
    let dial: DialModel

    var body: some View {
        WeightReadout(value: dial.reading, unit: dial.unit)
    }
}

/// The dial's VoiceOver value, observed in a modifier for the same reason.
private struct DialValue: ViewModifier {
    let dial: DialModel

    func body(content: Content) -> some View {
        content.accessibilityValue(WeightFormat.spoken(dial.reading, dial.unit))
    }
}
