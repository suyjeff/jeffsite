import SwiftUI

/// One reading: weight on the left, when on the right. Used by the home log and History.
struct LogRow: View {
    enum Stamp {
        /// "Today, 7:30 AM"
        case relative
        /// "Nov 24, 2026 at 7:30 AM"
        case full
    }

    let entry: WeightEntry
    let unit: WeightUnit
    /// The reference for "Today" / "Yesterday"; Home passes its own so it rolls at midnight.
    var now: Date = .now
    var stamp: Stamp = .relative
    /// Print color for the unit and the timestamp. Darker inside the log well.
    var secondary: Color = Palette.inkSecondary
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let value = entry.value(in: unit)
        let time = stamp == .relative ? TimestampFormat.relative(entry.date, now: now) : TimestampFormat.full(entry.date)
        // At accessibility sizes the two halves stack instead of truncating.
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline))

        layout {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(WeightFormat.number(value))
                    .font(.body.weight(.medium).monospacedDigit())
                    .foregroundStyle(Palette.ink)
                Text(unit.symbol)
                    .font(.footnote)
                    .foregroundStyle(secondary)
            }
            if !stacked { Spacer(minLength: 16) }
            Text(time)
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(secondary)
                .lineLimit(stacked ? nil : 1)
                .minimumScaleFactor(stacked ? 1 : 0.85)
        }
        .padding(.vertical, 3)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(WeightFormat.spoken(value, unit))
        .accessibilityValue(time)
    }
}

extension View {
    /// The log's swipe-to-delete. Deleting is a slip that's easy to make on a
    /// list of near-identical numbers, so the full swipe is disabled: delete
    /// takes a deliberate swipe and tap.
    func deletesEntry(_ entry: WeightEntry, from store: WeightStore) -> some View {
        swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button(role: .destructive) {
                withAnimation(.spring(duration: 0.35, bounce: 0)) {
                    store.delete(entry)
                }
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }
}
