import Foundation
import Testing
@testable import FocusCore

struct ActivityTests {
    let chat = AppActivity.application(id: "chat", name: "ChatGPT")
    let kakao = AppActivity.application(id: "kakao", name: "카카오톡")
    func moment(_ tick: Double) -> Moment {
        Moment(tick: tick, date: Date(timeIntervalSince1970: tick))
    }
    func record(_ intervals: [(Double, Double)]) -> FocusRecord {
        FocusRecord(task: "업무", segments: intervals.map {
            DateInterval(start: moment($0.0).date, duration: $0.1 - $0.0)
        })
    }

    @Test func switchesRecordExactTimesAndAggregateReturningApps() {
        var tracker = ActivityTracker()
        tracker.resume(at: moment(0), app: chat, idleSeconds: 0)
        tracker.observe(at: moment(60), app: kakao, idleSeconds: 0)
        tracker.observe(at: moment(90), app: chat, idleSeconds: 0)
        let result = tracker.finish(record([(0, 120)]), at: moment(120))
        #expect(result.activities?.map(\.activity) == [chat, kakao, chat])
        #expect(result.activities?.map { $0.interval.duration } == [60, 30, 30])
        #expect(result.activities?.last?.interval.end == moment(120).date)
        #expect(result.activityTotals[chat] == 90)
        #expect(result.activityTotals[kakao] == 30)
    }

    @Test func idleRetroactivelyReplacesAppTimeAndRecoversAtInput() {
        var tracker = ActivityTracker()
        tracker.resume(at: moment(0), app: chat, idleSeconds: 0)
        tracker.observe(at: moment(60), app: chat, idleSeconds: 0)
        tracker.observe(at: moment(239), app: chat, idleSeconds: 179)
        tracker.observe(at: moment(240), app: chat, idleSeconds: 180)
        tracker.observe(at: moment(300), app: kakao, idleSeconds: 1)
        let result = tracker.finish(record([(0, 330)]), at: moment(330))
        #expect(result.activityTotals[.away] == 239)
        #expect(result.activityTotals[chat] == 61)
        #expect(result.activityTotals[kakao] == 30)
        #expect(result.activities?.map { $0.interval.duration }.reduce(0, +) == 330)
    }

    @Test func pauseAndDelayedExpiryAreClippedToTimerIntervals() {
        var tracker = ActivityTracker()
        tracker.resume(at: moment(0), app: chat, idleSeconds: 0)
        tracker.suspend(at: moment(60))
        tracker.resume(at: moment(120), app: kakao, idleSeconds: 0)
        tracker.observe(at: moment(230), app: chat, idleSeconds: 0)
        let result = tracker.finish(record([(0, 60), (120, 180)]), at: moment(240))
        #expect(result.activityTotals[chat] == 60)
        #expect(result.activityTotals[kakao] == 60)
        #expect(result.activities?.last?.interval.end == moment(180).date)
    }

    @Test func idleThresholdReachedAfterDeadlineDoesNotRewriteFinishedSession() {
        var tracker = ActivityTracker()
        tracker.resume(at: moment(0), app: chat, idleSeconds: 0)
        tracker.observe(at: moment(240), app: chat, idleSeconds: 240)
        let result = tracker.finish(record([(0, 120)]), at: moment(240))
        #expect(result.activityTotals[chat] == 120)
        #expect(result.activityTotals[.away] == nil)
    }

    @Test func separatedRecentInputsDoNotProveAnIdleInterval() {
        var tracker = ActivityTracker()
        tracker.resume(at: moment(0), app: chat, idleSeconds: 0)
        tracker.observe(at: moment(240), app: chat, idleSeconds: 0)
        let result = tracker.finish(record([(0, 240)]), at: moment(240))
        #expect(result.activityTotals[.away] == nil)
        #expect(result.activityTotals[chat] == 240)
    }

    @Test func pausedStopKeepsSessionEndAndExcludesPauseFromDuration() throws {
        var timer = FocusTimer()
        timer.start(.focus("업무"), at: moment(0))
        _ = timer.pause(at: moment(60))
        let event = timer.stop(at: moment(300))
        let record = try #require(event?.record)
        #expect(record.startedAt == moment(0).date)
        #expect(record.endedAt == moment(300).date)
        #expect(record.duration == 60)
    }

    @Test func sleepAndUnknownAppRemainSeparate() {
        var tracker = ActivityTracker()
        tracker.resume(at: moment(0), app: chat, idleSeconds: 0)
        tracker.observe(at: moment(20), app: .away, idleSeconds: 0)
        tracker.observe(at: moment(40), app: .unavailable, idleSeconds: 0)
        let result = tracker.finish(record([(0, 60)]), at: moment(60))
        #expect(result.activityTotals[chat] == 20)
        #expect(result.activityTotals[.away] == 20)
        #expect(result.activityTotals[.unavailable] == 20)
    }

    @Test func oldRecordsLoadAndNewActivitySurvivesEncoding() throws {
        let old = record([(0, 60)])
        let loaded = try JSONDecoder().decode(FocusRecord.self, from: JSONEncoder().encode(old))
        #expect(loaded.activities == nil)
        var tracker = ActivityTracker()
        tracker.resume(at: moment(0), app: chat, idleSeconds: 0)
        let tracked = tracker.finish(old, at: moment(60))
        let reloaded = try JSONDecoder().decode(FocusRecord.self, from: JSONEncoder().encode(tracked))
        #expect(reloaded.id == old.id)
        #expect(reloaded.activities == tracked.activities)
        #expect(reloaded.startedAt == moment(0).date)
        #expect(reloaded.endedAt == moment(60).date)
    }
}
