import Foundation

/// Settings that leave no file behind and that no other test can see. Only covers `Bool`, the one type the
/// app stores.
final class InMemorySettings: UserDefaults {
    private var registeredValues: [String: Any] = [:]
    private var values: [String: Any] = [:]

    init() {
        super.init(suiteName: nil)!
    }

    override func register(defaults registrationDictionary: [String: Any]) {
        registeredValues.merge(registrationDictionary) { _, new in new }
    }

    override func object(forKey defaultName: String) -> Any? {
        values[defaultName] ?? registeredValues[defaultName]
    }

    override func bool(forKey defaultName: String) -> Bool {
        object(forKey: defaultName) as? Bool ?? false
    }

    override func set(_ value: Bool, forKey defaultName: String) {
        values[defaultName] = value
    }
}
