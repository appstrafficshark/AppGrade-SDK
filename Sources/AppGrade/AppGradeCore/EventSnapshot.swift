
import Foundation

/// Latest collected data shared by all events.
///
/// Several tasks (launch, attribution, purchases, going to background) update and read this
/// data at the same time, so it lives in an actor instead of plain properties.
actor EventSnapshot {

    private(set) var device: SendingDeviceInfoModel?
    private(set) var network: NetworkInfoModel?
    private(set) var session: SessionInfoModel?
    private(set) var attribution: AttributionInfo?
    private(set) var subscription: ReceiptSubscriptionInfoModel?
    private(set) var purchase: ReceiptNonRenewingPurchaseInfoModel?

    func set(device: SendingDeviceInfoModel) { self.device = device }
    func set(network: NetworkInfoModel) { self.network = network }
    func set(session: SessionInfoModel) { self.session = session }
    func set(attribution: AttributionInfo) { self.attribution = attribution }
    func set(subscription: ReceiptSubscriptionInfoModel) { self.subscription = subscription }
    func set(purchase: ReceiptNonRenewingPurchaseInfoModel) { self.purchase = purchase }

}
