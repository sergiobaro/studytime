//
//  TodayWidgetCenter.swift
//  studytime
//
//  Created by Sergio Baró on 04/11/2026.
//

import Foundation
import WidgetKit

final class TodayWidgetCenter {

    static let widgetKind: String = "TodaySessions"

    static let shared = TodayWidgetCenter()

    private let notifications: NotificationCenter
    /// Asks WidgetKit to reload a widget kind; injected so tests can see it.
    private let reload: (String) -> Void
    private var observer: any NSObjectProtocol?

    init(
        notifications: NotificationCenter = .default,
        reload: @escaping (String) -> Void = { WidgetCenter.shared.reloadTimelines(ofKind: $0) }
    ) {
        self.notifications = notifications
        self.reload = reload
    }

    deinit {
        if let observer {
            notifications.removeObserver(observer)
        }
    }

    func activate() {
        guard observer == nil
        else { return }

        self.observer = notifications.addObserver(forName: .tasksDidChange) { [weak self] _ in
            self?.update()
        }
    }

    func update() {
        reload(Self.widgetKind)
    }
}
