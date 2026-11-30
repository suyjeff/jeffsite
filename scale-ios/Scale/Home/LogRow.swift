import SwiftUI

/// One row of a log: the value on the left, when on the right. Weights read
/// "160.3 lb", fasts "16:30 hr" (how long it ran), each with when it was logged
/// or started. Used by the home logs and History.
struct LogRow: View {
    enum Stamp {
        /// "Today, 7:30 AM"
        case relative
        /// "Nov 24, 2026 at 7:30 AM"
        case full
    }

    let value: String
    let unit: String
    let spoken: String
    let date: Date
    /// The reference for "Today" / "Yesterday"; Home passes its own so it rolls at midnight.
    var now: Date = .now
    var stamp: Stamp = .relative
    var primary: Color = Palette.ink
    var secondary: Color = Palette.inkSecondary
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let time = stamp == .relative ? TimestampFormat.relative(date, now: now) : TimestampFormat.full(date)
        // At accessibility sizes the two halves stack instead of truncating.
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline))

        layout {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value)
                    .font(.body.weight(.medium).monospacedDigit())
                    .foregroundStyle(primary)
                Text(unit)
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
        .accessibilityLabel(spoken)
        .accessibilityValue(time)
    }
}

extension LogRow {
    init(entry: WeightEntry, unit: WeightUnit, now: Date = .now, stamp: Stamp = .relative,
         primary: Color = Palette.ink, secondary: Color = Palette.inkSecondary) {
        let value = entry.value(in: unit)
        self.init(value: WeightFormat.number(value), unit: unit.symbol, spoken: WeightFormat.spoken(value, unit),
                  date: entry.date, now: now, stamp: stamp, primary: primary, secondary: secondary)
    }

    /// A fast: how long it ran, and when it started.
    init(fast: FastEntry, now: Date = .now, stamp: Stamp = .relative,
         primary: Color = Palette.ink, secondary: Color = Palette.inkSecondary) {
        let elapsed = fast.elapsed(at: now)
        self.init(value: DurationFormat.clock(elapsed), unit: "hr", spoken: "Fasted \(DurationFormat.spoken(elapsed))",
                  date: fast.start, now: now, stamp: stamp, primary: primary, secondary: secondary)
    }
}

extension View {
    /// A log's swipe-to-delete. Deleting is a slip that's easy to make on a list
    /// of near-identical numbers, so the full swipe is disabled: delete takes a
    /// deliberate swipe and tap.
    func deletesEntry(_ delete: @escaping () -> Void) -> some View {
        swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button(role: .destructive, action: delete) {
                Label("Delete", systemImage: "trash")
            }
        }
    }
}
