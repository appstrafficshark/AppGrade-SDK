
# 🚀 AppGrade.pro

**Lightweight iOS SDK for analytics, attribution, subscriptions, and user behavior tracking.**

AppGrade.pro helps you understand your users by collecting **device, network, attribution, receipt, and session data** — and sending it to backend in a clean, structured way.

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

```swift
import AppGradeSDK

AppGrade.shared.configure(
    apiKey: "agk_YOUR_KEY",
    secret: "ags_YOUR_SECRET",
    enableLogs: true
)
```

Get the key and the secret for your app in the AppGrade dashboard. They are issued after you confirm
ownership of the app, and work only for the app's bundle ID.

## 🔗 Attribution

### Correct usage

```swift
import AppTrackingTransparency
import AppGradeSDK

func requestTrackingAndUpdateAttribution() async {
    guard ATTrackingManager.trackingAuthorizationStatus == .notDetermined else { return }
    let _ = await ATTrackingManager.requestTrackingAuthorization()
    AppGrade.shared.updateAttributionInfo()
}
```
