import Foundation
import Testing
@testable import FocusCore

struct FocusTests {
    let origin = Date(timeIntervalSince1970: 0)
    func instant(_ seconds: Double) -> Moment {
        Moment(tick: seconds, date: origin.addingTimeInterval(seconds))
    }

    @Test func earlyFinishExcludesPausedTime() throws {
        var timer = FocusTimer()
        timer.start(.focus("개발"), at: instant(0))
        #expect(timer.pause(at: instant(600)) == nil)
        #expect(timer.remaining(at: instant(900)) == 900)
        timer.resume(at: instant(900))
        let completion = timer.stop(at: instant(1320))
        let event = try #require(completion)
        #expect(!event.expired)
        #expect(event.record?.segments.map(\.duration) == [600, 420])
        #expect(timer.stop(at: instant(1330)) == nil)
    }

    @Test func delayedTickCapsAndDeliversOnce() throws {
        var timer = FocusTimer()
        timer.start(.focus("설계"), at: instant(100))
        #expect(timer.update(at: instant(1599)) == nil)
        let completion = timer.update(at: instant(1800))
        let event = try #require(completion)
        #expect(event.expired)
        #expect(event.record?.segments.last?.end == instant(1600).date)
        #expect(timer.update(at: instant(1801)) == nil)
    }

    @Test func breakCompletesWithoutRecord() throws {
        var timer = FocusTimer()
        timer.start(.rest, at: instant(0))
        let completion = timer.pause(at: instant(300))
        let event = try #require(completion)
        #expect(event.expired)
        #expect(event.record == nil)
    }

    @Test func reloadAndSplitTotalsAtPeriodBoundary() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        calendar.firstWeekday = 2
        let monday = try #require(calendar.date(from: DateComponents(year: 2026, month: 11, day: 23)))
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let history = FocusHistory(url: folder.appendingPathComponent("history.json"))
        let record = FocusRecord(task: "개발", segments: [
            DateInterval(start: monday.addingTimeInterval(-60), duration: 180)
        ])
        try history.append(record)
        try history.append(record)
        let loaded = try FocusHistory(url: history.url).load()
        #expect(loaded.count == 1)
        let now = monday.addingTimeInterval(86401)
        #expect(FocusHistory.totals(loaded, for: .weekOfYear, at: now, calendar: calendar) == ["개발": 120])
        #expect(FocusHistory.totals(loaded, for: .day, at: now, calendar: calendar).isEmpty)
    }
}
