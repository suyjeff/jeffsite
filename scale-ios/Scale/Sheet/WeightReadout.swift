import SwiftUI

/// The plain reading (Figma 10:1116): "the most standard, non-textured thing on the
/// screen so that the user has a nice and readable reading". No grain, no shadow,
/// with the unit in a small outlined box as sketched ("160.3 [lb]"). Set in the
/// dial's own compressed numeral face, heavier, so the reading and the dial match.
struct WeightReadout: View {
    let value: Double
    let unit: WeightUnit

    var body: some View {
        DialReadout(text: WeightFormat.number(value), value: value, unit: unit.symbol)
    }
}

/// The reading under a dial: a big number in the numeral face and its unit in a
/// small outlined box. The scale shows "160.3 [lb]", the timer "16:00 [hr]".
struct DialReadout: View {
    let text: String
    /// Drives the digit roll.
    let value: Double
    let unit: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(text)
                .font(Numerals.font(size: 104, weight: .heavy))
                .monospacedDigit()
                .tracking(-0.5)
                .contentTransition(.numericText(value: value))
                .foregroundStyle(Palette.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)

            Text(unit)
                .font(Numerals.font(size: 26, weight: .bold))
                .foregroundStyle(Palette.ink.opacity(0.8))
                .padding(.horizontal, 7)
                .padding(.vertical, 1)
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
