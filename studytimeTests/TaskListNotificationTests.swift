import Foundation
import Testing
@testable import studytime

/// `tasksDidChange` is what tells the widget to reload, so it must go out for
/// every change the widget could show — and not for every second the clock
/// counts, which would spend WidgetKit's reload budget on nothing.
struct TaskListNotificationTests {

    let store = InMemoryKeyValueStore()
    let notifications = NotificationCenter()
    let changes: ChangeCounter
    let tasks: TaskList

    init() {
        self.changes = ChangeCounter(notifications)
        self.tasks = TaskList(store: store, notifications: notifications)
    }

    /// Counts `tasksDidChange` posts, and remembers what was saved at the time.
    final class ChangeCounter {
        private(set) var count = 0
        private(set) var savedTaskNames: [[String]] = []
        var store: KeyValueStore?
        private var observer: (any NSObjectProtocol)?

        init(_ notifications: NotificationCenter) {
            observer = notifications.addObserver(forName: .tasksDidChange) { [unowned self] _ in
                count += 1
                if let store {
                    savedTaskNames.append(TasksStoreDefault(store: store).tasks().map(\.name))
                }
            }
        }

        func reset() { count = 0 }
    }

    // MARK: - Edits announce

    @Test func addingATaskAnnouncesIt() {
        tasks.add(named: "Maths")
        #expect(changes.count == 1)
    }

    @Test func everyEditAnnouncesItself() throws {
        let maths = try #require(tasks.add(named: "Maths"))
        let reading = try #require(tasks.add(named: "Reading"))
        let session = try #require(tasks.addSession(to: maths.id, startedAt: .now, seconds: 60))

        let edits: [(String, () throws -> Void)] = [
            ("rename", { tasks.rename(maths.id, to: "Algebra") }),
            ("restyle", { tasks.restyle(maths.id, icon: .flask, color: .teal) }),
            ("add session", { tasks.addSession(to: maths.id, startedAt: .now, seconds: 30) }),
            ("move session", { tasks.moveSession(session.id, to: reading.id) }),
            ("remove session", { tasks.removeSession(session.id) }),
            ("remove task", { tasks.remove(reading.id) }),
            ("restore", { try tasks.restore(tasks.backup()) }),
        ]

        for (name, edit) in edits {
            changes.reset()
            try edit()
            #expect(changes.count >= 1, "\(name) didn't announce the change")
        }
    }

    @Test func anEditThatChangesNothingAnnouncesNothing() throws {
        let maths = try #require(tasks.add(named: "Maths"))
        changes.reset()

        tasks.rename(maths.id, to: "Maths")
        tasks.restyle(maths.id, icon: maths.icon, color: maths.color)
        tasks.removeSession(UUID())
        tasks.addSession(to: UUID(), startedAt: .now, seconds: 60)

        #expect(changes.count == 0)
    }

    /// The widget reads storage when told to reload, so the save must come
    /// first.
    @Test func theAnnouncementComesAfterTheSave() {
        changes.store = store

        tasks.add(named: "Maths")

        #expect(changes.savedTaskNames == [["Maths"]])
    }

    // MARK: - The clock

    @Test func countedSecondsAnnounceNothing() {
        tasks.add(named: "Maths")
        changes.reset()

        for _ in 0..<10 { tasks.recordStudied(seconds: 1) }

        #expect(changes.count == 0)
    }

    @Test func endingARunAnnouncesItOnce() {
        tasks.add(named: "Maths")
        tasks.recordStudied(seconds: 5)
        changes.reset()

        tasks.endSession()

        #expect(changes.count == 1)
    }

    @Test func endingWithNoRunOpenAnnouncesNothing() {
        tasks.add(named: "Maths")
        changes.reset()

        tasks.endSession()

        #expect(changes.count == 0)
    }

    @Test func switchingTaskWhileIdleAnnouncesNothing() throws {
        let maths = try #require(tasks.add(named: "Maths"))
        tasks.add(named: "Reading")
        changes.reset()

        tasks.selectedTaskID = maths.id

        #expect(changes.count == 0)
    }

    // MARK: - Relaunch

    @Test func aRelaunchWithNothingToCloseAnnouncesNothing() {
        tasks.add(named: "Maths")
        tasks.recordStudied(seconds: 5)
        tasks.endSession()

        let relaunchNotifications = NotificationCenter()
        let relaunchChanges = ChangeCounter(relaunchNotifications)
        _ = TaskList(store: store, notifications: relaunchNotifications)

        #expect(relaunchChanges.count == 0)
    }

    /// A run cut off by a quit is closed on launch, and the widget needs to
    /// hear about it to start showing that session.
    @Test func aRelaunchThatClosesARunAnnouncesIt() {
        tasks.add(named: "Maths")
        tasks.recordStudied(seconds: 5)

        let relaunchNotifications = NotificationCenter()
        let relaunchChanges = ChangeCounter(relaunchNotifications)
        _ = TaskList(store: store, notifications: relaunchNotifications)

        #expect(relaunchChanges.count == 1)
    }
}
