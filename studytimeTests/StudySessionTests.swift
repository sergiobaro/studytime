import Foundation
import Testing
@testable import studytime

struct StudySessionTests {

    let store: InMemoryKeyValueStore
    let tasks: TaskList
    /// A clock the test drives, so recorded dates are exact.
    let clock: Clock

    init() {
        self.store = InMemoryKeyValueStore()
        self.clock = Clock()
        self.tasks = TaskList(store: store, now: { [clock] in clock.now })
    }

    final class Clock {
        var now = Date(timeIntervalSinceReferenceDate: 1_000_000)

        func advance(_ seconds: TimeInterval) {
            now += seconds
        }
    }

    /// Runs the clock for `seconds`, a second at a time, the way the ticker does.
    private func study(seconds: Int) {
        for _ in 0..<seconds {
            clock.advance(1)
            tasks.recordStudied(seconds: 1)
        }
    }

    @Test func thefirstCountedSecondOpensASession() {
        tasks.add(named: "Maths")
        let start = clock.now

        study(seconds: 1)

        let session = try! #require(tasks.selectedTask?.sessions.first)
        // The second had already elapsed when it was counted.
        #expect(session.startedAt == start)
        #expect(session.endedAt == start.addingTimeInterval(1))
        #expect(session.seconds == 1)
    }

    @Test func furtherSecondsExtendTheSameSession() {
        tasks.add(named: "Maths")
        let start = clock.now

        study(seconds: 30)

        #expect(tasks.selectedTask?.sessions.count == 1)
        let session = try! #require(tasks.selectedTask?.sessions.first)
        #expect(session.startedAt == start)
        #expect(session.endedAt == start.addingTimeInterval(30))
        #expect(session.seconds == 30)
    }

    @Test func aPauseStaysInsideTheSameSession() {
        tasks.add(named: "Maths")
        let start = clock.now

        study(seconds: 10)
        // Paused: the clock moves on without counting.
        clock.advance(300)
        study(seconds: 5)

        #expect(tasks.selectedTask?.sessions.count == 1)
        let session = try! #require(tasks.selectedTask?.sessions.first)
        #expect(session.startedAt == start)
        #expect(session.endedAt == start.addingTimeInterval(315))
        // The gap is not studied time.
        #expect(session.seconds == 15)
    }

    @Test func endingASessionStartsAFreshOneOnTheNextSecond() {
        tasks.add(named: "Maths")

        study(seconds: 10)
        tasks.endSession()
        clock.advance(60)
        study(seconds: 5)

        let sessions = tasks.selectedTask?.sessions ?? []
        #expect(sessions.count == 2)
        #expect(sessions.first?.seconds == 10)
        #expect(sessions.last?.seconds == 5)
        #expect(sessions.last!.startedAt > sessions.first!.endedAt)
    }

    @Test func switchingTaskEndsTheRunInProgress() {
        let maths = tasks.add(named: "Maths")!
        study(seconds: 10)

        let reading = tasks.add(named: "Reading")!
        study(seconds: 4)

        #expect(tasks.tasks.first { $0.id == maths.id }?.sessions.count == 1)
        #expect(tasks.tasks.first { $0.id == reading.id }?.sessions.count == 1)
        #expect(tasks.selectedTask?.sessions.first?.seconds == 4)
    }

    @Test func theSessionInProgressIsReportedUntilItEnds() {
        tasks.add(named: "Maths")
        #expect(tasks.sessionInProgress == nil)

        study(seconds: 3)
        #expect(tasks.sessionInProgress?.seconds == 3)

        tasks.endSession()
        #expect(tasks.sessionInProgress == nil)
    }

    @Test func sessionTotalsAgreeWithTheTaskTotal() {
        tasks.add(named: "Maths")

        study(seconds: 10)
        tasks.endSession()
        study(seconds: 20)

        let task = try! #require(tasks.selectedTask)
        #expect(task.sessions.reduce(0) { $0 + $1.seconds } == task.studiedSeconds)
    }

    @Test func deletingASessionTakesItsTimeOutOfTheTotal() {
        tasks.add(named: "Maths")
        study(seconds: 10)
        tasks.endSession()
        study(seconds: 20)
        tasks.endSession()

        let first = try! #require(tasks.selectedTask?.sessions.first)
        tasks.removeSession(first.id)

        let task = try! #require(tasks.selectedTask)
        #expect(task.sessions.count == 1)
        #expect(task.sessions.first?.seconds == 20)
        #expect(task.studiedSeconds == 20)
        // The invariant the history relies on still holds.
        #expect(task.sessions.reduce(0) { $0 + $1.seconds } == task.studiedSeconds)
    }

    @Test func deletingTheRunInProgressStopsItCollecting() {
        tasks.add(named: "Maths")
        study(seconds: 10)

        let open = try! #require(tasks.sessionInProgress)
        tasks.removeSession(open.id)
        #expect(tasks.sessionInProgress == nil)

        // The next second opens a fresh session rather than reviving the old one.
        study(seconds: 5)
        #expect(tasks.selectedTask?.sessions.count == 1)
        #expect(tasks.selectedTask?.sessions.first?.seconds == 5)
        #expect(tasks.selectedTask?.studiedSeconds == 5)
    }

    @Test func deletingAnUnknownSessionChangesNothing() {
        tasks.add(named: "Maths")
        study(seconds: 10)

        tasks.removeSession(UUID())

        #expect(tasks.selectedTask?.sessions.count == 1)
        #expect(tasks.selectedTask?.studiedSeconds == 10)
    }

    @Test func movingASessionCarriesItsTimeToTheOtherTask() {
        let maths = tasks.add(named: "Maths")!
        study(seconds: 10)
        let reading = tasks.add(named: "Reading")!
        study(seconds: 4)
        tasks.endSession()

        let session = try! #require(tasks.tasks.first { $0.id == maths.id }?.sessions.first)
        #expect(tasks.moveSession(session.id, to: reading.id))

        let from = try! #require(tasks.tasks.first { $0.id == maths.id })
        let to = try! #require(tasks.tasks.first { $0.id == reading.id })
        #expect(from.sessions.isEmpty)
        #expect(from.studiedSeconds == 0)
        #expect(to.studiedSeconds == 14)
        // Kept oldest first: the moved session began before Reading's own.
        #expect(to.sessions.map(\.seconds) == [10, 4])
    }

    @Test func movingASessionOntoItsOwnTaskOrAnUnknownOneChangesNothing() {
        let maths = tasks.add(named: "Maths")!
        study(seconds: 10)
        let session = try! #require(tasks.selectedTask?.sessions.first)

        #expect(!tasks.moveSession(session.id, to: maths.id))
        #expect(!tasks.moveSession(session.id, to: UUID()))
        #expect(!tasks.moveSession(UUID(), to: maths.id))
        #expect(tasks.selectedTask?.studiedSeconds == 10)
        #expect(tasks.selectedTask?.sessions.count == 1)
    }

    @Test func movingTheRunInProgressEndsIt() {
        let reading = tasks.add(named: "Reading")!
        let maths = tasks.add(named: "Maths")!
        study(seconds: 10)

        let open = try! #require(tasks.sessionInProgress)
        tasks.moveSession(open.id, to: reading.id)
        #expect(tasks.sessionInProgress == nil)

        // Further time stays with the selected task, in a fresh session.
        study(seconds: 5)
        let selected = try! #require(tasks.tasks.first { $0.id == maths.id })
        #expect(selected.sessions.map(\.seconds) == [5])
        #expect(tasks.tasks.first { $0.id == reading.id }?.studiedSeconds == 10)
    }

    @Test func aMovedSessionStaysMovedAfterRelaunch() {
        let maths = tasks.add(named: "Maths")!
        study(seconds: 10)
        let reading = tasks.add(named: "Reading")!
        let session = try! #require(tasks.tasks.first { $0.id == maths.id }?.sessions.first)
        tasks.moveSession(session.id, to: reading.id)

        let relaunched = TaskList(store: store)
        #expect(relaunched.tasks.first { $0.id == reading.id }?.studiedSeconds == 10)
        #expect(relaunched.tasks.first { $0.id == maths.id }?.sessions.isEmpty == true)
    }

    @Test func anAddedSessionCountsTowardsTheTotal() {
        let maths = tasks.add(named: "Maths")!
        let start = clock.now.addingTimeInterval(-7200)

        let session = try! #require(tasks.addSession(to: maths.id, startedAt: start, seconds: 1800))

        #expect(session.startedAt == start)
        #expect(session.endedAt == start.addingTimeInterval(1800))
        #expect(tasks.selectedTask?.studiedSeconds == 1800)
        #expect(tasks.selectedTask?.sessions == [session])
    }

    @Test func anAddedSessionIsKeptInOrderAndDoesNotTouchTheRunInProgress() {
        let maths = tasks.add(named: "Maths")!
        study(seconds: 10)
        let open = try! #require(tasks.sessionInProgress)

        let earlier = try! #require(
            tasks.addSession(to: maths.id, startedAt: clock.now.addingTimeInterval(-3600), seconds: 60)
        )

        #expect(tasks.selectedTask?.sessions.map(\.id) == [earlier.id, open.id])
        // The clock keeps extending the run it was already counting.
        study(seconds: 5)
        #expect(tasks.sessionInProgress?.seconds == 15)
        #expect(tasks.selectedTask?.studiedSeconds == 75)
    }

    @Test func addingASessionToAnUnknownTaskOrWithNoTimeChangesNothing() {
        let maths = tasks.add(named: "Maths")!

        #expect(tasks.addSession(to: UUID(), startedAt: clock.now, seconds: 60) == nil)
        #expect(tasks.addSession(to: maths.id, startedAt: clock.now, seconds: 0) == nil)
        #expect(tasks.addSession(to: maths.id, startedAt: clock.now, seconds: -60) == nil)
        #expect(tasks.selectedTask?.sessions.isEmpty == true)
        #expect(tasks.selectedTask?.studiedSeconds == 0)
    }

    @Test func anAddedSessionSurvivesRelaunch() {
        let maths = tasks.add(named: "Maths")!
        tasks.addSession(to: maths.id, startedAt: clock.now, seconds: 900)

        let relaunched = TaskList(store: store)
        #expect(relaunched.selectedTask?.sessions.map(\.seconds) == [900])
        #expect(relaunched.selectedTask?.studiedSeconds == 900)
    }

    @Test func aDeletedSessionStaysDeletedAfterRelaunch() {
        tasks.add(named: "Maths")
        study(seconds: 10)
        tasks.endSession()
        study(seconds: 20)

        let first = try! #require(tasks.selectedTask?.sessions.first)
        tasks.removeSession(first.id)

        let relaunched = TaskList(store: store)
        #expect(relaunched.selectedTask?.sessions.count == 1)
        #expect(relaunched.selectedTask?.studiedSeconds == 20)
    }

    @Test func sessionsSurviveRelaunch() {
        tasks.add(named: "Maths")
        study(seconds: 7)

        let relaunched = TaskList(store: store)
        let session = try! #require(relaunched.selectedTask?.sessions.first)
        #expect(session.seconds == 7)
        #expect(relaunched.sessionInProgress == nil)
    }

    // MARK: - Open sessions

    @Test func aTimedRunIsOpenUntilItEnds() {
        tasks.add(named: "Maths")

        study(seconds: 10)
        #expect(tasks.selectedTask?.sessions.first?.isOpen == true)

        // Pausing leaves the run open.
        clock.advance(300)
        #expect(tasks.selectedTask?.sessions.first?.isOpen == true)

        tasks.endSession()
        #expect(tasks.selectedTask?.sessions.first?.isOpen == false)
    }

    @Test func anAddedSessionIsNeverOpen() {
        let maths = tasks.add(named: "Maths")!

        let session = try! #require(tasks.addSession(to: maths.id, startedAt: clock.now, seconds: 600))

        #expect(!session.isOpen)
    }

    @Test func onlyTheRunInProgressIsOpen() {
        tasks.add(named: "Maths")
        study(seconds: 10)
        tasks.endSession()
        study(seconds: 5)

        #expect(tasks.selectedTask?.sessions.map(\.isOpen) == [false, true])
    }

    /// Adding a task selects it without ending the run, so the next second
    /// opens a session on the new task — and must close the old one.
    @Test func addingATaskMidRunClosesTheRunOnTheNextSecond() {
        let maths = tasks.add(named: "Maths")!
        study(seconds: 10)
        let reading = tasks.add(named: "Reading")!
        study(seconds: 1)

        #expect(tasks.tasks.first { $0.id == maths.id }?.sessions.first?.isOpen == false)
        #expect(tasks.tasks.first { $0.id == reading.id }?.sessions.first?.isOpen == true)
    }

    @Test func switchingTaskClosesTheRunInProgress() {
        let maths = tasks.add(named: "Maths")!
        study(seconds: 10)
        let reading = tasks.add(named: "Reading")!

        tasks.selectedTaskID = maths.id
        tasks.selectedTaskID = reading.id

        #expect(tasks.tasks.first { $0.id == maths.id }?.sessions.first?.isOpen == false)
    }

    @Test func movingTheRunInProgressClosesIt() {
        let reading = tasks.add(named: "Reading")!
        tasks.add(named: "Maths")
        study(seconds: 10)

        let open = try! #require(tasks.sessionInProgress)
        tasks.moveSession(open.id, to: reading.id)

        let moved = tasks.tasks.first { $0.id == reading.id }?.sessions.first
        #expect(moved?.id == open.id)
        #expect(moved?.isOpen == false)
    }

    /// The widget reads storage while the clock runs, and hides the run by
    /// this flag — so it has to be saved, not just held in memory.
    @Test func aRunInProgressIsSavedAsOpen() {
        tasks.add(named: "Maths")
        study(seconds: 10)

        let saved = TasksStoreDefault(store: store).tasks()

        #expect(saved.first?.sessions.map(\.seconds) == [10])
        #expect(saved.first?.sessions.first?.isOpen == true)
    }

    @Test func anEndedRunIsSavedAsFinished() {
        tasks.add(named: "Maths")
        study(seconds: 10)
        tasks.endSession()

        let relaunched = TaskList(store: store)
        #expect(relaunched.selectedTask?.sessions.first?.isOpen == false)
    }

    /// A quit or crash mid-run leaves the session saved as open; the next
    /// launch can't resume it, so it is finished from then on.
    @Test func aRunCutOffByRelaunchIsClosedAndSaved() {
        tasks.add(named: "Maths")
        study(seconds: 10)

        _ = TaskList(store: store)
        // Read straight from storage, as the widget does.
        let saved = TasksStoreDefault(store: store).tasks()

        #expect(saved.first?.sessions.map(\.seconds) == [10])
        #expect(saved.first?.sessions.first?.isOpen == false)
    }

    /// Sessions stored before `isOpen` existed must still load, as finished.
    @Test func sessionsStoredWithoutAnOpenFlagLoadAsFinished() {
        let legacy = """
        [{"id":"\(UUID().uuidString)","name":"Maths","studiedSeconds":60,
          "sessions":[{"id":"\(UUID().uuidString)","startedAt":0,"endedAt":60,"seconds":60}]}]
        """
        let loaded = TaskList(store: InMemoryKeyValueStore(["tasks": Data(legacy.utf8)]))

        #expect(loaded.tasks.first?.sessions.map(\.seconds) == [60])
        #expect(loaded.tasks.first?.sessions.first?.isOpen == false)
    }

    /// Tasks stored before sessions existed must still load — dropping them
    /// would take their totals with them.
    @Test func tasksStoredWithoutASessionLogStillLoad() {
        let legacy = """
        [{"id":"\(UUID().uuidString)","name":"Maths","studiedSeconds":4210}]
        """
        let loaded = TaskList(store: InMemoryKeyValueStore(["tasks": Data(legacy.utf8)]))

        #expect(loaded.tasks.map(\.name) == ["Maths"])
        #expect(loaded.tasks.first?.studiedSeconds == 4210)
        #expect(loaded.tasks.first?.sessions.isEmpty == true)
    }
}
