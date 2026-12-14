import Foundation

/// Live evaluations are opt-in; ordinary tests never require inference.
struct SBJAITestEnvironment {
    private let values: [String: String]

    init(values: [String: String]) {
        self.values = values
    }

    static var current: Self {
        .init(values: ProcessInfo.processInfo.environment)
    }

    func isEnabled(_ key: String) -> Bool {
        values[key] == "1"
    }

    func value(for key: String) -> String? {
        guard let value = values[key], !value.isEmpty else { return nil }
        return value
    }
}
