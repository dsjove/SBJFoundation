import SBJStructuredSemantics
import SBJStructure
import Foundation
#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import FoundationModels
#endif

/// Provider selection is expressible even on platforms without native inference.
public enum SBJLanguageModel {
	case none
	case system
	case privateCloudCompute
	case provider(any SBJAIProvider)

	#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
	case injected(NativeModel)

	/// Opaque storage avoids exposing an OS-27 type on earlier deployment targets.
	public struct NativeModel {
		let instance: Any
		let availability: @MainActor () -> SBJAIAvailability

		fileprivate init(instance: Any, availability: @escaping @MainActor () -> SBJAIAvailability) {
			self.instance = instance
			self.availability = availability
		}
	}

	@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
	public static func native(
		_ model: any LanguageModel,
		availability: @escaping @MainActor () -> SBJAIAvailability = { .ready }
	) -> Self {
		.injected(.init(instance: model, availability: availability))
	}
	#endif
}

public enum SBJAIAvailability: Sendable, Equatable {
	case unsupported
	case disabled
	case unavailable
	case ready
}

/// Scope of tools exposed during a conversation, intersected with host authority.
public enum SBJAIToolScope: Sendable, Equatable {
	case resolution, readOnly, full
}

/// Initial disclosure of static declarations only. Runtime data is always requested on demand.
package enum SBJAIInitialSchema: Sendable, Equatable {
	/// Static application terminology in session instructions; no declaration IDs or runtime values.
	case dataDefinition
	case discovery
	/// Declaration depth, with immediate root declarations at depth 1. Must be positive.
	case outline(depth: Int)
	/// Complete declaration topology with abbreviated structural metadata.
	case catalog
	/// Complete static structural metadata, subject to the independent nomenclature policy.
	case complete
	/// Select a coherent projection within provider resources and dialog needs.
	case automatic
}

/// Initial nomenclature facets for an explicit structural disclosure.
/// Vocabulary disclosure has its own associated projection options.
public enum SBJAINomenclatureDisclosure: Sendable, Equatable {
	case onDemand
	/// Declared titles and aliases.
	case essential
	/// All declared nomenclature.
	case complete
	/// Prioritize titles and aliases; adapt supplementary detail to the model and resources.
	case automatic
}

/// Immutable policy; changing it requires constructing another assistant.
public struct SBJAIConfiguration {
	public let model: SBJLanguageModel
	public let isEnabled: Bool
	/// Prepare the compatible inference session with the model before the first prompt.
	public let prewarmsSession: Bool
	/// Whether the provider generates provisional response snapshots.
	public let streamsResponses: Bool
	/// Include provider-disclosed tool metadata in the technical audit.
	public let recordsToolMetadata: Bool
	public let toolScope: SBJAIToolScope
	/// Exploration order for semantic resolution. It affects bounded discovery
	/// and tie order, not match weights, address validation or authority.
	public let traversalOrder: SBJTraversalOrder
	/// Initial domain disclosure is a selectable policy, not a framework requirement.
	public let knowledgeIntegration: SBJAIKnowledgeIntegration
	public let domainInstructions: String
	/// Permits general conversation in addition to application-focused dialogue.
	public let enablesNaturalConversation: Bool
	public let verbosity: SBJAIVerbosity
	/// Minimum tokens reserved after registration and prompt for automatic vocabulary admission.
	/// The response reserve remains a lower bound.
	let automaticVocabularyReserveTokens: Int
	/// Tokens reserved for a response during admission, reuse, history and evidence budgeting.
	let responseReserveTokens: Int
	let resourceLimits: SBJAIResourceLimits

	public init(
		model: SBJLanguageModel = .system,
		isEnabled: Bool = true,
		prewarmsSession: Bool = false,
		streamsResponses: Bool = false,
		recordsToolMetadata: Bool = false,
		knowledgeIntegration: SBJAIKnowledgeIntegration = .init(),
		domainInstructions: String = "",
		enablesNaturalConversation: Bool = true,
		verbosity: SBJAIVerbosity = .concise,
		toolScope: SBJAIToolScope = .resolution,
		traversalOrder: SBJTraversalOrder = .ownershipFirst
	) {
		self.init(model: model, isEnabled: isEnabled, prewarmsSession: prewarmsSession, streamsResponses: streamsResponses, recordsToolMetadata: recordsToolMetadata, knowledgeIntegration: knowledgeIntegration, domainInstructions: domainInstructions, enablesNaturalConversation: enablesNaturalConversation, verbosity: verbosity, toolScope: toolScope, traversalOrder: traversalOrder, automaticVocabularyReserveTokens: 384, responseReserveTokens: 128, resourceLimits: .init())
	}

	init(
		model: SBJLanguageModel = .system,
		isEnabled: Bool = true,
		prewarmsSession: Bool = false,
		streamsResponses: Bool = false,
		recordsToolMetadata: Bool = false,
		knowledgeIntegration: SBJAIKnowledgeIntegration = .init(),
		domainInstructions: String = "",
		enablesNaturalConversation: Bool = true,
		verbosity: SBJAIVerbosity = .concise,
		toolScope: SBJAIToolScope = .resolution,
		traversalOrder: SBJTraversalOrder,
		automaticVocabularyReserveTokens: Int = 384,
		responseReserveTokens: Int = 128,
		resourceLimits: SBJAIResourceLimits
	) {
		self.toolScope = toolScope
		self.traversalOrder = traversalOrder
		self.model = model
		self.isEnabled = isEnabled
		self.prewarmsSession = prewarmsSession
		self.streamsResponses = streamsResponses
		self.recordsToolMetadata = recordsToolMetadata
		self.knowledgeIntegration = knowledgeIntegration
		self.domainInstructions = domainInstructions
		self.enablesNaturalConversation = enablesNaturalConversation
		self.verbosity = verbosity
		self.automaticVocabularyReserveTokens = max(0, automaticVocabularyReserveTokens)
		self.responseReserveTokens = max(0, responseReserveTokens)
		self.resourceLimits = resourceLimits
	}
}

public enum SBJAIVerbosity: Sendable {
	case concise
	case standard
	case detailed
}

public enum SBJAIError: Error, Equatable {
	case modelUnavailable(SBJAIAvailability)
	case operationInProgress
	case unsupportedModelInput
	case unexpectedModelOutput
	case missingInstructions
	case contextLimit
	case communicationLimit
	case turnTimeout
	case executionEvidenceLimit
}

extension SBJAIError: LocalizedError {
	public var errorDescription: String? {
		switch self {
		case .contextLimit: "The model context cannot accommodate the request and required structural information. Try a smaller request or reset the conversation."
		case .executionEvidenceLimit: "An operation returned an authoritative receipt, but the model could not accept its evidence. Inspect the execution audit before issuing another request."
		case .turnTimeout: "The assistant timed out waiting for inference. The session was invalidated."
		case .communicationLimit: "Structural communication reached its exchange or resource limit. Try a more focused request."
		case .unsupportedModelInput: "The selected provider cannot accept this model input."
		case .unexpectedModelOutput: "The provider returned an invalid or unexpected response."
		case .missingInstructions: "Session instructions are missing."
		case .modelUnavailable(let availability): "The model is not available (\(availability))."
		case .operationInProgress: "An assistant operation is already in progress."
		}
	}
}
