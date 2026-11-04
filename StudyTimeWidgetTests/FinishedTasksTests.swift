import Foundation
import Testing

/// The rows the Today widget shows: time per task from today's finished
/// sessions. A fixed UTC calendar keeps "today" independent of when and where
/// the suite runs.
struct FinishedTasksTests {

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

    private func finishedTasks(_ tasks: [StudyTask], at now: Date) -> [TaskEntry] {
        TodayProvider.finishedTasks(in: tasks, containing: now, calendar: utc)
    }

    @Test func onlyTheDayContainingNowCounts() {
        let maths = StudyTask(name: "Maths", sessions: [
            session(day: 9, hour: 10, minutes: 30),
            session(day: 10, hour: 9, minutes: 45),
        ])

        let rows = finishedTasks([maths], at: date(day: 10, hour: 18))

        #expect(rows.map(\.seconds) == [45 * 60])
    }

    /// A session belongs to the day it started on, even if it ran past
    /// midnight — the same rule as the app's history.
    @Test func aSessionRunningPastMidnightCountsForTheDayItStarted() {
        let maths = StudyTask(name: "Maths", sessions: [session(day: 9, hour: 23, minutes: 90)])

        #expect(finishedTasks([maths], at: date(day: 9, hour: 23, minute: 59)).map(\.seconds) == [90 * 60])
        #expect(finishedTasks([maths], at: date(day: 10, hour: 8)).isEmpty)
    }

    @Test func theRunInProgressIsLeftOut() {
        let maths = StudyTask(name: "Maths", sessions: [
            session(day: 10, hour: 9, minutes: 45),
            session(day: 10, hour: 16, minutes: 12, isOpen: true),
        ])

        let rows = finishedTasks([maths], at: date(day: 10, hour: 16, minute: 12))

        #expect(rows.map(\.seconds) == [45 * 60])
    }

    @Test func onlyARunInProgressMeansNoRows() {
        let maths = StudyTask(name: "Maths", sessions: [
            session(day: 10, hour: 9, minutes: 5, isOpen: true),
        ])

        #expect(finishedTasks([maths], at: date(day: 10, hour: 9, minute: 5)).isEmpty)
    }

    @Test func nothingStudiedTodayMeansNoRows() {
        let maths = StudyTask(name: "Maths", sessions: [session(day: 9, hour: 10, minutes: 30)])

        #expect(finishedTasks([maths], at: date(day: 10, hour: 8)).isEmpty)
        #expect(finishedTasks([], at: date(day: 10, hour: 8)).isEmpty)
        #expect(finishedTasks([StudyTask(name: "Reading")], at: date(day: 10, hour: 8)).isEmpty)
    }

    @Test func aTasksSessionsTodayAddUpToOneRow() {
        let maths = StudyTask(name: "Maths", sessions: [
            session(day: 10, hour: 9, minutes: 45),
            session(day: 10, hour: 14, minutes: 20),
        ])

        let rows = finishedTasks([maths], at: date(day: 10, hour: 18))

        #expect(rows.count == 1)
        #expect(rows.first?.seconds == 65 * 60)
    }

    @Test func aRowCarriesItsTasksIdentityAndStyle() throws {
        let french = StudyTask(name: "French", icon: .translate, color: .green, sessions: [
            session(day: 10, hour: 14, minutes: 25),
        ])

        let row = try #require(finishedTasks([french], at: date(day: 10, hour: 18)).first)

        #expect(row.id == french.id)
        #expect(row.name == "French")
        #expect(row.icon == .translate)
        #expect(row.color == .green)
    }

    @Test func rowsAreMostStudiedFirstThenByName() {
        let tasks = [
            StudyTask(name: "Maths", sessions: [session(day: 10, hour: 9, minutes: 30)]),
            StudyTask(name: "art", sessions: [session(day: 10, hour: 10, minutes: 30)]),
            StudyTask(name: "French", sessions: [session(day: 10, hour: 11, minutes: 50)]),
        ]

        let rows = finishedTasks(tasks, at: date(day: 10, hour: 18))

        #expect(rows.map(\.name) == ["French", "art", "Maths"])
    }
}
