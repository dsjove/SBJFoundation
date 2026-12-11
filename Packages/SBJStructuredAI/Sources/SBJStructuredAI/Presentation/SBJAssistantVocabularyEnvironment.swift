import SwiftUI

private struct SBJAssistantVocabularyKey: EnvironmentKey {
    static let defaultValue = SBJAssistantVocabulary()
}

extension EnvironmentValues {
    var assistantVocabulary: SBJAssistantVocabulary {
        get { self[SBJAssistantVocabularyKey.self] }
        set { self[SBJAssistantVocabularyKey.self] = newValue }
    }
}

public extension View {
    /// Supplies localized terminology to assistant views and their accessibility metadata.
    func assistantVocabulary(_ vocabulary: SBJAssistantVocabulary) -> some View {
        environment(\.assistantVocabulary, vocabulary)
    }
}
