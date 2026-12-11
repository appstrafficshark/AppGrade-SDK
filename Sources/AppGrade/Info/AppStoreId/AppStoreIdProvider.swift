import Foundation
import StoreKit

// MARK: - AppStoreIdProvider
/// Resolves the value of the `bundle_id` header: the app's App Store ID as `id<number>`
/// (for example `id6800797706`), or the bundle identifier if the App Store ID is not known.
///
/// Sources, in order:
/// 1. The `appStoreId` passed to `configure`, if any.
/// 2. The value found earlier and saved in `UserDefaults` (the ID of an app never changes).
/// 3. StoreKit 2 `AppTransaction.shared.appID`.
/// 4. `Bundle.main.bundleIdentifier`.
///
/// The SDK never calls `AppTransaction.refresh()`: it can show an Apple ID sign-in prompt.
/// `appID` is `nil` in Xcode, sandbox and TestFlight builds, so those builds send the bundle
/// identifier unless `appStoreId` is passed to `configure`.
actor AppStoreIdProvider {

    private let override: String?
    private let logService: LogServiceProtocol
    private let defaults: UserDefaults
    private let bundleId: String

    private var cached: String?
    private var lookup: Task<String?, Never>?
    /// StoreKit is asked again after this interval if it had no ID.
    private let retryInterval: TimeInterval = 60
    private var lastFailedLookup: Date?
    /// `AppTransaction.shared` can wait for the App Store for a long time (or never answer in
    /// the Simulator); events must not wait for it longer than this.
    private let lookupTimeout: Duration = .seconds(5)

    init(override: String?,
         logService: LogServiceProtocol,
         defaults: UserDefaults = .standard,
         bundleId: String = Bundle.main.bundleIdentifier ?? "") {
        self.override = override.flatMap(Self.normalize)
        self.logService = logService
        self.defaults = defaults
        self.bundleId = bundleId
        if let override, self.override == nil {
            logService.log("⚠️ appStoreId \"\(override)\" is not an App Store ID (expected digits, e.g. \"6800797706\"); it is ignored", debugLog: false)
        }
    }

    /// The App Store ID as `id<number>`, or the bundle identifier if the App Store ID is not known.
    func appIdentifier() async -> String {
        return await appStoreId() ?? bundleId
    }

    /// The App Store ID as `id<number>`, or `nil` if it is not known yet.
    func appStoreId() async -> String? {
        if let override { return override }
        if let cached { return cached }

        if let saved = defaults.string(forKey: StorageServiceKey.appStoreId.rawValue).flatMap(Self.normalize) {
            cached = saved
            return saved
        }

        if let lastFailedLookup, Date().timeIntervalSince(lastFailedLookup) < retryInterval {
            return nil
        }

        let timeout = lookupTimeout
        let task = lookup ?? Task { await Self.fetchFromStoreKit(timeout: timeout) }
        lookup = task
        let result = await task.value
        lookup = nil

        if let result {
            cached = result
            defaults.set(result, forKey: StorageServiceKey.appStoreId.rawValue)
            logService.log("✅ App Store ID: \(result)", debugLog: true)
        } else {
            lastFailedLookup = Date()
            logService.log("⚠️ App Store ID is not available from StoreKit (normal in Xcode, sandbox and TestFlight builds). Sending the bundle ID \"\(bundleId)\" instead", debugLog: false)
        }
        return result
    }

    /// Accepts `6800797706` or `id6800797706` and returns `id6800797706`.
    static func normalize(_ raw: String) -> String? {
        var digits = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if digits.lowercased().hasPrefix("id") {
            digits.removeFirst(2)
        }
        guard !digits.isEmpty, digits.allSatisfy(\.isASCIIDigit), UInt64(digits).map({ $0 > 0 }) == true else {
            return nil
        }
        return "id" + digits
    }

    /// Returns `nil` if StoreKit has no ID or does not answer within `timeout`.
    /// Not a task group: it would wait for the StoreKit call even after the timeout.
    private static func fetchFromStoreKit(timeout: Duration) async -> String? {
        return await withCheckedContinuation { continuation in
            let once = ResumeOnce(continuation)
            Task { once.resume(with: await storeKitAppId()) }
            Task {
                try? await Task.sleep(for: timeout)
                once.resume(with: nil)
            }
        }
    }

    private static func storeKitAppId() async -> String? {
        guard let result = try? await AppTransaction.shared else { return nil }
        // The ID is only used to identify the app, so an unverified transaction is accepted too.
        let transaction: AppTransaction
        switch result {
        case .verified(let value), .unverified(let value, _):
            transaction = value
        }
        return transaction.appID.flatMap { normalize(String($0)) }
    }

}

/// Resumes a continuation with the first value only.
private final class ResumeOnce: @unchecked Sendable {

    private let lock = NSLock()
    private var continuation: CheckedContinuation<String?, Never>?

    init(_ continuation: CheckedContinuation<String?, Never>) {
        self.continuation = continuation
    }

    func resume(with value: String?) {
        let continuation: CheckedContinuation<String?, Never>? = lock.withLock {
            defer { self.continuation = nil }
            return self.continuation
        }
        continuation?.resume(returning: value)
    }

}

private extension Character {
    var isASCIIDigit: Bool { isASCII && isNumber }
}
