import SwiftUI

/// Low · avg · high, then the recent log: two flat dark-gray cards on the black
/// mat with a small gap between them, where the mat's leather shows (owner,
/// round 4). Values use the scale's numeral face. Tapping a value turns the gauge
/// to it and labels it, like tapping its bead.
struct Ledger: View {
    let stats: WeightStats?
    let unit: WeightUnit
    let entries: [WeightEntry]
    /// "Now" from Home, so "Today" / "Yesterday" turn over at midnight.
    let now: Date
    let focus: RangeGauge.Readout?
    let onFocus: (RangeGauge.Readout) -> Void
    /// Long-press a row → Delete (History also swipes).
    let onDelete: (WeightEntry) -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var numberSize: CGFloat = 48

    var body: some View {
        VStack(spacing: 8) {
            statsRow
                .ledgerCard()
            LogCard(items: entries, emptyText: "No weights yet. Tap + to add your first.", onDelete: onDelete) { entry in
                LogRow(entry: entry, unit: unit, now: now,
                       primary: Palette.ledgerInk, secondary: Palette.ledgerInkSecondary)
            }
        }
        .animation(reduceMotion ? nil : .spring(duration: 0.45, bounce: 0), value: stats)
        .animation(reduceMotion ? nil : .spring(duration: 0.45, bounce: 0), value: unit)
    }

    // MARK: Stats

    private var statsRow: some View {
        // At accessibility sizes the columns stack so no value has to shrink.
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        return layout {
            column("Low", .low, value: stats?.low.value(in: unit), spoken: "Lowest")
            divider(stacked)
            column("Avg", .average, value: stats?.average(in: unit), spoken: "Average")
            divider(stacked)
            column("High", .high, value: stats?.high.value(in: unit), spoken: "Highest")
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

    private func column(_ title: String, _ kind: RangeGauge.Readout, value: Double?, spoken: String) -> some View {
        Button {
            onFocus(kind)
        } label: {
            VStack(spacing: 4) {
                Text(title)
                    .font(.caption2.weight(.semibold))
                    .textCase(.uppercase)
                    .tracking(0.8)
                    .foregroundStyle(Palette.ledgerInkSecondary)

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
                .minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.7)
            }
            .padding(.vertical, 14)
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(LedgerPressStyle(isFocused: focus == kind))
        .disabled(value == nil)
        .accessibilityLabel(spoken)
        .accessibilityValue(value.map { WeightFormat.spoken($0, unit) } ?? "No weights")
        .accessibilityHint("Shows it on the gauge.")
    }
}

/// A stat gives a touch under the finger and stays faintly lit while the gauge
/// is turned to it.
private struct LedgerPressStyle: ButtonStyle {
    let isFocused: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(Color.white.opacity(configuration.isPressed ? 0.08 : isFocused ? 0.045 : 0))
            .animation(.easeOut(duration: configuration.isPressed ? 0.08 : 0.2), value: configuration.isPressed)
            .animation(.easeOut(duration: 0.2), value: isFocused)
    }
}

/// A log of rows in a flat dark card: a "Log" header, hairline rules between
/// rows, long-press to delete. The scale's and the fasts' logs are the same card.
struct LogCard<Item: Identifiable & Equatable, Row: View>: View {
    let items: [Item]
    let emptyText: String
    let onDelete: (Item) -> Void
    @ViewBuilder let row: (Item) -> Row

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Log")
                .font(.headline)
                .foregroundStyle(Palette.ledgerInk)
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 4)

            if items.isEmpty {
                Text(emptyText)
                    .font(.subheadline)
                    .foregroundStyle(Palette.ledgerInkSecondary)
                    .padding(.horizontal, 16)
                    .padding(.top, 6)
                    .padding(.bottom, 18)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        VStack(spacing: 0) {
                            if index > 0 {
                                Rectangle().fill(Palette.ledgerRule).frame(height: 0.5)
                                    .padding(.horizontal, 16)
                                    .accessibilityHidden(true)
                            }
                            row(item)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 9)
                                // The lifted preview needs the dark ground; its light text vanishes on white.
                                .background(Palette.ledger)
                                .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .contextMenu {
                                    Button("Delete", systemImage: "trash", role: .destructive) {
                                        onDelete(item)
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
        .frame(maxWidth: .infinity, alignment: .leading)
        .ledgerCard()
    }
}

extension View {
    /// The flat dark card the ledger's sections sit in.
    func ledgerCard() -> some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        return background(shape.fill(Palette.ledger))
            // Row grounds run edge to edge; keep them inside the rounded corners.
            .clipShape(shape)
            // Barely lighter than the mat, so a hairline edge defines it.
            .overlay(shape.strokeBorder(.white.opacity(0.07), lineWidth: 0.5).allowsHitTesting(false))
    }
}

#Preview {
    let store = WeightStore.preview
    ScrollView {
        Ledger(
            stats: WeightStats(entries: store.entries(in: .month)), unit: .pounds,
            entries: Array(store.entries.prefix(5)), now: .now, focus: nil, onFocus: { _ in }
        ) { _ in }
        .padding()
    }
    .background(BlackMat())
}
