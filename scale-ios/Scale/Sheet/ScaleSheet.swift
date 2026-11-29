import SwiftUI

/// The scale sheet (Figma 10:1037): spawned by Log on the home screen.
///
/// Top to bottom: Liquid Glass close and confirm; the scale; the swipe hint;
/// the plain reading; the clock display and the unit keys side by side.
/// The weight is set by swiping: directly on the dial, or anywhere after a
/// slight hold (`ScrubRecognizer`).
struct ScaleSheet: View {
    let store: WeightStore
    let onLogged: (WeightEntry) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("unit") private var unitRaw = WeightUnit.pounds.rawValue
    /// How many sessions have turned the dial. The hint retires after three.
    @AppStorage("scrubSessions") private var scrubSessions = 0

    @State private var dial: DialModel
    @State private var tilt = TiltSensor.shared
    @State private var date = Date.now
    @State private var dateEdited = false
    @State private var showsHint: Bool
    @State private var dialFrame: CGRect = .zero

    private static let space = "scaleSheet"

    init(store: WeightStore, unit: WeightUnit, onLogged: @escaping (WeightEntry) -> Void) {
        self.store = store
        self.onLogged = onLogged
        let start = store.latest.map { $0.value(in: unit) } ?? unit.firstRunWeight
        _dial = State(initialValue: DialModel(unit: unit, weight: start))
        _showsHint = State(initialValue: UserDefaults.standard.integer(forKey: "scrubSessions") < 3)
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .top) {
                scrubSurface

                VStack(spacing: 0) {
                    ScaleGauge(dial: dial, tilt: tilt)
                        .padding(.horizontal, 16)
                        .padding(.top, 36)
                        .onGeometryChange(for: CGRect.self) { proxy in
                            proxy.frame(in: .named(Self.space))
                        } action: { frame in
                            dialFrame = frame
                        }
                        .accessibilityElement()
                        .accessibilityLabel("Scale")
                        .accessibilityValue(WeightFormat.spoken(dial.reading, dial.unit))
                        .accessibilityHint("Swipe up or down to change the weight by a tenth")
                        .accessibilityAdjustableAction { direction in
                            switch direction {
                            case .increment: dial.adjust(byTenths: 1)
                            case .decrement: dial.adjust(byTenths: -1)
                            @unknown default: break
                            }
                        }

                    // A fixed slot, so the reading below never shifts when the hint leaves.
                    ZStack {
                        if showsHint {
                            SwipeHint()
                                .transition(
                                    .asymmetric(
                                        insertion: .opacity.combined(with: .offset(y: -6)),
                                        removal: .opacity.combined(with: .scale(scale: 0.96))
                                    )
                                )
                        }
                    }
                    .frame(height: 44)
                    .padding(.top, 18)
                    .allowsHitTesting(false)

                    Spacer(minLength: 16)

                    WeightReadout(value: dial.reading, unit: dial.unit)
                        .padding(.horizontal, 24)
                        .allowsHitTesting(false)

                    Spacer(minLength: 24)

                    HStack(alignment: .top) {
                        ClockDisplay(date: $date, isLive: !dateEdited) {
                            dateEdited = true
                        }
                        Spacer(minLength: 16)
                        UnitKeys(selection: dial.unit) { unit in
                            select(unit)
                        }
                    }
                    .padding(.horizontal, 28)
                    .padding(.bottom, 28)
                }
            }
            .coordinateSpace(.named(Self.space))
            .background { PlasticSurface() }
            .toolbar { toolbar }
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground { PlasticSurface() }
        .interactiveDismissDisabled(dial.isHeld)
        .onAppear { tilt.begin() }
        .onDisappear { tilt.end() }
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
            .gesture(ScrubGesture(dial: dial, dialFrame: dialFrame))
            .accessibilityHidden(true)
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Close", systemImage: "xmark", role: .close) {
                dismiss()
            }
        }
        ToolbarItem(placement: .confirmationAction) {
            Button("Log \(WeightFormat.spoken(dial.reading, dial.unit))", systemImage: "checkmark", role: .confirm) {
                log()
            }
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

    private func log() {
        let entry = store.add(kilograms: dial.kilograms, date: dateEdited ? min(date, .now) : .now)
        Feedback.shared.commit()
        onLogged(entry)
        dismiss()
    }
}

#Preview {
    Color.clear.sheet(isPresented: .constant(true)) {
        ScaleSheet(store: .preview, unit: .pounds) { _ in }
    }
}
