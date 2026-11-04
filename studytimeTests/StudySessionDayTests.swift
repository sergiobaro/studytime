import Foundation
import Testing
@testable import studytime

/// Which day a session belongs to — the rule the history, the calendar and
/// the widget all share through `StudySession.day(in:)`.
struct StudySessionDayTests {

    private let madrid: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Madrid")!
        return calendar
    }()

    private func date(month: Int = 3, day: Int, hour: Int, minute: Int = 0, in calendar: Calendar) -> Date {
        DateComponents(
            calendar: calendar,
            timeZone: calendar.timeZone,
            year: 2026, month: month, day: day, hour: hour, minute: minute
        ).date!
    }

    private func session(from start: Date, minutes: Int) -> StudySession {
        StudySession(startedAt: start, endedAt: start.addingTimeInterval(Double(minutes * 60)), seconds: minutes * 60)
    }

    @Test func aSessionBelongsToTheMidnightOfTheDayItStarted() {
        let session = session(from: date(day: 10, hour: 15, minute: 20, in: madrid), minutes: 30)

        #expect(session.day(in: madrid) == date(day: 10, hour: 0, in: madrid))
    }

    @Test func aSessionRunningPastMidnightStaysOnTheDayItStarted() {
        let session = session(from: date(day: 10, hour: 23, minute: 30, in: madrid), minutes: 75)

        #expect(session.day(in: madrid) == date(day: 10, hour: 0, in: madrid))
    }

    @Test func aSessionStartingAtMidnightBelongsToThatDay() {
        let session = session(from: date(day: 11, hour: 0, in: madrid), minutes: 30)

        #expect(session.day(in: madrid) == date(day: 11, hour: 0, in: madrid))
    }

    /// The day depends on the calendar's time zone: 23:30 in Madrid is
    /// already the next day in Tokyo.
    @Test func theDayFollowsTheCalendarsTimeZone() {
        var tokyo = Calendar(identifier: .gregorian)
        tokyo.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        let session = session(from: date(day: 10, hour: 23, minute: 30, in: madrid), minutes: 30)

        #expect(session.day(in: madrid) == date(day: 10, hour: 0, in: madrid))
        #expect(session.day(in: tokyo) == date(day: 11, hour: 0, in: tokyo))
    }

    /// On the short daylight-saving day the clocks skip 02:00–03:00, but a
    /// session after the change still belongs to that day.
    @Test func aSessionOnTheShortDayBelongsToIt() {
        let session = session(from: date(day: 29, hour: 10, in: madrid), minutes: 30)

        #expect(session.day(in: madrid) == date(day: 29, hour: 0, in: madrid))
    }

    /// The history groups by the same rule, so the two can't drift apart.
    @Test func theHistoryGroupsSessionsByTheirDay() {
        let late = session(from: date(day: 10, hour: 23, minute: 30, in: madrid), minutes: 75)
        let maths = StudyTask(name: "Maths", sessions: [late])

        let days = SessionHistory.days(from: [maths], calendar: madrid)

        #expect(days.map(\.date) == [late.day(in: madrid)])
    }
}
