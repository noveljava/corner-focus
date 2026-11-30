import AppKit

private final class TimerPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class Overlay: NSObject {
    private let panel = TimerPanel(contentRect: NSRect(x: 0, y: 0, width: 94, height: 38),
                                   styleMask: [.borderless, .nonactivatingPanel],
                                   backing: .buffered, defer: false)
    private let label = NSTextField(labelWithString: "")
    private var displayID: NSNumber?

    override init() {
        super.init()
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.canHide = false
        panel.ignoresMouseEvents = true
        let surface = NSView(frame: panel.contentRect(forFrameRect: panel.frame))
        surface.wantsLayer = true
        surface.layer?.backgroundColor = NSColor(white: 0.10, alpha: 0.88).cgColor
        surface.layer?.cornerRadius = 12
        label.font = .monospacedDigitSystemFont(ofSize: 21, weight: .medium)
        label.textColor = .white
        label.alignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        surface.addSubview(label)
        NSLayoutConstraint.activate([label.centerXAnchor.constraint(equalTo: surface.centerXAnchor),
                                     label.centerYAnchor.constraint(equalTo: surface.centerYAnchor)])
        panel.contentView = surface
        NotificationCenter.default.addObserver(self, selector: #selector(reposition),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    func show(_ text: String) {
        label.stringValue = text
        guard !panel.isVisible else { return }
        displayID = NSScreen.main?.deviceDescription[.init("NSScreenNumber")] as? NSNumber
        reposition()
        panel.orderFrontRegardless()
    }

    @objc private func reposition() {
        let screen = NSScreen.screens.first { ($0.deviceDescription[.init("NSScreenNumber")] as? NSNumber) == displayID }
        guard let frame = (screen ?? NSScreen.main)?.visibleFrame else { return }
        panel.setFrameOrigin(NSPoint(x: frame.maxX - panel.frame.width - 14, y: frame.minY + 14))
    }

    func hide() { panel.orderOut(nil) }
}
