import Foundation
import Testing
import FocusCore
@testable import CornerFocus

@MainActor
struct DurationTests {
    @Test func durationUpdatesPreviewAndSurvivesRestart() throws {
        let suite = "CornerFocusTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let model = Controller(defaults: defaults)
        #expect(model.seconds == 1500)
        model.focusMinutesText = "45"
        #expect(model.seconds == 2700)
        var timer = model.timer
        let start = Moment(tick: 0, date: Date(timeIntervalSince1970: 0))
        timer.start(.focus("test"), at: start)
        #expect(timer.remaining(at: Moment(tick: 60, date: start.date.addingTimeInterval(60))) == 2640)
        #expect(Controller(defaults: defaults).focusMinutesText == "45")
        #expect(Controller(defaults: defaults).seconds == 2700)
    }

    @Test func invalidInputCannotStartFocusOrReplaceSavedDuration() throws {
        let suite = "CornerFocusTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let model = Controller(defaults: defaults)
        for input in ["", "0", "181", "-5", "1.5", "abc", "9999999999999999999999"] {
            model.focusMinutesText = input
            #expect(model.focusMinutes == nil)
            model.start(.focus("test"))
            #expect(model.timer.session == nil)
            #expect(Controller(defaults: defaults).seconds == 1500)
        }
        model.focusMinutesText = "1"
        #expect(model.seconds == 60)
        model.focusMinutesText = "180"
        #expect(model.seconds == 10800)
    }

    @Test func invalidSavedDurationFallsBackToTwentyFiveMinutes() throws {
        let suite = "CornerFocusTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(-1, forKey: "focusMinutes")
        #expect(Controller(defaults: defaults).seconds == 1500)
    }
}
