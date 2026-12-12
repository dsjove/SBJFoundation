# Public interfaces

The normative [Design principles](DesignPrinciples.md) govern this implementation.

Use `SBJAIAvailability.state(for: configuration)` and `.isVisible(for: configuration)` to decide whether to offer the assistant. A configuration with `isEnabled: false` hides the assistant and prevents construction without querying its provider. The selection-only overloads report provider state independently of host policy. `makeAssistant(document:configuration:callbacks:commands:)` is main-actor isolated and returns an optional `any SBJAssistant`. It returns nil on unsupported platforms; disabled or preparing models still have a presentation state. The native adapter requires FoundationModels, excludes watchOS/tvOS and x86_64, and checks iOS/macOS/Mac Catalyst/visionOS 27 availability. The package declares earlier deployment targets so the host can build without native AI on those systems.

## Factory configuration

The single async, throwing factory takes an immutable `SBJAIConfiguration`, optional `SBJAICallbacks`, and an optional host-owned `SBJAICommandExecution`. Select the language model or external provider in `configuration.languageModel`. Supply a single `SBJAssistantDocumentAccess<Root>` as `document`; it describes live access and commit capability, not language-model policy. System and external providers prepare lazily; other native selections prepare before construction returns.

```swift
let configuration = SBJAIConfiguration(
    domainInstructions: "The business domain is Role Playing Game.",
    documentName: "Character",
    structure: .init(
        traversalOptions: .all,
        encoding: SBJJSONSchemaStructuralEncoding()
    ),
    reasoning: .init(
        strategy: .guided,
        semanticMatching: SBJAILexicalSemanticMatching()
    )
)
let assistant = try await SBJAIAvailability.makeAssistant(
    document: documentAccess,
    configuration: configuration,
    callbacks: .init(displayError: { "Host: " + $0 })
)
```

`domainInstructions` is required (an empty string is permitted). Defaults are document name `"document"`, traversal `.all`, JSON Schema encoding, autonomous tools, standard hybrid semantic matching (lexical fallback), automatic retrieval hints enabled, deny-all method authorization, no diagnostic callback and identity error formatting. `Structure` and `Reasoning` are independent nested value types; hosts can override just the relevant settings. Language-model selection is part of reusable policy; document access are not. Change configuration for the next assistant rather than trying to change an existing assistant's strategy. The optional callbacks let the host record structured diagnostic events or customize displayed errors without changing the model’s instructions.

Set `reasoning: .init(strategy: .guided, automaticRetrievalHints: false)` (or use `.autonomousTools`) to disable automatic lexical/embedding and expression-based member hints. Explicit model-requested discovery, the configured matching strategy for explicit search, and historical reference handling remain available. This changes navigation assistance, not interpretation or authority.

## Host contract

`SBJAssistantDocumentAccess<Root>` is the application-owned live content adaptor. Construct it with `read:commit:` or explicitly use `.readOnly(read:)`. The read operation supplies current identity, content revision, content, editability and isolation; nil means no document. The commit operation accepts the exact human-confirmed candidate and its expected original snapshot. Both run on the main actor. Commit is synchronous and throwing so the owner can compare and replace content without suspension. It must atomically verify identity, revision, current editability and structural equivalence, accept the replacement, advance the content revision and return; on error it must leave content unchanged. Storage and asynchronous saving are outside the adaptor. An applied result means live content was accepted, not that a file was saved.

```swift
let documentAccess = SBJAssistantDocumentAccess<Character>(
    read: { contentOwner.currentStructuralSnapshot() },
    commit: { candidate, expected in
        try contentOwner.replaceContent(candidate, expected: expected)
    }
)
let assistant = try await SBJAIAvailability.makeAssistant(
    document: documentAccess,
    configuration: configuration
)
```

The content-owner methods are illustrative application-owned operations, shared with ordinary editors. No application document type needs to depend on StructuredAI. Supply `.valueSemantic` only for audited value-semantic content, or a custom `SBJStructuralIsolation` that detaches mutable descendants. The assistant rechecks live identity, revision, authority and structural content before approval and commit. `synchronize()` is an optional proactive context refresh, not a host confirmation obligation. Use an existing canonical document revision when available; a broader document revision can conservatively invalidate proposals after unrelated edits.

Both reasoning strategies expose mutation requests regardless of authority. The actor denies unauthorized operations; a writable declaration is not editing permission. The transaction isolates candidates, checks invariants and computes actual differences before mandatory human confirmation. Approval rechecks the original content and invariants and commits only that reviewed candidate. Rejection leaves live content unchanged. External command authority is separate.

`SBJAssistant` composes the lifecycle and presentation contracts.

`SBJAssistantCoordinating`: `activate()` and `deactivate()` delimit presentation; `synchronize()` invalidates stale document context; `prewarm()` optionally prepares an idle backend, even before activation; hosts supply live document access and may invoke prewarm when the document becomes available; `hasDocument` reports document availability.

`SBJAssistantPresenting`: conversation messages, availability, shortcuts, response/commit state, pending document proposal, optional external command executor (`commands`), and feedback are UI inputs. `submit`, `stop`, `startNewSession`, `approve`, `reject` and `selectShortcut` are interaction actions. `exportText(vocabulary:)` is explicit and may contain sensitive document content if diagnostics are present.

`SBJAssistantView` renders the presentation protocol and accepts `SBJAssistantViewOptions` and optional host content via view-builder slots. `SBJAssistantState` distinguishes ready, unsupported, disabled, preparing and unknown. Only ready permits chat; unsupported hides the entry point.

## Model-facing behavior

An autonomous session receives the complete declared schema in the selected `SBJStructuralEncoding` when it fits, or an explicitly partial outline with structural discovery tools. The complete domain instructions are retained. The default is `SBJJSONSchemaStructuralEncoding()`; alternatively pass `SBJJSONSchemaStructuralEncoding(useReferences: false)`, `SBJYAMLStructuralEncoding()` (anchors enabled), `SBJExpandedKeyPathEncoding()` or `SBJYAMLStructuralEncoding(useAnchors: false)` as `configuration.structure.encoding`. Each supports `includeDocumentInInstructions: true` to append a separate snapshot data section; the default is false. Tools remain authoritative. `SBJExpandedKeyPathEncoding().encodeKeyPaths(snapshot)` returns the expanded declaration listing independently of instance contents. In the expanded representation each row contains a comma-separated key path, optional trailing container tag and comment aliases. The model selects relevant paths by meaning; Swift validates concrete tool arguments. The artificial root word is not a path component or a factory parameter. Native paths are arrays of strings. `*` is an unspecified array/dictionary member; `@n` is a one-based array ordinal. The complete schema is measured against the selected model’s context budget when metrics are available; it is not silently truncated. See [Adaptive context](AdaptiveContext.md) for the reduced mode and discovery contracts.

Autonomous sessions enable `readValue`, `readKeys`, `readDescription`, `readCollectionState`, `findPaths`, `discoverStructure` and `findMembers`. `mutateValue` and `mutateCollection` are available regardless of editing authority. Changes require explicit human confirmation, typed validation and successful content commit. Guided reasoning uses the same transaction for scalar edits and authorized semantic-method proposals; it does not expose the full collection mutation tool. Semantic methods are discoverable in guided reasoning but cannot execute without an explicit `configuration.reasoning.methodAuthorization` policy. See [Semantic methods](SemanticMethods.md) and [External commands](ExternalCommands.md) for the host contracts. See [Architecture](Architecture.md) for details.

## Model selection and availability

| Selection | When to use it |
| --- | --- |
| `.noAI` | Deliberately disable the native assistant; returns nil. Available on all builds. |
| `.system` | Apple's on-device system language model. A good starting point without a separately installed model. |
| `.privateCloudCompute` | Apple's cloud-backed model, when available and appropriate for the application's data policy. This is not an on-device-only choice. |
| `.native(instance, availability: ...)` | A host-created Foundation Models `LanguageModel`; the host owns resource loading and can provide a custom availability callback (default `.ready`). |
| `.url(URL)` | Reserved resource-directory selection. The loader is not implemented and the factory throws; use an injected model instead. |
| `.backend(backend)` | A host-supplied `SBJAIBackend`, for a provider that implements the shared backend contract. |

The default `.system` selection prepares lazily. Native injection requires OS 27 and compatible SDK/architecture support; the other selection cases can be expressed on all builds. Native selections return nil on unsupported runtimes. External providers may be constructed independently of native platform support. `SBJLanguageModelSelection.enabled` describes whether AI was requested, not provider readiness.

Use `SBJAIAvailability.state(for: configuration.languageModel)` and `.isVisible(for:)` for the selected provider. `supportsNativeBackend` checks Apple adapter SDK/runtime support independently of readiness. The static `state` and `isVisible` properties refer to the system model. The assistant's `availabilityState` also reflects reasoning capability.

| State | UI behavior |
| --- | --- |
| `.ready` | Chat is available, subject to document and lifecycle state. |
| `.unsupported` | Hide the assistant entry point. |
| `.disabled` | Explain how to enable the provider where applicable. |
| `.preparing` | Show preparation progress state. |
| `.unknown` | Provider readiness is not established; do not submit chat requests. |

Injected native providers can implement `SBJLanguageModelPreparing` and `SBJLanguageModelMetrics` for preparation and measurements. Missing provider metrics are not substituted with system-model measurements.

## Application instructions and diagnostics


Ordinary conversation policy is host-owned and belongs in domain instructions. For example, supply “Respond naturally to general conversation” if the application wants social exchanges, or constrain discussion to its domain. A guided `respond` decision does not require a document lookup: it uses an empty path and selectors, an empty replacement value, and response text in `detail` (Apple numbered declaration ID 0). The UI displays that response directly, without a document-evidence annotation. These instructions express policy, not a guarantee that the model will comply. The framework applies key-path output rules only to explicit key-path requests. Built-in instructions contain no illustrative schema examples. Both strategies describe intent independently of permission; the actor denies unauthorized execution. Public instruction inspection uses the same authority-independent operation guidance.

`SBJAssistantMessage` separates conversational `text` from optional host-retrieved `evidence`. The built-in `SBJAssistantView` shows evidence in italics on a separate line when `SBJAssistantViewOptions.hasDiagnostics` is true. The default initializer leaves evidence nil, so existing user, diagnostic and error messages remain valid. Custom views can display or hide evidence independently; explicit `exportText(vocabulary:)` includes it even when hidden.

The assistant diagnostic interface exposes current native tool definitions and execution traces, or guided retrieval, projection and provider-call traces. `communicationAudit: [SBJAssistantAuditTurn]` exposes session-local retained records, independent of the latest-request diagnostics. Each Codable record includes turn identity, expression, start time, source revision, provider, strategy, build, status, lifecycle events, diagnostic strings and optional provider-reported transcript. `exportText(vocabulary:)` includes the retained records. The built-in view shows expandable turns with communication/outcome, diagnostic and provider-transcript sections. Records are cleared on conversation reset, deactivation or document identity change, not on successful same-document mutation. See [Context and diagnostics](AdaptiveContext.md) for interpreting these traces. These are local diagnostics, not additional model instructions. Exports may contain current document values and mutation arguments. Known declared key-path queries are instructed not to invoke tools; unfamiliar concepts may use semantic retrieval; the execution trace verifies actual behavior rather than assuming model compliance.


## External AI providers

Implement `SBJAIBackend`, `SBJAISessionTools`, `SBJAISession` and `SBJAIHistory` on the main actor. Pass the backend through the `.backend(backend)` instead of `model:`. Use the supplied backend's availability or the returned assistant's availability for external providers; the static native model availability APIs do not describe an external backend. Host policy is controlled by `SBJAIConfiguration.isEnabled`.

The backend's `makeTools(_:)` receives a session request. Call `try request.portableTools(tokenCount:contextCapacity:)` to obtain the ordered operation tools. Each `SBJAIProviderTool` provides `descriptor`, `argumentSchema` (JSON Schema data), and `call(arguments:)`. Register those definitions with the chosen provider and forward its JSON arguments to `call`. Unknown metrics should return nil. The external provider must retain errors from tool registration and propagate them during session use, rather than inventing tools. Session history and recovery checkpoints remain provider-owned. Mutation approval and document revision checks remain coordinator-owned; commit is delegated to the content owner. The test `SBJExternalBackendTests.swift` imports only the public module and shows the complete adapter pattern.

`SBJSemanticReadSnapshot.semanticCatalog` exposes the authoritative declaration catalog. It is separate from the existing flattened model-facing structural encodings.

## Semantic retrieval

The assistant factory accept `configuration.reasoning.semanticMatching` independently of model/backend and structural encoding. The default combines Apple English sentence embeddings and lexical matching on supported Apple silicon platforms. See [Semantic retrieval](SemanticRetrieval.md) for the strategy, index, tool contract, ranking policy and limitations.


## Presentation vocabulary

`SBJAssistantVocabulary` holds immutable presentation descriptors keyed by the stable identifiers in `SBJAssistantNomenclature.all`. Supply localized or application-specific descriptors through the SwiftUI environment:

```swift
SBJAssistantView(assistant: assistant)
    .assistantVocabulary(.init(overrides: [
        "speakerAssistant": .init(title: "Recipe helper"),
        "prompt": .init(title: "Ask about this recipe")
    ]))
```

The vocabulary applies to assistant controls, command review, availability views, feedback, accessibility descriptors and transcript labels. Provide complete descriptors for overridden keys, including symbols and accessibility metadata where needed. Unspecified keys use the canonical English descriptors. The host may build the dictionary from its own localization resources. `exportText(vocabulary:)` accepts the same vocabulary for non-view exports. Provider messages and execution errors are independent; use `SBJAICallbacks.displayError` for host-specific error formatting. Structural keys, tool arguments, diagnostic codes and generated responses are not translated by this presentation mechanism.

## Test and source identity

Application-level integration tests use `SBJStructureSampleModel`. Small fixtures cover isolated structural edge cases, including opaque scalar roots and specialized collection identity. The shared test plan runs deterministic tests by default; opt-in model evaluations are described in [Evaluation](Evaluation.md).

Run `python3 Scripts/source_identity.py` from the package directory when preparing a distributed source revision. The script hashes relative paths and bytes of Swift files under `Sources`, plus `Package.swift`, excluding the generated identity itself. `--check` verifies that the embedded fingerprint matches the distributed sources. The identifier is a source fingerprint, not a compiler or binary fingerprint.

See [Communication and auditing](CommunicationAudit.md) for privacy, retention and evaluation guidance. The audit journal has no execution authority and is never submitted to inference.
