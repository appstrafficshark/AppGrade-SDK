
import Foundation

// MARK: - RequestServiceProtocol
protocol RequestServiceProtocol {
    func track<T: Encodable>(id: String?, eventType: EventType, model: T) async throws
    func updateSessionTime(event: AppStateType)
    func currentSessionTime() -> TimeInterval
}

// MARK: - RequestService
final class RequestService {
    
    private let apiKey: String
    private let sessionId: String
    private let coreInfo: SDKStorageData
    
    private let sessionStart: TimeInterval
    private var sessionInactiveStart: TimeInterval?
    private var sessionInactiveTime: TimeInterval = 0
    
    private let logService: LogServiceProtocol
    private let queue: EventQueue
    private let dispatcher: EventDispatcher
    
    init(apiKey: String, sessionId: String, coreInfo: SDKStorageData, logService: LogServiceProtocol) {
        self.apiKey = apiKey
        self.sessionId = sessionId
        self.coreInfo = coreInfo
        self.sessionStart = Date().timeIntervalSince1970
        
        self.logService = logService
        let storage = EventStorage()
        self.queue = EventQueue(storage: storage)
        self.dispatcher = EventDispatcher(queue: queue, network: NetworkService(), logService: self.logService)
        self.dispatcher.start()
    }
  
}

// MARK: - RequestServiceProtocol
extension RequestService: RequestServiceProtocol {
    
    func track<T: Encodable>(id: String? = nil, eventType: EventType, model: T) async throws {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .secondsSince1970
            let data = try encoder.encode(model)
            logService.log("📦 \(eventType.rawValue) payload: \(String(data: data, encoding: .utf8) ?? "<non-utf8 \(data.count) bytes>")", debugLog: true)
            let duration = currentSessionTime()
            let event = EventModel(eventName: eventType.rawValue, id: UUID().uuidString, eventId: id ?? UUID().uuidString, apiKey: apiKey, coreInfo: coreInfo, sessionId: sessionId, payload: data, createdAt: Date(), sessionTime: duration, retryCount: 0, nextAttemptAt: nil)
            await queue.enqueue(event)
            dispatcher.notifyNewEvent()
        } catch {
            logService.log("⛔️ Encoding error: \(error.localizedDescription)", debugLog: false)
        }
    }
            
    func updateSessionTime(event: AppStateType) {
        switch event {
        case .background:
            self.sessionInactiveStart = Date().timeIntervalSince1970
        case .active:
            guard let sessionInactiveStart else { return }
            let duration = Date().timeIntervalSince1970 - sessionInactiveStart
            self.sessionInactiveTime += duration
        }
    }

    func currentSessionTime() -> TimeInterval {
        return Date().timeIntervalSince1970 - sessionStart - sessionInactiveTime
    }
    
}
