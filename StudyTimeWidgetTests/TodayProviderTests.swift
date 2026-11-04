import Foundation
import Testing

// No `import`: this target compiles the widget's sources itself, because a
// test bundle can't be hosted by an app extension.

struct TodayProviderTests {

    let keyValues = InMemoryKeyValueStore()
    var provider: TodayProvider { TodayProvider(store: TasksStoreDefault(store: keyValues)) }

    /// Midday today, so sessions a few hours either side stay on the same day.
    let now = Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: .now)!

    private func session(hoursAgo: Double, minutes: Int, isOpen: Bool = false) -> StudySession {
        let start = now.addingTimeInterval(-hoursAgo * 3600)
        return StudySession(
            startedAt: start,
            endedAt: start.addingTimeInterval(Double(minutes * 60)),
            seconds: minutes * 60,
            isOpen: isOpen
        )
    }

    private func save(_ tasks: [StudyTask]) {
        TasksStoreDefault(store: keyValues).setTasks(tasks)
    }

    private func entry() -> TodayEntry {
        provider.makeTodayEntry(now: now)
    }

    // MARK: - Empty

    @Test func nothingStoredGivesAnEmptyEntry() {
        let entry = entry()

        #expect(entry.tasks.isEmpty)
        #expect(entry.totalSeconds == 0)
        #expect(entry.date == now)
    }

    @Test func onlyEarlierDaysGivesAnEmptyEntry() {
        save([StudyTask(name: "Maths", sessions: [session(hoursAgo: 36, minutes: 30)])])

        #expect(entry().tasks.isEmpty)
    }

    // MARK: - One row per task

    @Test func sessionsOfOneTaskAddUpToOneRow() {
        save([StudyTask(name: "Maths", sessions: [
            session(hoursAgo: 3, minutes: 45),
            session(hoursAgo: 1, minutes: 20),
        ])])

        let entry = entry()

        #expect(entry.tasks.map(\.name) == ["Maths"])
        #expect(entry.tasks.first?.seconds == 65 * 60)
        #expect(entry.totalSeconds == 65 * 60)
    }

    @Test func eachTaskGetsItsOwnRowAndTheTotalIsTheirSum() {
        save([
            StudyTask(name: "Maths", icon: .function, color: .blue, sessions: [session(hoursAgo: 3, minutes: 40)]),
            StudyTask(name: "French", icon: .translate, color: .green, sessions: [session(hoursAgo: 2, minutes: 25)]),
        ])

        let entry = entry()

        #expect(Set(entry.tasks.map(\.name)) == ["Maths", "French"])
        #expect(entry.totalSeconds == entry.tasks.reduce(0) { $0 + $1.seconds })
        #expect(entry.totalSeconds == 65 * 60)
        let french = entry.tasks.first { $0.name == "French" }
        #expect(french?.icon == .translate)
        #expect(french?.color == .green)
    }

    @Test func aRowIsIdentifiedByItsTask() {
        let maths = StudyTask(name: "Maths", sessions: [session(hoursAgo: 2, minutes: 30)])
        save([maths])

        #expect(entry().tasks.first?.id == maths.id)
    }

    @Test func earlierDaysDontCountTowardsToday() {
        save([StudyTask(name: "Maths", sessions: [
            session(hoursAgo: 36, minutes: 90),
            session(hoursAgo: 2, minutes: 30),
        ])])

        #expect(entry().tasks.first?.seconds == 30 * 60)
    }

    @Test func theRunInProgressIsNotCounted() {
        save([StudyTask(name: "Maths", sessions: [
            session(hoursAgo: 3, minutes: 30),
            session(hoursAgo: 0.5, minutes: 10, isOpen: true),
        ])])

        #expect(entry().tasks.first?.seconds == 30 * 60)
        #expect(entry().totalSeconds == 30 * 60)
    }

    @Test func aTaskWithOnlyARunInProgressHasNoRow() {
        save([
            StudyTask(name: "Maths", sessions: [session(hoursAgo: 3, minutes: 30)]),
            StudyTask(name: "French", sessions: [session(hoursAgo: 0.5, minutes: 10, isOpen: true)]),
        ])

        #expect(entry().tasks.map(\.name) == ["Maths"])
    }

    // MARK: - Order

    @Test func theMostStudiedTaskComesFirst() {
        save([
            StudyTask(name: "French", sessions: [session(hoursAgo: 4, minutes: 25)]),
            StudyTask(name: "Chemistry", sessions: [session(hoursAgo: 3, minutes: 50)]),
            StudyTask(name: "Maths", sessions: [session(hoursAgo: 2, minutes: 40)]),
        ])

        #expect(entry().tasks.map(\.name) == ["Chemistry", "Maths", "French"])
    }

    /// Equal totals must not reshuffle between reloads, whatever order the
    /// tasks are stored in.
    @Test func equalTotalsComeOutInTheSameOrderEveryTime() {
        let tasks = ["Maths", "French", "Chemistry", "History"].map {
            StudyTask(name: $0, sessions: [session(hoursAgo: 2, minutes: 30)])
        }

        save(tasks)
        let first = entry().tasks.map(\.name)
        save(tasks.reversed())
        let second = entry().tasks.map(\.name)

        #expect(first == second)
        #expect(first == ["Chemistry", "French", "History", "Maths"])
    }

    /// Names are ordered the way people read them, not by character code,
    /// which would put every capitalised name before every lowercase one.
    @Test func equalTotalsIgnoreCaseInTheirNames() {
        save(["Maths", "art", "Biology"].map {
            StudyTask(name: $0, sessions: [session(hoursAgo: 2, minutes: 30)])
        })

        #expect(entry().tasks.map(\.name) == ["art", "Biology", "Maths"])
    }

    /// Numbers in names compare by value: "Unit 2" before "Unit 10".
    @Test func equalTotalsOrderNumbersInNamesByValue() {
        save(["Unit 10", "Unit 2", "Unit 1"].map {
            StudyTask(name: $0, sessions: [session(hoursAgo: 2, minutes: 30)])
        })

        #expect(entry().tasks.map(\.name) == ["Unit 1", "Unit 2", "Unit 10"])
    }

    /// Time decides first; names only break ties.
    @Test func timeComesBeforeNameInTheOrder() {
        save([
            StudyTask(name: "Art", sessions: [session(hoursAgo: 4, minutes: 20)]),
            StudyTask(name: "Maths", sessions: [session(hoursAgo: 3, minutes: 30)]),
            StudyTask(name: "Biology", sessions: [session(hoursAgo: 2, minutes: 30)]),
        ])

        #expect(entry().tasks.map(\.name) == ["Biology", "Maths", "Art"])
    }

    // MARK: - Placeholder

    /// The gallery shows the placeholder; durations are seconds, so each
    /// task should be at least a minute and the total their sum.
    @Test func thePlaceholderIsAPlausibleDay() {
        let placeholder = TodayEntry.placeholder

        #expect(!placeholder.tasks.isEmpty)
        #expect(placeholder.tasks.allSatisfy { $0.seconds >= 60 })
        #expect(placeholder.totalSeconds == placeholder.tasks.reduce(0) { $0 + $1.seconds })
    }
}
