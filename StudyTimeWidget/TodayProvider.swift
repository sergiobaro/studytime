//
//  TodayProvider.swift
//  StudyTimeWidgetExtension
//
//  Created by Sergio Baró on 04/11/2026.
//

import WidgetKit
import Foundation

struct TaskEntry: Identifiable {
    let id: StudyTask.ID
    let name: String
    let icon: TaskIcon
    let color: TaskColor
    let seconds: Int
}

struct TodayEntry: TimelineEntry {

    let date: Date
    let tasks: [TaskEntry]
    let totalSeconds: Int

    init(date: Date, tasks: [TaskEntry] = []) {
        self.date = date
        self.tasks = tasks
        self.totalSeconds = tasks.reduce(0) { $0 + $1.seconds }
    }

    static var placeholder: TodayEntry {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)

        return TodayEntry(
            date: today,
            tasks: [
                .init(id: UUID(), name: "Maths", icon: .function, color: .green, seconds: 40 * 60),
                .init(id: UUID(), name: "French", icon: .translate, color: .blue, seconds: 25 * 60),
                .init(id: UUID(), name: "Chemistry", icon: .flask, color: .orange, seconds: 50 * 60),
                .init(id: UUID(), name: "History", icon: .history, color: .purple, seconds: 35 * 60),
                .init(id: UUID(), name: "Physics", icon: .atom, color: .indigo, seconds: 30 * 60),
                .init(id: UUID(), name: "Reading", icon: .book, color: .red, seconds: 20 * 60),
                .init(id: UUID(), name: "Coding", icon: .code, color: .teal, seconds: 15 * 60)
            ]
        )
    }
}

struct TodayProvider: TimelineProvider {

    private let store: TasksStore

    init(store: TasksStore = TasksStoreDefault()) {
        self.store = store
    }

    func placeholder(in context: Context) -> TodayEntry {
        .placeholder
    }

    func getSnapshot(in context: Context, completion: @escaping (TodayEntry) -> ()) {
        if context.isPreview {
            completion(.placeholder)
        } else {
            completion(makeTodayEntry())
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayEntry>) -> ()) {
        let now = Date.now
        let reloadAfter = Self.nextMidnight(after: now) ?? now.addingTimeInterval(60 * 60)
        let timeline = Timeline(entries: [makeTodayEntry(now: now)], policy: .after(reloadAfter))
        completion(timeline)
    }
}

// Internal rather than private so StudyTimeWidgetTests, which compiles this
// file, can call them.
extension TodayProvider {

    /// Time studied on each task on the day containing `now`, most studied
    /// first and equal totals by name, so the rows don't reshuffle between
    /// reloads.
    ///
    /// Only finished sessions count: the run still being counted is saved
    /// every second, and would otherwise show as a session cut short. Which
    /// day a session belongs to is `StudySession.day(in:)`'s call, shared
    /// with the app's history.
    static func finishedTasks(
        in tasks: [StudyTask],
        containing now: Date,
        calendar: Calendar = .current
    ) -> [TaskEntry] {
        let today = calendar.startOfDay(for: now)
        var entries = [TaskEntry]()

        for task in tasks {
            let sessions = task.sessions.filter {
                !$0.isOpen && $0.day(in: calendar) == today
            }
            guard !sessions.isEmpty else { continue }

            let seconds = sessions.reduce(0) { $0 + $1.seconds }
            entries.append(TaskEntry(
                id: task.id,
                name: task.name,
                icon: task.icon,
                color: task.color,
                seconds: seconds
            ))
        }

        return entries.sorted {
            if $0.seconds == $1.seconds {
                return $0.name.localizedStandardCompare($1.name) == .orderedAscending
            }
            return $0.seconds > $1.seconds
        }
    }

    /// The midnight that ends the day containing `date`, when "today" moves on
    /// and the timeline needs rebuilding.
    ///
    /// Adds a calendar day rather than 24 hours: on a daylight-saving change
    /// the day is 23 or 25 hours long, and a fixed 24 hours lands on the
    /// wrong side of midnight.
    static func nextMidnight(after date: Date, calendar: Calendar = .current) -> Date? {
        calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: date))
    }

    func makeTodayEntry(now: Date = .now) -> TodayEntry {
        TodayEntry(date: now, tasks: Self.finishedTasks(in: store.tasks(), containing: now))
    }
}
