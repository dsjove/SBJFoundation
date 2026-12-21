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
        "searchAudit": .init(title: "Search audit", symbol: .system("magnifyingglass")),
        "noSearchResults": .init(title: "No matching results"),
        "previousPrompt": .init(title: "Previous prompt", symbol: .system("chevron.up")),
        "nextPrompt": .init(title: "Next prompt", symbol: .system("chevron.down")),
        "firstAuditEvent": .init(title: "First audit event", symbol: .system("arrow.up.to.line")),
        "lastAuditEvent": .init(title: "Last audit event", symbol: .system("arrow.down.to.line")),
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
        "newSession": .init(title: "Reset Assistant", summary: "Discard the current conversation and draft.", symbol: .system("trash.fill"), accessibilityHint: "Opens a confirmation before resetting the assistant."),
        "resetConfirmationTitle": .init(title: "Reset AI Assistant?"),
        "resetConfirmationMessage": .init(title: "This discards the conversation and draft. The communication audit is retained."),
        "send": .init(title: "Send", summary: "Submit the current message to the assistant.", symbol: .system("arrow.up.circle.fill")),
        "stop": .init(title: "Stop", summary: "Stop the current assistant response.", symbol: .system("stop.circle.fill")),
        "communicationAudit": .init(title: "Communication audit", summary: "Review every recorded turn, including successful operations.", symbol: .system("list.bullet.rectangle")),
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
        "done": .init(title: "Done", summary: "Close the inspector.", symbol: .system("xmark")),
        "emptyDescription": .init(title: "Start a conversation"),
        "shareAudit": .init(title: "Share audit", symbol: .system("square.and.arrow.up")),
        "copyAuditPayload": .init(title: "Copy event payload", symbol: .system("doc.on.doc")),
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

    public subscript(dynamicMember key: String) -> SBJNomenclature {
        guard let entry = entries[key] else { preconditionFailure("Unknown assistant nomenclature key: \(key)") }
        return entry
    }
}
