
import UIKit

// MARK: - AppStateType
enum AppStateType {
    case background
    case active
}

// MARK: - AppStateObserver
final class AppStateObserver {
    
    var onStateChanges: ((AppStateType) -> Void)?

    /// With the scene lifecycle, iOS posts `willEnterForeground` on a cold launch too.
    /// Only a return from the background is reported as `.active`.
    private var wasInBackground = false
    
    init() {
        NotificationCenter.default.addObserver(self, selector: #selector(didEnterBackground), name: UIApplication.didEnterBackgroundNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(willEnterForeground), name: UIApplication.willEnterForegroundNotification, object: nil)
    }

    @objc private func didEnterBackground() {
        wasInBackground = true
        onStateChanges?(.background)
    }

    @objc private func willEnterForeground() {
        guard wasInBackground else { return }
        wasInBackground = false
        onStateChanges?(.active)
    }
    
}
