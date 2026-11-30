import Foundation
import Observation

/// The fasting log, saved by `LogFile`. At most one fast runs at a time; it ends
/// when its timer runs out, or when the timer is turned back to zero.
@MainActor
@Observable
final class FastStore {
    /// Newest first, the running fast (if any) included.
    private(set) var entries: [FastEntry] = []

    @ObservationIgnored private let file: LogFile<FastEntry>

    init(fileURL: URL? = LogFile<FastEntry>.defaultURL(named: "fasts")) {
        self.file = LogFile(url: fileURL)
        load()
        settle()
    }

    /// An in-memory store for previews and tests.
    init(previewEntries: [FastEntry]) {
        self.file = LogFile(url: nil)
        self.entries = previewEntries.sorted { $0.start > $1.start }
    }

    /// The fast whose timer is running.
    var active: FastEntry? { entries.first { $0.end == nil } }

    /// Where the timer starts for a new fast: the last one's setting, else 16 hours.
    var suggestedHours: Double {
        guard let last = entries.first else { return 16 }
        return min(max((last.goal / 900).rounded() / 4, 0.25), 24)
    }

    /// Finished fasts, newest first.
    var finished: [FastEntry] { entries.filter { $0.end != nil } }

    /// Starts a fast now, ending any that was still running.
    @discardableResult
    func start(hours: Double, notifies: Bool, now: Date = .now) -> FastEntry {
        if active != nil { finishActive(at: now) }
        let entry = FastEntry(start: now, goal: hours * 3600, notifies: notifies)
        entries.insert(entry, at: 0)
        persist()
        FastNotifier.schedule(entry)
        return entry
    }

    /// Resets the running fast's timer to `hours` from now (the sheet reopened to
    /// edit it). Turning it to zero ends the fast now.
    func setRemaining(hours: Double, notifies: Bool, now: Date = .now) {
        guard let index = entries.firstIndex(where: { $0.end == nil }) else { return }
        if hours <= 0 {
            entries[index].notifies = notifies
            return finishActive(at: now)
        }
        entries[index].goal = now.addingTimeInterval(hours * 3600).timeIntervalSince(entries[index].start)
        entries[index].notifies = notifies
        persist()
        FastNotifier.schedule(entries[index])
    }

    func delete(_ entry: FastEntry) {
        entries.removeAll { $0.id == entry.id }
        FastNotifier.cancel(entry)
        persist()
    }

    /// A timer that has run out ends its fast at the moment it ran out. Call when
    /// the app comes forward and when a running timer is due.
    func settle(now: Date = .now) {
        guard let active, now >= active.plannedEnd else { return }
        finishActive(at: active.plannedEnd)
    }

    private func finishActive(at date: Date) {
        guard let index = entries.firstIndex(where: { $0.end == nil }) else { return }
        entries[index].end = max(date, entries[index].start)
        FastNotifier.cancel(entries[index])
        persist()
    }

    // MARK: Persistence

    private func load() {
        if let saved = file.read() {
            let unsaved = entries
            entries = (saved + unsaved).sorted { $0.start > $1.start }
            if !unsaved.isEmpty { persist() }
        } else if file.canWrite, !entries.isEmpty {
            persist()
        }
    }

    func reloadIfNeeded() {
        if !file.canWrite { load() }
        settle()
    }

    private func persist() {
        guard file.canWrite else { return load() }
        file.write(entries)
    }
}

extension FastStore {
    /// A few weeks of 16-hour evenings-to-lunch fasts and one running now, for previews.
    static var preview: FastStore {
        let calendar = Calendar.current
        let now = Date.now
        var entries: [FastEntry] = []
        for day in stride(from: 20, through: 1, by: -1) where day % 4 != 2 {
            guard let date = calendar.date(byAdding: .day, value: -day, to: now),
                  let evening = calendar.date(bySettingHour: 20, minute: (day * 7) % 50, second: 0, of: date)
            else { continue }
            let goal = Double([16, 16, 18, 14][day % 4]) * 3600
            let actual = goal + Double((day * 37) % 90 - 45) * 60
            entries.append(FastEntry(start: evening, goal: goal, end: evening.addingTimeInterval(actual)))
        }
        if let start = calendar.date(byAdding: .hour, value: -9, to: now) {
            entries.append(FastEntry(start: start, goal: 16 * 3600))
        }
        return FastStore(previewEntries: entries)
    }
}
