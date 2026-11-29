import Foundation
import Testing
@testable import Scale

@MainActor
@Suite("Weight store")
struct WeightStoreTests {
    private func temporaryFile() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("scale-tests-\(UUID().uuidString)", isDirectory: true)
            .appendingPathComponent("weights.json")
    }

    @Test("Adding keeps the log newest first, wherever the date falls")
    func newestFirst() {
        let store = WeightStore(previewEntries: [])
        store.add(kilograms: 70, date: daysAgo(2))
        store.add(kilograms: 71, date: daysAgo(0))
        store.add(kilograms: 72, date: daysAgo(5))
        store.add(kilograms: 73, date: daysAgo(1))
        #expect(store.entries.map(\.kilograms) == [71, 73, 70, 72])
        #expect(store.latest?.kilograms == 71)
    }

    @Test("Deleting removes exactly that entry")
    func delete() {
        let store = WeightStore(previewEntries: [])
        let keep = store.add(kilograms: 70, date: daysAgo(2))
        let drop = store.add(kilograms: 71, date: daysAgo(1))
        store.delete(drop)
        #expect(store.entries == [keep])
    }

    @Test("A range keeps only entries between its start and now")
    func rangeFilter() {
        let store = WeightStore(previewEntries: [
            WeightEntry(kilograms: 70, date: daysAgo(3)),
            WeightEntry(kilograms: 71, date: daysAgo(10)),
            WeightEntry(kilograms: 72, date: daysAgo(-1)),  // in the future: excluded
        ])
        let week = store.entries(in: .week, now: referenceNow)
        #expect(week.map(\.kilograms) == [70])
        let month = store.entries(in: .month, now: referenceNow)
        #expect(Set(month.map(\.kilograms)) == [70, 71])
    }

    @Test("What is written is read back by the next launch")
    func persistsAcrossLaunches() async throws {
        let file = temporaryFile()
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }

        let store = WeightStore(fileURL: file)
        #expect(store.entries.isEmpty)
        // Fractional seconds on purpose: the file stores dates as Doubles (JSONEncoder's
        // default), so they must come back bit-for-bit.
        let first = store.add(kilograms: pounds(160.3), date: Date(timeIntervalSince1970: 1_795_900_000.125))
        let second = store.add(kilograms: pounds(158.9), date: Date(timeIntervalSince1970: 1_795_990_000.731))
        store.delete(first)
        let third = store.add(kilograms: pounds(159.4), date: Date(timeIntervalSince1970: 1_795_995_000.402))

        // Writes happen off the main actor; wait for the last one to land.
        let expected = [third.id, second.id]
        var reloaded: [WeightEntry] = []
        for _ in 0..<100 {
            reloaded = WeightStore(fileURL: file).entries
            if reloaded.map(\.id) == expected { break }
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(reloaded.map(\.id) == expected)
        #expect(reloaded.map { WeightUnit.tenths($0.value(in: .pounds)) } == [1594, 1589])
        #expect(reloaded.map(\.date) == [third.date, second.date])
    }

    @Test("A missing or unreadable file starts an empty log")
    func corruptFile() throws {
        let file = temporaryFile()
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        #expect(WeightStore(fileURL: file).entries.isEmpty)
        try Data("not json".utf8).write(to: file)
        #expect(WeightStore(fileURL: file).entries.isEmpty)
    }

    @Test("A corrupt log is kept aside, never overwritten, and new weights still save")
    func corruptFileIsKeptAside() async throws {
        let file = temporaryFile()
        let folder = file.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let original = Data("not json".utf8)
        try original.write(to: file)

        let store = WeightStore(fileURL: file)
        store.add(kilograms: 70, date: referenceNow)
        #expect(store.entries.count == 1)

        // The unreadable file survives under another name…
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        let aside = try #require(names.first { $0.hasPrefix("weights.corrupt-") })
        let kept = try Data(contentsOf: folder.appendingPathComponent(aside))
        #expect(kept == original)

        // …and the new weight is written to a fresh log.
        var reopened: [WeightEntry] = []
        for _ in 0..<50 {
            try await Task.sleep(for: .milliseconds(20))
            reopened = WeightStore(fileURL: file).entries
            if reopened.count == 1 { break }
        }
        #expect(reopened.count == 1)
    }

    @Test("The preview log is plausible: dated, ordered, in range")
    func preview() {
        let store = WeightStore.preview
        #expect(store.entries.count > 20)
        #expect(store.entries.map(\.date) == store.entries.map(\.date).sorted(by: >))
        #expect(store.entries.allSatisfy { WeightUnit.pounds.dialRange.contains($0.value(in: .pounds)) })
    }
}
