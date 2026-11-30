import AppKit
import CoreGraphics
import FocusCore

@MainActor
final class ActivityMonitor: NSObject {
    var onChange: (() -> Void)?
    private var frontmost = NSWorkspace.shared.frontmostApplication
    private var sleeping = false

    override init() {
        super.init()
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(activated), name: NSWorkspace.didActivateApplicationNotification, object: nil)
        center.addObserver(self, selector: #selector(willSleep), name: NSWorkspace.willSleepNotification, object: nil)
        center.addObserver(self, selector: #selector(didWake), name: NSWorkspace.didWakeNotification, object: nil)
    }

    var app: AppActivity {
        if sleeping { return .away }
        guard let frontmost, !frontmost.isTerminated else { return .unavailable }
        let name = frontmost.localizedName ?? "이름 없는 앱"
        let identifier = frontmost.bundleIdentifier
            ?? frontmost.executableURL?.lastPathComponent
            ?? "process-\(frontmost.processIdentifier)"
        return .application(id: identifier, name: name)
    }

    var idleSeconds: TimeInterval {
        CGEventSource.secondsSinceLastEventType(.combinedSessionState,
                                                eventType: CGEventType(rawValue: UInt32.max)!)
    }

    @objc private func activated(_ notification: Notification) {
        frontmost = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
        onChange?()
    }

    @objc private func willSleep() {
        sleeping = true
        onChange?()
    }

    @objc private func didWake() {
        sleeping = false
        frontmost = NSWorkspace.shared.frontmostApplication
        onChange?()
    }

    deinit { NSWorkspace.shared.notificationCenter.removeObserver(self) }
}
