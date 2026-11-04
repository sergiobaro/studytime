//
//  Notifications.swift
//  studytime
//
//  Created by Sergio Baró on 04/11/2026.
//

import Foundation

extension Notification.Name {

    static let tasksDidChange = Notification.Name("TasksDidChange")
}

extension NotificationCenter {

    func post(name: Notification.Name) {
        self.post(name: name, object: nil)
    }

    @discardableResult
    func addObserver(forName name: Notification.Name, using: @escaping (Notification) -> Void) -> any NSObjectProtocol {
        self.addObserver(forName: name, object: nil, queue: nil, using: using)
    }
}
