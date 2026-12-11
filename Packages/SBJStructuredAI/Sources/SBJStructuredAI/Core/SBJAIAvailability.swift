import Foundation
import SBJStructure
#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import FoundationModels
#endif

/// Provider availability and the single public assistant construction boundary.
@MainActor
public enum SBJAIAvailability {
    public static var isVisible: Bool { state.isVisible }
    public static var state: SBJAssistantState { state(for: .system) }

    /// OS/SDK/architecture support for the Apple adapter, not provider readiness.
    public static var supportsNativeBackend: Bool {
        #if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
        if #available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *) { return true }
        #endif
        return false
    }

    /// Construction never reads the document or starts a conversation. System and
    /// external providers prepare lazily; other native selections prepare before return.
    /// Disabled selections and unsupported runtimes return nil; preparation can throw.
    public static func makeAssistant<Root>(
        snapshot: @escaping @MainActor () -> SBJAssistantDocument<Root>?,
        persist: SBJAIPersistence<Root>? = nil,
        configuration: SBJAIConfiguration,
        callbacks: SBJAICallbacks = .init(),
        commands: SBJAICommandExecution? = nil
    ) async throws -> (any SBJAssistant)? {
        guard configuration.isEnabled, let prepared = try await resolve(configuration.languageModel) else { return nil }
        try Task.checkCancellation()
        return SBJAIAssistantCoordinator(context: .init(
            snapshot: snapshot, persist: persist, configuration: configuration,
            backend: prepared.backend, modelIsPrepared: prepared.isPrepared, callbacks: callbacks, commands: commands
        ))
    }

    private static func resolve(_ selection: SBJLanguageModelSelection) async throws -> (backend: any SBJAIBackend, isPrepared: Bool)? {
        if case .backend(let backend) = selection { return (backend, false) }
        #if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
        if #available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *) {
            if case .system = selection {
                return (SBJAppleAIBackend(model: SystemLanguageModel.default, availability: { .ready }), false)
            }
            guard let (instance, availability) = try await selection.resolve() else { return nil }
            return (SBJAppleAIBackend(model: instance, availability: availability), true)
        }
        #endif
        return nil
    }

    /// Host policy is evaluated before provider capability or readiness.
    public static func state(for configuration: SBJAIConfiguration) -> SBJAssistantState {
        configuration.isEnabled ? state(for: configuration.languageModel) : .unsupported
    }

    public static func isVisible(for configuration: SBJAIConfiguration) -> Bool { state(for: configuration).isVisible }

    public static func isVisible(for selection: SBJLanguageModelSelection) -> Bool { state(for: selection).isVisible }

    public static func state(for selection: SBJLanguageModelSelection) -> SBJAssistantState {
        if case .backend(let backend) = selection { return backend.availabilityState }
        #if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
        if #available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *) {
            switch selection {
            case .noAI: return .unsupported
            case .system: return SystemLanguageModel.default.assistantState(fallback: { .unknown })
            case .privateCloudCompute: return PrivateCloudComputeLanguageModel().assistantState(fallback: { .unknown })
            case .url: return .unknown
            case .backend(let backend): return backend.availabilityState
            case .injectedModel(let native):
                guard let instance = native.instance as? any LanguageModel else { return .unsupported }
                return instance.assistantState(fallback: native.availability)
            }
        }
        #endif
        return .unsupported
    }

	/// Provider-specific guidance is owned by the Apple adapter, not the views.
	static func message(for state: SBJAssistantState) -> String? {
		switch state {
		case .disabled:
			"Enable Apple Intelligence in Settings (System Settings on Mac) to use the Assistant."
		case .preparing:
			"The language model is not ready. It may be downloading or updating. The Assistant will become available when the model is ready."
		default:
			nil
		}
	}

	#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
	@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
	static func classify(_ availability: SystemLanguageModel.Availability) -> SBJAssistantState {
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
