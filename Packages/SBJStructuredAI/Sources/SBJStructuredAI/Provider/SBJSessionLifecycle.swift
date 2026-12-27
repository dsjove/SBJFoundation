import Foundation

/// Compatibility is independent of live document revision. The model/provider
/// is fixed by the owning model lifecycle; catalog identity is supplied explicitly.
struct SBJSessionIdentity: Equatable {
	let configuration: SBJAIProviderSessionConfiguration
	let capabilities: SBJAIInstructions.Capabilities
	let catalogNamespace: String?
	let initialContextIdentity: String?
}

/// Apple's SDK 27 historyTransform supplies a per-profile projected view
/// of history without permanently changing the transcript; onResponse and
/// @SessionProperty history can also update retained history. Native changes
/// to instructions/tools or old transcript entries may invalidate KV caches
/// and change model behavior. Retain native history during normal reuse;
/// reset only after actual context exhaustion for a safe retry. Retain
/// revision and capability checks independently of all transcript management.
/// https://developer.apple.com/documentation/foundationmodels/optimizing-key-value-caching-in-language-model-sessions
@MainActor
final class SBJSessionLifecycle {
	private let model: SBJModelLifecycle
	private var session: (any SBJAIProviderSession)?
	private var identity: SBJSessionIdentity?
	private var operation: UUID?
	private(set) var completedExchanges = 0
	private(set) var needsHistoryRestoration = false

	func restrictToolsToSynthesis() {
		guard operation != nil else { return }
		session?.restrictToolsToSynthesis()
	}

	init(model: SBJModelLifecycle) { self.model = model }

	func respond(
		to input: SBJAIModelInput,
		identity requested: SBJSessionIdentity,
		history: [SBJAIModelInput.Message],
		observe: @MainActor (SBJAIModelInput, Bool) -> Void,
		observeProvider: @escaping @MainActor (SBJAIProviderObservation) -> Void
	) async throws -> SBJAIModelOutput {
		try await respond(to: input, identity: requested, history: history, observe: observe,
						  observeProvider: observeProvider, observeLifecycle: { _ in },
						  executeTool: { _ in throw SBJAIError.unsupportedModelInput })
	}

	func requiresHistoryRestoration(for requested: SBJSessionIdentity) -> Bool { session == nil || identity != requested || needsHistoryRestoration }

	func contextTokens(matching requested: SBJSessionIdentity) async throws -> Int? {
		guard identity == requested, let session else { return nil }
		return try await session.contextTokens()
	}

	func respond(
		to input: SBJAIModelInput,
		identity requested: SBJSessionIdentity,
		history: [SBJAIModelInput.Message],
		observe: @MainActor (SBJAIModelInput, Bool) -> Void,
		observeProvider: @escaping @MainActor (SBJAIProviderObservation) -> Void,
		observeLifecycle: @MainActor (String) -> Void,
		executeTool: @escaping SBJAIExecuteTool
	) async throws -> SBJAIModelOutput {
		guard operation == nil else { throw SBJAIError.operationInProgress }
		let id = UUID()
		operation = id
		defer { if operation == id { operation = nil } }
		var stage = "session acquisition"
		do {
			let current: any SBJAIProviderSession
			let restoresHistory: Bool
			if let session, identity == requested {
				current = session
				restoresHistory = needsHistoryRestoration
			} else {
				session = nil
				identity = nil
				completedExchanges = 0
				needsHistoryRestoration = false
				observeProvider(.progress(.preparingSession))
				stage = "session creation"
				observeLifecycle("Creating provider session.")
				current = try await model.makeSession(configuration: requested.configuration)
				try checkCurrent(id)
				stage = "session prewarm"
				observeLifecycle("Provider session created; prewarming.")
				try await current.prewarm()
				try checkCurrent(id)
				observeLifecycle("Provider session ready for inference.")
				session = current
				identity = requested
				restoresHistory = true
			}
			stage = "model availability"
			guard model.availability == .ready else {
				throw SBJAIError.modelUnavailable(model.availability)
			}
			let delivered = restoresHistory ? SBJAIModelInput(messages: history + input.messages) : input
			stage = "provider inference"
			observeProvider(.progress(.thinking))
			observe(delivered, restoresHistory)
			let output = try await current.respond(to: delivered, observe: observeProvider, executeTool: executeTool)
			try checkCurrent(id)
			needsHistoryRestoration = false
			completedExchanges += 1
			return output
		} catch {
			if operation == id {
				observeLifecycle("Failure during \(stage): \(String(reflecting: error))")
				// Only read-only inference can reuse native rollback and clear history.
				// Cancellation, other failures and effect-capable turns fail closed.
				if stage == "provider inference", error as? SBJAIError == .contextLimit,
				   !Task.isCancelled, requested.capabilities.intersection([.mutations, .commands]).isEmpty,
				   let session, session.resetHistoryAfterContextLimit() {
					needsHistoryRestoration = true
					completedExchanges = 0
					observeLifecycle("Reset idle native history after context exhaustion.")
				} else {
					invalidate()
				}
			}
			throw error
		}
	}

	func invalidate() {
		operation = nil
		needsHistoryRestoration = false
		completedExchanges = 0
		session = nil
		identity = nil
	}

	private func checkCurrent(_ id: UUID) throws {
		try Task.checkCancellation()
		guard operation == id else { throw CancellationError() }
	}
}
