import Foundation
#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import FoundationModels
#endif

/// Select a language model or a complete external provider independently of document access.
/// A selection can be expressed on every platform; availability is checked separately.
public enum SBJLanguageModelSelection {
    case noAI
    case system
    case privateCloudCompute
    /// Reserved for a resource loader. Currently fails explicitly when selected.
    case url(URL)
    /// A provider-neutral adapter implementing the shared assistant contracts.
    case backend(any SBJAIBackend)

    /// Whether AI was requested, not whether the selected provider is available.
    public var enabled: Bool {
        if case .noAI = self { return false }
        return true
    }

    #if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
    case injectedModel(NativeModel)

    /// Opaque storage for OS 27-only native language models on earlier deployment targets.
    public struct NativeModel {
        let instance: Any
        let availability: @MainActor () -> SBJAssistantState

        fileprivate init(instance: Any, availability: @escaping @MainActor () -> SBJAssistantState) {
            self.instance = instance
            self.availability = availability
        }
    }

    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    public static func native(_ languageModel: any LanguageModel,
                              availability: @escaping @MainActor () -> SBJAssistantState = { .ready }) -> Self {
        .injectedModel(NativeModel(instance: languageModel, availability: availability))
    }
    #endif
}
