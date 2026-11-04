import Foundation
@testable import studytime

extension TaskList {

    /// A list over the real `TasksStoreDefault` encoding, backed by a key-value
    /// store the test controls, so tests can relaunch over the same storage or
    /// seed it with raw JSON. Gets its own notification center by default, so
    /// it never reaches the app's widget observer; pass one to watch it.
    convenience init(
        store: KeyValueStore,
        notifications: NotificationCenter = NotificationCenter(),
        now: @escaping () -> Date = Date.init
    ) {
        self.init(
            store: TasksStoreDefault(store: store),
            notifications: notifications,
            now: now
        )
    }
}
