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
                    UnitKey(unit: unit, isLatched: unit == selection) {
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
    static let size = CGSize(width: 54, height: 34)
    static let gap: CGFloat = 2
    static let trayInset: CGFloat = 3
    static let trayRadius: CGFloat = 6
    static let keyRadius: CGFloat = 3.5
    /// Height of the key's front face visible below its top when the key is up.
    static let skirtUp: CGFloat = 6
    /// …when latched down: most of the travel is hidden inside the tray.
    static let skirtDown: CGFloat = 0.75
    /// Height of the whole bank, so the clock can match it (Figma: "same size as these switches").
    static var bankHeight: CGFloat { size.height + skirtUp + trayInset * 2 }
}

/// One key and its touch handling.
///
/// A latching key catches at the *bottom of the press*, while the finger is still
/// on it, not when the finger lifts: press → pre-travel (soft click) → 45 ms later
/// it latches (the clack, and the other key springs up). A tap shorter than that
/// latches as it lifts. Sliding well off the key before it latches cancels.
private struct UnitKey: View {
    let unit: WeightUnit
    let isLatched: Bool
    let onLatch: () -> Void

    @State private var isPressed = false
    @State private var isCancelled = false
    @State private var latchTask: Task<Void, Never>?

    private static let latchDelay: Duration = .milliseconds(45)
    private static let cancelDistance: CGFloat = 36

    var body: some View {
        PianoKey(isLatched: isLatched, isPressed: isPressed)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard !isCancelled else { return }
                        let drift = hypot(value.translation.width, value.translation.height)
                        if drift > Self.cancelDistance {
                            cancelPress()
                            return
                        }
                        guard !isPressed else { return }
                        isPressed = true
                        guard !isLatched else { return }
                        latchTask = Task { @MainActor in
                            try? await Task.sleep(for: Self.latchDelay)
                            guard !Task.isCancelled, isPressed else { return }
                            onLatch()
                        }
                    }
                    .onEnded { _ in
                        if isPressed, !isCancelled, !isLatched {
                            latchTask?.cancel()
                            onLatch()
                        }
                        latchTask = nil
                        isPressed = false
                        isCancelled = false
                    }
            )
            .accessibilityElement()
            .accessibilityAddTraits(isLatched ? AccessibilityTraits([.isButton, .isSelected]) : AccessibilityTraits.isButton)
            .accessibilityLabel(unit.spokenName.capitalized)
            // Voice Control: "Tap lb" should work, since "lb" is what's printed.
            .accessibilityInputLabels([unit.spokenName.capitalized, unit.symbol])
            .accessibilityHint(isLatched ? "" : "Shows weights in \(unit.spokenName)")
            .accessibilityAction { onLatch() }
            .accessibilityShowsLargeContentViewer {
                Text(unit.symbol)
            }
    }

    private func cancelPress() {
        latchTask?.cancel()
        latchTask = nil
        isPressed = false
        isCancelled = true
    }
}

/// One graphite key, drawn. `travel` 0 is fully up, 1 fully latched.

private struct PianoKey: View {
    let isLatched: Bool
    let isPressed: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Pressing an up key takes it to the pre-travel point (it hasn't latched yet);
    /// a latched key under the finger bottoms out a little further.
    private var travel: CGFloat {
        switch (isLatched, isPressed) {
        case (true, true): 1.12
        case (true, false): 1
        case (false, true): 0.6
        case (false, false): 0
        }
    }

    var body: some View {
        let skirt = KeyMetrics.skirtUp - (KeyMetrics.skirtUp - KeyMetrics.skirtDown) * travel
        let drop = (KeyMetrics.skirtUp - skirt)

        ZStack(alignment: .top) {
            // Front face (skirt): the part of the key below its top, in shadow.
            RoundedRectangle(cornerRadius: KeyMetrics.keyRadius, style: .continuous)
                .fill(Palette.keySide)
                .frame(height: KeyMetrics.size.height + skirt)
                .offset(y: drop)

            // Top face: satin graphite, lit from above. A latched key sits below the
            // tray's rim, so the rim shades it and its top reads darker.
            RoundedRectangle(cornerRadius: KeyMetrics.keyRadius, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: travel > 0.5
                            ? [Palette.keyTopLatched, Palette.keyTopLatched]
                            : [Palette.keyTopLit, Palette.keyTop],
                        startPoint: .top, endPoint: .bottom
                    )
                    .shadow(.inner(color: .white.opacity(travel > 0.5 ? 0.06 : 0.22), radius: 0.5, x: 0, y: 0.8))
                    .shadow(.inner(color: .black.opacity(0.35), radius: 0.8, x: 0, y: -0.6))
                )
                .plasticGrain(0.03)
                .overlay(alignment: .top) {
                    // The tray rim's shadow falling onto a recessed key.
                    LinearGradient(colors: [.black.opacity(0.5), .clear], startPoint: .top, endPoint: .bottom)
                        .frame(height: 6)
                        .opacity(Double(min(max(travel - 0.4, 0) / 0.6, 1)))
                        .clipShape(RoundedRectangle(cornerRadius: KeyMetrics.keyRadius, style: .continuous))
                }
                .frame(height: KeyMetrics.size.height)
                .offset(y: drop)
        }
        .frame(width: KeyMetrics.size.width, height: KeyMetrics.size.height + KeyMetrics.skirtUp, alignment: .top)
        // A raised key throws a short shadow onto the tray floor; a latched one barely does.
        .shadow(color: .black.opacity(0.28 * (1 - Double(min(travel, 1)) * 0.75)), radius: 1.2, x: 0, y: 1.5)
        .contentShape(Rectangle())
        // Spring-loaded keys pop up with a little bounce; going down is a firm, damped press.
        // Down is a firm, damped press. Up is spring-loaded but stops at its top
        // stop (no overshoot past it) and lands with the pop in `keyLatch` (~35 ms).
        .animation(
            reduceMotion ? .easeOut(duration: 0.12)
                : (isLatched || isPressed ? .spring(response: 0.12, dampingFraction: 0.9)
                                          : .spring(response: 0.14, dampingFraction: 0.82)),
            value: travel
        )
        .onChange(of: isPressed) { _, pressed in
            guard pressed else { return }
            if isLatched { Feedback.shared.keyBottom() } else { Feedback.shared.keyPress() }
        }
        .onChange(of: isLatched) { _, latched in
            if latched { Feedback.shared.keyLatch() }
        }
    }
}
