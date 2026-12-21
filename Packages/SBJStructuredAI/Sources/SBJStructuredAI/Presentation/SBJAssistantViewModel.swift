import Foundation
import Observation

/// Presentation state and actions, independent of SwiftUI. Conversation state belongs to the assistant.
@MainActor
@Observable
public final class SBJAssistantViewModel<Root> {
    public let assistant: SBJAssistant<Root>
    public let options: SBJAssistantViewOptions
    public let vocabulary: SBJAssistantVocabulary
    @ObservationIgnored private let displayError: @MainActor (String) -> String
    public var draft = ""
    private var promptHistory = SBJAssistantPromptHistory()

    private var submittedPrompts: [String] { messages.filter { $0.role == .user }.map(\.text) }
    public var canRecallPreviousPrompt: Bool {
        canEdit && promptHistory.canPrevious(draft: draft, prompts: submittedPrompts)
    }
    public var canRecallNextPrompt: Bool {
        canEdit && promptHistory.canNext(draft: draft, prompts: submittedPrompts)
    }
    public func recallPreviousPrompt() {
        guard canRecallPreviousPrompt else { return }
        let prompts = submittedPrompts
        let currentDraft = draft
        if let value = promptHistory.previous(draft: currentDraft, prompts: prompts) { draft = value }
    }
    public func recallNextPrompt() {
        guard canRecallNextPrompt else { return }
        let prompts = submittedPrompts
        let currentDraft = draft
        if let value = promptHistory.next(draft: currentDraft, prompts: prompts) { draft = value }
    }

    /// Search displayed completed messages without altering the conversation.
    public func matchingMessages(_ query: String) -> [SBJAssistantMessage] {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return messages }
        return messages.filter { displayText(for: $0).localizedStandardContains(query) }
    }
    private var submissionID: UUID?
    @ObservationIgnored private var submission: Task<Void, Never>?
    @ObservationIgnored private let speechInput: (any SBJSpeechInput)?
    @ObservationIgnored private let speechOutput: (any SBJSpeechOutput)?
    @ObservationIgnored private var recognition: Task<Void, Never>?
    @ObservationIgnored private var speech: Task<Void, Never>?
    private var recognitionID: UUID?
    public private(set) var dictationState: DictationState = .idle
    public var speaksResponses = false {
        didSet { if !speaksResponses { stopSpeaking() } }
    }
    public var feedback: [SBJAssistantFeedback] { assistant.feedback }
    public var diagnostics: SBJAssistantDiagnostics { assistant.diagnostics }
    private var sampledAvailability: SBJAIAvailability

    public init(assistant: SBJAssistant<Root>, options: SBJAssistantViewOptions = .init(),
                vocabulary: SBJAssistantVocabulary = .init(),
                speechInput: (any SBJSpeechInput)? = nil, speechOutput: (any SBJSpeechOutput)? = nil,
                displayError: @escaping @MainActor (String) -> String = { $0 }) {
        self.assistant = assistant
        self.options = options
        self.vocabulary = vocabulary
        self.displayError = displayError
        sampledAvailability = assistant.availability
        #if canImport(Speech) && canImport(AVFoundation) && (os(macOS) || os(iOS) || os(visionOS))
        self.speechInput = speechInput ?? (options.hasMicrophoneToggle ? SBJAppleSpeechInput() : nil)
        #else
        self.speechInput = speechInput
        #endif
        #if canImport(AVFoundation) && (os(macOS) || os(iOS) || os(visionOS))
        self.speechOutput = speechOutput ?? (options.hasSpeechToggle ? SBJAppleSpeechOutput() : nil)
        #else
        self.speechOutput = speechOutput
        #endif
    }

    public var messages: [SBJAssistantMessage] { assistant.messages }
    public var availability: SBJAIAvailability { sampledAvailability }
    public var activity: SBJAssistantActivity { assistant.activity }
    public var isResponding: Bool { submissionID != nil || activity == .communicating }
    public var provisionalText: String? { assistant.provisionalText }
    public var progressTitle: String {
        vocabulary.progress(assistant.progress).title
    }
    public var hasSpeechInput: Bool { speechInput != nil }
    public var hasSpeechOutput: Bool { speechOutput != nil }
    public enum DictationState: Sendable, Equatable { case idle, starting, recording, finishing }
    public enum PrimaryAction: Sendable, Equatable { case dictate, startingDictation, finishDictation, finishingDictation, send, stop }
    public var isListening: Bool { dictationState != .idle }
    private var hasDraft: Bool { !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    public var primaryAction: PrimaryAction {
        if isResponding { return .stop }
        switch dictationState {
        case .starting: return .startingDictation
        case .recording: return .finishDictation
        case .finishing: return .finishingDictation
        case .idle: break
        }
        return !hasDraft && options.hasMicrophoneToggle && hasSpeechInput ? .dictate : .send
    }
    public var canPerformPrimaryAction: Bool {
        switch primaryAction {
        case .stop, .finishDictation: true
        case .dictate: canListen
        case .send: canSend
        case .startingDictation, .finishingDictation: false
        }
    }
    public func performPrimaryAction() {
        guard canPerformPrimaryAction else { return }
        switch primaryAction {
        case .stop: stop()
        case .dictate: startDictation()
        case .finishDictation: finishDictation()
        case .send: send()
        case .startingDictation, .finishingDictation: break
        }
    }
    public var canListen: Bool { !preparationFailed && hasSpeechInput && !isListening && availability == .ready && activity == .idle && !isResponding }
    public var canEdit: Bool { availability == .ready && activity == .idle && !isResponding && !isListening && options.allowsTextInput }
    public var canSend: Bool { !preparationFailed && availability == .ready && activity == .idle && !isResponding && !isListening && (options.allowsTextInput || (options.hasMicrophoneToggle && hasSpeechInput)) && hasDraft }
    public var canReset: Bool { !messages.isEmpty || !draft.isEmpty || isResponding || isListening }

    @ObservationIgnored private var preparationID: UUID?
    @ObservationIgnored private var preparation: Task<Void, Never>?
    public private(set) var preparationFailed = false

    /// Prepare the model if necessary. Failure is recoverable without replacing
    /// the assistant. A concurrent prewarm and presentation share the same work.
    public func prepare() async {
        refreshAvailability()
        if let preparation {
            await preparation.value
            return
        }
        guard !Task.isCancelled, availability == .ready,
              activity == .idle || activity == .preparing else { return }
        clearPreparationFailure()
        guard !assistant.isModelPrepared else { return }
        let id = UUID()
        preparationID = id
        let task = Task { @MainActor [weak self, assistant] in
            defer {
                if self?.preparationID == id {
                    self?.preparationID = nil
                    self?.preparation = nil
                    self?.refreshAvailability()
                }
            }
            do {
                try Task.checkCancellation()
                try await assistant.prepare()
            } catch is CancellationError { }
            catch {
                if let self, self.preparationID == id && !Task.isCancelled {
                    self.preparationFailed = true
                    self.showError(error)
                }
            }
        }
        preparation = task
        await task.value
    }

    private func cancelPreparation() {
        preparationID = nil
        preparation?.cancel()
        preparation = nil
    }

    private func clearPreparationFailure() {
        guard preparationFailed else { return }
        preparationFailed = false
    }

    /// Run for the lifetime of a presentation, including custom compositions.
    /// After cancellation a still-visible presentation can resume preparation.
    public func monitorAvailability() async {
        while !Task.isCancelled {
            refreshAvailability()
            if availability == .ready && !preparationFailed && !assistant.isModelPrepared && activity == .idle {
                await prepare()
            }
            do { try await Task.sleep(for: .seconds(1)) } catch { return }
        }
    }

    /// Removing a presentation stops its audio, not its retained conversation.
    public func endPresentation() {
        cancelDictation()
        stopSpeaking()
    }

    /// Providers need not be observable. Custom presentations may refresh independently.
    public func refreshAvailability() {
        let next = assistant.availability
        if sampledAvailability != next {
            sampledAvailability = next
            clearPreparationFailure()
        } else if assistant.isModelPrepared {
            clearPreparationFailure()
        }
    }

    public func send() {
        refreshAvailability()
        guard canSend else { return }
        stopSpeaking()
        let expression = draft
        promptHistory = .init()
        draft = ""
        let id = UUID()
        submissionID = id
        submission = Task { @MainActor [weak self, assistant] in
            defer {
                if self?.submissionID == id {
                    self?.submissionID = nil
                    self?.submission = nil
                    self?.refreshAvailability()
                }
            }
            let previousMessageID = assistant.messages.last(where: { $0.role != .status })?.id
            do { try await assistant.send(expression) }
            catch is CancellationError { return }
            catch { /* The assistant owns inference failure messages. */ }
            if let self, self.submissionID == id, !Task.isCancelled {
                self.speakNewMessage(after: previousMessageID)
            }
        }
    }

    public func stop() {
        cancelPreparation()
        endPresentation()
        submissionID = nil
        submission?.cancel()
        submission = nil
        assistant.cancel()
        refreshAvailability()
    }

    public func reset() {
        stop()
        do { try assistant.reset(); promptHistory = .init(); draft = "" }
        catch { showError(error) }
    }

    public var pendingReview: SBJAIReview? { assistant.pendingReview }

    public func review(_ id: UUID, decision: SBJAIReviewDecision) async {
        guard pendingReview?.id == id, !Task.isCancelled else { return }
        let previousMessageID = messages.last(where: { $0.role != .status })?.id
        do { try await assistant.review(id, decision: decision) }
        catch is CancellationError { return }
        catch { /* The assistant owns review failure messages. */ }
        if !Task.isCancelled { speakNewMessage(after: previousMessageID) }
    }

    public func startDictation() {
        refreshAvailability()
        guard canListen, !isListening, let speechInput else { return }
        stopSpeaking()
        let id = UUID()
        recognitionID = id
        dictationState = .starting
        recognition = Task { @MainActor [weak self] in
            defer {
                if self?.recognitionID == id { self?.recognitionID = nil; self?.recognition = nil; self?.dictationState = .idle }
            }
            do {
                try Task.checkCancellation()
                guard self?.recognitionID == id else { return }
                let text = try await speechInput.recognize(onRecording: { [weak self] in
                    guard let self, self.recognitionID == id, self.dictationState == .starting else { return }
                    self.dictationState = .recording
                })
                guard let self, self.recognitionID == id, !Task.isCancelled, !text.isEmpty else { return }
                self.draft += (self.draft.isEmpty ? "" : " ") + text
            } catch is CancellationError { }
            catch { if self?.recognitionID == id { self?.showError(error) } }
        }
    }

    public func finishDictation() {
        guard dictationState == .recording else { return }
        dictationState = .finishing
        speechInput?.finish()
    }
    public func cancelDictation() {
        recognitionID = nil
        dictationState = .idle
        recognition?.cancel()
        recognition = nil
        speechInput?.cancel()
    }

    private func speakNewMessage(after previousMessageID: UUID?) {
        guard let message = messages.last(where: { $0.role != .status }), message.id != previousMessageID,
              message.role == .assistant || message.role == .error else { return }
        speak(displayText(for: message))
    }

    private func speak(_ text: String) {
        guard speaksResponses, let speechOutput else { return }
        stopSpeaking()
        speech = Task { @MainActor [weak self] in
            do { try await speechOutput.speak(text) }
            catch is CancellationError { }
            catch { if !Task.isCancelled { self?.assistant.appendError(error) } }
        }
    }
    public func stopSpeaking() {
        speech?.cancel()
        speech = nil
        speechOutput?.cancel()
    }

    public func synchronize() {
        cancelPreparation()
        endPresentation()
        submissionID = nil
        submission?.cancel()
        submission = nil
        do { try assistant.synchronize() }
        catch { showError(error) }
    }

    /// The default inspector rates only the latest completed response, never an older answer after a failure.
    public var feedbackTarget: SBJAssistantMessage? {
        guard options.hasFeedbackDialog, !isResponding,
              let message = messages.last(where: { $0.role != .status }), message.role == .assistant else { return nil }
        return message
    }

    /// Record against the displayed response only if it is still the current target.
    public func recordFeedback(_ category: SBJAssistantFeedback.Category, messageID: UUID) {
        guard feedbackTarget?.id == messageID else { return }
        assistant.recordFeedback(category, messageID: messageID)
    }

    /// Explicit user feedback, separate from audit; no document or transcript content.
    public func recordFeedback(_ category: SBJAssistantFeedback.Category) {
        guard let message = feedbackTarget else { return }
        recordFeedback(category, messageID: message.id)
    }
    public func deleteFeedback() { assistant.deleteFeedback() }
    public func exportFeedback() -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return (try? encoder.encode(feedback)).map { String(decoding: $0, as: UTF8.self) } ?? "[]"
    }
    private func showError(_ error: Error) {
        let previousMessageID = messages.last(where: { $0.role != .status })?.id
        assistant.appendError(error)
        speakNewMessage(after: previousMessageID)
    }
    /// Apply application-specific error formatting only at the presentation boundary.
    public func displayText(for message: SBJAssistantMessage) -> String {
        message.role == .error ? displayError(message.text) : message.text
    }
    public func exportTranscript() -> String {
        messages.map { message in
            let name: String
            switch message.role {
            case .user: name = vocabulary.speakerUser.title
            case .assistant: name = vocabulary.speakerAssistant.title
            case .error: name = vocabulary.speakerError.title
            case .status: name = vocabulary.speakerStatus.title
            }
            return "\(name):\n\(displayText(for: message))"
        }.joined(separator: "\n\n")
    }
    public func audit() -> SBJAIAudit { assistant.audit() }
}
