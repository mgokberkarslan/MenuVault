import Foundation

/// Reports when the Mac's screen is locked (⌃⌘Q, hot corner, screen saver password).
@MainActor
final class ScreenLockWatcher: NSObject {
    nonisolated static let screenIsLocked = Notification.Name("com.apple.screenIsLocked")
    private let action: @MainActor () -> Void

    init(name: Notification.Name = ScreenLockWatcher.screenIsLocked, action: @escaping @MainActor () -> Void) {
        self.action = action
        super.init()
        // By default the notification is held back while another app is in front; locking must happen right away.
        DistributedNotificationCenter.default().addObserver(self, selector: #selector(locked), name: name, object: nil, suspensionBehavior: .deliverImmediately)
    }

    deinit { DistributedNotificationCenter.default().removeObserver(self) }

    @objc private func locked() { action() }
}
