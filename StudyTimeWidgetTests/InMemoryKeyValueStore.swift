import Foundation

/// The widget tests' own in-memory store. The app tests have one too, but it
/// imports the app module, which this target must not: it compiles the
/// widget's sources itself, and the shared types would then exist twice.
final class InMemoryKeyValueStore: KeyValueStore {
    private var storage: [String: Any] = [:]

    func object(forKey key: String) -> Any? {
        storage[key]
    }

    func set(_ value: Any?, forKey key: String) {
        if let value {
            storage[key] = value
        } else {
            storage.removeValue(forKey: key)
        }
    }

    func removeObject(forKey key: String) {
        storage.removeValue(forKey: key)
    }
}
