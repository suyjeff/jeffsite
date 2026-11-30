import Foundation

/// A log saved as one small JSON file in Application Support, shared by weights and
/// fasts. A log is a few thousand rows at most; a plain file keeps every write
/// atomic and inspectable.
///
/// It never writes over a file it couldn't read: an unreadable file (data
/// protection before first unlock) blocks writes until a read succeeds, and a
/// corrupt one is moved aside under a `.corrupt-<time>` name first.
@MainActor
final class LogFile<Entry: Codable & Sendable> {
    let url: URL?
    /// False while a file exists that couldn't be read.
    private(set) var canWrite = true
    private var pendingWrite: Task<Void, Never>?

    init(url: URL?) {
        self.url = url
    }

    nonisolated static func defaultURL(named name: String) -> URL? {
        guard let directory = try? FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask,
            appropriateFor: nil, create: true
        ) else { return nil }
        return directory.appendingPathComponent("\(name).json", isDirectory: false)
    }

    /// The saved entries, or nil when there is nothing to merge (no file, or one
    /// that couldn't be used; `canWrite` says whether saving is safe).
    func read() -> [Entry]? {
        guard let url else { return nil }
        guard FileManager.default.fileExists(atPath: url.path) else {
            canWrite = true  // first run: nothing to protect
            return nil
        }
        // Dates use the default (seconds since 2001 as a Double) so they survive a
        // round trip exactly; ISO 8601 would drop fractional seconds.
        guard let data = try? Data(contentsOf: url) else {
            canWrite = false
            return nil
        }
        guard let decoded = try? JSONDecoder().decode([Entry].self, from: data) else {
            // Readable but not a log: keep it for recovery under another name. Only
            // once it's safely aside may anything be written over its name.
            let stamp = Int(Date.now.timeIntervalSince1970)
            let base = url.deletingPathExtension().lastPathComponent
            let aside = url.deletingLastPathComponent()
                .appendingPathComponent("\(base).corrupt-\(stamp).json", isDirectory: false)
            canWrite = (try? FileManager.default.moveItem(at: url, to: aside)) != nil
            return nil
        }
        canWrite = true
        return decoded
    }

    /// Encodes here (cheap at this size) and writes off the main actor, atomically
    /// and in order, so a quick add-then-delete can't land out of order.
    func write(_ entries: [Entry]) {
        guard let url, canWrite, let data = try? JSONEncoder().encode(entries) else { return }
        let previous = pendingWrite
        pendingWrite = Task.detached(priority: .utility) {
            await previous?.value
            try? data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        }
    }
}
