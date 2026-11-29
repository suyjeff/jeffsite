import Foundation

/// Lowest, average and highest reading over a set of entries.
/// The gauge on the home screen centers on `averageKilograms` and frames `low`…`high`.
nonisolated struct WeightStats: Equatable, Sendable {
    let low: WeightEntry
    let high: WeightEntry
    let averageKilograms: Double
    let count: Int

    /// `nil` when there is nothing to summarize.
    init?(entries: [WeightEntry]) {
        guard let first = entries.first else { return nil }
        var low = first
        var high = first
        var sum = 0.0
        for entry in entries {
            // Ties go to the most recent reading, which is the one people remember.
            if entry.kilograms < low.kilograms || (entry.kilograms == low.kilograms && entry.date > low.date) {
                low = entry
            }
            if entry.kilograms > high.kilograms || (entry.kilograms == high.kilograms && entry.date > high.date) {
                high = entry
            }
            sum += entry.kilograms
        }
        self.low = low
        self.high = high
        self.averageKilograms = sum / Double(entries.count)
        self.count = entries.count
    }

    func average(in unit: WeightUnit) -> Double {
        WeightUnit.snap(unit.fromKilograms(averageKilograms))
    }
}
