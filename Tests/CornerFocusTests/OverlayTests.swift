import AppKit
import Testing
@testable import CornerFocus

@Suite(.serialized)
@MainActor
struct OverlayTests {
    private func visiblePanel() throws -> NSPanel {
        try #require(NSApplication.shared.windows.compactMap { $0 as? NSPanel }.first { $0.isVisible })
    }

    @Test func completionStaysSmallThenDisappears() async throws {
        _ = NSApplication.shared
        let overlay = Overlay()
        defer { overlay.hide() }
        overlay.show("00:01")
        let panel = try visiblePanel()
        let frame = panel.frame
        overlay.showCompletion()
        #expect(overlay.isCompleting)
        #expect(panel.isVisible)
        #expect(panel.frame == frame)
        #expect(panel.ignoresMouseEvents)
        #expect(!panel.canBecomeKey)
        let label = try #require(panel.contentView?.subviews.first as? NSTextField)
        #expect(label.stringValue == "✓ 완료")
        try await Task.sleep(for: .seconds(2.9))
        #expect(!panel.isVisible)
        #expect(!overlay.isCompleting)
    }

    @Test func newTimerCancelsCompletionWithoutBeingHiddenLater() async throws {
        _ = NSApplication.shared
        let overlay = Overlay()
        defer { overlay.hide() }
        overlay.showCompletion()
        let panel = try visiblePanel()
        overlay.show("25:00")
        #expect(!overlay.isCompleting)
        #expect(panel.contentView?.layer?.animationKeys()?.isEmpty ?? true)
        try await Task.sleep(for: .seconds(2.9))
        #expect(panel.isVisible)
        let label = try #require(panel.contentView?.subviews.first as? NSTextField)
        #expect(label.stringValue == "25:00")
        #expect(label.textColor == .white)
    }
}
