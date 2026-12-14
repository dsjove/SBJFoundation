import Foundation
import Observation

/// Presentation state and actions, independent of SwiftUI. Conversation state belongs to the assistant.
@MainActor
@Observable
public final class SBJAssistantViewModel<Root> {
    public let assistant: SBJAssistant<Root>
    public var options: SBJAssistantViewOptions
    public let vocabulary: SBJAssistantVocabulary
    @ObservationIgnored private let displayError: @MainActor (String) -> String
    public var draft = ""
    public private(set) var error: String?
    private var submissionID: UUID?
    @ObservationIgnored private var submission: Task<Void, Never>?
    @ObservationIgnored private let speechInput: (any SBJSpeechInput)?
    @ObservationIgnored private let speechOutput: (any SBJSpeechOutput)?
    @ObservationIgnored private var recognition: Task<Void, Never>?
    @ObservationIgnored private var speech: Task<Void, Never>?
    private var recognitionID: UUID?
    private var recognitionStarted = false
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
    public var hasSpeechInput: Bool { speechInput != nil }
    public var hasSpeechOutput: Bool { speechOutput != nil }
    public var isListening: Bool { recognitionID != nil }
    public var canListen: Bool { hasSpeechInput && availability == .ready && activity == .idle && !isResponding }
    public var canEdit: Bool { availability == .ready && activity == .idle && !isResponding && !isListening && options.allowsTextInput }
    public var canSend: Bool { availability == .ready && activity == .idle && !isResponding && !isListening && (options.allowsTextInput || (options.hasMicrophoneToggle && hasSpeechInput)) && !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    public var canReset: Bool { !messages.isEmpty || !draft.isEmpty || isResponding || isListening }

    public func prepare() async {
        refreshAvailability()
        guard availability == .ready else { return }
        do { try await assistant.prepare() }
        catch is CancellationError { }
        catch { if !Task.isCancelled { self.error = self.displayError(error.localizedDescription) } }
        refreshAvailability()
    }

    /// Providers need not be observable. Custom presentations may refresh independently.
    public func refreshAvailability() { sampledAvailability = assistant.availability }

    public func send() {
        refreshAvailability()
        guard canSend else { return }
        stopSpeaking()
        let expression = draft
        draft = ""
        error = nil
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
            do {
                try await assistant.send(expression)
                if self?.submissionID == id, !Task.isCancelled, let message = assistant.messages.last, message.role == .assistant {
                    self?.speak(message.text)
                }
            }
            catch is CancellationError { }
            catch { if self?.submissionID == id && !Task.isCancelled { self?.showError(error) } }
        }
    }

    public func stop() {
        cancelDictation()
        stopSpeaking()
        submissionID = nil
        submission?.cancel()
        submission = nil
        assistant.cancel()
        refreshAvailability()
    }

    public func reset() {
        stop()
        do { try assistant.reset(); draft = ""; error = nil }
        catch { showError(error) }
    }

    public var pendingReview: SBJAIReview? { assistant.pendingReview }

    public func review(_ id: UUID, decision: SBJAIReviewDecision) async {
        do { try await assistant.review(id, decision: decision) }
        catch { showError(error) }
    }

    public func startDictation() {
        refreshAvailability()
        guard canListen, !isListening, let speechInput else { return }
        stopSpeaking()
        error = nil
        let id = UUID()
        recognitionID = id
        recognition = Task { @MainActor [weak self] in
            defer {
                if self?.recognitionID == id { self?.recognitionID = nil; self?.recognition = nil; self?.recognitionStarted = false }
            }
            do {
                try Task.checkCancellation()
                guard self?.recognitionID == id else { return }
                self?.recognitionStarted = true
                let text = try await speechInput.recognize()
                guard let self, self.recognitionID == id, !Task.isCancelled, !text.isEmpty else { return }
                self.draft += (self.draft.isEmpty ? "" : " ") + text
            } catch is CancellationError { }
            catch { if self?.recognitionID == id { self?.showError(error) } }
        }
    }

    public func finishDictation() {
        if recognitionStarted { speechInput?.finish() } else { cancelDictation() }
    }
    public func cancelDictation() {
        recognitionID = nil
        recognitionStarted = false
        recognition?.cancel()
        recognition = nil
        speechInput?.cancel()
    }

    private func speak(_ text: String) {
        guard speaksResponses, let speechOutput else { return }
        stopSpeaking()
        speech = Task { @MainActor [weak self] in
            do { try await speechOutput.speak(text) }
            catch is CancellationError { }
            catch { if !Task.isCancelled { self?.showError(error) } }
        }
    }
    public func stopSpeaking() {
        speech?.cancel()
        speech = nil
        speechOutput?.cancel()
    }

    public func synchronize() {
        cancelDictation()
        stopSpeaking()
        submissionID = nil
        submission?.cancel()
        submission = nil
        do { try assistant.synchronize() }
        catch { showError(error) }
    }

    /// Explicit user feedback, separate from audit; no document or transcript content.
    public func recordFeedback(_ category: SBJAssistantFeedback.Category) {
        guard options.hasFeedbackDialog, let message = messages.last(where: { $0.role == .assistant }) else { return }
        assistant.recordFeedback(category, messageID: message.id)
    }
    public func deleteFeedback() { assistant.deleteFeedback() }
    public func exportFeedback() -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return (try? encoder.encode(feedback)).map { String(decoding: $0, as: UTF8.self) } ?? "[]"
    }
    private func showError(_ error: Error) { self.error = displayError(error.localizedDescription) }
    public func clearError() { error = nil }
    public func exportTranscript() -> String {
        messages.map { message in
            let name = message.role == .user ? vocabulary.speakerUser.title : vocabulary.speakerAssistant.title
            return "\(name):\n\(message.text)"
        }.joined(separator: "\n\n")
    }
    public func audit() -> SBJAIAudit { assistant.audit() }
}
