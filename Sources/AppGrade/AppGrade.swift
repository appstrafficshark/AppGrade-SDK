
import Foundation
import UIKit

public class AppGrade {

    public static let shared = AppGrade()
    
    private let lock = NSLock()
    private var _core: AppGradeCore?

    /// The SDK can be called from any thread, so access to the core is guarded by a lock.
    private var core: AppGradeCore? {
        lock.withLock { _core }
    }
    
    private init() {}
    
    // MARK: - Initialization
    /// Starts the SDK. Call once, as early as possible (for example in `application(_:didFinishLaunchingWithOptions:)`).
    ///
    /// - Parameters:
    ///   - apiKey: The app's SDK key from the AppGrade dashboard (`agk_…`).
    ///   - secret: The app's SDK secret from the AppGrade dashboard (`ags_…`). Used to sign requests.
    ///   - appStoreId: The app's App Store ID, the number from its App Store link
    ///     (`apps.apple.com/app/id1234567890` → `"1234567890"`). Optional: by default the SDK
    ///     reads it from StoreKit, which has it only in App Store builds. Pass it to send `app_id`
    ///     from Xcode and TestFlight builds too.
    ///   - enableLogs: Prints SDK logs to the console.
    public func configure(apiKey: String, secret: String, appStoreId: String? = nil, enableLogs: Bool = false) {
        if !apiKey.hasPrefix("agk_") {
            print("[AppGradeSDK] --- ⚠️ apiKey should start with \"agk_\". Check the key in the AppGrade dashboard")
        }
        if !secret.hasPrefix("ags_") {
            print("[AppGradeSDK] --- ⚠️ secret should start with \"ags_\". Check the secret in the AppGrade dashboard")
        }
        let newCore: AppGradeCore? = lock.withLock {
            guard _core == nil else { return nil }
            let core = AppGradeCore(configuration: SDKConfiguration(apiKey: apiKey, secret: secret, appStoreId: appStoreId, enableLogs: enableLogs))
            _core = core
            return core
        }
        guard let newCore else {
            print("[AppGradeSDK] --- ⚠️ configure(apiKey:) was called more than once; the extra call is ignored")
            return
        }
        newCore.start()
    }
    
    // MARK: - Attribution
    public func updateAttributionInfo() {
        core?.updateAttributionInfo()
    }
    
    // MARK: - Subscriptions
    public func sendSubscriptionInfo(canceledAt: Date?, expiresDate: Date, originalTransactionId: String?, productId: String, startedAt: Date, status: String, isAutorenewEnabled: Bool, isInRetryBilling: Bool, isIntroductoryActivated: Bool, isLocal: Bool, isSandbox: Bool) {
        let info = AppGradeSubscriptionInfo.init(canceledAt: canceledAt, expiresDate: expiresDate, originalTransactionId: originalTransactionId, productId: productId, startedAt: startedAt, status: status, isAutorenewEnabled: isAutorenewEnabled, isInRetryBilling: isInRetryBilling, isIntroductoryActivated: isIntroductoryActivated, isLocal: isLocal, isSandbox: isSandbox)
        core?.sendSubscriptionInfo(info: info)
    }
    
    // MARK: - In-App Purchases
    public func sendNonRenewingPurchaseInfo(productId: String, canceledAt: Date?, purchasedAt: Date, transactionId: String?, isLocal: Bool, isSandbox: Bool) {
        let info = AppGradeNonRenewingPurchaseInfo(productId: productId, canceledAt: canceledAt, purchasedAt: purchasedAt, transactionId: transactionId, isLocal: isLocal, isSandbox: isSandbox)
        core?.sendNonRenewingPurchaseInfo(info: info)
    }
    
}
