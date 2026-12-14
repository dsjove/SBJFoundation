# Assistant presentation

`SBJAssistant` owns the conversation and model lifecycle. `SBJAssistantViewModel` is a Swift Observation presentation manager: it owns the editable draft, presentation options, submission coordination and presentation errors, and reads authoritative messages and activity directly from the assistant. It does not depend on SwiftUI. Provider availability is sampled explicitly because providers need not be observable.

`SBJAssistantView` is an embeddable default composition with no title or toolbar. The host owns surrounding navigation. Optional controls appear in the composer row. No Combine or environment-injected application dependencies are used.

```swift
@MainActor
struct ConversationView: View {
    @State private var manager = SBJAssistantViewModel(
        assistant: SBJAssistant<Void>(host: .init(read: { nil }), configuration: .init(model: .system)),
        options: .init(hasDiagnostics: true, hasShareDialog: true, hasResetButton: true)
    )

    var body: some View {
        SBJAssistantView(viewModel: manager)
    }
}
```

The convenience initializer accepts an assistant directly and owns a manager for that view's lifetime. For custom composition, retain a manager explicitly and pass it to the desired components. All components sharing a manager share one draft and submission lifecycle. The host should retain the manager as long as its conversation presentation is needed; removing an individual component does not cancel the shared conversation.

```swift
VStack {
    SBJAssistantTranscriptView(viewModel: manager)
    SBJAssistantAvailabilityView(viewModel: manager)
    SBJAssistantComposer(viewModel: manager)
}
.task { await manager.prepare() }
```

A completely custom UI can bind the manager's draft, display its messages, call `send()`, `stop()`, `reset()` and `clearError()`, and use `canSend`, `canEdit`, `canReset` and `isResponding` to configure controls. Custom presentations should call `prepare()` and refresh availability when appropriate. The default view refreshes availability while visible. `SBJAssistantMessageView`, `SBJAssistantPromptField`, `SBJAssistantActionsView`, `SBJAssistantSendButton` and `SBJAssistantAuditView` can also be used individually.

## Options

All optional controls default to off. `simpleCommands` and `allowsTextInput` default to true.

| Option | Behavior |
| --- | --- |
| `hasDiagnostics` | Direct audit button, opening a separate inspector; audit collection remains independent. |
| `hasShareDialog` | Share displayed transcript on supported platforms; audit export is separate. |
| `hasResetButton` | Confirmation-protected reset. Prior audit events are retained. |
| `simpleCommands` | Unmodified Return submits on supported keyboards; Shift-Return is left to the multiline field. |
| `allowsTextInput` | Shows and enables text entry. |
| `hasSpeechToggle` | Optional spoken completed responses, disabled by default; native service on supported Apple platforms or injected service. |
| `hasMicrophoneToggle` | Dictation replaces the empty-draft send button. Finish recognition to populate an editable draft; submit separately. |
| `hasFeedbackDialog` | Local categorical feedback and explicit JSON export, without prompt, answer, audio or document contents. |

The previous `init(showsAudit:allowsTextInput:)` remains a convenience for diagnostic visibility. Speech services may be injected; supported Apple adapters are selected when their options are enabled at initialization. Sharing may contain sensitive text; review before sharing. The audit is an immutable snapshot at inspection time.

## Vocabulary

`SBJAssistantVocabulary` reuses `SBJNomenclature` from SBJLocalization. Pass overrides by the stable keys in `SBJAssistantNomenclature.all`. Override titles, symbols and accessibility descriptors without affecting model instructions or structural nomenclature. A title-only override preserves the original symbol. No dependency on SBJUIVocabulary is required.

## Behavior and limitations

Autonomous native text and guided native answer generation both display provisional snapshots. Guided tool fields are never presented as answer text; only the completed validated decision can invoke a tool. Custom providers may emit provisional observations or complete without streaming. Inline Markdown is rendered with whitespace preserved; complex Markdown blocks are not separately typeset. Stop cancels inference. After cancellation or a failed exchange, prior displayed messages are not automatically replayed into a replacement session. Speech remains optional and presentation-owned; explicit ratings and opt-in diagnostic feedback are retained by the assistant independently of view lifetime. Document review controls are reusable through SBJAssistantMutationReviewView.

The `SBJStructuredAIPlaygrounds` scheme contains the System Assistant preview. Run it as a live macOS preview on supported Apple hardware; it consumes the production view and system provider.

## Native speech integration

For dictation, the host must provide `NSMicrophoneUsageDescription` and `NSSpeechRecognitionUsageDescription` in its Info.plist. On sandboxed macOS enable Audio Input (`com.apple.security.device.audio-input`); configure speech recognition capability/entitlements where required by the host platform and provisioning. Speech framework authorization and microphone permission are requested only after the user starts dictation. Recognition may use Apple services depending on device configuration. No audio is stored by the assistant. Native audio and recognition require verification on the actual host device, including Mac Catalyst.

`SBJAssistantViewModel` owns optional speech services, draft-only dictation, interruption, and error formatting. A custom `displayError` closure maps presentation errors only. A completed response can be spoken, not provisional text or diagnostic payloads. The `SBJAssistantFeedbackView` records explicit categories and supports local deletion and export.

Call `try assistant.synchronize()` (or `manager.synchronize()`) when an independent host document change occurs. This cancels active inference, invalidates runtime references and pending proposals, and replaces the inference session while retaining static declarations and completed conversation turns. Do not call it reentrantly from the assistant's own commit closure. The host must still advance revisions and atomically check commits. Outstanding external command acknowledgments remain independent.

## Streaming and feedback contracts

`SBJAssistant.provisionalText` and `SBJAssistantEvent.provisionalTextChanged` provide full provisional snapshots, cleared at an exchange boundary, cancellation, failure or completed response. Only completed text enters the conversation and speech playback. Guided structured streaming publishes answer text only while the partial decision has no tool fields; a completed tool decision is validated before dispatch.

The feedback control is available before the first answer so the user can opt in to sanitized lifecycle diagnostic collection. Explicit ratings require a completed assistant message and are retained on the assistant; a custom presentation can call `recordFeedback(_:messageID:)`. The existing ratings JSON array keeps its original record shape. `assistant.diagnostics.isEnabled` defaults to false; disabling clears its records. Diagnostic records use closed typed codes, category, phase, outcome, timestamp and optional turn identifier. They never include document IDs, values, prompts, replies or arbitrary error descriptions. They can be inspected, deleted and explicitly exported independently from ratings. Neither feedback artifact is sent automatically or used as inference context. The separate technical audit may contain sensitive content.
