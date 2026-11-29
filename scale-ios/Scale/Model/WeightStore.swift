import Foundation
import Observation

/// The log. A small JSON file in Application Support: a weight log is a few
/// thousand rows at most, and a plain file keeps every write atomic and inspectable.
@MainActor
@Observable
final class WeightStore {
    /// Newest first. The canonical order; views re-sort a copy for display.
    private(set) var entries: [WeightEntry] = []

    @ObservationIgnored private let fileURL: URL?
    @ObservationIgnored private var pendingWrite: Task<Void, Never>?
    /// False when a log file exists but couldn't be read (locked device during a
    /// prewarmed launch, or corruption). Writing then would replace the real log
    /// with whatever is in memory, so writes wait until a load succeeds.
    @ObservationIgnored private var canWrite = true

    init(fileURL: URL? = WeightStore.defaultFileURL) {
        self.fileURL = fileURL
        load()
    }

    /// An in-memory store for previews and tests.
    init(previewEntries: [WeightEntry]) {
        self.fileURL = nil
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

    nonisolated static var defaultFileURL: URL? {
        guard let directory = try? FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask,
            appropriateFor: nil, create: true
        ) else { return nil }
        return directory.appendingPathComponent("weights.json", isDirectory: false)
    }

    private func load() {
        guard let fileURL else { return }
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            canWrite = true  // first run: nothing to protect
            return
        }
        // Dates use the default (seconds since 2001 as a Double) so they survive
        // a round-trip exactly; ISO 8601 would drop fractional seconds.
        guard let data = try? Data(contentsOf: fileURL) else {
            // Exists but can't be read yet (data protection before first unlock):
            // don't write over it; `reloadIfNeeded` tries again on the next activation.
            canWrite = false
            return
        }
        guard let decoded = try? JSONDecoder().decode([WeightEntry].self, from: data) else {
            // Readable but not a log (corruption, a partial write). Keep it for
            // recovery under another name and carry on, so new weights are saved.
            let stamp = Int(Date.now.timeIntervalSince1970)
            let aside = fileURL.deletingLastPathComponent()
                .appendingPathComponent("weights.corrupt-\(stamp).json", isDirectory: false)
            // Only once the bad file is safely aside may anything be written over its name.
            guard (try? FileManager.default.moveItem(at: fileURL, to: aside)) != nil else {
                canWrite = false
                return
            }
            canWrite = true
            if !entries.isEmpty { persist() }
            return
        }
        let unsaved = entries
        entries = (decoded + unsaved).sorted { $0.date > $1.date }
        canWrite = true
        if !unsaved.isEmpty { persist() }
    }

    /// Retries a load that failed earlier (call when the app becomes active).
    func reloadIfNeeded() {
        if !canWrite { load() }
    }

    /// Encodes on the main actor (cheap at this size) and writes off it, atomically.
    /// Writes are serialized so a quick log-then-delete can't land out of order.
    private func persist() {
        guard let fileURL else { return }
        guard canWrite else {
            // Try the read again; if it succeeds, `load` merges what's in memory and saves.
            load()
            return
        }
        let encoder = JSONEncoder()
        guard let data = try? encoder.encode(entries) else { return }
        let previous = pendingWrite
        pendingWrite = Task.detached(priority: .utility) {
            await previous?.value
            try? data.write(to: fileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        }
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
