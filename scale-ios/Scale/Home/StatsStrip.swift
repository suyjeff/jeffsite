import SwiftUI

/// Low · Avg · High (owner, round 2): an inset plate of light brushed aluminum,
/// each value in the scale's compressed numeral face, each with a colored dot that
/// matches its mark on the gauge — blue bead for low, the red line for the average,
/// green bead for high. Left to right in the same order they sit on the gauge.
struct StatsStrip: View {
    let stats: WeightStats?
    let unit: WeightUnit
    @Environment(\.dynamicTypeSize) private var typeSize

    static let cornerRadius: CGFloat = 16

    var body: some View {
        // At accessibility sizes the columns stack so no value has to shrink.
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked ? AnyLayout(VStackLayout(spacing: 14)) : AnyLayout(HStackLayout(spacing: 0))
        let shape = RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous)

        layout {
            column("Low", dot: Palette.lowMarker, value: stats?.low.value(in: unit), spokenLabel: "Lowest")
            if !stacked { divider }
            column("Avg", dot: Palette.averageMarker, value: stats?.average(in: unit), spokenLabel: "Average")
            if !stacked { divider }
            column("High", dot: Palette.highMarker, value: stats?.high.value(in: unit), spokenLabel: "Highest")
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 8)
        .background { AluminumPlate(shape: shape) }
        // Inset into the housing: its edge shades the top, the floor lights the bottom.
        .innerShadow(shape, color: .black.opacity(0.26), radius: 2.4, y: 2.4)
        .innerShadow(shape, color: .white.opacity(0.75), radius: 0.7, y: -1)
        .animation(.spring(duration: 0.45, bounce: 0), value: stats)
        .animation(.spring(duration: 0.45, bounce: 0), value: unit)
    }

    /// An engraved divider: a dark line beside a light one.
    private var divider: some View {
        HStack(spacing: 0) {
            Rectangle().fill(.black.opacity(0.14)).frame(width: 0.5)
            Rectangle().fill(.white.opacity(0.55)).frame(width: 0.5)
        }
        .frame(height: 38)
        .accessibilityHidden(true)
    }

    private func column(_ title: String, dot: Color, value: Double?, spokenLabel: String) -> some View {
        VStack(spacing: 4) {
            HStack(spacing: 5) {
                ColorDot(color: dot)
                Text(title)
                    .font(.caption2.weight(.semibold))
                    .textCase(.uppercase)
                    .tracking(0.8)
                    .foregroundStyle(Palette.engraved)
            }

            HStack(alignment: .firstTextBaseline, spacing: 3) {
                if let value {
                    Text(WeightFormat.number(value))
                        .font(Numerals.font(.title, weight: .heavy))
                        .monospacedDigit()
                        .foregroundStyle(Palette.ink)
                        .contentTransition(.numericText(value: value))
                    Text(unit.symbol)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Palette.engraved)
                } else {
                    Text("—")
                        .font(Numerals.font(.title, weight: .heavy))
                        .foregroundStyle(Palette.engraved)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.8)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenLabel)
        .accessibilityValue(value.map { WeightFormat.spoken($0, unit) } ?? "No weights")
    }
}

/// Light brushed aluminum: fine horizontal brushing, a soft anisotropic sheen band
/// (brushed metal reflects in a stripe across the grain), cooler toward the bottom.
private struct AluminumPlate: View {
    let shape: RoundedRectangle

    var body: some View {
        shape
            .fill(Palette.aluminum)
            .overlay {
                LinearGradient(
                    stops: [
                        .init(color: .white.opacity(0.18), location: 0),
                        .init(color: .white.opacity(0.42), location: 0.22),
                        .init(color: .white.opacity(0.05), location: 0.50),
                        .init(color: .black.opacity(0.02), location: 0.80),
                        .init(color: .black.opacity(0.07), location: 1),
                    ],
                    startPoint: .top, endPoint: .bottom
                )
            }
            .clipShape(shape)
            .brushedMetal(0.045)
    }
}

/// A small glass dot, the same material as the beads on the gauge.
struct ColorDot: View {
    let color: Color
    var diameter: CGFloat = 8

    var body: some View {
        GlassBead(color: color, diameter: diameter, showsContactShadow: false)
            .accessibilityHidden(true)
    }
}

#Preview {
    StatsStrip(stats: WeightStats(entries: WeightStore.preview.entries), unit: .pounds)
        .padding()
        .background(Palette.surround)
}
