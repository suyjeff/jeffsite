import Foundation

/// How weights read everywhere outside the dial: locale-aware, always one decimal,
/// because the scale logs tenths and "160" next to "160.3" looks like a different precision.
nonisolated enum WeightFormat {
    static func number(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(1)))
    }

    static func withUnit(_ value: Double, _ unit: WeightUnit) -> String {
        "\(number(value)) \(unit.symbol)"
    }

    /// What VoiceOver reads: "160.3 pounds".
    static func spoken(_ value: Double, _ unit: WeightUnit) -> String {
        "\(number(value)) \(unit.spokenName)"
    }
}

/// Timestamps in the log. Recent readings say how long ago in words people use;
/// older ones fall back to a date.
nonisolated enum TimestampFormat {
    /// "Today, 7:30 AM" · "Yesterday, 7:30 AM" · "Mon, Nov 24, 7:30 AM" · "Nov 24, 2025, 7:30 AM"
    static func relative(_ date: Date, now: Date = .now, calendar: Calendar = .current) -> String {
        let time = date.formatted(date: .omitted, time: .shortened)
        if calendar.isDateInToday(date) {
            return String(localized: "Today, \(time)")
        }
        if calendar.isDateInYesterday(date) {
            return String(localized: "Yesterday, \(time)")
        }
        if calendar.isDate(date, equalTo: now, toGranularity: .year) {
            let day = date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
            return "\(day), \(time)"
        }
        let day = date.formatted(.dateTime.month(.abbreviated).day().year())
        return "\(day), \(time)"
    }

    /// The full stamp used in History: "Nov 24, 2026 at 7:30 AM".
    static func full(_ date: Date) -> String {
        date.formatted(date: .abbreviated, time: .shortened)
    }

    /// "Nov 3", for the gauge's small label.
    static func shortDay(_ date: Date) -> String {
        date.formatted(.dateTime.month(.abbreviated).day())
    }

    /// "November 2026", for History's section headers.
    static func month(_ date: Date) -> String {
        date.formatted(.dateTime.month(.wide).year())
    }
}
