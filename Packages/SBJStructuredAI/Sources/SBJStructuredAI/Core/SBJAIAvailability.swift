import Foundation
import SBJStructure
#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS)
import FoundationModels
#endif

/// Model selection on SDKs and architectures supporting the native backend.
#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
public enum SBJAIModel {
    case noAI
    case system
    case privateCloudCompute
    case url(URL)
    case injectedModel(NativeModel)

    public var enabled: Bool {
        switch self {
		case .noAI:
			return false
		case .system:
			return true
		case .privateCloudCompute:
			return true
		case .url(_):
			return true
		case .injectedModel(_):
			return true
		}
    }

    /// Keeps OS 27-only types out of the enum's stored layout on older runtimes.
    public struct NativeModel {
        let instance: Any
        let availability: @MainActor () -> SBJAssistantState

        fileprivate init(instance: Any, availability: @escaping @MainActor () -> SBJAssistantState) {
            self.instance = instance
            self.availability = availability
        }
    }

    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    public static func model(_ instance: any LanguageModel, availability: @escaping @MainActor () -> SBJAssistantState = { .ready }) -> Self {
        .injectedModel(NativeModel(instance: instance, availability: availability))
    }
}
#else
/// Model selection on platforms without the native backend.
public enum SBJAIModel {
    case noAI

    public var enabled: Bool { false }
}
#endif

@MainActor
public enum SBJAIAvailability {
	public static var isVisible: Bool { state.isVisible }

    /// Runtime support, independent of the selected model's availability.
    public static var supportsBackend: Bool {
        #if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
        if #available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *) { return true }
        #endif
        return false
    }

	/// Create an assistant for a supported SDK/runtime without exposing its concrete type.
	/// Disabled or preparing Apple Intelligence is still a valid presentation state.
	/// Returns nil when the native backend cannot run on this OS/architecture.
	/// Construction does not load a model, read the snapshot, or start a conversation.
	public static func makeAssistant<Root>(
		snapshot: @escaping @MainActor () -> SBJAssistantDocument<Root>?,
		persist: (@MainActor (Root, String, Int, @escaping @MainActor (Result<Void, Error>) -> Void) -> Void)? = nil,
		domainInstructions: String,
        documentName: String = "document",
        traversalOptions: SBJTraversalOptions = .all,
        structuralEncoding: any SBJStructuralEncoding = SBJJSONSchemaStructuralEncoding(),
		diagnostic: (@MainActor (SBJAssistantDiagnostic, UUID, Int) -> Void)? = nil,
		displayError: @escaping @MainActor (String) -> String = { $0 }
	) -> (any SBJAssistantCoordinating & SBJAssistantPresenting)? {
		#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
		if #available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *) {
			return SBJAIAssistantCoordinator(context: .init(
				snapshot: snapshot, persist: persist, domainInstructions: domainInstructions, documentName: documentName, model: SystemLanguageModel.default, modelIsPrepared: false, modelAvailability: { .ready }, traversalOptions: traversalOptions, structuralEncoding: structuralEncoding,
				diagnostic: diagnostic, displayError: displayError
			))
		}
		#endif
		return nil
	}

	public static func makeAssistant<Root>(
		snapshot: @escaping @MainActor () -> SBJAssistantDocument<Root>?,
		persist: (@MainActor (Root, String, Int, @escaping @MainActor (Result<Void, Error>) -> Void) -> Void)? = nil,
		domainInstructions: String,
        documentName: String = "document",
        model: SBJAIModel,
        traversalOptions: SBJTraversalOptions = .all,
        structuralEncoding: any SBJStructuralEncoding = SBJJSONSchemaStructuralEncoding(),
		diagnostic: (@MainActor (SBJAssistantDiagnostic, UUID, Int) -> Void)? = nil,
		displayError: @escaping @MainActor (String) -> String = { $0 }
	) async throws -> (any SBJAssistantCoordinating & SBJAssistantPresenting)? {
        #if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
        if #available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *) {
            guard let (instance, availability) = try await model.resolve() else { return nil }
            try Task.checkCancellation()
            return SBJAIAssistantCoordinator(context: .init(
                snapshot: snapshot, persist: persist, domainInstructions: domainInstructions, documentName: documentName,
                model: instance, modelIsPrepared: true, modelAvailability: availability, traversalOptions: traversalOptions, structuralEncoding: structuralEncoding,
                diagnostic: diagnostic, displayError: displayError
            ))
        }
		#endif
        return nil
	}

	public static var state: SBJAssistantState {
        #if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
        if #available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *) {
            return state(for: .system)
        }
        #endif
        return .unsupported
    }

    public static func isVisible(for model: SBJAIModel) -> Bool { state(for: model).isVisible }

    public static func state(for model: SBJAIModel) -> SBJAssistantState {
		#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
		if #available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *) {
            switch model {
            case .noAI: return .unsupported
            case .system: return SystemLanguageModel.default.assistantState(fallback: { .unknown })
            case .privateCloudCompute: return PrivateCloudComputeLanguageModel().assistantState(fallback: { .unknown })
            case .url: return .unknown // No loader linked yet.
            case .injectedModel(let native):
                guard let instance = native.instance as? any LanguageModel else { return .unsupported }
                return instance.assistantState(fallback: native.availability)
            }
        }
        #endif
        return .unsupported
    }

	/// Provider-specific guidance is owned by the Apple adapter, not the views.
	public static func message(for state: SBJAssistantState) -> String? {
		switch state {
		case .disabled:
			"Enable Apple Intelligence in Settings (System Settings on Mac) to use the Assistant."
		case .preparing:
			"The language model is not ready. It may be downloading or updating. The Assistant will become available when the model is ready."
		default:
			nil
		}
	}

	#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS)
	@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
	public static func classify(_ availability: SystemLanguageModel.Availability) -> SBJAssistantState {
		switch availability {
		case .available: return .ready
		case .unavailable(let reason):
			switch reason {
			case .deviceNotEligible: return .unsupported
			case .appleIntelligenceNotEnabled: return .disabled
			case .modelNotReady: return .preparing
			@unknown default: return .unknown
			}
		@unknown default: return .unknown
		}
	}
	#endif
}
