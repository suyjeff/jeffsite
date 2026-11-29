import SwiftUI

/// The plain reading (Figma 10:1116): "the most standard, non-textured thing on the
/// screen so that the user has a nice and readable reading". System type, no grain,
/// no shadow, with the unit in a small outlined box as sketched ("160.3 [lb]").
struct WeightReadout: View {
    let value: Double
    let unit: WeightUnit

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(WeightFormat.number(value))
                .font(.system(size: 76, weight: .medium))
                .monospacedDigit()
                .tracking(-1.2)
                .contentTransition(.numericText(value: value))
                .foregroundStyle(Palette.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)

            Text(unit.symbol)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Palette.ink.opacity(0.8))
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .overlay {
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .strokeBorder(Palette.ink.opacity(0.45), lineWidth: 1.2)
                }
                .contentTransition(.interpolate)
                // Sit the box on the numeral's baseline: "160.3 [lb]".
                .alignmentGuide(.firstTextBaseline) { $0[.bottom] }
        }
        .accessibilityHidden(true)  // the dial carries the value for VoiceOver
    }
}
