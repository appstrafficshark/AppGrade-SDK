
import Foundation

// MARK: - SessionInfoServiceProtocol
protocol SessionInfoServiceProtocol {
    func collect(data: SDKStorageData) async -> SessionInfoModel
    func startSession()
    func endSession() -> TimeInterval
}

// MARK: - SessionInfoService
/// `startSession()` / `endSession()` are called from app lifecycle notifications, while
/// `collect` runs on background tasks, so all state is guarded by a lock.
final class SessionInfoService: SessionInfoServiceProtocol, @unchecked Sendable {

    /// Only the most recent entries are kept so `UserDefaults` does not grow forever.
    private let maxStoredEntries = 1000

    private let lock = NSLock()
    private var sessionStart: TimeInterval?

    init() {
        self.startSession()
    }

    func collect(data: SDKStorageData) async -> SessionInfoModel {
        let total: Int = lock.withLock {
            let sessions: [TimeInterval] = StorageService.load(key: .sessionsKey, defaultValue: [])
            return sessions.count
        }
        return .init(installTs: data.firstLaunchDate.timeIntervalSince1970,
                     firstOpenTs: data.firstLaunchDate.timeIntervalSince1970,
                     totalSessionsCount: total)
    }

}

// MARK: - Session
extension SessionInfoService {

    func startSession() {
        lock.withLock {
            guard sessionStart == nil else { return }
            let now = Date().timeIntervalSince1970
            sessionStart = now
            append(now, key: .sessionsKey)
        }
    }

    func endSession() -> TimeInterval {
        lock.withLock {
            guard let start = sessionStart else { return 0 }
            let duration = Date().timeIntervalSince1970 - start
            append(duration, key: .durationsKey)
            sessionStart = nil
            return duration
        }
    }

}

// MARK: - Helpers
private extension SessionInfoService {

    func append(_ value: TimeInterval, key: StorageServiceKey) {
        var values: [TimeInterval] = StorageService.load(key: key, defaultValue: [])
        values.append(value)
        if values.count > maxStoredEntries {
            values.removeFirst(values.count - maxStoredEntries)
        }
        StorageService.save(key: key, value: values)
    }

}
