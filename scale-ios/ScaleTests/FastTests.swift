import Foundation
import Testing
@testable import Scale

@MainActor
@Suite("Fasting")
struct FastTests {
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

    @Test("Starting a fast runs one timer; starting another ends the first")
    func startEndsPrevious() {
        let store = FastStore(previewEntries: [])
        store.start(hours: 16, notifies: false, now: start)
        #expect(store.active?.goal == 16 * 3600)
        let later = start.addingTimeInterval(3600)
        store.start(hours: 12, notifies: false, now: later)
        #expect(store.entries.count == 2)
        #expect(store.entries.filter { $0.end == nil }.count == 1)
        #expect(store.finished.first?.end == later)
    }

    @Test("A timer that runs out ends its fast at the moment it ran out")
    func settleAtPlannedEnd() {
        let store = FastStore(previewEntries: [])
        store.start(hours: 1, notifies: false, now: start)
        store.settle(now: start.addingTimeInterval(1800))
        #expect(store.active != nil)
        store.settle(now: start.addingTimeInterval(7200))
        #expect(store.active == nil)
        #expect(store.finished.first?.end == start.addingTimeInterval(3600))
    }

    @Test("Resetting the time left moves the end; turning it to zero ends the fast now")
    func setRemaining() {
        let store = FastStore(previewEntries: [])
        store.start(hours: 16, notifies: false, now: start)
        let now = start.addingTimeInterval(2 * 3600)
        store.setRemaining(hours: 3, notifies: false, now: now)
        #expect(store.active?.plannedEnd == now.addingTimeInterval(3 * 3600))
        #expect(abs((store.active?.remainingHours(at: now) ?? 0) - 3) < 1e-9)
        store.setRemaining(hours: 0, notifies: false, now: now)
        #expect(store.active == nil)
        #expect(store.finished.first?.end == now)
    }

    @Test("A new timer starts where the last one was set, else 16 hours")
    func suggestedHours() {
        #expect(FastStore(previewEntries: []).suggestedHours == 16)
        let store = FastStore(previewEntries: [FastEntry(start: start, goal: 18.5 * 3600, end: start)])
        #expect(store.suggestedHours == 18.5)
    }

    @Test("Opening the timer on a running fast and confirming untouched keeps its exact end")
    func untouchedTimerKeepsExactHours() {
        let dial = TimerDialModel(hours: 9.73)
        #expect(dial.reading == 9.75)
        #expect(dial.hours == 9.73)
        dial.adjust(byQuarters: 1)
        #expect(dial.hours == 10)
    }

    @Test("Durations read as a clock")
    func durations() {
        #expect(DurationFormat.clock(16 * 3600) == "16:00")
        #expect(DurationFormat.clock(hours: 9.75) == "9:45")
        #expect(DurationFormat.clock(15 * 60) == "0:15")
        #expect(DurationFormat.clock(-5) == "0:00")
    }

    @Test("The timer's physics seat on quarter hours")
    func quarterDetents() {
        var configuration = DialPhysics.Configuration(bounds: 0...24)
        configuration.resolution = 0.25
        var dial = DialPhysics(position: 16.1, configuration: configuration)
        #expect(dial.value == 16)
        dial.jump(to: 16.4)
        #expect(dial.value == 16.5)
        #expect(dial.snap(23.88) == 24)
    }

    @Test("Quarter-hour clicks land heavier on hours and heaviest on numerals")
    func timerTicks() {
        var ticks = TickCrossings(position: 1.9, perUnit: 4) { quarter in
            quarter.isMultiple(of: 8) ? .major : quarter.isMultiple(of: 4) ? .mid : .minor
        }
        let hour = ticks.update(position: 3.0)  // 2:00 (numeral), 2:15 … 3:00 (hour)
        #expect(hour.count == 5)
        #expect(hour.heaviest == .major)
    }
}

@MainActor
@Suite("Tab bar")
struct TabBarTests {
    @Test("Scrolling down tucks the bar away; up, or back at the top, brings it back")
    func tucks() {
        let app = AppModel()
        for offset in stride(from: 0.0, through: 120, by: 4) { app.scrolled(to: offset) }
        #expect(app.isMinimized)
        for offset in stride(from: 120.0, through: 80, by: -4) { app.scrolled(to: offset) }
        #expect(!app.isMinimized)
        for offset in stride(from: 80.0, through: 200, by: 4) { app.scrolled(to: offset) }
        #expect(app.isMinimized)
        app.scrolled(to: 0)
        #expect(!app.isMinimized)
    }

    @Test("A small jitter doesn't flap the bar")
    func jitter() {
        let app = AppModel()
        for offset in stride(from: 0.0, through: 200, by: 5) { app.scrolled(to: offset) }
        #expect(app.isMinimized)
        for offset in [196.0, 199, 194, 198] { app.scrolled(to: offset) }
        #expect(app.isMinimized)
    }

    @Test("After a tab change, offsets are measured from the new tab's scroll view")
    func resyncsOnTabChange() {
        let app = AppModel()
        for offset in stride(from: 0.0, through: 40, by: 4) { app.scrolled(to: offset) }
        app.tab = .log
        app.scrolled(to: 400)  // the Log list was left scrolled down
        app.scrolled(to: 402)
        #expect(!app.isMinimized)
    }

    @Test("Changing tabs opens the bar")
    func tabChangeOpens() {
        let app = AppModel()
        app.setMinimized(true)
        app.tab = .fast
        #expect(!app.isMinimized)
    }
}
