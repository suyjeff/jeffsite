import Foundation

/// One logged reading. Stored in kilograms so switching units never rewrites history.
nonisolated struct WeightEntry: Identifiable, Codable, Hashable, Sendable {
    var id: UUID
    var kilograms: Double
    var date: Date

    init(id: UUID = UUID(), kilograms: Double, date: Date) {
        self.id = id
        self.kilograms = kilograms
        self.date = date
    }

    /// The reading in `unit`, rounded to the tenth it was logged at.
    func value(in unit: WeightUnit) -> Double {
        WeightUnit.snap(unit.fromKilograms(kilograms))
    }
}

/// The time windows the menu offers for low / average / high.
nonisolated enum StatsRange: String, CaseIterable, Codable, Identifiable, Sendable {
    case week = "1W"
    case month = "1M"
    case quarter = "3M"
    case halfYear = "6M"
    case year = "1Y"

    var id: String { rawValue }

    /// The short label ("1M"), printed beside the unit on the gauge.
    var shortTitle: String { rawValue }

    /// The spelled-out label for VoiceOver and the gauge caption.
    var title: String {
        switch self {
        case .week: "Past week"
        case .month: "Past month"
        case .quarter: "Past 3 months"
        case .halfYear: "Past 6 months"
        case .year: "Past year"
        }
    }

    func startDate(before now: Date, calendar: Calendar = .current) -> Date {
        let component: Calendar.Component
        let amount: Int
        switch self {
        case .week: (component, amount) = (.day, -7)
        case .month: (component, amount) = (.month, -1)
        case .quarter: (component, amount) = (.month, -3)
        case .halfYear: (component, amount) = (.month, -6)
        case .year: (component, amount) = (.year, -1)
        }
        return calendar.date(byAdding: component, value: amount, to: now) ?? now
    }
}

/// How the log under the gauge is ordered.
nonisolated enum LogSort: String, CaseIterable, Codable, Identifiable, Sendable {
    case newest
    case oldest
    case heaviest
    case lightest

    var id: String { rawValue }

    var title: String {
        switch self {
        case .newest: "Newest first"
        case .oldest: "Oldest first"
        case .heaviest: "Heaviest first"
        case .lightest: "Lightest first"
        }
    }

    var systemImage: String {
        switch self {
        case .newest: "arrow.down"
        case .oldest: "arrow.up"
        case .heaviest: "arrow.down.right"
        case .lightest: "arrow.up.right"
        }
    }

    func sorted(_ entries: [WeightEntry]) -> [WeightEntry] {
        switch self {
        case .newest: entries.sorted { $0.date > $1.date }
        case .oldest: entries.sorted { $0.date < $1.date }
        case .heaviest: entries.sorted { ($0.kilograms, $0.date) > ($1.kilograms, $1.date) }
        case .lightest: entries.sorted { ($0.kilograms, $1.date) < ($1.kilograms, $0.date) }
        }
    }
}
