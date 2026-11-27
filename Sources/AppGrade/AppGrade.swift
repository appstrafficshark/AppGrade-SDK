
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
    public func configure(apiKey: String, enableLogs: Bool = false) {
        let newCore: AppGradeCore? = lock.withLock {
            guard _core == nil else { return nil }
            let core = AppGradeCore(configuration: SDKConfiguration(apiKey: apiKey, enableLogs: enableLogs))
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
