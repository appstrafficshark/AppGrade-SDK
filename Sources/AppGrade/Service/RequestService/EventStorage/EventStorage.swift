
import Foundation

final class EventStorage {

    private let url: URL

    /// Events are kept in `Library/Application Support/AppGradeSDK/`, which is hidden from the
    /// Files app, excluded from iCloud backup and cannot collide with the host app's files.
    init(filename: String = "events.json") {
        let fileManager = FileManager.default
        let baseDir = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory
        var dir = baseDir.appendingPathComponent("AppGradeSDK", isDirectory: true)
        try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? dir.setResourceValues(values)

        self.url = dir.appendingPathComponent(filename)
        migrateLegacyFile(filename: filename)
    }

    func load() -> [EventModel] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        guard !data.isEmpty else { return [] }
        do {
            let model = try JSONDecoder().decode([EventModel].self, from: data)
            return model.map { event in
                var new = event
                new.retryCount = 0
                new.nextAttemptAt = nil
                return new
            }
        } catch {
            print("[AppGradeSDK] --- ⚠️ Failed to decode cached events: \(error.localizedDescription)")
            return []
        }
    }

    func save(_ events: [EventModel]) {
        guard let data = try? JSONEncoder().encode(events) else { return }
        try? data.write(to: url, options: .atomic)
    }

}

// MARK: - Migration
private extension EventStorage {

    /// SDK 1.0.0 kept the queue in `Documents/events.json`. Move it to the new location,
    /// but only if the file really is an SDK event queue: a host app file with the same
    /// name is left untouched.
    func migrateLegacyFile(filename: String) {
        let fileManager = FileManager.default
        guard let documents = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
        let legacyURL = documents.appendingPathComponent(filename)
        guard fileManager.fileExists(atPath: legacyURL.path),
              let data = try? Data(contentsOf: legacyURL),
              !data.isEmpty,
              (try? JSONDecoder().decode([EventModel].self, from: data)) != nil else { return }

        if !fileManager.fileExists(atPath: url.path) {
            guard (try? data.write(to: url, options: .atomic)) != nil else { return }
        }
        try? fileManager.removeItem(at: legacyURL)
    }

}
