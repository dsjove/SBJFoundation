#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import FoundationModels
import SBJStructure
@testable import SBJStructuredAI

// Convenience construction exists only in the test target. Exact result tests opt into the expanded encoder.
@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
func testToolContext(_ snapshot: SBJSemanticReadSnapshot, isCurrent: @escaping @MainActor @Sendable () -> Bool = { true }, encoding: any SBJStructuralEncoding = SBJExpandedKeyPathEncoding()) -> SBJAIToolContext {
    .init(snapshot: snapshot, isCurrent: isCurrent, model: SystemLanguageModel.default, structuralEncoding: encoding, trace: SBJAIToolTrace())
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
extension SBJAIAssistantCoordinator {
    convenience init(
        snapshot: @escaping @MainActor () -> SBJAssistantDocument<Root>?,
        persist: SBJAssistantTransaction<Root>.Persist? = nil,
        domainInstructions: String,
        structuralEncoding: any SBJStructuralEncoding = SBJJSONSchemaStructuralEncoding()
    ) {
        self.init(context: .init(snapshot: snapshot, persist: persist, domainInstructions: domainInstructions, documentName: "document",
                                 model: SystemLanguageModel.default, modelIsPrepared: false, modelAvailability: { .ready }, traversalOptions: .all,
                                 structuralEncoding: structuralEncoding, diagnostic: nil, displayError: { $0 }))
    }
}
#endif
