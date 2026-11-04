import Foundation

protocol KeyValueStore: AnyObject {
    
    func object(forKey key: String) -> Any?
    /// Passing `nil` removes the key.
    func set(_ value: Any?, forKey key: String)
    func removeObject(forKey key: String)
}

/// The real store, over `UserDefaults`.
///
/// A wrapper rather than a conformance on `UserDefaults` itself, which
/// already has `string(forKey:)` and `data(forKey:)` with looser rules (a
/// stored number reads back as a string). With a conformance, the same call
/// would follow different rules depending on whether the compiler saw a
/// `UserDefaults` or a `KeyValueStore`; here only the protocol's exist.
final class UserDefaultsStore: KeyValueStore {

    /// The app's own defaults, for settings only the app reads.
    static let standard = UserDefaultsStore(.standard)

    /// The App Group's defaults, shared with the widget.
    static let shared = UserDefaultsStore(UserDefaults(suiteName: "group.sbs.studytime")!)

    private let defaults: UserDefaults

    init(_ defaults: UserDefaults) {
        self.defaults = defaults
    }

    func object(forKey key: String) -> Any? {
        defaults.object(forKey: key)
    }

    func set(_ value: Any?, forKey key: String) {
        defaults.set(value, forKey: key)
    }

    func removeObject(forKey key: String) {
        defaults.removeObject(forKey: key)
    }
}

extension KeyValueStore {

    func data(forKey key: String) -> Data? {
        value(forKey: key)
    }

    func int(forKey key: String) -> Int? {
        value(forKey: key)
    }

    func string(forKey key: String) -> String? {
        value(forKey: key)
    }

    func value<Value>(forKey key: String) -> Value? {
        object(forKey: key) as? Value
    }
}
