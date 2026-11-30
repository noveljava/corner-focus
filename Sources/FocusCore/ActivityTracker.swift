import Foundation

public enum AppActivity: Codable, Hashable {
    case application(id: String, name: String)
    case away
    case unavailable

    public var id: String {
        switch self {
        case let .application(id, _): return "app:" + id
        case .away: return "away"
        case .unavailable: return "unavailable"
        }
    }

    public var name: String {
        switch self {
        case let .application(_, name): return name
        case .away: return "자리 비움"
        case .unavailable: return "확인 불가"
        }
    }

    public static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

public struct ActivitySpan: Codable, Equatable {
    public let activity: AppActivity
    public let interval: DateInterval
}

public struct ActivityTracker {
    private struct Run {
        let start: Moment
        let end: TimeInterval
    }
    private struct Change {
        let tick: TimeInterval
        let app: AppActivity
    }
    private struct IdlePeriod {
        let start: TimeInterval
        var end: TimeInterval
    }
    private var runs: [Run] = []
    private var activeStart: Moment?
    private var changes: [Change] = []
    private var idlePeriods: [IdlePeriod] = []
    private var lastInput: TimeInterval?
    private let idleThreshold: TimeInterval

    public init(idleThreshold: TimeInterval = 180) {
        self.idleThreshold = idleThreshold
    }

    public mutating func resume(at now: Moment, app: AppActivity, idleSeconds: TimeInterval) {
        guard activeStart == nil else { return }
        activeStart = now
        lastInput = nil
        observe(at: now, app: app, idleSeconds: idleSeconds)
    }

    public mutating func observe(at now: Moment, app: AppActivity, idleSeconds: TimeInterval) {
        guard activeStart != nil else { return }
        if idleSeconds.isFinite, idleSeconds >= 0 {
            let input = now.tick - idleSeconds
            if let previous = lastInput, input > previous + 0.1 {
                // Only extend an idle interval already confirmed by an observation.
                if idlePeriods.last?.start == previous {
                    addIdle(from: previous, to: input)
                }
                lastInput = input
            } else if lastInput == nil {
                lastInput = input
            }
            if let lastInput, now.tick - lastInput >= idleThreshold {
                addIdle(from: lastInput, to: now.tick)
            }
        }
        if changes.last?.app != app {
            changes.append(Change(tick: now.tick, app: app))
        }
    }

    private mutating func addIdle(from start: TimeInterval, to end: TimeInterval) {
        if idlePeriods.last?.start == start {
            idlePeriods[idlePeriods.count - 1].end = max(idlePeriods.last!.end, end)
        } else {
            idlePeriods.append(IdlePeriod(start: start, end: end))
        }
    }

    public mutating func suspend(at now: Moment) {
        guard let start = activeStart else { return }
        if now.tick > start.tick { runs.append(Run(start: start, end: now.tick)) }
        activeStart = nil
    }

    public mutating func finish(_ record: FocusRecord, at now: Moment) -> FocusRecord {
        suspend(at: now)
        var result = record
        var spans: [ActivitySpan] = []
        // Timer segments are authoritative, including expiry caps and pauses.
        let matchedRuns = Array(zip(runs, record.segments))
        let cutoff = matchedRuns.last.map { $0.0.start.tick + $0.1.duration } ?? now.tick
        let idle = idlePeriods.filter { $0.start + idleThreshold <= cutoff }
        var changeIndex = 0
        for (run, interval) in matchedRuns {
            let start = run.start.tick
            let end = min(run.end, start + interval.duration)
            let appBoundaries = changes.map(\.tick).filter { $0 > start && $0 < end }
            let idleBoundaries = idle.flatMap { [$0.start, $0.end] }.filter { $0 > start && $0 < end }
            let boundaries = Set([start, end] + appBoundaries + idleBoundaries).sorted()
            for (lower, upper) in zip(boundaries, boundaries.dropFirst()) {
                while changeIndex + 1 < changes.count, changes[changeIndex + 1].tick <= lower {
                    changeIndex += 1
                }
                var activity = changes.isEmpty ? .unavailable : changes[changeIndex].app
                let midpoint = (lower + upper) / 2
                if idle.contains(where: { $0.start <= midpoint && midpoint < $0.end }) { activity = .away }
                let spanInterval = DateInterval(
                    start: interval.start.addingTimeInterval(lower - start), duration: upper - lower)
                if let last = spans.last, last.activity == activity, last.interval.end == spanInterval.start {
                    spans[spans.count - 1] = ActivitySpan(activity: activity,
                        interval: DateInterval(start: last.interval.start, end: spanInterval.end))
                } else {
                    spans.append(ActivitySpan(activity: activity, interval: spanInterval))
                }
            }
        }
        result.activities = spans
        return result
    }
}
