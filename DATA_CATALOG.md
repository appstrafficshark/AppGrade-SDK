# Data Catalog

This document lists every piece of data the AppGrade SDK collects, where it comes from, and how it is sent.
Use it to fill in your App Store privacy details ("nutrition labels") and your privacy policy.

All data is sent over HTTPS to `https://event.appgrade.pro/api/event/external` as a `POST` request.
Each request carries metadata in **HTTP headers** and a snapshot of the device in a **JSON body**.

---

## 1. Request headers

| Header | Type | Description | Source |
|--------|------|-------------|--------|
| `api_key` | String | The app's SDK key (`agk_…`) | `configure(apiKey:secret:)` |
| `bundle_id` | String | Bundle ID of the app running the SDK | `Bundle.main.bundleIdentifier` |
| `app_id` | String | App Store ID of the app with the `id` prefix, e.g. `id6800797706`; the header is left out if the ID is not known (not signed) | `configure(appStoreId:)`, otherwise StoreKit 2 `AppTransaction.appID` |
| `sdk_version` | String | SDK version, e.g. `1.1.0` | SDK constant |
| `sign_timestamp` | Int | Send time in Unix seconds, corrected by the server clock; new on every retry | `Date()` + offset from the `Date` response header |
| `event_id` | String | Lowercase UUID, new for every event, the same on retries | `UUID()` |
| `user_id` | String | Device / user identifier | `identifierForVendor` (falls back to a random UUID) |
| `session_id` | String | ID of the current process session | `UUID()` generated on each app launch |
| `event_name` | String | Event type (see [Events](#6-events)) | SDK |
| `created_at` | Double | Time the event was created (Unix seconds) | `Date()` |
| `signature` | String | HMAC-SHA256 of the request, 64 lowercase hex characters | see below |
| `launch_counter` | Int | How many times the app has been launched (not signed) | SDK counter |
| `session_time` | Double | Foreground time in the current session, seconds (not signed) | SDK |

### Signature

1. The body is serialized to JSON once; the same bytes are hashed and sent.
2. `body_hash` = lowercase hex SHA-256 of the body.
3. The string to sign is these 11 values joined with `\n`, without a trailing newline:
   `v1`, `api_key`, `bundle_id`, `sdk_version`, `sign_timestamp`, `event_id`, `user_id`,
   `session_id`, `event_name`, `created_at`, `body_hash`. Each value is exactly the header
   string; a missing value is an empty string.
4. `signature` = lowercase hex `HMAC-SHA256(key, message)`, where `key` is the UTF-8 bytes of the
   whole secret string (`ags_…` prefix included).

The secret is never sent and never written to disk by the SDK.

`user_id`, the launch counter and the first launch date are stored in `UserDefaults`.
They survive app restarts but **not** a reinstall.

---

## 2. Body: `info` (static device data)

| Key | Type | Description | Source |
|-----|------|-------------|--------|
| `device_model` | String | Model identifier, e.g. `iPhone15,2` | `uname()` / `utsname.machine` |
| `device_manufacturer` | String | Always `Apple` | constant |
| `screen_width` / `screen_height` | Double | Screen resolution in native pixels | `UIScreen.nativeBounds` |
| `screen_scale` | Double | Screen scale (@2x / @3x) | `UIScreen.scale` |
| `screen_refresh_rate` | Int | Maximum frame rate (60 / 120 Hz) | `UIScreen.maximumFramesPerSecond` |
| `ram_total` | UInt64 | Total RAM, bytes | `ProcessInfo.physicalMemory` |
| `cpu_core_count` | Int | Number of active CPU cores | `ProcessInfo.activeProcessorCount` |
| `cpu_architecture` | String | `arm64` / `x86_64` / `i386` | compile-time check |
| `is_emulator` | Bool | Running in the Simulator | `targetEnvironment(simulator)` |

---

## 3. Body: `environment` (dynamic data)

### 3.1 Device state

| Key | Type | Description | Source |
|-----|------|-------------|--------|
| `os_version` | String | iOS version | `UIDevice.systemVersion` |
| `ram_available` | Int | Memory available to the app, bytes | `os_proc_available_memory()` |
| `battery_state` | String | `charging` / `full` / `unplugged` / `unknown` | `UIDevice.batteryState` |
| `thermal_state` | String | `nominal` / `fair` / `serious` / `critical` | `ProcessInfo.thermalState` |
| `preferred_languages` | [String] | User's preferred languages | `Locale.preferredLanguages` |
| `locale_region` | String | Region, e.g. `US` | `Locale.current.region` |
| `locale_language` | String | Language, e.g. `en` | `Locale.current.language` |
| `timezone_id` | String | Time zone, e.g. `Europe/London` | `TimeZone.current` |
| `is_voiceover_on` | Bool | VoiceOver is on | `UIAccessibility` |
| `is_bold_text` | Bool | Bold Text is on | `UIAccessibility` |
| `is_reduce_motion` | Bool | Reduce Motion is on | `UIAccessibility` |
| `preferred_content_size` | String | Dynamic Type size | `preferredContentSizeCategory` |
| `is_low_power_mode` | Bool | Low Power Mode is on | `ProcessInfo` |
| `ui_style` | String | `dark` / `light` / `unspecified` | `traitCollection.userInterfaceStyle` |
| `is_jail_broken` | Bool | Signs of a jailbreak | checks for known paths (`Cydia`, `/bin/bash`, …) |

### 3.2 Network

| Key | Type | Description | Source |
|-----|------|-------------|--------|
| `connection_type` | String | `wifi` / `cellular` / `ethernet` / `unknown` | `NWPathMonitor` |
| `cellular_technology` | String | Radio technology (LTE, 5G, …), or `unsupported` / `unknown` | `CTTelephonyNetworkInfo` |
| `carrier_name` | String | Mobile carrier name | `CTCarrier` (deprecated since iOS 16) |
| `is_vpn_active` | Bool | A VPN interface (`tap` / `tun` / `ppp`) is active | system proxy settings |
| `is_proxy_configured` | Bool | An HTTP or HTTPS proxy is configured | `CFNetworkCopySystemProxySettings` |
| `connection_changes_count` | Int | Number of network changes since launch | `NWPathMonitor` counter |

> Since iOS 16 `CTCarrier` is deprecated and often returns placeholder values. This is an Apple limitation.

### 3.3 Attribution

| Key | Type | Description | Source |
|-----|------|-------------|--------|
| `install_source` | String | `organic` or an Apple Ads campaign ID | Apple Ads attribution (`AAAttribution`) |
| `idfa` | String | IDFA, or the tracking status (`ATT_denied` / `ATT_notDetermined`) | `ASIdentifierManager` + App Tracking Transparency |
| `gaid` | null | Google Advertising ID; always `null` on iOS | — |
| `idfv` | String | Identifier for Vendor | `identifierForVendor` |
| `is_organic` | Bool | The install is organic | derived from `install_source` |

The IDFA is read only after the user grants App Tracking Transparency permission.

### 3.4 Session

| Key | Type | Description |
|-----|------|-------------|
| `install_ts` | Int | Time of the first launch with the SDK (Unix seconds) |
| `session_time` | Int | Foreground time in the current session, seconds |

---

## 4. Body: `subscription_info` (only in `user_subscribed`)

Sent after you call `sendSubscriptionInfo(...)`.

| Key | Type | Description |
|-----|------|-------------|
| `receipt` | String | App Store receipt, base64 (for server-side validation) |
| `info.product_id` | String | Product ID |
| `info.status` | String | Subscription status |
| `info.started_at` / `info.expires_date` | Double | Start / expiration |
| `info.canceled_at` | Double? | Cancellation date |
| `info.original_transaction_id` | String? | Original transaction ID |
| `info.is_autorenew_enabled` | Bool | Auto-renew is on |
| `info.is_in_retry_billing` | Bool | In billing retry |
| `info.is_introductory_activated` | Bool | Introductory / trial offer was used |
| `info.is_local` | Bool | Validated locally (not on a server) |
| `info.is_sandbox` | Bool | Sandbox environment |

## 5. Body: `non_renewing_purchase_info` (only in `user_purchase`)

Sent after you call `sendNonRenewingPurchaseInfo(...)`.

| Key | Type | Description |
|-----|------|-------------|
| `receipt` | String | App Store receipt, base64 |
| `info.product_id` | String | Product ID |
| `info.purchased_at` | Double | Purchase time |
| `info.canceled_at` | Double? | Cancellation date |
| `info.transaction_id` | String? | Transaction ID |
| `info.is_local` / `info.is_sandbox` | Bool | Validated locally / sandbox |

All dates are Unix timestamps in seconds.

---

## 6. Events

Each event carries the full snapshot described above.

| Event | When it is sent |
|-------|-----------------|
| `launch_app` | The SDK is configured (app launch) |
| `left_app` | The app goes to the background (with fresh network data) |
| `after_idfa` | You call `updateAttributionInfo()` after the ATT prompt |
| `user_subscribed` | You report a subscription |
| `user_purchase` | You report a one-time purchase |

Events are queued on disk and retried with exponential backoff (up to 60 s) if sending fails.
A `4xx` response (for example `401` invalid signature or `409` duplicate `event_id`) drops the event,
except a `401` caused by a wrong device clock, which is retried with a corrected `sign_timestamp`.
The queue holds at most 1000 events.

---

## 7. Data stored on the device

| Storage | Key / file | Contents |
|---------|------------|----------|
| `UserDefaults` | `appgrade_sdk_storage_data` | `user_id`, launch counter, first launch date |
| `UserDefaults` | `appgrade_sessions` | Start times of the last 1000 sessions (not sent) |
| `UserDefaults` | `appgrade_durations` | Durations of the last 1000 finished sessions (not sent) |
| File | `Library/Application Support/AppGradeSDK/events.json` | Events waiting to be sent (excluded from backup) |

---

## 8. Privacy

- The SDK ships a privacy manifest (`PrivacyInfo.xcprivacy`) that Xcode merges into your app's privacy report.

- The IDFA requires App Tracking Transparency consent. Without it the SDK sends only the ATT status.
- Everything listed here must be reflected in your App Store privacy details and your privacy policy.
