import Foundation
import Testing

/// When the Today widget next rebuilds its timeline: the midnight that ends
/// the current day, which on a daylight-saving change is 23 or 25 hours away.
struct NextMidnightTests {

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
        let next = TodayProvider.nextMidnight(after: madridDate(month: 3, day: 10, hour: 15), calendar: madrid)

        #expect(next == madridDate(month: 3, day: 11, hour: 0))
    }

    /// 24 hours after 23:30 on the eve of the short day is already past the
    /// short day's end, so a fixed interval would skip its midnight.
    @Test func theEveOfTheShortDayEndsAtTheShortDaysMidnight() {
        let next = TodayProvider.nextMidnight(after: madridDate(month: 3, day: 28, hour: 23, minute: 30), calendar: madrid)

        #expect(next == madridDate(month: 3, day: 29, hour: 0))
    }

    @Test func theShortDayEndsTwentyThreeHoursAfterItStarts() throws {
        let start = madridDate(month: 3, day: 29, hour: 0)
        let next = try #require(TodayProvider.nextMidnight(after: madridDate(month: 3, day: 29, hour: 12), calendar: madrid))

        #expect(next == madridDate(month: 3, day: 30, hour: 0))
        #expect(next.timeIntervalSince(start) == 23 * 3600)
    }

    /// 24 hours after 00:30 on the long day is still that day, so a fixed
    /// interval would land on a midnight already past — a refresh loop.
    @Test func theStartOfTheLongDayEndsAtTheLongDaysOwnEnd() throws {
        let now = madridDate(month: 10, day: 25, hour: 0, minute: 30)
        let next = try #require(TodayProvider.nextMidnight(after: now, calendar: madrid))

        #expect(next == madridDate(month: 10, day: 26, hour: 0))
        #expect(next > now)
        #expect(next.timeIntervalSince(madridDate(month: 10, day: 25, hour: 0)) == 25 * 3600)
    }

    @Test func midnightItselfEndsAtTheNextOne() {
        let next = TodayProvider.nextMidnight(after: madridDate(month: 3, day: 10, hour: 0), calendar: madrid)

        #expect(next == madridDate(month: 3, day: 11, hour: 0))
    }
}
