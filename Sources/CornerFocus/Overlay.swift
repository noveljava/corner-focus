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
    private var completionTask: Task<Void, Never>?
    var isCompleting: Bool { completionTask != nil }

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
        if isCompleting { cancelCompletion() }
        label.stringValue = text
        guard !panel.isVisible else { return }
        displayID = NSScreen.main?.deviceDescription[.init("NSScreenNumber")] as? NSNumber
        reposition()
        panel.orderFrontRegardless()
    }

    func showCompletion() {
        show("✓ 완료")
        label.textColor = .systemMint
        if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion,
           let layer = panel.contentView?.layer {
            let glow = CABasicAnimation(keyPath: "backgroundColor")
            glow.fromValue = layer.backgroundColor
            glow.toValue = NSColor(red: 0.12, green: 0.32, blue: 0.27, alpha: 0.94).cgColor
            glow.duration = 0.45
            glow.autoreverses = true
            glow.repeatCount = 2
            glow.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            layer.add(glow, forKey: "completionGlow")

            let fade = CAKeyframeAnimation(keyPath: "opacity")
            fade.values = [1, 1, 0]
            fade.keyTimes = [0, NSNumber(value: 2.0 / 2.6), 1]
            fade.duration = 2.6
            fade.fillMode = .forwards
            fade.isRemovedOnCompletion = false
            layer.add(fade, forKey: "completionFade")
        }
        completionTask = Task { @MainActor [weak self] in
            do { try await Task.sleep(for: .seconds(2.6)) }
            catch { return }
            guard !Task.isCancelled else { return }
            self?.hide()
        }
    }

    private func cancelCompletion() {
        completionTask?.cancel()
        completionTask = nil
        panel.contentView?.layer?.removeAllAnimations()
        label.textColor = .white
    }

    @objc private func reposition() {
        let screen = NSScreen.screens.first { ($0.deviceDescription[.init("NSScreenNumber")] as? NSNumber) == displayID }
        guard let frame = (screen ?? NSScreen.main)?.visibleFrame else { return }
        panel.setFrameOrigin(NSPoint(x: frame.maxX - panel.frame.width - 14, y: frame.minY + 14))
    }

    func hide() {
        cancelCompletion()
        panel.orderOut(nil)
    }
}
