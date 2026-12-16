import AppKit

/// AppKit owns status menu tracking. Observe focus changes without requesting
/// activation or restoring another application while a selection is pending.
@MainActor final class MenuTrackingDiagnostics: NSObject, NSMenuDelegate {
    private var openedAt: TimeInterval?
    private var session = 0

    func menuWillOpen(_ menu: NSMenu) {
        guard openedAt == nil else { return }
        session += 1
        openedAt = ProcessInfo.processInfo.systemUptime
        record("open")
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(focusChanged(_:)),
                           name: NSApplication.didBecomeActiveNotification, object: NSApp)
        center.addObserver(self, selector: #selector(focusChanged(_:)),
                           name: NSApplication.didResignActiveNotification, object: NSApp)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(frontAppChanged),
            name: NSWorkspace.didActivateApplicationNotification, object: nil)
    }

    @objc private func frontAppChanged() { record("front-changed") }

    func menuDidClose(_ menu: NSMenu) {
        record("close")
        openedAt = nil
        NotificationCenter.default.removeObserver(self)
        NSWorkspace.shared.notificationCenter.removeObserver(self)
    }

    @objc private func focusChanged(_ note: Notification) {
        record(note.name == NSApplication.didBecomeActiveNotification ? "active" : "inactive")
    }

    func statusItemRebuilt() {
        record("rebuild")
    }

    // No event monitor, pointer coordinates, window titles or application names.
    private func record(_ event: String) {
        let now = ProcessInfo.processInfo.systemUptime
        let elapsed = openedAt.map { Int((now - $0) * 1000) } ?? -1
        let primaryDown = NSEvent.pressedMouseButtons & 1 != 0
        AppLog.shared.info("status-menu id=\(session) event=\(event) elapsed_ms=\(elapsed) active=\(NSApp.isActive) primary_down=\(primaryDown)")
    }
}
