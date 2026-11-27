
import Foundation

actor EventDispatcher {

    private let queue: EventQueue
    private let network: NetworkService
    private let logService: LogServiceProtocol

    private var isRunning = false
    private var isSending = false

    private let pollInterval: Duration = .milliseconds(500)
    private let maxBackoff: TimeInterval = 60

    init(queue: EventQueue, network: NetworkService, logService: LogServiceProtocol) {
        self.queue = queue
        self.network = network
        self.logService = logService
    }

    nonisolated func start() {
        Task { await self.run() }
    }

    nonisolated func notifyNewEvent() {
        Task { await self.process() }
    }

    private func run() async {
        guard !isRunning else { return }
        isRunning = true
        await loop()
    }

    private func loop() async {
        while isRunning {
            await process()
            try? await Task.sleep(for: pollInterval)
        }
    }

    private func process() async {
        guard !isSending else { return }
        isSending = true
        defer { isSending = false }

        guard let event = await queue.nextEligible() else { return }

        do {
            try await network.send(event: event)
            logService.log("✅ Sent \(event.eventName) event_id=\(event.eventId ?? event.id) retry=\(event.retryCount)", debugLog: false)
            await queue.remove(id: event.id)
        } catch {
            await handleFailure(event, error: error)
        }
    }

    private func handleFailure(_ event: EventModel, error: Error) async {
        if isPermanent(error) {
            logService.log("🗑 Dropping rejected \(event.eventName) event_id=\(event.eventId ?? event.id) error=\(Self.describe(error))", debugLog: false)
            await queue.remove(id: event.id)
            return
        }

        var updated = event
        updated.retryCount += 1
        let delay = min(pow(2.0, Double(min(updated.retryCount, 16))), maxBackoff)
        updated.nextAttemptAt = Date().addingTimeInterval(delay)
        await queue.update(updated)

        logService.log("❌ Send failed \(event.eventName) event_id=\(event.eventId ?? event.id) retry=\(updated.retryCount), next in \(Int(delay))s error=\(Self.describe(error))", debugLog: false)
    }

    /// 4xx responses (401 bad signature, 409 duplicate event_id, …) are dropped, as the API expects.
    /// The exception is a 401 that came with a large clock correction: the event is retried
    /// with a corrected `sign_timestamp`.
    /// Shows the HTTP status for server errors instead of a generic localized message.
    private static func describe(_ error: Error) -> String {
        if case let NetworkService.SendError.http(status, _) = error {
            return "HTTP \(status)"
        }
        return error.localizedDescription
    }

    private func isPermanent(_ error: Error) -> Bool {
        guard case let NetworkService.SendError.http(status, clockAdjusted) = error else {
            return false
        }
        if status == 401 && clockAdjusted {
            return false
        }
        return (400..<500).contains(status) && status != 408 && status != 429
    }

}
