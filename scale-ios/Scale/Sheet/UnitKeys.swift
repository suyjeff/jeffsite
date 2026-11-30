import SwiftUI

/// The lb / kg switch: a two-key bank of Braun-style piano keys set into the housing.
///
/// Mechanically interlocked like the radio buttons in the inspo: exactly one key
/// is always latched down (recessed), pressing the other latches it and pops the
/// first back up. Labels are silk-screened on the housing below the keys.
struct UnitKeys: View {
    let selection: WeightUnit
    let onSelect: (WeightUnit) -> Void

    var body: some View {
        VStack(spacing: 7) {
            HStack(spacing: KeyMetrics.gap) {
                ForEach(WeightUnit.allCases) { unit in
                    UnitKey(
                        label: unit.spokenName.capitalized,
                        // Voice Control: "Tap lb" should work, since "lb" is what's printed.
                        inputLabels: [unit.spokenName.capitalized, unit.symbol],
                        hint: "Shows weights in \(unit.spokenName)",
                        isLatched: unit == selection
                    ) {
                        guard unit != selection else { return }
                        onSelect(unit)
                    }
                }
            }
            .padding(KeyMetrics.trayInset)
            .background {
                // The slot the keys sit in, cut into the housing.
                RoundedRectangle(cornerRadius: KeyMetrics.trayRadius, style: .continuous)
                    .fill(Palette.underside.opacity(0.55).recessed())
            }

            HStack(spacing: KeyMetrics.gap) {
                ForEach(WeightUnit.allCases) { unit in
                    Text(unit.symbol)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Palette.inkSecondary)
                        .frame(width: KeyMetrics.size.width)
                }
            }
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Units")
    }
}

enum KeyMetrics {
    static let size = CGSize(width: 60, height: 46)
    static let gap: CGFloat = 2
    static let trayInset: CGFloat = 3
    static let trayRadius: CGFloat = 6
    static let keyRadius: CGFloat = 3.5
    /// The key's front face, visible below its top. Constant: a pressed key never
    /// changes size (that left a gap in the tray); color and shadow show the press.
    static let skirt: CGFloat = 4
    /// Height of everything inside the tray. The clock matches it, so the two
    /// controls are the same height (owner: "they should be the same height").
    static var faceHeight: CGFloat { size.height + skirt }
}

/// A single push-on, push-off key in its own tray, with its legend below: the
/// fast sheet's "notify" switch. Starts latched when `isOn` is true.
struct LatchKey: View {
    @Binding var isOn: Bool
    let legend: String
    let accessibilityLabel: String

    var body: some View {
        VStack(spacing: 7) {
            UnitKey(label: accessibilityLabel, inputLabels: [accessibilityLabel, legend], hint: "", isLatched: isOn, latchesOnly: false) {
                isOn.toggle()
            }
            .accessibilityAddTraits(.isToggle)
            .padding(KeyMetrics.trayInset)
            .background {
                RoundedRectangle(cornerRadius: KeyMetrics.trayRadius, style: .continuous)
                    .fill(Palette.underside.opacity(0.55).recessed())
            }
            Text(legend)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Palette.inkSecondary)
                .accessibilityHidden(true)
        }
    }
}

/// One key and its touch handling.
///
/// A latching key catches at the *bottom of the press*, while the finger is still
/// on it, not when the finger lifts: press → pre-travel (soft click) → 45 ms later
/// it latches (the clack, and the other key springs up). A tap shorter than that
/// latches as it lifts. Sliding well off the key before it latches cancels.
private struct UnitKey: View {
    let label: String
    let inputLabels: [String]
    let hint: String
    let isLatched: Bool
    /// Radio keys only latch; a push-on, push-off key also releases when pressed.
    var latchesOnly = true
    let onLatch: () -> Void

    @State private var isPressed = false
    @State private var latchTask: Task<Void, Never>?

    private static let latchDelay: Duration = .milliseconds(45)
    private static let cancelDistance: CGFloat = 36

    var body: some View {
        PianoKey(isLatched: isLatched, isPressed: isPressed)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        // Slide well off the key to cancel; slide back on to resume.
                        let drift = hypot(value.translation.width, value.translation.height)
                        if drift > Self.cancelDistance {
                            cancelPress()
                            return
                        }
                        guard !isPressed else { return }
                        isPressed = true
                        guard !isLatched || !latchesOnly else { return }
                        latchTask = Task { @MainActor in
                            try? await Task.sleep(for: Self.latchDelay)
                            guard !Task.isCancelled, isPressed else { return }
                            latchTask = nil
                            onLatch()
                        }
                    }
                    .onEnded { _ in
                        // A tap shorter than the latch delay acts as it lifts.
                        if isPressed, let latchTask {
                            latchTask.cancel()
                            onLatch()
                        }
                        latchTask = nil
                        isPressed = false
                    }
            )
            .accessibilityElement()
            .accessibilityAddTraits(isLatched ? AccessibilityTraits([.isButton, .isSelected]) : AccessibilityTraits.isButton)
            .accessibilityLabel(label)
            .accessibilityInputLabels(inputLabels)
            .accessibilityHint(isLatched && latchesOnly ? "" : hint)
            .accessibilityAction { onLatch() }
            .accessibilityShowsLargeContentViewer {
                Text(inputLabels.last ?? label)
            }
    }

    private func cancelPress() {
        latchTask?.cancel()
        latchTask = nil
        isPressed = false
    }
}

/// One graphite key, drawn. It never moves or resizes. Its state is all light:
/// - up: lit satin graphite with a bright top edge, throwing a short shadow on the tray;
/// - under the finger: a step darker, its shadow tucked in;
/// - latched: clearly darker graphite, still gray, in the shadow of the tray's rim,
///   with no shadow of its own, so it reads as sunk into the housing.
private struct PianoKey: View {
    let isLatched: Bool
    let isPressed: Bool

    /// 0 up, 1 latched; pressing an up key takes it most of the way.
    private var depth: Double {
        switch (isLatched, isPressed) {
        case (true, _): 1
        case (false, true): 0.65
        case (false, false): 0
        }
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: KeyMetrics.keyRadius, style: .continuous)
        let d = depth

        ZStack(alignment: .top) {
            // Front face (skirt): the part of the key below its top, in shadow.
            shape
                .fill(Palette.keySide.mix(with: .black, by: 0.35 * d))
                .frame(height: KeyMetrics.faceHeight)

            // Top face: satin graphite lit from above, darkening as it goes down.
            shape
                .fill(
                    LinearGradient(
                        colors: [
                            Palette.keyTopLit.mix(with: Palette.keyTopLatched, by: d),
                            Palette.keyTop.mix(with: Palette.keyTopLatched, by: d),
                        ],
                        startPoint: .top, endPoint: .bottom
                    )
                    .shadow(.inner(color: .white.opacity(0.22 * (1 - d) + 0.04), radius: 0.5, x: 0, y: 0.8))
                    .shadow(.inner(color: .black.opacity(0.35), radius: 0.8, x: 0, y: -0.6))
                )
                .plasticGrain(0.03)
                .overlay(alignment: .top) {
                    // The tray rim's shadow falling across a sunk key.
                    LinearGradient(colors: [.black.opacity(0.55), .clear], startPoint: .top, endPoint: .bottom)
                        .frame(height: 10)
                        .opacity(d)
                        .clipShape(shape)
                }
                .overlay {
                    // Pressing the key that's already down still shows: a touch darker.
                    shape.fill(.black.opacity(isLatched && isPressed ? 0.12 : 0))
                }
                .frame(height: KeyMetrics.size.height)
        }
        .frame(width: KeyMetrics.size.width, height: KeyMetrics.faceHeight, alignment: .top)
        // A raised key throws a short shadow onto the tray floor; a latched one doesn't.
        .shadow(color: .black.opacity(0.30 * (1 - d)), radius: 1.4, x: 0, y: 1.6)
        .contentShape(Rectangle())
        // Color and shadow change quickly and cleanly; nothing moves.
        .animation(.easeOut(duration: isPressed || isLatched ? 0.08 : 0.16), value: d)
        .animation(.easeOut(duration: isPressed ? 0.08 : 0.16), value: isPressed)
        .onChange(of: isPressed) { _, pressed in
            guard pressed else { return }
            if isLatched { Feedback.shared.keyBottom() } else { Feedback.shared.keyPress() }
        }
        .onChange(of: isLatched) { _, latched in
            if latched { Feedback.shared.keyLatch() }
        }
    }
}
