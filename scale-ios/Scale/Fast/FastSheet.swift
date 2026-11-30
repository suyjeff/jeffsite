import SwiftUI

/// The fast sheet (owner's sketch, round 5 notes): the scale sheet's anatomy
/// around the kitchen timer, on glossy neutral plastic. Liquid Glass close and a
/// teal confirm; the timer, large; the swipe hint; the reading, "16 [hr] 00 [min]";
/// and one key, "notify", at the right, latched by default.
///
/// The dial turns under the finger by angle (`RotaryGesture`): put a finger
/// anywhere on it and go round. Elsewhere on the sheet, the scale's hold-and-swipe
/// turns it too. Opened from + to start a fast, or from Fast home's timer to
/// change the running one, where the knob shows the time left.
struct FastSheet: View {
    enum Mode: Equatable {
        case new
        /// Changing the running fast; turning the timer to 0 ends it.
        case edit
    }

    let mode: Mode
    /// Hands the setting back; the caller starts or updates the fast.
    let onCommit: (_ hours: Double, _ notifies: Bool) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(DialFlight.self) private var flight

    @State private var dial: TimerDialModel
    @State private var notifies: Bool
    @State private var showsHint: Bool
    @State private var isCommitting = false
    @State private var pendingCommit: Task<Void, Never>?
    @State private var zones = TouchZones()
    /// The disc and knob are flying to Fast home: this copy steps aside.
    @State private var handedOff = false

    init(mode: Mode, hours: Double, notifies: Bool, onCommit: @escaping (_ hours: Double, _ notifies: Bool) -> Void) {
        self.mode = mode
        self.onCommit = onCommit
        _dial = State(initialValue: TimerDialModel(hours: hours))
        _notifies = State(initialValue: notifies)
        // Shown every time, until the dial is turned (owner, round 6).
        _showsHint = State(initialValue: true)
    }

    var body: some View {
        NavigationStack {
            GeometryReader { proxy in
                ZStack(alignment: .top) {
                    // Behind everything: turning by angle on the dial, hold-and-swipe elsewhere.
                    Color.clear
                        .contentShape(Rectangle())
                        .gesture(ScrubGesture(dial: dial, zones: zones, excludesDial: true))
                        .gesture(RotaryGesture(dial: dial, zones: zones))
                        .accessibilityHidden(true)

                    VStack(spacing: 0) {
                        LiveTimer(dial: dial, showsRotor: !handedOff)
                            .background(ZoneProbe { zones.dial = $0 }.allowsHitTesting(false))
                            .background(ZoneProbe { flight.sourceView = $0 }.allowsHitTesting(false))
                            // As large as the width allows, but never so tall that the
                            // reading has no room (a 667 pt phone).
                            .frame(width: min(proxy.size.width - 24, proxy.size.height * 0.56))
                            .padding(.top, 12)
                            .allowsHitTesting(false)
                            .accessibilityElement()
                            .accessibilityLabel("Timer")
                            .modifier(TimerValue(dial: dial))
                            .accessibilityHint("Swipe up or down to change it by a quarter hour.")
                            .accessibilityAdjustableAction { direction in
                                switch direction {
                                case .increment: dial.adjust(byQuarters: 1)
                                case .decrement: dial.adjust(byQuarters: -1)
                                @unknown default: break
                                }
                            }
                            .accessibilityAction(named: "Up 1 hour") { dial.adjust(byQuarters: 4) }
                            .accessibilityAction(named: "Down 1 hour") { dial.adjust(byQuarters: -4) }

                        ZStack(alignment: .top) {
                            LiveTimerReadout(dial: dial)
                                .padding(.horizontal, 24)
                                .allowsHitTesting(false)
                                .background(ZoneProbe { zones.readout = $0 }.allowsHitTesting(false))
                                // Centered below the hint's slot, so the two never overlap.
                                .padding(.top, 54)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)

                            ZStack {
                                if showsHint {
                                    SwipeHint(text: "Turn the dial to set the timer")
                                        .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
                                }
                            }
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .padding(.top, 10)
                            .allowsHitTesting(false)
                            .background(ZoneProbe { zones.hint = $0 }.allowsHitTesting(false))
                        }
                        .frame(maxHeight: .infinity)

                        HStack {
                            Spacer()
                            LatchKey(isOn: $notifies, legend: "notify", accessibilityLabel: "Notify when done")
                        }
                        .padding(.horizontal, 24)
                        .padding(.bottom, 28)
                    }
                }
            }
            .containerBackground(.clear, for: .navigation)
            .toolbar { toolbar }
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground { PlasticSurface() }
        .interactiveDismissDisabled(dial.isHeld)
        .onDisappear { pendingCommit?.cancel() }
        .onChange(of: dial.completedScrubs) { old, new in
            guard old == 0, new > 0 else { return }
            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.35, bounce: 0)) {
                showsHint = false
            }
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Close", systemImage: "xmark", role: .close) {
                pendingCommit?.cancel()
                dismiss()
            }
        }
        ToolbarItem(placement: .confirmationAction) {
            Button(mode == .new ? "Start fast" : "Update fast", systemImage: "checkmark", role: .confirm) {
                commit()
            }
            .buttonStyle(.glassProminent)
            .tint(Palette.teal)
        }
    }

    /// Confirmed mid-spin, the dial seats first (as on the scale), so the time set
    /// is the one on the readout.
    private func commit() {
        guard !isCommitting else { return }
        isCommitting = true
        guard dial.isMoving || dial.isHeld else { return finish() }
        pendingCommit = Task { @MainActor in
            while dial.isHeld, !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(16))
            }
            let deadline = ContinuousClock.now + .seconds(2)
            while dial.isMoving, ContinuousClock.now < deadline, !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(16))
            }
            guard !Task.isCancelled else { return }
            finish()
        }
    }

    private func finish() {
        let hours = dial.hours
        onCommit(hours, notifies)
        Feedback.shared.commit()
        // The sheet goes while the turning part of the timer flies to its place on
        // Fast home (owner: "the dial itself should move seamlessly").
        if hours > 0, !reduceMotion, flight.launch(hours: hours) {
            handedOff = true
        }
        dismiss()
    }
}

/// The timer, observed on its own so a detent redraws only the dial.
private struct LiveTimer: View {
    let dial: TimerDialModel
    let showsRotor: Bool

    var body: some View {
        TimerDial(hours: dial.position, showsRotor: showsRotor)
    }
}

private struct LiveTimerReadout: View {
    let dial: TimerDialModel

    var body: some View {
        TimeReadout(hours: dial.reading)
    }
}

private struct TimerValue: ViewModifier {
    let dial: TimerDialModel

    func body(content: Content) -> some View {
        content.accessibilityValue(DurationFormat.spoken(dial.reading * 3600))
    }
}
