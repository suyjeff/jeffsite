import SwiftUI

/// Low · Avg · High, in the same left-to-right order they sit on the gauge,
/// so the eye can map each number to its marker without a legend.
struct StatsStrip: View {
    let stats: WeightStats?
    let unit: WeightUnit
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // At accessibility sizes the columns stack so no value has to shrink.
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 0))
        layout {
            column("Low", value: stats?.low.value(in: unit), spokenLabel: "Lowest")
            if !stacked { divider }
            column("Avg", value: stats?.average(in: unit), spokenLabel: "Average")
            if !stacked { divider }
            column("High", value: stats?.high.value(in: unit), spokenLabel: "Highest")
        }
        .padding(.vertical, 4)
        .animation(.spring(duration: 0.45, bounce: 0), value: stats)
        .animation(.spring(duration: 0.45, bounce: 0), value: unit)
    }

    private var divider: some View {
        Rectangle()
            .fill(Palette.ink.opacity(0.1))
            .frame(width: 1, height: 30)
            .accessibilityHidden(true)
    }

    private func column(_ title: String, value: Double?, spokenLabel: String) -> some View {
        VStack(spacing: 3) {
            Text(title)
                .font(.caption2.weight(.semibold))
                .textCase(.uppercase)
                .tracking(0.8)
                .foregroundStyle(Palette.inkTertiary)

            HStack(alignment: .firstTextBaseline, spacing: 3) {
                if let value {
                    Text(WeightFormat.number(value))
                        .font(.title3.weight(.medium).monospacedDigit())
                        .foregroundStyle(Palette.ink)
                        .contentTransition(.numericText(value: value))
                    Text(unit.symbol)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Palette.inkTertiary)
                } else {
                    Text("—")
                        .font(.title3.weight(.medium))
                        .foregroundStyle(Palette.inkTertiary)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.8)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenLabel)
        .accessibilityValue(value.map { WeightFormat.spoken($0, unit) } ?? "No readings")
    }
}

#Preview {
    StatsStrip(stats: WeightStats(entries: WeightStore.preview.entries), unit: .pounds)
        .padding()
        .background(Palette.surround)
}
