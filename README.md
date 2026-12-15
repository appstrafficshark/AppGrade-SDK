
# 🚀 AppGrade.pro

**Lightweight iOS SDK for analytics, attribution, subscriptions, and user behavior tracking.**

📘 **[Step-by-step setup guide with screenshots](https://docs.appgrade.pro/set-up-your-apps/appgrade-sdk)**: confirming app ownership, getting the SDK
key and integrating the SDK.

AppGrade.pro helps you understand your users by collecting **device, network, attribution, receipt, and session data** — and sending it to the AppGrade backend in a clean, structured way.

---

## ✨ What AppGrade.pro does

AppGrade.pro collects and sends:

- 📱 Device information (model, OS, screen, locale)
- 🌐 Network information (carrier, connection type)
- 🔗 Attribution data (install source, campaign tracking)
- 🧾 Receipt information (IAP & subscriptions)
- ⏱ Session tracking (app usage duration, foreground time)
- 📊 Lifecycle events (launch, background, attribution, purchases)

All data is designed for **server-side processing and validation**.
See [DATA_CATALOG.md](DATA_CATALOG.md) for the full list of collected fields.

---

## 🧠 Why AppGrade.pro exists

Most analytics SDKs are:

- Too heavy
- Locked into ecosystems
- Expensive or limited
- Hard to extend for custom backend logic

AppGrade.pro is built for developers who want:

- Full control over data
- Server-first architecture
- Lightweight iOS integration
- Flexible analytics pipeline

---

## 📋 Requirements

- iOS 16.0+
- Xcode 15+ / Swift 5.8+
- An SDK key (`agk_…`) and secret (`ags_…`) from the AppGrade dashboard. They are issued after you
  confirm ownership of the app and work only for the app's bundle ID.
  See the [setup guide](https://docs.appgrade.pro/set-up-your-apps/appgrade-sdk) for how to get them.

---

## ⚙️ Installation

### Swift Package Manager

**In Xcode:** File → Add Package Dependencies… and paste the repository URL:

```
https://github.com/appstrafficshark/AppGrade-SDK.git
```

Then add the `AppGradeSDK` product to your app target.

**Or in `Package.swift`:**

```swift
dependencies: [
    .package(url: "https://github.com/appstrafficshark/AppGrade-SDK.git", from: "1.1.0")
],
targets: [
    .target(
        name: "YourApp",
        dependencies: [
            .product(name: "AppGradeSDK", package: "AppGrade-SDK")
        ]
    )
]
```

---

## 🚀 Quick Start

Call `configure` once, as early as possible in the app's launch. The SDK then sends a `launch_app`
event and tracks sessions automatically.

### SwiftUI

```swift
import SwiftUI
import AppGradeSDK

@main
struct MyApp: App {

    init() {
        AppGrade.shared.configure(
            apiKey: "agk_YOUR_KEY",
            secret: "ags_YOUR_SECRET",
            appStoreId: "YOUR_APP_STORE_ID", // optional, see below
            enableLogs: true
        )
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
```

### UIKit

```swift
import UIKit
import AppGradeSDK

@main
class AppDelegate: UIResponder, UIApplicationDelegate {

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        AppGrade.shared.configure(
            apiKey: "agk_YOUR_KEY",
            secret: "ags_YOUR_SECRET",
            appStoreId: "YOUR_APP_STORE_ID", // optional, see below
            enableLogs: true
        )
        return true
    }
}
```

### UIKit with SceneDelegate

If your app has a `SceneDelegate`, the `AppDelegate` example above still works and is the preferred
place: it runs once, before any scene is created. If you set everything up in `SceneDelegate`, call
`configure` when the scene connects:

```swift
import UIKit
import AppGradeSDK

class SceneDelegate: UIResponder, UIWindowSceneDelegate {

    var window: UIWindow?

    func scene(_ scene: UIScene,
               willConnectTo session: UISceneSession,
               options connectionOptions: UIScene.ConnectionOptions) {
        AppGrade.shared.configure(
            apiKey: "agk_YOUR_KEY",
            secret: "ags_YOUR_SECRET",
            appStoreId: "YOUR_APP_STORE_ID", // optional, see below
            enableLogs: true
        )
        // Your window setup
    }
}
```

Call `configure` in one place only. In apps with several windows this method runs for every scene;
the SDK ignores the extra calls and prints a warning.

`enableLogs: true` prints SDK logs to the Xcode console, prefixed with `[AppGradeSDK]`.
Set it to `false` in release builds.

### App Store ID

Besides the bundle ID, the SDK sends the app's App Store ID, the number in its App Store link:
`apps.apple.com/app/id1234567890` → `1234567890`.

- In App Store builds the SDK reads it from StoreKit 2 (`AppTransaction.appID`), so
  `appStoreId` can be left out.
- In Xcode, sandbox and TestFlight builds StoreKit has no App Store ID. Events are still
  sent, just without it. Pass `appStoreId` to `configure` to send it from those builds too.

`"1234567890"` and `"id1234567890"` are both accepted.

---

## 🔗 Attribution (App Tracking Transparency)

The SDK reads the IDFA only if the user allows tracking. After the user answers the tracking prompt,
call `updateAttributionInfo()` so the SDK sends an `after_idfa` event with the new status.

1. Add `NSUserTrackingUsageDescription` to your app's `Info.plist` with a message explaining why you
   ask for tracking. Without it the app crashes when the prompt is requested.
2. Request permission when the app is **active**. A request made earlier (for example in
   `didFinishLaunchingWithOptions`) is ignored by iOS and no prompt is shown.

### SwiftUI

```swift
import SwiftUI
import AppTrackingTransparency
import AppGradeSDK

struct ContentView: View {

    var body: some View {
        Text("Hello")
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
                Task { await requestTrackingAndUpdateAttribution() }
            }
    }
}

func requestTrackingAndUpdateAttribution() async {
    guard ATTrackingManager.trackingAuthorizationStatus == .notDetermined else { return }
    _ = await ATTrackingManager.requestTrackingAuthorization()
    AppGrade.shared.updateAttributionInfo()
}
```

### UIKit

```swift
import UIKit
import AppTrackingTransparency
import AppGradeSDK

class SceneDelegate: UIResponder, UIWindowSceneDelegate {

    var window: UIWindow?

    func sceneDidBecomeActive(_ scene: UIScene) {
        Task { await requestTrackingAndUpdateAttribution() }
    }
}

func requestTrackingAndUpdateAttribution() async {
    guard ATTrackingManager.trackingAuthorizationStatus == .notDetermined else { return }
    _ = await ATTrackingManager.requestTrackingAuthorization()
    AppGrade.shared.updateAttributionInfo()
}
```

The prompt is shown only once per install, so `updateAttributionInfo()` is called only once.

---

## 🧾 Purchases and subscriptions

Report a purchase after you have verified the transaction. The SDK attaches the App Store receipt
and sends a `user_subscribed` or `user_purchase` event.

The example below uses StoreKit 2 and works the same in SwiftUI and UIKit:

```swift
import StoreKit
import AppGradeSDK

// `StoreKit.Transaction`: SwiftUI also has a type named `Transaction`.
func report(_ transaction: StoreKit.Transaction) {
    let isSandbox = transaction.environment != .production

    switch transaction.productType {
    case .autoRenewable:
        AppGrade.shared.sendSubscriptionInfo(
            canceledAt: transaction.revocationDate,
            expiresDate: transaction.expirationDate ?? Date(),
            originalTransactionId: String(transaction.originalID),
            productId: transaction.productID,
            startedAt: transaction.purchaseDate,
            status: "active",
            isAutorenewEnabled: true,
            isInRetryBilling: false,
            isIntroductoryActivated: transaction.offerType == .introductory,
            isLocal: true,
            isSandbox: isSandbox
        )
    default:
        AppGrade.shared.sendNonRenewingPurchaseInfo(
            productId: transaction.productID,
            canceledAt: transaction.revocationDate,
            purchasedAt: transaction.purchaseDate,
            transactionId: String(transaction.id),
            isLocal: true,
            isSandbox: isSandbox
        )
    }
}
```

| Parameter | Meaning |
|-----------|---------|
| `status` | Subscription status as your app sees it, e.g. `active` |
| `isAutorenewEnabled` | Auto-renew is on (`Product.SubscriptionInfo.RenewalInfo.willAutoRenew`) |
| `isInRetryBilling` | The subscription is in billing retry |
| `isIntroductoryActivated` | An introductory or trial offer was used |
| `isLocal` | The transaction was verified on the device, not by your server |
| `isSandbox` | The transaction is from the sandbox or Xcode environment |

---

## 🔒 Privacy

- The SDK ships a privacy manifest (`PrivacyInfo.xcprivacy`). Xcode merges it into your app's
  privacy report when you archive the app.
- List the data the SDK collects in your App Store privacy details and your privacy policy.
  See [DATA_CATALOG.md](DATA_CATALOG.md) for every field.
- The IDFA is sent only if the user allows tracking.

---

## 🛠 Troubleshooting

With `enableLogs: true` the SDK prints what it does:

| Log | Meaning |
|-----|---------|
| `✅ Sent launch_app event_id=…` | The event reached the server |
| `🗑 Dropping rejected … HTTP 401` | Wrong key or secret, or the key belongs to another bundle ID |
| `⚠️ App Store ID is not available from StoreKit` | Xcode or TestFlight build without `appStoreId`. Events are sent without `app_id` |
| `🗑 Dropping rejected … HTTP 409` | The server has already received this event |
| `❌ Send failed …` | Network error. The SDK retries automatically |

In the Simulator, Apple Ads attribution is not available (`Attribution is only available on iOS or
ipadOS` in the console) and the install is reported as `organic`. Test attribution on a real device.

---

## 💬 Help

- [Setup guide](https://docs.appgrade.pro/set-up-your-apps/appgrade-sdk)
- [AppGrade Help Center](https://docs.appgrade.pro)

---

## 📄 License

The SDK is available under the MIT license. See [LICENSE](LICENSE).
