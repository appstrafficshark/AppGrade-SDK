
import UIKit

// MARK: - Model
struct SDKStorageData: Codable {
    var userId: String
    var launchCount: Int
    var firstLaunchDate: Date

    var isFirstLaunch: Bool {
        return launchCount <= 1
    }
}

// MARK: - Key
/// All keys are prefixed so they never collide with the host app's own `UserDefaults` keys.
enum StorageServiceKey: String {
    case sdkStorageData = "appgrade_sdk_storage_data"
    case sessionsKey = "appgrade_sessions"
    case durationsKey = "appgrade_durations"
    case installSource = "appgrade_install_source"
    case appStoreId = "appgrade_app_store_id"
}

// MARK: - StorageServiceProtocol
protocol StorageServiceProtocol {
    var coreInfo: SDKStorageData { get }
    func clear()
}

// MARK: - StorageService
final class StorageService {

    private let defaults = UserDefaults.standard

    private(set) var coreInfo: SDKStorageData

    init() {
        StorageService.migrateLegacyKeys()
        if let saved: SDKStorageData = StorageService.loadFromDefaults() {
            self.coreInfo = saved
        } else {
            let now = Date()
            self.coreInfo = SDKStorageData(userId: UIDevice.deviceId, launchCount: 0, firstLaunchDate: now)
        }
        incrementLaunchCount()
        saveToDefaults()
    }

}

// MARK: - StorageServiceProtocol
extension StorageService: StorageServiceProtocol {

    func clear() {
        defaults.removeObject(forKey: StorageServiceKey.sdkStorageData.rawValue)
        coreInfo = SDKStorageData(userId: UIDevice.deviceId, launchCount: 0, firstLaunchDate: Date())
    }

}

// MARK: - Helpers
private extension StorageService {

    private func incrementLaunchCount() {
        if coreInfo.launchCount == 0 {
            coreInfo.firstLaunchDate = Date()
        }
        coreInfo.launchCount += 1
    }

    private func saveToDefaults() {
        if let encoded = try? JSONEncoder().encode(coreInfo) {
            defaults.set(encoded, forKey: StorageServiceKey.sdkStorageData.rawValue)
        }
    }

}

// MARK: - Static
extension StorageService {

    static func loadFromDefaults() -> SDKStorageData? {
        let defaults = UserDefaults.standard
        let storageKey = StorageServiceKey.sdkStorageData.rawValue
        guard let saved = defaults.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode(SDKStorageData.self, from: saved) else {
            return nil
        }
        return decoded
    }

    static func load<T>(key: StorageServiceKey, defaultValue: T) -> T {
        return UserDefaults.standard.object(forKey: key.rawValue) as? T ?? defaultValue
    }

    static func save<T>(key: StorageServiceKey, value: T) {
        UserDefaults.standard.set(value, forKey: key.rawValue)
    }

}

// MARK: - Migration
private extension StorageService {

    /// Moves values written by SDK 1.0.0 under unprefixed keys to the new keys.
    /// A legacy value is moved only if it has the SDK's own format, so a host app value
    /// that happens to use the same key is left untouched.
    static func migrateLegacyKeys() {
        let defaults = UserDefaults.standard

        let legacyCore = "sdk_storage_data"
        if defaults.object(forKey: StorageServiceKey.sdkStorageData.rawValue) == nil,
           let data = defaults.data(forKey: legacyCore),
           (try? JSONDecoder().decode(SDKStorageData.self, from: data)) != nil {
            defaults.set(data, forKey: StorageServiceKey.sdkStorageData.rawValue)
            defaults.removeObject(forKey: legacyCore)
        }

        let legacyArrays: [(String, StorageServiceKey)] = [("sa_sessions", .sessionsKey),
                                                           ("sa_durations", .durationsKey)]
        for (legacyKey, newKey) in legacyArrays {
            guard defaults.object(forKey: newKey.rawValue) == nil,
                  let values = defaults.object(forKey: legacyKey) as? [TimeInterval] else { continue }
            defaults.set(values, forKey: newKey.rawValue)
            defaults.removeObject(forKey: legacyKey)
        }
        // The legacy "install_source" key was only ever read by SDK 1.0.0, never written,
        // so any value there belongs to the host app and is not touched.
    }

}
