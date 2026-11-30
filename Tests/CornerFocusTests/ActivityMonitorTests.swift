import AppKit
import Testing
import FocusCore
@testable import CornerFocus

@MainActor
struct ActivityMonitorTests {
    @Test func workspaceEventsUpdateAppAndSleepState() {
        let monitor = ActivityMonitor()
        let center = NSWorkspace.shared.notificationCenter
        let current = NSRunningApplication.current
        var received = 0
        monitor.onChange = { received += 1 }
        center.post(name: NSWorkspace.didActivateApplicationNotification,
                    object: NSWorkspace.shared,
                    userInfo: [NSWorkspace.applicationUserInfoKey: current])
        let name = current.localizedName ?? "이름 없는 앱"
        let identifier = current.bundleIdentifier ?? current.executableURL?.lastPathComponent
            ?? "process-\(current.processIdentifier)"
        #expect(monitor.app == .application(id: identifier, name: name))
        center.post(name: NSWorkspace.willSleepNotification, object: NSWorkspace.shared)
        #expect(monitor.app == .away)
        center.post(name: NSWorkspace.didWakeNotification, object: NSWorkspace.shared)
        #expect(monitor.app != .away)
        #expect(received == 3)
        #expect(monitor.idleSeconds.isFinite)
        #expect(monitor.idleSeconds >= 0)
    }
}
