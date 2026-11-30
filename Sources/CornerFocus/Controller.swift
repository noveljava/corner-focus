import SwiftUI
import UserNotifications
import FocusCore

@MainActor
final class Controller: NSObject, ObservableObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    @Published var period = Calendar.Component.day
    @Published var task = "일반 업무"
    @Published var focusMinutesText: String {
        didSet { updateFocusDuration() }
    }
    var focusMinutes: Int? {
        guard let minutes = Int(focusMinutesText), (1...180).contains(minutes) else { return nil }
        return minutes
    }
    @Published private(set) var seconds = 1500
    @Published var selectedRecordID: UUID?
    @Published private(set) var records: [FocusRecord] = []
    @Published private(set) var storageError: String?
    private(set) var timer = FocusTimer()
    private let clock = ContinuousClock()
    private let origin = ContinuousClock.now
    private lazy var overlay = Overlay()
    private var heartbeat: Timer?
    private var pending: FocusRecord?
    private var activityTracker = ActivityTracker()
    private lazy var activityMonitor: ActivityMonitor = {
        let monitor = ActivityMonitor()
        monitor.onChange = { [weak self] in self?.refresh() }
        return monitor
    }()

    private var askedForNotifications = false
    private let defaults: UserDefaults
    var reopenWindow: (() -> Void)?

    override convenience init() {
        self.init(defaults: .standard)
    }

    init(defaults: UserDefaults) {
        self.defaults = defaults
        let savedMinutes = defaults.integer(forKey: "focusMinutes")
        focusMinutesText = String((1...180).contains(savedMinutes) ? savedMinutes : 25)
        super.init()
        updateFocusDuration()
    }

    private func updateFocusDuration() {
        guard timer.session == nil, let focusMinutes else { return }
        defaults.set(focusMinutes, forKey: "focusMinutes")
        timer = FocusTimer(focusSeconds: TimeInterval(focusMinutes * 60))
        #if DEBUG
        if shortSession { timer = FocusTimer(focusSeconds: 10, restSeconds: 5) }
        #endif
        seconds = Int(timer.remaining(at: now))
    }

    private lazy var history: FocusHistory = {
        var folder = "CornerFocus"
        #if DEBUG
        if shortSession { folder = "CornerFocus-Debug" }
        #endif
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return FocusHistory(url: base.appendingPathComponent(folder).appendingPathComponent("history.json"))
    }()
    #if DEBUG
    private let shortSession = CommandLine.arguments.contains("--short-session")
    #endif

    func applicationDidFinishLaunching(_ notification: Notification) {
        UNUserNotificationCenter.current().delegate = self
        reload()
        refresh()
    }

    private var now: Moment {
        let elapsed = origin.duration(to: clock.now).components
        return Moment(tick: Double(elapsed.seconds) + Double(elapsed.attoseconds) * 1e-18, date: Date())
    }

    func start(_ session: Session) {
        guard (session == .rest || storageError == nil), timer.session == nil else { return }
        if case .focus = session, focusMinutes == nil { return }
        objectWillChange.send()
        let moment = now
        timer.start(session, at: moment)
        if case .focus = session {
            activityTracker = ActivityTracker()
            activityTracker.resume(at: moment, app: activityMonitor.app, idleSeconds: activityMonitor.idleSeconds)
        }
        refresh()
        if !askedForNotifications {
            askedForNotifications = true
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
        }
    }

    func togglePause() {
        objectWillChange.send()
        let moment = now
        if timer.isRunning {
            observeActivity(at: moment)
            let event = timer.pause(at: moment)
            activityTracker.suspend(at: moment)
            finish(event, at: moment)
        } else {
            timer.resume(at: moment)
            if case .focus = timer.session {
                activityTracker.resume(at: moment, app: activityMonitor.app, idleSeconds: activityMonitor.idleSeconds)
            }
        }
        refresh()
    }

    func stop() {
        let moment = now
        observeActivity(at: moment)
        finish(timer.stop(at: moment), at: moment)
        refresh()
    }

    func reload() {
        do {
            if let pending { try history.append(pending) }
            records = try history.load()
            pending = nil
            storageError = nil
        } catch {
            storageError = "기록 파일을 열거나 저장할 수 없어요. " + error.localizedDescription
        }
    }

    private func observeActivity(at moment: Moment) {
        guard timer.isRunning, case .focus = timer.session else { return }
        activityTracker.observe(at: moment, app: activityMonitor.app, idleSeconds: activityMonitor.idleSeconds)
    }

    private func refresh() {
        let moment = now
        observeActivity(at: moment)
        finish(timer.update(at: moment), at: moment)
        let remaining = Int(ceil(timer.remaining(at: moment)))
        if seconds != remaining { seconds = remaining }
        if timer.isRunning {
            if case .focus = timer.session { overlay.show(Self.timeString(seconds)) }
            else { overlay.hide() }
            if heartbeat == nil {
                let ticker = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in
                    MainActor.assumeIsolated { self?.refresh() }
                }
                RunLoop.main.add(ticker, forMode: .common)
                heartbeat = ticker
            }
        } else {
            heartbeat?.invalidate()
            heartbeat = nil
            if !overlay.isCompleting { overlay.hide() }
        }
    }

    private func finish(_ event: Completion?, at moment: Moment) {
        guard let event else { return }
        if let record = event.record {
            pending = activityTracker.finish(record, at: moment)
            selectedRecordID = record.id
            reload()
        }
        if event.expired {
            overlay.showCompletion()
            let content = UNMutableNotificationContent()
            content.title = event.session == .rest ? "휴식이 끝났어요" : "집중 시간이 끝났어요"
            content.sound = .default
            UNUserNotificationCenter.current().add(.init(identifier: UUID().uuidString, content: content, trigger: nil))
        }
        objectWillChange.send()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        reopenWindow?()
        return false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        stop()
        if pending != nil {
            reload()
            if pending != nil {
                let alert = NSAlert()
                alert.messageText = "집중 기록을 저장하지 못했어요"
                alert.informativeText = storageError ?? ""
                alert.addButton(withTitle: "돌아가기")
                alert.addButton(withTitle: "저장 없이 종료")
                return alert.runModal() == .alertFirstButtonReturn ? .terminateCancel : .terminateNow
            }
        }
        return .terminateNow
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
        willPresent notification: UNNotification, withCompletionHandler handler: @escaping (UNNotificationPresentationOptions) -> Void) {
        handler([.banner, .sound])
    }

    static func timeString(_ seconds: Int) -> String {
        String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }
}
