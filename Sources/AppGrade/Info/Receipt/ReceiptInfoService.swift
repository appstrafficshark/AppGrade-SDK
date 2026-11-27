
import Foundation

// MARK: - ReceiptInfoServiceProtocol
protocol ReceiptInfoServiceProtocol {
    func collect(subscription: AppGradeSubscriptionInfo) async -> ReceiptSubscriptionInfoModel
    func collect(nonRenewingPurchase: AppGradeNonRenewingPurchaseInfo) async -> ReceiptNonRenewingPurchaseInfoModel
}

// MARK: - ReceiptInfoService
/// Reads the App Store receipt from disk.
///
/// The SDK never calls `SKReceiptRefreshRequest`: a refresh can show the user an Apple ID
/// sign-in prompt, which an analytics SDK must not do. If there is no receipt on disk,
/// `"unknown"` is sent and the server relies on the purchase info passed by the app.
final class ReceiptInfoService {

    private let logService: LogServiceProtocol

    init(logService: LogServiceProtocol) {
        self.logService = logService
    }

}

// MARK: - ReceiptInfoServiceProtocol
extension ReceiptInfoService: ReceiptInfoServiceProtocol {

    func collect(subscription: AppGradeSubscriptionInfo) async -> ReceiptSubscriptionInfoModel {
        return .init(receipt: readReceipt(), info: subscription)
    }

    func collect(nonRenewingPurchase: AppGradeNonRenewingPurchaseInfo) async -> ReceiptNonRenewingPurchaseInfoModel {
        return .init(receipt: readReceipt(), info: nonRenewingPurchase)
    }

}

// MARK: - Helpers
private extension ReceiptInfoService {

    func readReceipt() -> String {
        guard let url = Bundle.main.appStoreReceiptURL,
              let data = try? Data(contentsOf: url),
              !data.isEmpty else {
            logService.log("⚠️ App Store receipt not found", debugLog: false)
            return "unknown"
        }
        return data.base64EncodedString()
    }

}
