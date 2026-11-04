import Foundation
import Testing
@testable import studytime

struct TodayWidgetCenterTests {

    let notifications = NotificationCenter()
    let reloads = Reloads()

    /// Records every kind the center asks WidgetKit to reload.
    final class Reloads {
        var kinds: [String] = []
    }

    func makeCenter() -> TodayWidgetCenter {
        TodayWidgetCenter(notifications: notifications) { [reloads] in reloads.kinds.append($0) }
    }

    @Test func nothingReloadsBeforeActivation() {
        let center = makeCenter()

        notifications.post(name: .tasksDidChange)

        #expect(reloads.kinds.isEmpty)
        withExtendedLifetime(center) {}
    }

    @Test func aChangeReloadsTheTodayWidget() {
        let center = makeCenter()
        center.activate()

        notifications.post(name: .tasksDidChange)

        #expect(reloads.kinds == [TodayWidgetCenter.widgetKind])
        withExtendedLifetime(center) {}
    }

    /// The kind the app reloads must be the one the widget registers — a
    /// mismatch silently reloads nothing.
    @Test func theReloadedKindIsTheWidgetsKind() {
        #expect(TodayWidgetCenter.widgetKind == "TodaySessions")
    }

    @Test func activatingTwiceStillReloadsOncePerChange() {
        let center = makeCenter()
        center.activate()
        center.activate()

        notifications.post(name: .tasksDidChange)

        #expect(reloads.kinds.count == 1)
        withExtendedLifetime(center) {}
    }

    @Test func otherNotificationsReloadNothing() {
        let center = makeCenter()
        center.activate()

        notifications.post(name: Notification.Name("SomethingElse"))

        #expect(reloads.kinds.isEmpty)
        withExtendedLifetime(center) {}
    }

    @Test func aReleasedCenterStopsObserving() {
        var center: TodayWidgetCenter? = makeCenter()
        center?.activate()
        center = nil

        notifications.post(name: .tasksDidChange)

        #expect(reloads.kinds.isEmpty)
    }

    /// End to end: an edit in the task list reaches WidgetKit.
    @Test func anEditInTheTaskListReloadsTheWidget() {
        let center = makeCenter()
        center.activate()
        let tasks = TaskList(store: InMemoryKeyValueStore(), notifications: notifications)

        tasks.add(named: "Maths")

        #expect(reloads.kinds == [TodayWidgetCenter.widgetKind])
        withExtendedLifetime(center) {}
    }
}
