import Foundation

/// Keeps tasks in memory, so previews stay out of the real `UserDefaults`.
final class InMemoryTasksStore: TasksStore {

    private var storedTasks = [StudyTask]()
    private var storedSelectedTaskID: UUID?

    func tasks() -> [StudyTask] {
        storedTasks
    }

    func setTasks(_ tasks: [StudyTask]) {
        storedTasks = tasks
    }

    func selectedTaskID() -> UUID? {
        storedSelectedTaskID
    }

    func setSelectedTaskID(_ taskID: UUID?) {
        storedSelectedTaskID = taskID
    }
}
