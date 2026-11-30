import Foundation

/// One fast: when it started, how long the timer was set for, and when it ended.
nonisolated struct FastEntry: Identifiable, Codable, Hashable, Sendable {
    var id: UUID
    var start: Date
    /// The timer's setting, in seconds.
    var goal: TimeInterval
    /// When it ended; nil while the timer is running.
    var end: Date?
    /// "Notify when done" was latched.
    var notifies: Bool

    init(id: UUID = UUID(), start: Date, goal: TimeInterval, end: Date? = nil, notifies: Bool = true) {
        self.id = id
        self.start = start
        self.goal = goal
        self.end = end
        self.notifies = notifies
    }

    /// When the timer runs out.
    var plannedEnd: Date { start.addingTimeInterval(goal) }

    func elapsed(at now: Date) -> TimeInterval {
        max((end ?? now).timeIntervalSince(start), 0)
    }

    /// Hours left on the timer, what the dial shows under its index.
    func remainingHours(at now: Date) -> Double {
        guard end == nil else { return 0 }
        return max(plannedEnd.timeIntervalSince(now), 0) / 3600
    }
}

/// How the fasts in History are ordered.
nonisolated enum FastSort: String, CaseIterable, Codable, Identifiable, Sendable {
    case newest
    case oldest
    case longest
    case shortest

    var id: String { rawValue }

    var title: String {
        switch self {
        case .newest: "Newest first"
        case .oldest: "Oldest first"
        case .longest: "Longest first"
        case .shortest: "Shortest first"
        }
    }

    var systemImage: String {
        switch self {
        case .newest: "arrow.down"
        case .oldest: "arrow.up"
        case .longest: "arrow.down.right"
        case .shortest: "arrow.up.right"
        }
    }

    func sorted(_ entries: [FastEntry]) -> [FastEntry] {
        switch self {
        case .newest: entries.sorted { $0.start > $1.start }
        case .oldest: entries.sorted { $0.start < $1.start }
        case .longest: entries.sorted { ($0.elapsed(at: .now), $0.start) > ($1.elapsed(at: .now), $1.start) }
        case .shortest: entries.sorted { ($0.elapsed(at: .now), $1.start) < ($1.elapsed(at: .now), $0.start) }
        }
    }
}
