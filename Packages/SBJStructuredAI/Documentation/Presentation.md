# Assistant presentation

`SBJAssistant` owns the conversation and model lifecycle. `SBJAssistantSession` is an optional retained acquisition boundary: an application-supplied async throwing factory returns an assistant, or nil when unsupported. The session owns one manager after successful acquisition; preparation failure never discards it. `SBJAssistantViewModel` is a Swift Observation presentation manager: it owns the editable draft, presentation options, submission coordination and speech lifecycle, and reads authoritative messages and activity directly from the assistant. It does not depend on SwiftUI. Provider availability is sampled explicitly because providers need not be observable.

`SBJAssistantView` is an embeddable default composition with no title or toolbar. The host owns surrounding navigation. Optional controls appear in the composer row. No Combine or environment-injected application dependencies are used.

```swift
@MainActor
struct ConversationView: View {
    @State private var manager = SBJAssistantViewModel(
        assistant: SBJAssistant<Void>(host: .init(), configuration: .init(model: .system)),
        options: .init(hasDiagnostics: true, hasShareDialog: true, hasResetButton: true)
    )

    var body: some View {
        SBJAssistantView(viewModel: manager)
    }
}
```

The convenience initializer accepts an assistant directly and owns a manager for that view's lifetime; changing the assistant instance creates a new manager. An explicitly supplied manager is never copied into view-owned state. For asynchronous model acquisition, retain a session rather than implementing loading state, recovery and preparation in each application view:

```swift
@MainActor
struct AcquiredConversationView: View {
    @State private var session = SBJAssistantSession<Void>(options: .init(hasDiagnostics: true))

    var body: some View {
        SBJAssistantView(session: session) {
            // This async throwing closure can first load an application-owned
            // model and inject it into the configuration.
            SBJAssistant(host: .init(), configuration: .init(model: .system))
        }
    }
}
```

Retain the session in the application coordinator if it must survive view dismissal. Call `session.prewarm(factory)` outside the presentation if desired; acquisition and preparation are shared. Acquisition failure permits retry; a nil result is unsupported and is not automatically retried. Preparation failure retains the acquired manager and offers retry in the availability component. Preparation never reads the document or creates an inference session. Call `session.stop()` when abandoning in-flight work, and `session.synchronize()` after independent document changes. Removing a presentation stops presentation-owned audio; it does not reset or abandon a retained conversation. The session supports the same options, vocabulary, injected speech services and error formatter as direct manager construction.

Custom compositions retain a manager explicitly and attach the shared lifecycle once at their root:

```swift
VStack {
    SBJAssistantTranscriptView(viewModel: manager)
    SBJAssistantMutationReviewView(viewModel: manager)
    SBJAssistantAvailabilityView(viewModel: manager)
    HStack {
        SBJAssistantActionView(.speech, viewModel: manager)
        SBJAssistantActionView(.cancelDictation, viewModel: manager)
        SBJAssistantPromptField(viewModel: manager)
        SBJAssistantSendButton(viewModel: manager)
    }
    SBJAssistantActionView(.audit, viewModel: manager)
}
.sbjAssistantLifecycle(viewModel: manager)
```

For a custom composition with asynchronous acquisition, use `SBJAssistantSessionView(session:acquire:content:)`; its content closure receives the retained manager and the shell attaches the shared lifecycle. Do not attach a second lifecycle modifier inside that closure. All components sharing a manager share one draft and submission lifecycle. `SBJAssistantActionsView` groups the secondary controls; `SBJAssistantActionView` exposes speech, cancel dictation, feedback, audit, share and reset individually, retaining their original visibility and their own sheets/confirmation. Message, prompt, send, composer, review, availability, audit and feedback views remain public.

A completely custom UI can bind the manager's draft, display its messages, call `send()`, `stop()` and `reset()`, and use `canSend`, `canEdit`, `canReset` and `isResponding` to configure controls. Run `await manager.monitorAvailability()` for the lifetime of such a presentation and call `manager.endPresentation()` on removal. Alternatively, use the lifecycle modifier. The manager samples provider availability, prepares when ready and not already prepared, and exposes `preparationFailed` for an explicit `prepare()` retry. The consumer owns surrounding navigation and conversation lifetime.

Applications can call `assistant.appendStatus(_:)` to insert a distinct host-originated status message into the live transcript and message event stream, including during a turn or review. Status messages participate in display, search, export and reset. They do not initiate inference, enter provider history, become feedback targets or replace the latest conversational answer for speech and feedback. Runtime evidence remains available through the authorized information-source contract.

## Options

Options are immutable for the lifetime of the manager because optional speech services are established at initialization. The default options enable the available controls; speech and recognition still depend on their services and user activation. `simpleCommands`, `allowsTextInput` and `hasSearch` default to true.

| Option | Behavior |
| --- | --- |
| `hasDiagnostics` | Direct audit button, opening a separate inspector; audit collection remains independent. |
| `hasShareDialog` | Share displayed transcript on supported platforms; audit export is separate. |
| `hasResetButton` | Confirmation-protected reset. Prior audit events are retained. |
| `hasSearch` | Conversation search button and filtering on supported platforms. Disable to present the complete transcript without search controls. Diagnostics search and programmatic search remain independent. |
| `simpleCommands` | One visible inline line when enabled, two when disabled. In the enabled inline editor, Return submits and Option–Return inserts a newline at the caret or replaces the selection. The expanded editor always uses normal multiline editing. No message editor is compiled for watchOS or tvOS. |
| `allowsTextInput` | Shows and enables text entry on platforms with a message editor. |
| `hasSpeechToggle` | Optional spoken completed responses, disabled by default; native service on supported Apple platforms or injected service. |
| `hasMicrophoneToggle` | Dictation replaces the empty-draft send button when a service is available. A nonempty draft always selects Send; unavailable actions are disabled rather than replaced. Finish recognition to populate an editable draft; submit separately. |
| `hasFeedbackDialog` | Local categorical feedback and explicit JSON export, without prompt, answer, audio or document contents. |

The previous `init(showsAudit:allowsTextInput:)` remains a convenience for diagnostic visibility. Speech services may be injected; supported Apple adapters are selected when their options are enabled at initialization. Sharing may contain sensitive text; review before sharing. The audit is an immutable snapshot at inspection time.

## Vocabulary

`SBJAssistantVocabulary` reuses `SBJNomenclature` from SBJLocalization. Pass overrides by the stable keys in `SBJAssistantNomenclature.all`. Override titles, symbols and accessibility descriptors without affecting model instructions or structural nomenclature. A title-only override preserves the original symbol. The default message editor uses `PlaceholderMultilineTextField` from SBJUIVocabulary; assistant vocabulary remains defined by SBJLocalization. Secondary symbol actions and inspector close controls use SBJUIVocabulary’s shared symbol button on supported platforms, retaining assistant-provided nomenclature and explicit dismissal actions. Sharing continues to use SwiftUI ShareLink.

## Behavior and limitations

Autonomous native text and guided native answer generation both display provisional snapshots. Guided tool fields are never presented as answer text; only the completed validated decision can invoke a tool. Custom providers may emit provisional observations or complete without streaming. Inline Markdown is rendered with whitespace preserved; complex Markdown blocks are not separately typeset. Stop cancels inference. After cancellation or a failed exchange, prior displayed messages are not automatically replayed into a replacement session. Speech remains optional and presentation-owned; explicit ratings and opt-in diagnostic feedback are retained by the assistant independently of view lifetime. Document review controls are reusable through SBJAssistantMutationReviewView.

The `SBJStructuredAIPlaygrounds` scheme contains the System Assistant preview. Run it as a live macOS preview on supported Apple hardware; it consumes the production view and system provider.

## Native speech integration

For dictation, the host must provide `NSMicrophoneUsageDescription` and `NSSpeechRecognitionUsageDescription` in its Info.plist. On sandboxed macOS enable Audio Input (`com.apple.security.device.audio-input`); configure speech recognition capability/entitlements where required by the host platform and provisioning. Speech framework authorization and microphone permission are requested only after the user starts dictation. Recognition may use Apple services depending on device configuration. No audio is stored by the assistant. Native audio and recognition require verification on the actual host device, including Mac Catalyst.

`SBJAssistantViewModel` owns optional speech services, draft-only dictation, interruption, and error formatting. The assistant retains typed `.error` messages alongside user and assistant messages. Inference and review execution failures are recorded at their origin; preparation failures surfaced by the manager and audio failures enter the same message stream. Cancellation and rejected stale operations are not conversational failures. Errors survive retries and manager replacement, appear in transcript exports, are excluded from completed provider history and cannot be feedback targets. A custom `displayError` closure formats error text for presentation and export without rewriting stored technical text. Acquisition failure before an assistant exists remains in the acquisition shell. A completed response can be spoken, not provisional text or diagnostic payloads. The `SBJAssistantFeedbackView` records explicit categories and supports local deletion and export.

Call `try assistant.synchronize()` (or `manager.synchronize()`) when an independent host document change occurs. This cancels active inference, invalidates runtime references and pending proposals, and replaces the inference session while retaining static declarations and completed conversation turns. Do not call it reentrantly from the assistant's own commit closure. The host must still advance revisions and atomically check commits. Outstanding external command acknowledgments remain independent.

## Streaming and feedback contracts

`SBJAssistant.provisionalText` and `SBJAssistantEvent.provisionalTextChanged` provide full provisional snapshots, cleared at an exchange boundary, cancellation, failure or completed response. Completed answers enter the conversation and speech playback; errors are conversation entries but never spoken as model responses. Guided structured streaming publishes answer text only while the partial decision has no tool fields; a completed tool decision is validated before dispatch.

The feedback control is available before the first answer so the user can opt in to sanitized lifecycle diagnostic collection. The default inspector displays the latest completed assistant response as its rating target, shows a local-save acknowledgment, and stays open after recording. If the latest message is an error or user message, or a response is in progress, it explains why ratings are unavailable instead of presenting disabled controls. The manager exposes `feedbackTarget` and validates the displayed ID at submission; custom presenters can explicitly rate earlier completed answers through the assistant. Saved ratings and opt-in troubleshooting diagnostics are separate form sections, with share and delete controls shown only when records exist. The default feedback sheet uses a standard Done button with sheet-local dismissal; custom inspectors may supply an explicit close callback. The existing ratings JSON array keeps its original record shape. A completed assistant message ID is recorded in the technical audit with its conversation and turn identifiers (or review identifier for host review receipts). This permits explicit correlation of independently exported ratings and audits, including after a conversation reset. Session configuration events reference the actual prepared registration; requested model and policy settings are recorded separately. Native tool registration is recorded during preparation; submitted prompt observations reference previously recorded content rather than repeating registration. Ratings do not include configuration text or conversation content. `assistant.diagnostics.isEnabled` defaults to false; disabling clears its records. Diagnostic records use closed typed codes, category, phase, outcome, timestamp and optional turn identifier. They never include document IDs, values, prompts, replies or arbitrary error descriptions. They can be inspected, deleted and explicitly exported independently from ratings. Neither feedback artifact is sent automatically or used as inference context. The separate technical audit may contain sensitive content.

For custom composers, `primaryAction`, `canPerformPrimaryAction` and `performPrimaryAction()` form a single action contract. `dictationState` distinguishes startup (including permissions), recording, final transcription and idle. `SBJSpeechInput.recognize(onRecording:)` calls its main-actor callback once capture is ready to finish; the asynchronous result is draft text. Cancel remains available throughout recognition, including startup and final transcription. Use the presentation manager to stop, reset or synchronize while its audio or submission tasks are active.

The empty transcript occupies and centers its message within the transcript viewport, not the composer or availability area. It is replaced by completed messages (including errors), provisional responses, command acknowledgments or active response progress. The populated transcript remains independently scrollable.

The communication audit inspector has a fixed header with icon-only Share, reset and close controls, separate from its bounded scroll view of full-width event rows. On text-input platforms the inspector filters event ID, kind and payload locally, with first/last result navigation. Filtering does not change audit capture or export. On macOS and UIKit platforms supporting the clipboard, each event provides an explicit Copy payload action; inline text selection is disabled to avoid selection gestures competing with sheet controls. Share exports the complete audit snapshot. Done retains the explicit presenter close callback when supplied, with sheet-local dismissal for standalone use. Indicator persistence and interaction follow platform behavior and system preferences. The event envelope and chronological observations are retained; repeated exact audit bodies reference their first recorded event instead of repeating the text.

## Message editor

Hosts embedding the reusable composer in a compact pane can supply its vertical padding through the optional `SBJAssistantComposer` initializer argument. Omitting it retains standard platform padding; horizontal padding remains unchanged.

`SBJAssistantPromptField` adapts the shared vocabulary editor to the manager's existing `draft` binding. The inline editor has a fixed visible height (one or two lines, not a limit on draft content). Its expansion button opens an ordinary multiline sheet using the same binding. Done closes the sheet without sending. No message field is compiled on watchOS or tvOS; their underlying assistant infrastructure remains available.

`SBJAssistantDictationControls` is also available as an independent presentation component on the supported editor platforms. It is supplied to the expanded editor as client-supplied leading toolbar content with icon-only dictation actions. It starts dictation even when the draft is nonempty, appends recognition to the draft, and offers finish or cancel according to `dictationState`. Cancel, failure and sheet dismissal preserve existing text; dismissal cancels unfinished recognition. No audio dependency or assistant-specific semantics enter SBJUIVocabulary.

### Conversation filtering and prompt recall

On text-input platforms the transcript exposes a local, case- and diacritic-insensitive filter of displayed completed messages. Clearing the query restores the full conversation. While a query is active, automatic scrolling to provisional responses and new activity is suspended. Filtering changes neither provider context nor transcript export. The composer provides previous/next prompt actions over submitted user messages in the current conversation. Navigation restores the unfinished draft after the newest prompt; editing recalled text starts a new navigation sequence. Recalling never submits a prompt. Reset clears the cursor. The compact native editor reports first-responder focus to the shared field chrome; its editing and expansion contracts remain unchanged.
