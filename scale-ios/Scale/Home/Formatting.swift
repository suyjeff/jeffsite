import Foundation

/// How weights read everywhere outside the dial: locale-aware, always one decimal,
/// because the scale logs tenths and "160" next to "160.3" looks like a different precision.
nonisolated enum WeightFormat {
    static func number(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(1)))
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
        if calendar.isDate(date, inSameDayAs: now) {
            return String(localized: "Today, \(time)")
        }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(date, inSameDayAs: yesterday) {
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

/// Fast lengths, as the timer shows them: hours and minutes on a clock ("16:00").
nonisolated enum DurationFormat {
    /// "16:00", "9:45", "0:15".
    static func clock(_ seconds: TimeInterval) -> String {
        let minutes = Int((max(seconds, 0) / 60).rounded())
        return String(format: "%d:%02d", minutes / 60, minutes % 60)
    }

    static func clock(hours: Double) -> String {
        clock(hours * 3600)
    }

    /// What VoiceOver reads: "16 hours, 30 minutes".
    static func spoken(_ seconds: TimeInterval) -> String {
        Duration.seconds((max(seconds, 0) / 60).rounded() * 60)
            .formatted(.units(allowed: [.hours, .minutes], width: .wide))
    }
}
