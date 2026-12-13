import Foundation
import SBJLocalization

/// A lightweight presentation boundary, including staged-change review.
@MainActor
public protocol SBJAssistantPresenting: AnyObject {
	var availabilityState: SBJAssistantState { get }
	/// Optional backend name for availability messaging.
	var availabilityProviderName: String? { get }
	/// A backend can provide guidance specific to its current availability.
	func availabilityMessage(for state: SBJAssistantState) -> String?
	/// Session-local feedback and the context for a user correction.
	var feedback: SBJAssistantFeedback { get }
	var currentTurnID: UUID { get }
	var feedbackRevision: Int { get }
	var messages: [SBJAssistantMessage] { get }
	var pendingProposal: SBJStructuralChangeSummary? { get }
	/// Optional host-owned external command review, independent of document approval.
	var commands: SBJAICommandExecution? { get }
	var isResponding: Bool { get }
	var isCommitting: Bool { get }
	var isActive: Bool { get }
	var canSubmit: Bool { get }
	var canApprove: Bool { get }
	/// Framework tool calls, arguments, results and failures supplied by the host.
	/// May contain document values. Shown only when diagnostics are expanded.
	var frameworkDiagnostics: [String] { get }
	/// Retained host-visible communication records for this document conversation.
	var communicationAudit: [SBJAssistantAuditTurn] { get }
	/// Optional raw backend transcript supplied by the host, for export.
	var frameworkTranscript: String? { get }
	/// Explicit local diagnostic action; never submits a model request.
	var canPrintInstructions: Bool { get }
	func printInstructions()

	/// Discard the current conversation and prepare a fresh session.
	func startNewSession()
	func submit(_ text: String)
	/// Retain a local input/output error without submitting a model request.
	func reportError(_ message: String)
	func stop()
	func approve()
	func reject()
	/// Current structured reply choices; for example, ambiguity resolution.
	var shortcuts: [SBJAssistantShortcut] { get }
	/// Called for a shortcut; default behavior is equivalent to submitting its reply.
	func selectShortcut(_ shortcut: SBJAssistantShortcut)
	/// Hosts can customize errors without modifying the generic view.
	func displayError(_ message: String) -> String
}

public extension SBJAssistantPresenting {
	var availabilityProviderName: String? { nil }
	func availabilityMessage(for state: SBJAssistantState) -> String? { nil }
	var isCommitting: Bool { false }
	var frameworkDiagnostics: [String] { [] }
	var communicationAudit: [SBJAssistantAuditTurn] { [] }
	var frameworkTranscript: String? { nil }
	var canPrintInstructions: Bool { false }
	func printInstructions() {}
	var shortcuts: [SBJAssistantShortcut] { [] }
	func selectShortcut(_ shortcut: SBJAssistantShortcut) { submit(shortcut.reply) }
	func displayError(_ message: String) -> String { message }

	/// Explicit export only; raw backend diagnostics may contain document values.
	func exportText(vocabulary: SBJAssistantVocabulary = .init()) -> String {
		var lines: [String] = [vocabulary.conversationExport.title, ""]
		for message in messages {
			let speaker = message.speaker.nomenclature(in: vocabulary).title
			lines.append("\(speaker):")
			if let result = message.executionResult { lines.append(result + "\n\n" + vocabulary.explanation.title + ":") }
			lines.append(message.text)
			if let path = message.keyPath, !path.isEmpty { lines.append(path.joined(separator: " / ")) }
			if let evidence = message.evidence { lines.append("\n" + vocabulary.documentEvidence.title + ": " + evidence) }
			lines.append("")
		}
        let audit = communicationAudit
        if !audit.isEmpty {
            lines.append("\n--- " + vocabulary.communicationAudit.title + " ---\n")
            lines.append(vocabulary.auditPrivacy.title)
            for turn in audit {
                lines.append("\n--- " + turn.exportText + "\n")
            }
            // Completed records already include their diagnostic details.
            // During inference, the current diagnostics may contain additional live data.
            if !isResponding { return lines.joined(separator: "\n") }
        }
		let diagnostics = frameworkDiagnostics
		if !diagnostics.isEmpty {
			lines.append("\n--- " + vocabulary.toolDiagnostics.title + " ---\n")
			lines.append(contentsOf: diagnostics)
		}
		if let transcript = frameworkTranscript {
			lines.append("\n--- " + vocabulary.backendTranscript.title + " ---\n")
			lines.append(transcript)
		}
		return lines.joined(separator: "\n")
	}
}
