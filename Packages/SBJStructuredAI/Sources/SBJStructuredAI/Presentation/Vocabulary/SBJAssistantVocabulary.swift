import Foundation
import SBJLocalization

public enum SBJAssistantNomenclature: SBJNomenclatureSet {
	public static let all: [String: SBJNomenclature] = [
		"reviewDocument": .init(title: "Review proposed document changes"),
		"reviewCommand": .init(title: "Review external command"),
		"reviewBefore": .init(title: "Before"),
		"reviewAfter": .init(title: "After"),
		"reviewDestination": .init(title: "Destination"),
		"reviewDocumentID": .init(title: "Document"),
		"reviewRevision": .init(title: "Revision"),
		"reviewReceiver": .init(title: "Receiver"),
		"reviewArguments": .init(title: "Arguments"),
		"reviewCommandWarning": .init(title: "This action may have effects outside the document and cannot be rolled back."),
		"reviewReject": .init(title: "Reject"),
		"reviewApprove": .init(title: "Approve"),
		"searchConversation": .init(title: "Search conversation", symbol: .system("magnifyingglass")),
		"searchAudit": .init(title: "Search audit", details: "Filter the complete audit by event ID, category, tool name or displayed text. Filtering never changes chronology, indentation, timing or export.", symbol: .system("magnifyingglass")),
		"noSearchResults": .init(title: "No matching results"),
		"previousPrompt": .init(title: "Previous prompt", symbol: .system("chevron.up")),
		"nextPrompt": .init(title: "Next prompt", symbol: .system("chevron.down")),
		"firstAuditEvent": .init(title: "First audit event", details: "Scroll to the first matching recorded event.", symbol: .system("arrow.up.to.line")),
		"lastAuditEvent": .init(title: "Last audit event", details: "Scroll to the last matching recorded event.", symbol: .system("arrow.down.to.line")),
		"clearDraft": .init(title: "Clear draft", symbol: .system("xmark.circle")),
		"commandAcknowledgments": .init(title: "Host command acknowledgments"),
		"shareFeedback": .init(title: "Share saved ratings", symbol: .system("square.and.arrow.up")),
		"microphone": .init(title: "Dictate", symbol: .system("mic.circle.fill")),
		"startingDictation": .init(title: "Starting dictation", symbol: .system("mic.circle")),
		"finishingDictation": .init(title: "Transcribing", symbol: .system("waveform.circle")),
		"finishDictation": .init(title: "Finish dictation", symbol: .system("stop.circle.fill")),
		"cancelDictation": .init(title: "Cancel dictation", symbol: .system("xmark.circle")),
		"speechOn": .init(title: "Speech on", symbol: .system("speaker.wave.2.fill")),
		"speechOff": .init(title: "Speech off", symbol: .system("speaker.slash")),
		"provisionalResponse": .init(title: "Draft response — not yet complete"),
		"feedback": .init(title: "Feedback", symbol: .system("hand.thumbsup")),
		"feedbackRate": .init(title: "Rate the latest response"),
		"feedbackTarget": .init(title: "You are rating this response:"),
		"feedbackUnavailable": .init(title: "Complete a conversation response before rating it. If the assistant fails, diagnostic collection below can help investigate."),
		"feedbackRecorded": .init(title: "Latest rating saved locally", symbol: .system("checkmark.circle")),
		"feedbackSaved": .init(title: "Saved ratings"),
		"diagnosticsSection": .init(title: "Troubleshooting"),
		"diagnosticsEmpty": .init(title: "No diagnostic events collected yet."),
		"diagnosticsRecords": .init(title: "View collected diagnostic events"),
		"feedbackHelpful": .init(title: "Helpful"),
		"feedbackWrongField": .init(title: "Wrong field"),
		"feedbackWrongValue": .init(title: "Wrong value"),
		"feedbackWrongIntent": .init(title: "Wrong intent"),
		"feedbackOther": .init(title: "Other problem"),
		"feedbackDelete": .init(title: "Delete all saved ratings"),
		"feedbackPrivacy": .init(title: "Choose a rating to save it locally. Ratings include a category, identifiers and a timestamp, not the response text. Nothing is sent unless you share it."),
		"collectDiagnostics": .init(title: "Collect troubleshooting diagnostics"),
		"diagnosticsPrivacy": .init(title: "Helps investigate failures in future interactions. Records event types, timestamps and identifiers, not conversation or document contents. Turning this off deletes collected events. Nothing is sent automatically."),
		"shareDiagnosticFeedback": .init(title: "Share diagnostic records", symbol: .system("square.and.arrow.up")),
		"deleteDiagnosticFeedback": .init(title: "Delete diagnostic records"),
		"prompt": .init(title: "Message", summary: "Enter a question or request for the assistant."),
		"newSession": .init(title: "Reset Assistant", summary: "Discard the current conversation and draft.", details: "After confirmation, discard the conversation and draft. The communication audit is retained.", symbol: .system("trash.fill"), accessibilityHint: "Opens a confirmation before resetting the assistant."),
		"resetConfirmationTitle": .init(title: "Reset AI Assistant?"),
		"resetConfirmationMessage": .init(title: "This discards the conversation and draft. The communication audit is retained."),
		"send": .init(title: "Send", summary: "Submit the current message to the assistant.", symbol: .system("arrow.up.circle.fill")),
		"stop": .init(title: "Stop", summary: "Stop the current assistant response.", symbol: .system("stop.circle.fill")),
		"communicationAudit": .init(title: "Communication audit", summary: "Review every recorded turn, including successful operations.", details: "Inspect observed communication, timings and host outcomes. Includes successful operations and failures; it is not a reconstruction of the model’s thoughts.", symbol: .system("list.bullet.rectangle")),
		"auditPrivacy": .init(title: "Local technical records may contain document values, prompts and proposed changes. Review before sharing."),
		"availabilityUnsupported": .init(title: "Assistant Not Supported", summary: "The assistant is not available on this device or system version.", symbol: .system("sparkles.slash")),
		"availabilityDisabled": .init(title: "Assistant Is Off", summary: "Enable the assistant to continue.", symbol: .system("gear")),
		"availabilityPreparing": .init(title: "Preparing Assistant", summary: "The assistant is preparing. It will become available when ready."),
		"availabilityUnknown": .init(title: "Assistant Unavailable", summary: "The assistant is unavailable. Please try again later.", symbol: .system("exclamationmark.circle")),
		"shareSubject": .init(title: "Assistant conversation"),
		"shareMessage": .init(title: "Conversation exported from SBJStructuredAI"),
		"shareTranscript": .init(title: "Share transcript", summary: "Share the displayed conversation.", symbol: .system("square.and.arrow.up")),
		"retry": .init(title: "Retry", symbol: .system("arrow.clockwise")),
		"thinking": .init(title: "Thinking…"),
		"gettingReady": .init(title: "Getting ready…"),
		"resolving": .init(title: "Finding information…"),
		"describing": .init(title: "Exploring details…"),
		"reading": .init(title: "Retrieving information…"),
		"preparingChange": .init(title: "Preparing changes…"),
		"returningEvidence": .init(title: "Processing information…"),
		"waitingForModel": .init(title: "Considering results…"),
		"responding": .init(title: "Responding…"),
		"finishingResponse": .init(title: "Finishing response…"),
		"speakerUser": .init(title: "You"),
		"speakerError": .init(title: "Assistant error", symbol: .system("exclamationmark.circle")),
		"speakerAssistant": .init(title: "Assistant"),
		"speakerStatus": .init(title: "Status"),
		"cancel": .init(title: "Cancel"),
		"done": .init(title: "Done", summary: "Close the inspector.", details: "Close the audit inspector without resetting the assistant.", symbol: .system("xmark")),
		"emptyDescription": .init(title: "Start a conversation"),
		"shareAudit": .init(title: "Share audit", details: "Share the complete chronological audit as JSON, including unfiltered events and original diagnostic payloads. Review private content first.", symbol: .system("square.and.arrow.up")),
		"copyAuditPayload": .init(title: "Copy event payload", details: "Copy this row’s displayed payload (including readable JSON formatting), without its heading, timing or icons.", symbol: .system("doc.on.doc")),
		"audit.endpoint.user": .init(title: "User", details: "The person requesting information or changes.", symbol: SBJAssistantAuditSymbology.user),
		"audit.endpoint.assistant": .init(title: "Assistant", details: "The chat interface presenting messages and progress to the user.", symbol: SBJAssistantAuditSymbology.assistant),
		"audit.endpoint.framework": .init(title: "Framework", details: "The framework coordinating sessions, structural tools, resource accounting and host authority.", symbol: SBJAssistantAuditSymbology.framework),
		"audit.endpoint.model": .init(title: "AI model", details: "The inference model and its provider observations.", symbol: SBJAssistantAuditSymbology.model),
		"audit.endpoint.actor": .init(title: "Information source", details: "The internal information source that resolves, reads, validates or executes typed requests.", symbol: SBJAssistantAuditSymbology.actor),
		"audit.endpoint.host": .init(title: "Host", details: "The application and its review or external effect boundary.", symbol: SBJAssistantAuditSymbology.host),
		"audit.direction": .init(title: "Communication direction", details: "The first symbol identifies the sender; the arrow points toward the receiver. A single symbol indicates a local observation, not a message.", symbol: SBJAssistantAuditSymbology.direction),
		"audit.outlineBullet": .init(title: "Indented observation", details: "A bullet marks the first line of a nested observation. Indentation groups correlated exchanges and does not represent object graph depth.", symbol: SBJAssistantAuditSymbology.outlineBullet),
		"audit.timing.eventGap": .init(title: "Time since preceding event in this turn or initialization", details: "A leading + means a chronological gap, not measured execution duration."),
		"audit.timing.actor": .init(title: "Actor request to response", details: "Elapsed wall time between a correlated actor request and its response."),
		"audit.timing.tool": .init(title: "Tool admission to encoded result", details: "Elapsed wall time from callback admission to the encoded result; not a hardware feedback measurement."),
		"audit.timing.provider": .init(title: "Provider prompt to response", details: "Elapsed wall time between provider prompt and response; may include tool exchanges and measurements."),
		"audit.timing.framework": .init(title: "Framework model input to response", details: "Elapsed wall time between framework model input and response."),
		"audit.timing.turn": .init(title: "User prompt to assistant response", details: "Elapsed wall time between user prompt and completed assistant response."),
		"audit.userInput": .init(title: "User prompt", details: "The submitted user message."),
		"audit.assistantOutput": .init(title: "Assistant response", details: "The completed message identity and its body or a reference to the original recorded body."),
		"audit.modelInput": .init(title: "Model input (framework)", details: "Framework-level model input, before provider-specific rendering."),
		"audit.modelOutput": .init(title: "Model response (framework)", details: "Framework-level model response after processing provider output."),
		"audit.actorRequest": .init(title: "Internal actor request", details: "The typed operation dispatched to the information source, not the provider’s original arguments."),
		"audit.actorResponse": .init(title: "Internal actor response", details: "The observed typed actor result, with diagnostic detail that may not be sent to the model."),
		"audit.review": .init(title: "Host review", details: "A host review decision or review lifecycle observation. A proposal is not a committed change."),
		"audit.execution": .init(title: "Execution receipt", details: "The observed operation receipt. An applied assignment establishes that the setter ran; it does not prove an external physical effect."),
		"audit.lifecycle": .init(title: "Lifecycle (legacy)", details: "A lifecycle observation from an older audit format."),
		"audit.sessionConfiguration": .init(title: "Effective session configuration", details: "The configuration actually selected for the session, including registration contributions."),
		"audit.providerInput": .init(title: "Prompt submitted to provider", details: "The prompt or payload submitted to the provider."),
		"audit.providerOutput": .init(title: "Provider response", details: "The response actually received from the provider, which can contain the body later displayed in chat."),
		"audit.providerProvisionalOutput": .init(title: "Provisional provider response", details: "An observed provisional response snapshot, not a completed answer."),
		"audit.resourceMeasurement": .init(title: "Resource statistics", details: "Measured resource statistics and accounting; unknown values are not zero. Bytes of canonical evidence are not native context tokens."),
		"audit.toolRequest": .init(title: "Tool arguments (callback)", details: "The arguments admitted at the typed callback boundary."),
		"audit.toolRejection": .init(title: "Tool rejected", details: "A call rejected before or during validation; inspect its reason and any associated receipt before assuming an effect."),
		"audit.encodedEvidence": .init(title: "Encoded tool result", details: "The canonical tool result after resource checks, prepared for return to the provider."),
		"audit.disclosurePolicy": .init(title: "Disclosure decision", details: "The recorded decision about structural context and whether it fits the available resources."),
		"audit.requestedConfiguration": .init(title: "Requested configuration", details: "The requested model, configuration, resource bounds and revision identifiers, not necessarily the effective registration."),
		"audit.registrationCandidate": .init(title: "Registration candidate (framework)", details: "A framework-projected registration under consideration; not proof that a session was created."),
		"audit.nativeRegistrationCandidate": .init(title: "Registration candidate (provider)", details: "Provider-specific registration candidate or measurement; distinct from effective registration."),
		"audit.progress": .init(title: "Chat progress", details: "The same localized progress phase displayed in chat. Phases describe observed work, not model reasoning."),
		"audit.modelPreparation": .init(title: "Model preparation", details: "Preparation of the selected inference model."),
		"audit.sessionLifecycle": .init(title: "Session lifecycle", details: "Session creation, reuse, invalidation or prewarming observations. A prewarm request is not a measurement of completed loading."),
		"audit.history": .init(title: "Conversation history", details: "Conversation history restoration or projection observations."),
		"audit.turnLifecycle": .init(title: "Turn lifecycle", details: "The lifecycle of a user turn, including admission, cancellation or completion."),
		"audit.providerLifecycle": .init(title: "Provider lifecycle", details: "Lifecycle observations from the inference provider."),
		"audit.providerMeasurement": .init(title: "Provider measurement", details: "A provider measurement activity or observation, distinct from framework accounting."),
		"audit.providerInference": .init(title: "Provider inference", details: "An inference or synthesis lifecycle observation, not a claim about the model’s internal decision process."),
		"audit.providerToolCall": .init(title: "Provider tool call", details: "The tool call observed in the provider’s native transcript."),
		"audit.providerToolMetadata": .init(title: "Provider tool metadata", details: "Optional provider tool metadata, when enabled. Normally disabled; not required for execution or accounting."),
		"audit.providerToolOutput": .init(title: "Provider received tool output", details: "Observed receipt of tool output by the provider; distinct from evidence merely prepared for delivery."),
		"audit.providerReasoning": .init(title: "Provider reasoning observation", details: "A reasoning observation exposed by the provider, if available. It does not establish why a tool was selected."),
		"audit.evidenceDelivery": .init(title: "Tool evidence delivery", details: "Evidence delivery status at the framework boundary. An interruption does not reverse a previously observed effect."),
		"audit.resourceLimit": .init(title: "Resource limit", details: "A recorded resource bound exceeded or other resource admission decision."),
		"audit.failure": .init(title: "Failure", details: "A recorded failure. Cancellation, resource limits or missing receipts do not establish that an already dispatched effect did not occur."),
		"audit.hostLifecycle": .init(title: "Host lifecycle", details: "A host-side lifecycle observation."),
	]
}

/// Immutable presentation vocabulary. Hosts provide localized descriptors by stable key.
/// Overrides do not affect structural identifiers, tool arguments or model instructions.
@dynamicMemberLookup
public struct SBJAssistantVocabulary: Sendable, Equatable {
	public let entries: [String: SBJNomenclature]

	public init(overrides: [String: SBJNomenclature] = [:]) {
		precondition(overrides.keys.allSatisfy { SBJAssistantNomenclature.all[$0] != nil },
					 "Unknown assistant nomenclature key")
		entries = SBJAssistantNomenclature.all.merging(overrides) { original, override in
			SBJNomenclature(title: override.title, summary: override.summary,
							details: override.details, aliases: override.aliases,
							symbol: override.symbol ?? original.symbol,
							accessibilityLabel: override.accessibilityLabel,
							accessibilityHint: override.accessibilityHint,
							children: override.children)
		}
	}

	public func progress(_ phase: SBJAssistantProgress?) -> SBJNomenclature {
		switch phase {
		case .preparingModel, .preparingContext, .preparingSession: self.gettingReady
		case .resolving: self.resolving
		case .describing: self.describing
		case .reading: self.reading
		case .preparingChange: self.preparingChange
		case .returningEvidence: self.returningEvidence
		case .waitingForModel: self.waitingForModel
		case .responding: self.responding
		case .finishingResponse: self.finishingResponse
		case .thinking, nil: self.thinking
		}
	}

	/// The raw audit category stays stable and separate from localized presentation.
	public func auditTitle(_ kind: SBJAIAudit.Event.Kind) -> SBJNomenclature {
		self[dynamicMember: "audit." + kind.rawValue]
	}

	/// Incorporate the observed tool identity without parsing diagnostic payloads.
	func auditTitle(_ event: SBJAIAudit.Event) -> String {
		let title = auditTitle(event.kind).title
		guard let name = event.toolName, !name.isEmpty else { return title }
		return title + " — " + name
	}

	/// Render a progress observation with exactly the same vocabulary used in chat.
	func auditPayload(_ event: SBJAIAudit.Event) -> String {
		if event.kind == .progress, let phase = event.progress {
			return progress(phase).title
		}
		return event.formattedPayload
	}

	func auditEvents(_ audit: SBJAIAudit, matching query: String) -> [SBJAIAudit.Event] {
		audit.matchingEvents(query) { event, term in
			auditTitle(event).localizedStandardContains(term) ||
				auditPayload(event).localizedStandardContains(term)
		}
	}

	public subscript(dynamicMember key: String) -> SBJNomenclature {
		guard let entry = entries[key] else { preconditionFailure("Unknown assistant nomenclature key: \(key)") }
		return entry
	}
}
