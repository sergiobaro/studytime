import Foundation
import Testing
@testable import studytime

/// The store both the app and the widget read, so its behaviour is pinned
/// here directly rather than only through `TaskList`.
struct TasksStoreDefaultTests {

    let keyValues = InMemoryKeyValueStore()
    var store: TasksStoreDefault { TasksStoreDefault(store: keyValues) }

    private func sampleTasks() -> [StudyTask] {
        let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
        return [
            StudyTask(
                name: "Maths",
                icon: .function,
                color: .teal,
                studiedSeconds: 90,
                sessions: [
                    StudySession(startedAt: start, endedAt: start.addingTimeInterval(60), seconds: 60),
                    StudySession(
                        startedAt: start.addingTimeInterval(600),
                        endedAt: start.addingTimeInterval(630),
                        seconds: 30,
                        isOpen: true
                    ),
                ]
            ),
            StudyTask(name: "Reading"),
        ]
    }

    // MARK: - Empty

    @Test func anEmptyStoreHasNoTasksAndNoSelection() {
        #expect(store.tasks().isEmpty)
        #expect(store.selectedTaskID() == nil)
    }

    // MARK: - Round trips

    @Test func tasksRoundTripWithTheirSessions() {
        let tasks = sampleTasks()

        store.setTasks(tasks)

        #expect(store.tasks() == tasks)
    }

    /// The widget hides the run in progress by this flag, so it must survive
    /// the trip through storage.
    @Test func anOpenSessionStaysOpenInStorage() {
        store.setTasks(sampleTasks())

        #expect(store.tasks().first?.sessions.map(\.isOpen) == [false, true])
    }

    @Test func anEmptyListRoundTrips() {
        store.setTasks(sampleTasks())

        store.setTasks([])

        #expect(store.tasks().isEmpty)
    }

    @Test func theSelectionRoundTrips() {
        let id = UUID()

        store.setSelectedTaskID(id)

        #expect(store.selectedTaskID() == id)
    }

    @Test func clearingTheSelectionRemovesTheKey() {
        store.setSelectedTaskID(UUID())

        store.setSelectedTaskID(nil)

        #expect(store.selectedTaskID() == nil)
        #expect(keyValues.object(forKey: "selectedTaskID") == nil)
    }

    /// The app and the widget each make their own store over the same
    /// defaults; neither may cache what it read.
    @Test func separateStoresOverTheSameDefaultsSeeEachOthersWrites() {
        let app = TasksStoreDefault(store: keyValues)
        let widget = TasksStoreDefault(store: keyValues)

        app.setTasks(sampleTasks())
        #expect(widget.tasks().map(\.name) == ["Maths", "Reading"])

        app.setTasks([StudyTask(name: "French")])
        #expect(widget.tasks().map(\.name) == ["French"])
    }

    // MARK: - Stored format

    /// Data written before `TasksStoreDefault` existed lives under these
    /// keys; renaming either would lose every user's history.
    @Test func dataIsStoredUnderTheOriginalKeys() {
        let id = UUID()

        store.setTasks(sampleTasks())
        store.setSelectedTaskID(id)

        #expect(keyValues.object(forKey: "tasks") is Data)
        #expect(keyValues.object(forKey: "selectedTaskID") as? String == id.uuidString)
    }

    @Test func tasksWrittenAsPlainJSONLoad() throws {
        let id = UUID()
        let json = """
        [{"id":"\(id.uuidString)","name":"Maths","studiedSeconds":4210}]
        """
        keyValues.set(Data(json.utf8), forKey: "tasks")

        let tasks = store.tasks()

        #expect(tasks.map(\.id) == [id])
        #expect(tasks.first?.studiedSeconds == 4210)
        #expect(tasks.first?.sessions.isEmpty == true)
    }

    // MARK: - Unreadable values

    @Test func unreadableTaskDataReadsAsNoTasks() {
        keyValues.set(Data("not json".utf8), forKey: "tasks")

        #expect(store.tasks().isEmpty)
    }

    @Test func taskDataOfTheWrongShapeReadsAsNoTasks() {
        keyValues.set(Data(#"{"tasks":[]}"#.utf8), forKey: "tasks")

        #expect(store.tasks().isEmpty)
    }

    @Test func aNonDataValueForTasksReadsAsNoTasks() {
        keyValues.set("Maths", forKey: "tasks")

        #expect(store.tasks().isEmpty)
    }

    @Test func aSelectionThatIsNotAUUIDReadsAsNone() {
        keyValues.set("not-a-uuid", forKey: "selectedTaskID")

        #expect(store.selectedTaskID() == nil)
    }

    @Test func aSelectionOfTheWrongTypeReadsAsNone() {
        keyValues.set(42, forKey: "selectedTaskID")

        #expect(store.selectedTaskID() == nil)
    }
}
