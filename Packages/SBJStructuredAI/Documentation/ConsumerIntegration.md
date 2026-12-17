# Consumer integration

The core types are `SBJAIConfiguration`, `SBJAIHost<Root>`, `SBJAssistant<Root>` and `SBJAssistantViewModel<Root>`. `SBJAssistantSession<Root>` optionally manages application-owned asynchronous acquisition and retains the manager. A consumer retains its assistant and gives the default view or reusable components the same instance. See [Public API](PublicInterfaces.md) and [Presentation](Presentation.md). No prototype package is a runtime dependency.

## Application-owned conversational behavior

Supply domain, conversational tone, persona and style through `SBJAIConfiguration.domainInstructions`; select verbosity through the public configuration when needed. The framework owns structural communication and capability enforcement, not the application's conversational identity. See [Instruction contract](InstructionContract.md) for instruction ownership.

## Host lifecycle

1. Determine model availability before presenting the assistant. `.unsupported`, `.disabled` and `.unavailable` are distinct; `.ready` permits preparation. Use `.none` for explicitly disabled inference. Native Foundation Models declarations are conditionally compiled off Intel.
2. Supply a type-only host for declaration discovery, or a live reader that returns the current document identity, revision and content. A temporarily missing live document returns nil, not a fictitious empty model.
3. Enable document edits only when the host can atomically compare identity and revision, commit the exact isolated candidate and immediately return the advanced revision. Supply genuine structural isolation; `.valueSemantic` is appropriate only when the entire mutable model graph has value semantics. Otherwise keep the host read-only: use `SBJStructuralDocument(id:revision:content:)` and supply only `SBJAIHost(read:)`, without a commit closure, authorized methods or commands. The read-only document initializer supplies no detached invocation authority.
4. Authorize declared methods individually. Require review by default for document mutations and external commands. Only explicit host policy may allow automatic execution; model text never grants approval.
5. Call `session.synchronize()` or `manager.synchronize()` when using a retained presentation; call `try assistant.synchronize()` for core-only integration after independent edits, document selection changes or loss of access. Do not invoke synchronization reentrantly from the assistant's own synchronous commit closure. Retain the assistant across view recreation; cancel when abandoning in-flight work. A command already dispatched may still acknowledge later.
6. For core-only integration prepare with `try await assistant.prepare()`. The default view and custom lifecycle modifier manage presentation readiness. For an asynchronous app-owned model factory, use a retained `SBJAssistantSession` and `SBJAssistantView(session:acquire:)`; optionally call `session.prewarm(factory)` before presenting. A failed model preparation can be retried without acquiring a new assistant. `prepare()` loads model resources without reading the host. The public manager exposes review, draft, speech, feedback and diagnostics.

## Prototype migration

Use the concrete `SBJAssistant<Root>` in place of the prototype's coordination/presentation protocol existentials. Replace prototype availability factories with explicit host and configuration construction, and use `prepare()` and `cancel()` for lifecycle. Use the observable manager or default view rather than calling prototype activation/deactivation. Preserve application-owned vocabulary, errors, authorization and domain instructions. YAML without anchors is the recommended default, not an empirically optimized choice. Unsupported evidence encodings fail rather than falling back.

## Native permissions and deployment

When using native dictation supply `NSMicrophoneUsageDescription` and `NSSpeechRecognitionUsageDescription`, plus platform-required sandbox audio-input permissions. Speech services can be injected independently of the model. The package retains its existing deployment targets; native inference requires the OS/SDK/hardware guarded by the provider adapter. Test Intel, supported Apple Silicon and other consumer platform configurations independently.

See [Testing](Testing.md) for deterministic and opt-in native inference evaluation. Treat transcripts, audit exports and feedback as separate artifacts; audit records may include sensitive document data and should only be shared deliberately.
