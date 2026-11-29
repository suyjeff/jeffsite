import SwiftUI

/// "Swipe to select weight", with a finger gliding left and right (brief).
/// A small Liquid Glass capsule; it leaves as soon as the dial has been turned once,
/// and stops appearing once someone has used the dial a few times.
struct SwipeHint: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "hand.point.up.left.fill")
                .font(.system(size: 14, weight: .medium))
                .phaseAnimator(reduceMotion ? [0.0] : [-1.0, 1.0]) { finger, phase in
                    finger.offset(x: phase * 7)
                } animation: { _ in
                    .easeInOut(duration: 0.85)
                }
                .frame(width: 30)

            Text("Swipe to select weight")
                .font(.footnote.weight(.medium))
        }
        .foregroundStyle(Palette.inkSecondary)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .glassEffect(.regular, in: .capsule)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Swipe left or right on the scale to select a weight")
    }
}
