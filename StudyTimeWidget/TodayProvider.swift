//
//  TodayProvider.swift
//  StudyTimeWidgetExtension
//
//  Created by Sergio Baró on 04/11/2026.
//

import WidgetKit
import Foundation

struct TodayEntry: TimelineEntry {

    let date: Date
    let sessions: [RecordedSession]
    let totalSeconds: Int

    init(date: Date, sessions: [RecordedSession] = []) {
        self.date = date
        self.sessions = sessions
        self.totalSeconds = sessions.reduce(0) {
            $0 + $1.session.seconds
        }
    }

    static var placeholder: TodayEntry {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)

        let maths = UUID()
        let chemistry = UUID()
        let french = UUID()

        func session(
            _ taskID: UUID, _ name: String, _ icon: TaskIcon, _ color: TaskColor,
            at hour: Int, _ minute: Int,
            studied studiedMinutes: Int, spanning spanMinutes: Int? = nil
        ) -> RecordedSession {
            let start = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: today) ?? today
            let span = spanMinutes ?? studiedMinutes
            return RecordedSession(
                taskID: taskID,
                taskName: name,
                taskIcon: icon,
                taskColor: color,
                session: StudySession(
                    startedAt: start,
                    endedAt: start.addingTimeInterval(TimeInterval(span * 60)),
                    seconds: studiedMinutes * 60
                )
            )
        }

        return TodayEntry(
            date: today,
            sessions: [
                session(maths, "Maths", .function, .blue, at: 16, 10, studied: 40),
                session(french, "French", .translate, .green, at: 14, 30, studied: 25),
                session(chemistry, "Chemistry", .flask, .orange, at: 11, 0, studied: 50, spanning: 65),
                session(maths, "Maths", .function, .blue, at: 9, 15, studied: 45),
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
        let reloadAfter = SessionHistory.nextMidnight(after: now) ?? now.addingTimeInterval(60 * 60)
        let timeline = Timeline(entries: [makeTodayEntry(now: now)], policy: .after(reloadAfter))
        completion(timeline)
    }
}

private extension TodayProvider {

    func makeTodayEntry(now: Date = .now) -> TodayEntry {
        guard let today = SessionHistory.finishedDay(in: store.tasks(), containing: now)
        else { return .init(date: now) }

        return TodayEntry(date: today.date, sessions: today.sessions)
    }
}
