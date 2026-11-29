import SwiftUI

/// Low · avg · high and the recent log as one flat dark-gray section on the black
/// mat (owner, Figma 20:38): no texture, the stats on top with full-height dividers,
/// then the log. Values use the scale's numeral face; each stat keeps the colored
/// dot that matches its mark on the gauge (blue low, red average, green high).
struct Ledger: View {
    let stats: WeightStats?
    let unit: WeightUnit
    let entries: [WeightEntry]
    /// "Now" from Home, so "Today" / "Yesterday" turn over at midnight.
    let now: Date
    /// Long-press a row → Delete (History also swipes).
    let onDelete: (WeightEntry) -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var numberSize: CGFloat = 40

    static let cornerRadius: CGFloat = 18

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous)

        VStack(alignment: .leading, spacing: 0) {
            statsRow
            rule
            log
        }
        .background(shape.fill(Palette.ledger))
        // Row grounds run edge to edge; keep them inside the rounded corners.
        .clipShape(shape)
        // Barely lighter than the mat, so a hairline edge defines it.
        .overlay(shape.strokeBorder(.white.opacity(0.07), lineWidth: 0.5).allowsHitTesting(false))
        .animation(reduceMotion ? nil : .spring(duration: 0.45, bounce: 0), value: stats)
        .animation(reduceMotion ? nil : .spring(duration: 0.45, bounce: 0), value: unit)
    }

    // MARK: Stats

    private var statsRow: some View {
        // At accessibility sizes the columns stack so no value has to shrink.
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        return layout {
            column("Low", dot: Palette.lowMarker, value: stats?.low.value(in: unit), spoken: "Lowest")
            divider(stacked)
            column("Avg", dot: Palette.averageMarker, value: stats?.average(in: unit), spoken: "Average")
            divider(stacked)
            column("High", dot: Palette.highMarker, value: stats?.high.value(in: unit), spoken: "Highest")
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    /// Runs the full height of the stats row (or full width when stacked).
    private func divider(_ stacked: Bool) -> some View {
        Rectangle()
            .fill(Palette.ledgerRule)
            .frame(width: stacked ? nil : 0.5, height: stacked ? 0.5 : nil)
            .frame(maxWidth: stacked ? .infinity : nil, maxHeight: stacked ? nil : .infinity)
            .accessibilityHidden(true)
    }

    private func column(_ title: String, dot: Color, value: Double?, spoken: String) -> some View {
        VStack(spacing: 6) {
            HStack(spacing: 5) {
                ColorDot(color: dot)
                Text(title)
                    .font(.caption2.weight(.semibold))
                    .textCase(.uppercase)
                    .tracking(0.8)
                    .foregroundStyle(Palette.ledgerInkSecondary)
            }

            HStack(alignment: .firstTextBaseline, spacing: 5) {
                if let value {
                    Text(WeightFormat.number(value))
                        .font(Numerals.font(size: numberSize, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(Palette.ledgerInk)
                        .contentTransition(.numericText(value: value))
                    Text(unit.symbol)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Palette.ledgerInkSecondary)
                } else {
                    Text("—")
                        .font(Numerals.font(size: numberSize, weight: .bold))
                        .foregroundStyle(Palette.ledgerInkSecondary)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.75)
        }
        .padding(.vertical, 16)
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
        .accessibilityValue(value.map { WeightFormat.spoken($0, unit) } ?? "No weights")
    }

    private var rule: some View {
        Rectangle().fill(Palette.ledgerRule).frame(height: 0.5).accessibilityHidden(true)
    }

    // MARK: Log

    private var log: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Log")
                .font(.headline)
                .foregroundStyle(Palette.ledgerInk)
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 4)

            if entries.isEmpty {
                Text("No weights yet. Tap Log to add your first.")
                    .font(.subheadline)
                    .foregroundStyle(Palette.ledgerInkSecondary)
                    .padding(.horizontal, 16)
                    .padding(.top, 6)
                    .padding(.bottom, 18)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                        VStack(spacing: 0) {
                            if index > 0 {
                                Rectangle().fill(Palette.ledgerRule).frame(height: 0.5)
                                    .padding(.horizontal, 16)
                                    .accessibilityHidden(true)
                            }
                            LogRow(entry: entry, unit: unit, now: now,
                                   primary: Palette.ledgerInk, secondary: Palette.ledgerInkSecondary)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 9)
                                // The lifted preview needs the dark ground; its light text vanishes on white.
                                .background(Palette.ledger)
                                .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .contextMenu {
                                    Button("Delete", systemImage: "trash", role: .destructive) {
                                        onDelete(entry)
                                    }
                                }
                        }
                        // A new row drops in; a deleted one just fades (exits are smaller than enters).
                        .transition(.asymmetric(
                            insertion: reduceMotion ? .opacity : .opacity.combined(with: .offset(y: -6)),
                            removal: .opacity
                        ))
                    }
                }
                .padding(.bottom, 6)
            }
        }
    }
}

#Preview {
    let store = WeightStore.preview
    Ledger(
        stats: WeightStats(entries: store.entries(in: .month)), unit: .pounds,
        entries: Array(store.entries.prefix(5)), now: .now
    ) { _ in }
    .padding()
    .background(BlackMat())
}
