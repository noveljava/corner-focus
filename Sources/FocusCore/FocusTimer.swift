import Foundation

public struct Moment {
    public let tick: TimeInterval
    public let date: Date

    public init(tick: TimeInterval, date: Date) {
        self.tick = tick
        self.date = date
    }
}

public enum Session: Equatable {
    case focus(String)
    case rest
}

public struct Completion {
    public let session: Session
    public let expired: Bool
    public let record: FocusRecord?
}

public struct FocusTimer {
    public private(set) var session: Session?
    public var isRunning: Bool { began != nil }

    private var sessionStartedAt: Date?
    private var began: Moment?
    private var segments: [DateInterval] = []
    private let focusSeconds: TimeInterval
    private let restSeconds: TimeInterval

    public init(focusSeconds: TimeInterval = 1500, restSeconds: TimeInterval = 300) {
        self.focusSeconds = focusSeconds
        self.restSeconds = restSeconds
    }

    private var budget: TimeInterval {
        let duration = session == .rest ? restSeconds : focusSeconds
        return max(0, duration - segments.reduce(0) { $0 + $1.duration })
    }

    public func remaining(at now: Moment) -> TimeInterval {
        max(0, budget - (began.map { max(0, now.tick - $0.tick) } ?? 0))
    }

    public mutating func start(_ session: Session, at now: Moment) {
        guard self.session == nil else { return }
        self.session = session
        sessionStartedAt = now.date
        began = now
    }

    public mutating func resume(at now: Moment) {
        guard session != nil, began == nil else { return }
        began = now
    }

    public mutating func pause(at now: Moment) -> Completion? {
        if let event = update(at: now) { return event }
        closeSegment(at: now)
        return nil
    }

    public mutating func update(at now: Moment) -> Completion? {
        guard isRunning, remaining(at: now) == 0 else { return nil }
        return stop(at: now)
    }

    public mutating func stop(at now: Moment) -> Completion? {
        guard let session else { return nil }
        let expired = remaining(at: now) == 0
        closeSegment(at: now)
        var record: FocusRecord?
        if case let .focus(task) = session, !segments.isEmpty {
            record = FocusRecord(task: task, segments: segments, startedAt: sessionStartedAt,
                                 endedAt: expired ? segments.last?.end : now.date)
        }
        self.session = nil
        segments = []
        return Completion(session: session, expired: expired, record: record)
    }

    private mutating func closeSegment(at now: Moment) {
        guard let began else { return }
        let elapsed = min(budget, max(0, now.tick - began.tick))
        if elapsed > 0 {
            segments.append(DateInterval(start: began.date, duration: elapsed))
        }
        self.began = nil
    }
}
