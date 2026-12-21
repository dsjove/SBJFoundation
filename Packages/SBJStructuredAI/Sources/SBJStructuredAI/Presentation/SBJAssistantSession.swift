import Foundation
import Observation

/// Retained by the consumer across presentations. Acquires an application-owned
/// assistant independently of preparing its inference resources.
@MainActor
@Observable
public final class SBJAssistantSession<Root> {
    public typealias Acquire = @MainActor () async throws -> SBJAssistant<Root>?

    public enum State {
        case idle
        case acquiring
        case unsupported
        case failed(String)
        case acquired(SBJAssistantViewModel<Root>)
    }

    public private(set) var state: State = .idle
    public var viewModel: SBJAssistantViewModel<Root>? {
        if case .acquired(let manager) = state { return manager }
        return nil
    }

    @ObservationIgnored private var acquisition: Task<Void, Never>?
    @ObservationIgnored private var prewarming: Task<Void, Never>?
    @ObservationIgnored private var prewarmRequested = false
    private let options: SBJAssistantViewOptions
    public let vocabulary: SBJAssistantVocabulary
    @ObservationIgnored private let speechInput: (any SBJSpeechInput)?
    @ObservationIgnored private let speechOutput: (any SBJSpeechOutput)?
    @ObservationIgnored private let displayError: @MainActor (String) -> String

    public init(options: SBJAssistantViewOptions = .init(), vocabulary: SBJAssistantVocabulary = .init(),
                speechInput: (any SBJSpeechInput)? = nil, speechOutput: (any SBJSpeechOutput)? = nil,
                displayError: @escaping @MainActor (String) -> String = { $0 }) {
        self.options = options
        self.vocabulary = vocabulary
        self.speechInput = speechInput
        self.speechOutput = speechOutput
        self.displayError = displayError
    }

    deinit {
        acquisition?.cancel()
        prewarming?.cancel()
    }

    /// Idempotent across view reconstruction and concurrent prewarming requests.
    /// A nil result denotes unsupported acquisition, not a reason to repeat it.
    public func acquire(_ factory: @escaping Acquire) {
        guard case .idle = state else { return }
        state = .acquiring
        acquisition = Task { @MainActor [weak self] in
            defer { self?.acquisition = nil }
            do {
                let assistant = try await factory()
                try Task.checkCancellation()
                guard let self else { return }
                if let assistant {
                    self.state = .acquired(.init(assistant: assistant, options: self.options,
                                                 vocabulary: self.vocabulary, speechInput: self.speechInput,
                                                 speechOutput: self.speechOutput, displayError: self.displayError))
                } else {
                    self.state = .unsupported
                }
            } catch {
                if Task.isCancelled { self?.state = .idle }
                else { self?.state = .failed(error.localizedDescription) }
            }
        }
    }

    /// Retry acquisition only; never discard a successfully acquired conversation.
    public func retry(_ factory: @escaping Acquire) {
        guard case .failed = state else { return }
        state = .idle
        acquire(factory)
    }

    /// Prewarm without presenting a view or reading host content. Acquisition is
    /// shared with the presentation; preparation failure retains the manager.
    public func prewarm(_ factory: @escaping Acquire) {
        acquire(factory)
        prewarmRequested = true
        guard prewarming == nil else { return }
        let pending = acquisition
        prewarming = Task { @MainActor [weak self] in
            defer { self?.prewarming = nil }
            await pending?.value
            while !Task.isCancelled, self?.prewarmRequested == true {
                self?.prewarmRequested = false
                guard let manager = self?.viewModel, !manager.preparationFailed else { return }
                await manager.prepare()
            }
        }
    }

	/// Report a host failure without exposing the presentation manager.
	/// Returns false if no conversation has been acquired; the host retains
	/// responsibility for reporting the failure in that case.
	@discardableResult
	public func appendError(_ error: Error) -> Bool {
		guard let manager = viewModel else { return false }
		manager.assistant.appendError(error)
		return true
	}

    public func synchronize() {
        prewarmRequested = false
        viewModel?.synchronize()
    }

    /// Abandon in-flight conversation/presentation work, not the acquired model.
    public func stop() {
        prewarmRequested = false
        viewModel?.stop()
    }
}
