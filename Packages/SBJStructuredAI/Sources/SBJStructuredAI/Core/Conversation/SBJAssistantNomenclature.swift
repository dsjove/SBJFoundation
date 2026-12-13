import SBJLocalization

/// Reusable Assistant presentation terminology, independent of any host document.
/// Stable keys follow the same SBJNomenclatureSet pattern as other SBJFoundation editors.
/// Canonical visible wording, symbols and accessibility metadata.
/// Descriptors are presentation data; they do not authorize domain operations.
public enum SBJAssistantNomenclature: SBJNomenclatureSet {
    public static let all: [String: SBJNomenclature] = [
        "emptyTitle": .init(title: "Ask the Assistant", summary: "Ask questions about the current document or request a change.", symbol: .system("sparkles")),
        "emptyDescription": .init(title: "Ask a question to start the conversation."),
        "prompt": .init(title: "Message", summary: "Enter a question or request for the assistant."),
        "newSession": .init(title: "Reset Assistant", summary: "Discard the current conversation and unapproved changes.", symbol: .system("trash.fill"), accessibilityHint: "Opens a confirmation before resetting the assistant."),
        "resetConfirmationTitle": .init(title: "Reset AI Assistant?"),
        "resetConfirmationMessage": .init(title: "This will discard the current conversation, draft, diagnostics and any unapproved changes. Changes already applied to your document will not be affected."),
        "send": .init(title: "Send", summary: "Submit the current message to the assistant.", symbol: .system("arrow.up.circle.fill")),
        "stop": .init(title: "Stop", summary: "Stop the current assistant response."),
        "approveTitle": .init(title: "Review proposed changes", summary: "Inspect the proposed changes before applying them.", symbol: .system("checkmark.shield")),
        "approve": .init(title: "Apply", summary: "Approve the displayed proposal and ask the application to save it."),
        "reject": .init(title: "Cancel", summary: "Dismiss without applying changes."),
        "commandReview": .init(title: "Review external command", symbol: .system("exclamationmark.shield")),
        "commandDispatch": .init(title: "Dispatch command", summary: "Authorize the displayed command to operate the specified device."),
        "commandTarget": .init(title: "Target"),
        "commandArguments": .init(title: "Arguments"),
        "commandAwaiting": .init(title: "Awaiting device acknowledgment"),
        "commandUncertain": .init(title: "Command outcome unknown"),
        "commandExecuted": .init(title: "Device confirmed execution"),
        "commandNotExecuted": .init(title: "Device confirmed no execution"),
        "commandRejected": .init(title: "Command not dispatched"),
        "commandStopWaiting": .init(title: "Stop waiting", summary: "Stop waiting for acknowledgment; this does not stop the device."),
        "commandNoDispatch": .init(title: "No device operation has been dispatched."),
        "commandUnknownGuidance": .init(title: "Check the equipment before sending another command. Stopping the assistant does not stop the equipment."),
        "exactChanges": .init(title: "Exact values and full paths"),
        "resolvedField": .init(title: "Field"),
        "currentValue": .init(title: "Current"),
        "proposedValue": .init(title: "Proposed"),
        "readOnly": .init(title: "This document is read-only."),
        "speakResponses": .init(title: "Speak responses", summary: "Read assistant responses aloud.", symbol: .system("speaker.slash"), accessibilityHint: "Enable spoken responses."),
        "speakResponsesEnabled": .init(title: "Speak responses", summary: "Read assistant responses aloud.", symbol: .system("speaker.wave.2.fill"), accessibilityHint: "Disable spoken responses."),
        "explanation": .init(title: "Explanation"),
        "documentEvidence": .init(title: "Document evidence"),
        "conversationExport": .init(title: "Assistant Conversation"),
        "toolDiagnostics": .init(title: "Tool diagnostics"),
        "communicationAudit": .init(title: "Communication audit", summary: "Review every recorded turn, including successful operations.", symbol: .system("list.bullet.rectangle")),
        "auditPrivacy": .init(title: "Local technical records may contain document values, prompts and proposed changes. Review before sharing."),
        "auditDetails": .init(title: "Request diagnostics"),
        "auditEvents": .init(title: "Communication and outcomes"),
        "auditCurrent": .init(title: "Current diagnostics"),
        "backendTranscript": .init(title: "Backend transcript"),
        "availabilityUnsupported": .init(title: "Assistant Not Supported", summary: "The assistant is not available on this device or system version.", symbol: .system("sparkles.slash")),
        "availabilityDisabled": .init(title: "Assistant Is Off", summary: "Enable the assistant to continue.", symbol: .system("gear")),
        "availabilityPreparing": .init(title: "Preparing Assistant", summary: "The assistant is preparing. It will become available when ready."),
        "availabilityUnknown": .init(title: "Assistant Unavailable", summary: "The assistant is unavailable. Please try again later.", symbol: .system("exclamationmark.circle")),
        "speechPermissionDenied": .init(title: "Speech recognition permission was denied."),
        "microphonePermissionDenied": .init(title: "Microphone permission was denied."),
        "audioInputUnavailable": .init(title: "No valid microphone input format is available."),
        "speechUnavailable": .init(title: "Speech recognition is unavailable."),
        "shareSubject": .init(title: "Assistant conversation"),
        "shareMessage": .init(title: "Conversation and diagnostics exported from SBJStructuredAI"),
        "shareTranscript": .init(title: "Share transcript", summary: "Export the conversation and technical diagnostics; may include document values.", symbol: .system("square.and.arrow.up"), accessibilityLabel: "Share conversation and diagnostics"),
        "printInstructions": .init(title: "Print Instructions", summary: "Inspect the structural instructions without submitting a model request.", symbol: .system("doc.text")),
        "backendDiagnostics": .init(title: "Assistant diagnostics", summary: "Show or hide technical details, which may include document values.", symbol: .system("stethoscope")),
        "thinking": .init(title: "Thinking…"),
        "stopDictation": .init(title: "Stop dictation", summary: "Stop recording and retain the editable draft.", symbol: .system("stop.circle.fill")),
        "startDictation": .init(title: "Start dictation", summary: "Dictate a message into the editable draft.", symbol: .system("mic"), accessibilityHint: "Starts recording after any required permission is granted."),
        "speakerUser": .init(title: "You"),
        "speakerAssistant": .init(title: "Assistant"),
        "speakerError": .init(title: "Error"),
        "speakerDiagnostic": .init(title: "Discovery diagnostics"),
        "feedback": .init(title: "Feedback", summary: "Review feedback settings and report an assistant mistake.", symbol: .system("exclamationmark.bubble")),
        "feedbackTitle": .init(title: "Assistant Feedback"),
        "collectDiagnostics": .init(title: "Collect assistant feedback diagnostics", summary: "Enable collection of session-local diagnostic categories and codes."),
        "privacyDescription": .init(title: "Diagnostics remain in memory during this Assistant session. Feedback events record identifiers, timestamps, document revisions, categories and codes, not raw prompts, document values, responses or audio. Technical transcript exports are separate."),
        "exportDiagnostics": .init(title: "Export diagnostics", summary: "Share the collected feedback events explicitly.", symbol: .system("square.and.arrow.up")),
        "deleteDiagnostics": .init(title: "Delete all diagnostics", summary: "Remove collected feedback events from this session."),
        "reportMistake": .init(title: "Report an Assistant mistake"),
        "wrongField": .init(title: "Wrong field", summary: "Report that the assistant selected the wrong structural field."),
        "wrongIntent": .init(title: "Misunderstood request", summary: "Report that the assistant misunderstood the requested operation."),
        "wrongValue": .init(title: "Wrong value", summary: "Report that the assistant returned or proposed an incorrect value."),
        "done": .init(title: "Done", summary: "Close the feedback view."),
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
        entries = SBJAssistantNomenclature.all.merging(overrides) { _, override in override }
    }

    public subscript(dynamicMember key: String) -> SBJNomenclature {
        guard let entry = entries[key] else { preconditionFailure("Unknown assistant nomenclature key: \(key)") }
        return entry
    }
}
