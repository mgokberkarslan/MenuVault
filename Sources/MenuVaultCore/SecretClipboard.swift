import AppKit

/// Puts secrets on the clipboard and clears them after a delay if the clipboard is still ours.
@MainActor
final class SecretClipboard {
    private let pasteboard: NSPasteboard
    private var ownedChange: Int?
    private var timer: Timer?

    init(pasteboard: NSPasteboard = .general) { self.pasteboard = pasteboard }

    func copyPlain(_ text: String) {
        timer?.invalidate()
        ownedChange = nil
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }

    /// If `seconds` is nil the clipboard is not cleared, but the value is still marked as concealed.
    func copySecret(_ text: String, clearAfter seconds: TimeInterval?) {
        timer?.invalidate()
        ownedChange = nil
        // Keep it on this Mac only, and out of clipboard history apps.
        pasteboard.prepareForNewContents(with: .currentHostOnly)
        pasteboard.setString(text, forType: .string)
        pasteboard.setString("", forType: .init("org.nspasteboard.ConcealedType"))
        pasteboard.setString("", forType: .init("org.nspasteboard.TransientType"))
        guard let seconds else { return }
        ownedChange = pasteboard.changeCount
        timer = Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.clearIfOwned() }
        }
    }

    func clearIfOwned() {
        timer?.invalidate()
        if let ownedChange, pasteboard.changeCount == ownedChange { pasteboard.clearContents() }
        ownedChange = nil
    }
}
