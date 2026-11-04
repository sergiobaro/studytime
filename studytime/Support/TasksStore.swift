//
//  TasksStore.swift
//  studytime
//
//  Created by Sergio Baró on 04/11/2026.
//

import Foundation

protocol TasksStore {

    func tasks() -> [StudyTask]
    func setTasks(_ tasks: [StudyTask])

    func selectedTaskID() -> UUID?
    func setSelectedTaskID(_ taskID: UUID?)
}

final class TasksStoreDefault: TasksStore {

    private enum Key {
        static let tasks = "tasks"
        static let selectedTaskID = "selectedTaskID"
    }

    private let store: KeyValueStore

    init(store: KeyValueStore = UserDefaultsStore.shared) {
        self.store = store
    }

    func tasks() -> [StudyTask] {
        guard let data = store.data(forKey: Key.tasks),
              let tasks = try? JSONDecoder().decode([StudyTask].self, from: data)
        else { return [] }

        return tasks
    }

    func setTasks(_ tasks: [StudyTask]) {
        store.set(try? JSONEncoder().encode(tasks), forKey: Key.tasks)
    }

    func selectedTaskID() -> UUID? {
        guard let storedID = store.string(forKey: Key.selectedTaskID),
              let id = UUID(uuidString: storedID)
        else { return nil }

        return id
    }

    func setSelectedTaskID(_ taskID: UUID?) {
        store.set(taskID?.uuidString, forKey: Key.selectedTaskID)
    }
}
