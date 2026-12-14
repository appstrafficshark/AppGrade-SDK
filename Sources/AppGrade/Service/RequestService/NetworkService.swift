
import Foundation

/// Sends one signed event to the AppGrade API.
///
/// Called only from `EventDispatcher`, one request at a time. The clock offset is still
/// guarded by a lock so the class stays safe if that ever changes.
final class NetworkService: @unchecked Sendable {

    enum SendError: Error {
        /// `clockAdjusted` is true when the response showed that the device clock was off,
        /// so a 401 may have been caused by a bad `sign_timestamp` and is worth retrying.
        case http(status: Int, clockAdjusted: Bool)
    }

    private let apiKey: String
    private let secret: String
    private let bundleId: String
    private let appStoreIdProvider: AppStoreIdProvider

    private let lock = NSLock()
    /// Server time minus device time, in seconds, learned from the `Date` response header.
    private var clockOffset: TimeInterval = 0
    /// A correction larger than this means the previous signature used a wrong timestamp.
    private let significantClockChange: TimeInterval = 60

    init(apiKey: String, secret: String, bundleId: String = Bundle.main.bundleIdentifier ?? "", appStoreIdProvider: AppStoreIdProvider) {
        self.apiKey = apiKey
        self.secret = secret
        self.bundleId = bundleId
        self.appStoreIdProvider = appStoreIdProvider
    }

    func send(event: EventModel) async throws {
        guard let url = URL(string: AppGradeConstant.Project.endpointURL) else { throw URLError(.badURL) }
        // Resolved before signing: the lookup can take seconds and must not age `sign_timestamp`.
        let appStoreId = await appStoreIdProvider.appStoreId()

        // The body is serialized once when the event is created; the same bytes are signed and sent.
        let body = event.payload
        let fields = RequestSignature.Fields(
            apiKey: apiKey,
            bundleId: bundleId,
            sdkVersion: AppGradeConstant.SDK.version,
            signTimestamp: currentSignTimestamp(),
            eventId: event.eventId ?? event.id,
            userId: event.coreInfo.userId,
            sessionId: event.sessionId,
            eventName: event.eventName,
            createdAt: "\(event.createdAt.timeIntervalSince1970)")
        let signature = RequestSignature.signature(secret: secret, fields: fields, body: body)

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = body

        request.setValue(fields.apiKey, forHTTPHeaderField: "api_key")
        request.setValue(fields.bundleId, forHTTPHeaderField: "bundle_id")
        request.setValue(fields.sdkVersion, forHTTPHeaderField: "sdk_version")
        request.setValue(fields.signTimestamp, forHTTPHeaderField: "sign_timestamp")
        request.setValue(fields.eventId, forHTTPHeaderField: "event_id")
        request.setValue(fields.userId, forHTTPHeaderField: "user_id")
        request.setValue(fields.sessionId, forHTTPHeaderField: "session_id")
        request.setValue(fields.eventName, forHTTPHeaderField: "event_name")
        request.setValue(fields.createdAt, forHTTPHeaderField: "created_at")
        request.setValue(signature, forHTTPHeaderField: "signature")
        // Not part of the signature.
        if let appStoreId {
            request.setValue(appStoreId, forHTTPHeaderField: "app_id")
        }
        request.setValue("\(event.coreInfo.launchCount)", forHTTPHeaderField: "launch_counter")
        request.setValue("\(event.sessionTime)", forHTTPHeaderField: "session_time")

        let (_, response) = try await URLSession.shared.data(for: request)

        guard let http = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }
        let clockAdjusted = updateClockOffset(from: http)
        guard (200...299).contains(http.statusCode) else {
            throw SendError.http(status: http.statusCode, clockAdjusted: clockAdjusted)
        }
    }

}

// MARK: - Clock
private extension NetworkService {

    static let httpDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "GMT")
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        return formatter
    }()

    /// Unix seconds at send time, corrected by the known server clock offset.
    func currentSignTimestamp() -> String {
        let offset = lock.withLock { clockOffset }
        return String(Int64((Date().timeIntervalSince1970 + offset).rounded(.down)))
    }

    /// Learns the server clock from the `Date` header of any response.
    /// Returns true if the correction changed significantly.
    func updateClockOffset(from response: HTTPURLResponse) -> Bool {
        guard let header = response.value(forHTTPHeaderField: "Date"),
              let serverDate = NetworkService.httpDateFormatter.date(from: header) else {
            return false
        }
        let newOffset = serverDate.timeIntervalSince1970 - Date().timeIntervalSince1970
        return lock.withLock {
            let changed = abs(newOffset - clockOffset) > significantClockChange
            clockOffset = newOffset
            return changed
        }
    }

}
