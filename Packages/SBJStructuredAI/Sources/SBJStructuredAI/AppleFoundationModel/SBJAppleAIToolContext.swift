#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import FoundationModels

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
extension SBJAIToolContext {
    init(snapshot: SBJSemanticReadSnapshot, isCurrent: @escaping @MainActor @Sendable () -> Bool,
         model: any LanguageModel, structuralEncoding: any SBJStructuralEncoding, trace: SBJAIToolTrace) {
        self.init(snapshot: snapshot, semanticMatching: SBJAIHybridSemanticMatching.standard, isCurrent: isCurrent, structuralEncoding: structuralEncoding, trace: trace,
                  tokenCount: { try await model.tokenCount(for: $0) },
                  contextCapacity: { try await model.contextCapacity() })
    }
}
#endif
