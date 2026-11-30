import Foundation
import Observation

/// The weight log, saved by `LogFile`.
@MainActor
@Observable
final class WeightStore {
    /// Newest first. The canonical order; views re-sort a copy for display.
    private(set) var entries: [WeightEntry] = []

    @ObservationIgnored private let file: LogFile<WeightEntry>

    init(fileURL: URL? = WeightStore.defaultFileURL) {
        self.file = LogFile(url: fileURL)
        load()
    }

    /// An in-memory store for previews and tests.
    init(previewEntries: [WeightEntry]) {
        self.file = LogFile(url: nil)
        self.entries = previewEntries.sorted { $0.date > $1.date }
    }

    var latest: WeightEntry? { entries.first }

    @discardableResult
    func add(kilograms: Double, date: Date) -> WeightEntry {
        let entry = WeightEntry(kilograms: kilograms, date: date)
        let index = entries.firstIndex { $0.date <= date } ?? entries.endIndex
        entries.insert(entry, at: index)
        persist()
        return entry
    }

    func delete(_ entry: WeightEntry) {
        entries.removeAll { $0.id == entry.id }
        persist()
    }

    /// Entries whose date falls inside `range`, ending now.
    func entries(in range: StatsRange, now: Date = .now) -> [WeightEntry] {
        let start = range.startDate(before: now)
        return entries.filter { $0.date >= start && $0.date <= now }
    }

    // MARK: Persistence

    nonisolated static var defaultFileURL: URL? { LogFile<WeightEntry>.defaultURL(named: "weights") }

    private func load() {
        if let saved = file.read() {
            let unsaved = entries
            entries = (saved + unsaved).sorted { $0.date > $1.date }
            if !unsaved.isEmpty { persist() }
        } else if file.canWrite, !entries.isEmpty {
            persist()
        }
    }

    /// Retries a load that failed earlier (call when the app becomes active).
    func reloadIfNeeded() {
        if !file.canWrite { load() }
    }

    private func persist() {
        // A file we couldn't read yet: try again; a successful load merges and saves.
        guard file.canWrite else { return load() }
        file.write(entries)
    }
}

extension WeightStore {
    /// Six weeks of plausible mornings, for previews.
    static var preview: WeightStore {
        let calendar = Calendar.current
        let now = Date.now
        var entries: [WeightEntry] = []
        var pounds = 164.2
        for day in stride(from: 42, through: 0, by: -1) where day % 3 != 1 {
            guard let date = calendar.date(byAdding: .day, value: -day, to: now),
                  let morning = calendar.date(bySettingHour: 7, minute: 10 + day % 40, second: 0, of: date)
            else { continue }
            pounds += Double((day * 37) % 9 - 4) * 0.18 - 0.08
            entries.append(WeightEntry(kilograms: WeightUnit.pounds.toKilograms(WeightUnit.snap(pounds)), date: morning))
        }
        return WeightStore(previewEntries: entries)
    }
}
