import Foundation
import Testing
@testable import studytime

/// The day the Today widget shows, and when it next needs refreshing.
struct TodayWidgetDayTests {

    // MARK: - Finished sessions today

    private let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    private func date(day: Int, hour: Int, minute: Int = 0) -> Date {
        DateComponents(
            calendar: utc,
            timeZone: utc.timeZone,
            year: 2026, month: 3, day: day, hour: hour, minute: minute
        ).date!
    }

    private func session(day: Int, hour: Int, minutes: Int, isOpen: Bool = false) -> StudySession {
        let start = date(day: day, hour: hour)
        return StudySession(
            startedAt: start,
            endedAt: start.addingTimeInterval(Double(minutes * 60)),
            seconds: minutes * 60,
            isOpen: isOpen
        )
    }

    @Test func onlyTheDayContainingNowIsShown() throws {
        let maths = StudyTask(name: "Maths", sessions: [
            session(day: 9, hour: 10, minutes: 30),
            session(day: 10, hour: 9, minutes: 45),
        ])

        let today = try #require(
            SessionHistory.finishedDay(in: [maths], containing: date(day: 10, hour: 18), calendar: utc)
        )

        #expect(today.date == date(day: 10, hour: 0))
        #expect(today.sessions.map(\.session.seconds) == [45 * 60])
    }

    @Test func theRunInProgressIsLeftOutOfTheListAndTheTotal() throws {
        let maths = StudyTask(name: "Maths", sessions: [
            session(day: 10, hour: 9, minutes: 45),
            session(day: 10, hour: 16, minutes: 12, isOpen: true),
        ])

        let today = try #require(
            SessionHistory.finishedDay(in: [maths], containing: date(day: 10, hour: 16, minute: 12), calendar: utc)
        )

        #expect(today.sessions.map(\.session.seconds) == [45 * 60])
        #expect(today.totalSeconds == 45 * 60)
    }

    @Test func onlyARunInProgressMeansNothingFinishedYet() {
        let maths = StudyTask(name: "Maths", sessions: [
            session(day: 10, hour: 9, minutes: 5, isOpen: true),
        ])

        #expect(SessionHistory.finishedDay(in: [maths], containing: date(day: 10, hour: 9, minute: 5), calendar: utc) == nil)
    }

    @Test func nothingStudiedTodayMeansNoDay() {
        let maths = StudyTask(name: "Maths", sessions: [session(day: 9, hour: 10, minutes: 30)])

        #expect(SessionHistory.finishedDay(in: [maths], containing: date(day: 10, hour: 8), calendar: utc) == nil)
        #expect(SessionHistory.finishedDay(in: [], containing: date(day: 10, hour: 8), calendar: utc) == nil)
    }

    @Test func sessionsFromEveryTaskAreShownNewestFirst() throws {
        let maths = StudyTask(name: "Maths", sessions: [session(day: 10, hour: 9, minutes: 45)])
        let french = StudyTask(name: "French", sessions: [session(day: 10, hour: 14, minutes: 25)])

        let today = try #require(
            SessionHistory.finishedDay(in: [maths, french], containing: date(day: 10, hour: 18), calendar: utc)
        )

        #expect(today.sessions.map(\.taskName) == ["French", "Maths"])
        #expect(today.totalSeconds == 70 * 60)
    }

    // MARK: - Next midnight

    /// Madrid changes clocks in 2026 on 29 March (02:00 → 03:00, a 23-hour
    /// day) and 25 October (03:00 → 02:00, a 25-hour day).
    private let madrid: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Madrid")!
        return calendar
    }()

    private func madridDate(month: Int, day: Int, hour: Int, minute: Int = 0) -> Date {
        DateComponents(
            calendar: madrid,
            timeZone: madrid.timeZone,
            year: 2026, month: month, day: day, hour: hour, minute: minute
        ).date!
    }

    @Test func anOrdinaryDayEndsAtTheFollowingMidnight() {
        let next = SessionHistory.nextMidnight(after: madridDate(month: 3, day: 10, hour: 15), calendar: madrid)

        #expect(next == madridDate(month: 3, day: 11, hour: 0))
    }

    /// 24 hours after 23:30 on the eve of the short day is already past the
    /// short day's end, so a fixed interval would skip its midnight.
    @Test func theEveOfTheShortDayEndsAtTheShortDaysMidnight() {
        let next = SessionHistory.nextMidnight(after: madridDate(month: 3, day: 28, hour: 23, minute: 30), calendar: madrid)

        #expect(next == madridDate(month: 3, day: 29, hour: 0))
    }

    @Test func theShortDayEndsTwentyThreeHoursAfterItStarts() throws {
        let start = madridDate(month: 3, day: 29, hour: 0)
        let next = try #require(SessionHistory.nextMidnight(after: madridDate(month: 3, day: 29, hour: 12), calendar: madrid))

        #expect(next == madridDate(month: 3, day: 30, hour: 0))
        #expect(next.timeIntervalSince(start) == 23 * 3600)
    }

    /// 24 hours after 00:30 on the long day is still that day, so a fixed
    /// interval would land on a midnight already past — a refresh loop.
    @Test func theStartOfTheLongDayEndsAtTheLongDaysOwnEnd() throws {
        let now = madridDate(month: 10, day: 25, hour: 0, minute: 30)
        let next = try #require(SessionHistory.nextMidnight(after: now, calendar: madrid))

        #expect(next == madridDate(month: 10, day: 26, hour: 0))
        #expect(next > now)
        #expect(next.timeIntervalSince(madridDate(month: 10, day: 25, hour: 0)) == 25 * 3600)
    }

    @Test func midnightItselfEndsAtTheNextOne() {
        let next = SessionHistory.nextMidnight(after: madridDate(month: 3, day: 10, hour: 0), calendar: madrid)

        #expect(next == madridDate(month: 3, day: 11, hour: 0))
    }
}
