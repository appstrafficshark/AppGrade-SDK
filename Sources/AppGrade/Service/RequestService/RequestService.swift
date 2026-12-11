
import Foundation

// MARK: - RequestServiceProtocol
protocol RequestServiceProtocol {
    func track<T: Encodable>(eventType: EventType, model: T) async throws
    func updateSessionTime(event: AppStateType)
    func currentSessionTime() -> TimeInterval
}

// MARK: - RequestService
/// Session time is updated from lifecycle notifications and read from background tasks,
/// so it is guarded by a lock.
final class RequestService: @unchecked Sendable {
    
    private let apiKey: String
    private let sessionId: String
    private let coreInfo: SDKStorageData
    
    private let sessionStart: TimeInterval
    private let lock = NSLock()
    private var sessionInactiveStart: TimeInterval?
    private var sessionInactiveTime: TimeInterval = 0
    
    private let logService: LogServiceProtocol
    private let queue: EventQueue
    private let dispatcher: EventDispatcher
    
    init(apiKey: String, secret: String, appStoreId: String?, sessionId: String, coreInfo: SDKStorageData, logService: LogServiceProtocol) {
        self.apiKey = apiKey
        self.sessionId = sessionId
        self.coreInfo = coreInfo
        self.sessionStart = Date().timeIntervalSince1970
        
        self.logService = logService
        let storage = EventStorage()
        self.queue = EventQueue(storage: storage)
        self.dispatcher = EventDispatcher(queue: queue, network: NetworkService(apiKey: apiKey, secret: secret, appStoreIdProvider: AppStoreIdProvider(override: appStoreId, logService: logService)), logService: self.logService)
        self.dispatcher.start()
    }
  
}

// MARK: - RequestServiceProtocol
extension RequestService: RequestServiceProtocol {
    
    func track<T: Encodable>(eventType: EventType, model: T) async throws {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .secondsSince1970
            let data = try encoder.encode(model)
            logService.log("📦 \(eventType.rawValue) payload: \(String(data: data, encoding: .utf8) ?? "<non-utf8 \(data.count) bytes>")", debugLog: true)
            let duration = currentSessionTime()
            // A new lowercase UUID for every event; retries reuse it (the server uses it as a nonce).
            let eventId = UUID().uuidString.lowercased()
            let event = EventModel(eventName: eventType.rawValue, id: eventId, eventId: eventId, apiKey: apiKey, coreInfo: coreInfo, sessionId: sessionId, payload: data, createdAt: Date(), sessionTime: duration, retryCount: 0, nextAttemptAt: nil)
            await queue.enqueue(event)
            dispatcher.notifyNewEvent()
        } catch {
            logService.log("⛔️ Encoding error: \(error.localizedDescription)", debugLog: false)
        }
    }
            
    func updateSessionTime(event: AppStateType) {
        lock.withLock {
            let now = Date().timeIntervalSince1970
            switch event {
            case .background:
                sessionInactiveStart = now
            case .active:
                guard let inactiveStart = sessionInactiveStart else { return }
                sessionInactiveTime += now - inactiveStart
                sessionInactiveStart = nil
            }
        }
    }

    func currentSessionTime() -> TimeInterval {
        lock.withLock {
            let now = Date().timeIntervalSince1970
            // While in the background, time since going inactive does not count.
            let currentInactive = sessionInactiveStart.map { now - $0 } ?? 0
            return now - sessionStart - sessionInactiveTime - currentInactive
        }
    }
    
}
