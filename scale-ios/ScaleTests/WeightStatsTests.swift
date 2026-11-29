import Foundation
import Testing
@testable import Scale

@Suite("Low, average, high")
struct WeightStatsTests {
    @Test("Nothing to summarize gives no stats")
    func emptyIsNil() {
        #expect(WeightStats(entries: []) == nil)
    }

    @Test("Low, high and average over a range")
    func basics() throws {
        let entries = [
            WeightEntry(kilograms: 72, date: daysAgo(3)),
            WeightEntry(kilograms: 70, date: daysAgo(2)),
            WeightEntry(kilograms: 74, date: daysAgo(1)),
        ]
        let stats = try #require(WeightStats(entries: entries))
        #expect(stats.low.kilograms == 70)
        #expect(stats.high.kilograms == 74)
        #expect(isClose(stats.averageKilograms, 72))
        #expect(stats.count == 3)
    }

    @Test("A single reading is its own low, average and high")
    func single() throws {
        let entry = WeightEntry(kilograms: pounds(160.3), date: referenceNow)
        let stats = try #require(WeightStats(entries: [entry]))
        #expect(stats.low == entry)
        #expect(stats.high == entry)
        #expect(WeightUnit.tenths(stats.average(in: .pounds)) == 1603)
    }

    @Test("Ties go to the most recent reading")
    func tiesPreferRecent() throws {
        let older = WeightEntry(kilograms: 70, date: daysAgo(5))
        let newer = WeightEntry(kilograms: 70, date: daysAgo(1))
        let stats = try #require(WeightStats(entries: [older, newer]))
        #expect(stats.low.id == newer.id)
        #expect(stats.high.id == newer.id)
        let reversed = try #require(WeightStats(entries: [newer, older]))
        #expect(reversed.low.id == newer.id)
        #expect(reversed.high.id == newer.id)
    }

    @Test("The average is reported on a tenth in the display unit")
    func averageSnaps() throws {
        let entries = [pounds(160.1), pounds(160.2)].enumerated().map {
            WeightEntry(kilograms: $0.element, date: daysAgo(Double($0.offset)))
        }
        let stats = try #require(WeightStats(entries: entries))
        #expect(isOnDetent(stats.average(in: .pounds)))
    }
}

@Suite("Ranges and sorting")
struct RangeAndSortTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    @Test("Each range starts the right distance before now")
    func rangeStarts() {
        let now = referenceNow
        #expect(StatsRange.week.startDate(before: now, calendar: calendar) == calendar.date(byAdding: .day, value: -7, to: now))
        #expect(StatsRange.month.startDate(before: now, calendar: calendar) == calendar.date(byAdding: .month, value: -1, to: now))
        #expect(StatsRange.quarter.startDate(before: now, calendar: calendar) == calendar.date(byAdding: .month, value: -3, to: now))
        #expect(StatsRange.halfYear.startDate(before: now, calendar: calendar) == calendar.date(byAdding: .month, value: -6, to: now))
        #expect(StatsRange.year.startDate(before: now, calendar: calendar) == calendar.date(byAdding: .year, value: -1, to: now))
    }

    @Test("Ranges get strictly longer in menu order")
    func rangesOrdered() {
        let starts = StatsRange.allCases.map { $0.startDate(before: referenceNow, calendar: calendar) }
        #expect(zip(starts, starts.dropFirst()).allSatisfy { $0 > $1 })
        #expect(StatsRange.allCases.map(\.shortTitle) == ["1W", "1M", "3M", "6M", "1Y"])
    }

    private var entries: [WeightEntry] {
        [
            WeightEntry(kilograms: 71, date: daysAgo(4)),
            WeightEntry(kilograms: 73, date: daysAgo(3)),
            WeightEntry(kilograms: 71, date: daysAgo(2)),
            WeightEntry(kilograms: 73, date: daysAgo(1)),
        ]
    }

    @Test("Newest and oldest first order by date")
    func byDate() {
        let newest = LogSort.newest.sorted(entries).map(\.date)
        #expect(newest == newest.sorted(by: >))
        let oldest = LogSort.oldest.sorted(entries).map(\.date)
        #expect(oldest == oldest.sorted(by: <))
    }

    @Test("Heaviest and lightest first break ties with the newest reading")
    func byWeight() {
        let heaviest = LogSort.heaviest.sorted(entries)
        #expect(heaviest.map(\.kilograms) == [73, 73, 71, 71])
        #expect(heaviest[0].date > heaviest[1].date)
        #expect(heaviest[2].date > heaviest[3].date)

        let lightest = LogSort.lightest.sorted(entries)
        #expect(lightest.map(\.kilograms) == [71, 71, 73, 73])
        #expect(lightest[0].date > lightest[1].date)
        #expect(lightest[2].date > lightest[3].date)
    }
}
