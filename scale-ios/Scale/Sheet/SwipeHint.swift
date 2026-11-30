import SwiftUI

/// "Swipe to select weight", with a finger going left to right (brief).
///
/// A small toast set into the housing rather than floating glass: it isn't a
/// control, and on this sheet glass means "tap me". The finger acts out the real
/// gesture — press, slide right, lift, rest — so it teaches the hold as well as
/// the swipe. It leaves as soon as the dial has been turned, and stops appearing
/// once someone has used the dial a few times.
struct SwipeHint: View {
    var text: LocalizedStringKey = "Swipe to select weight"
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isDemonstrating = true

    var body: some View {
        HStack(spacing: 8) {
            finger
                .frame(width: 34, height: 20)

            Text(text)
                .font(.footnote.weight(.medium))
                // Never wraps into the reading below it, at any text size.
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .foregroundStyle(Palette.ink.opacity(0.82))  // ≥ 4.5:1 on the recessed capsule
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background {
            Capsule(style: .continuous)
                .fill(Palette.underside.opacity(0.22).recessed())
        }
        // VoiceOver users get the dial's own hint (swipe up or down); this one would contradict it.
        .accessibilityHidden(true)
        // Demonstrate a few times, then rest (moving content shouldn't loop indefinitely).
        .task {
            try? await Task.sleep(for: .seconds(4.9))  // under WCAG 2.2.2's 5 s
            // Settle, don't jump: the finger may be mid-slide when the demo ends.
            withAnimation(.easeOut(duration: 0.2)) { isDemonstrating = false }
        }
    }

    @ViewBuilder
    private var finger: some View {
        let icon = Image(systemName: "hand.point.up.left.fill")
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(Palette.inkSecondary)
        if reduceMotion || !isDemonstrating {
            icon.transition(.opacity)
        } else {
            icon.phaseAnimator(FingerPhase.allCases) { view, phase in
                view
                    .scaleEffect(phase.scale, anchor: .bottom)
                    .offset(x: phase.x)
                    .opacity(phase.opacity)
            } animation: { phase in
                phase.animation
            }
            .transition(.opacity)
        }
    }
}

/// One loop of the demonstrated gesture. Each case is the state animated *to*.
private enum FingerPhase: CaseIterable {
    case press, slide, lift, rest

    var x: CGFloat {
        switch self {
        case .press: -8
        case .slide, .lift: 10
        case .rest: -8
        }
    }

    /// Pressed, the fingertip flattens a little toward the surface.
    var scale: CGFloat {
        switch self {
        case .press, .slide: 0.86
        case .lift, .rest: 1
        }
    }

    var opacity: Double {
        switch self {
        case .press, .slide: 1
        case .lift, .rest: 0
        }
    }

    var animation: Animation {
        switch self {
        case .press: .easeOut(duration: 0.16)       // the hold, same length as the real one
        case .slide: .easeInOut(duration: 0.6)
        case .lift: .easeOut(duration: 0.2)
        case .rest: .linear(duration: 0.7)          // invisible: returns to the start
        }
    }
}
