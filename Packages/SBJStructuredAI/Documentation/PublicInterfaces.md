# Public interfaces

Use `SBJAIAvailability.state` and `.isVisible` to decide whether to offer the assistant. `makeAssistant(snapshot:persist:configuration:model:callbacks:)` is main-actor isolated and returns an optional `any SBJAssistantCoordinating & SBJAssistantPresenting`. It returns nil on unsupported platforms; disabled or preparing models still have a presentation state. The native adapter requires FoundationModels, excludes watchOS/tvOS and x86_64, and checks iOS/macOS/Mac Catalyst/visionOS 27 availability. The package declares earlier deployment targets so the host can build without native AI on those systems.

## Factory configuration

All three factory overloads take a required `SBJAIConfiguration` and optional `SBJAICallbacks`. Keep the document's live `snapshot` and optional `persist: SBJAIPersistence<Root>` as direct arguments: they establish access and mutation authority, not model policy. The explicit `model:` overload remains async/throwing and prepares the model; the no-model overload lazily uses the native system model, and `backend:` supplies an already constructed provider. All three capture a copy of configuration on construction.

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
    snapshot: snapshot,
    persist: persist,
    configuration: configuration,
    model: model,
    callbacks: .init(displayError: { "Host: " + $0 })
)
```

`domainInstructions` is required (an empty string is permitted). Defaults are document name `"document"`, traversal `.all`, JSON Schema encoding, autonomous tools, standard hybrid semantic matching (lexical fallback), no diagnostic callback and identity error formatting. `Structure` and `Reasoning` are independent nested value types; hosts can override just the relevant settings. No model or document closure is stored in reusable policy. Change configuration for the next assistant rather than trying to change an existing assistant's strategy. The optional callbacks let the host record structured diagnostic events or customize displayed errors without changing the model’s instructions.

## Host contract

The snapshot closure is called repeatedly. It must fetch the current model, identity, revision and editability from the host each time, rather than close over a fixed initial document. For example, a workspace-backed integration can use a weak capture and an explicit return type:

```swift
let assistant = try await SBJAIAvailability.makeAssistant(
    snapshot: { [weak workspace] () -> SBJAssistantDocument<Character>? in
        guard let workspace, let document = workspace.current else { return nil }
        return .init(id: document.id, revision: workspace.contentRevision,
                     model: document.character, allowsEditing: document.allowsEditing)
    },
    configuration: configuration,
    model: model
)
```

Here `workspace` and `Character` are application-defined types. The explicit closure return type anchors the generic root type. Notify the assistant with `synchronize()` after host document changes. A snapshot is not a persistence mechanism.

`SBJAssistantDocument(id:revision:model:allowsEditing:)` identifies the host snapshot. Supply a closure that returns the current document or nil. Domain instructions are host-provided. The optional persistence callback accepts the candidate root, identity, revision and completion. Without this callback, the assistant is read-only. On successful persistence, atomically validate the expected identity/revision and advance the revision. The default session uses Apple Intelligence on-device; `.privateCloudCompute` remains optional and requires an eligible model and access.

`SBJAssistantCoordinating`: `activate()` and `deactivate()` delimit presentation; `synchronize()` invalidates stale document context; `prewarm()` optionally prepares an idle backend, even before activation; hosts should supply a live snapshot callback and invoke prewarm when the document becomes available; `hasDocument` reports document availability.

`SBJAssistantPresenting`: conversation messages, availability, shortcuts, response/persistence state, pending proposal and feedback are UI inputs. `submit`, `stop`, `startNewSession`, `approve`, `reject` and `selectShortcut` are interaction actions. `exportText` is explicit and may contain sensitive document content if diagnostics are present.

`SBJAssistantView` renders the presentation protocol and accepts `SBJAssistantViewOptions` and optional host content via view-builder slots. `SBJAssistantState` distinguishes ready, unsupported, disabled, preparing and unknown. Only ready permits chat; unsupported hides the entry point.

## Model-facing behavior

An autonomous session receives the complete declared schema in the selected `SBJStructuralEncoding` when it fits, or an explicitly partial outline with structural discovery tools. The complete domain instructions are retained. The default is `SBJJSONSchemaStructuralEncoding()`; alternatively pass `SBJJSONSchemaStructuralEncoding(useReferences: false)`, `SBJYAMLStructuralEncoding()` (anchors enabled), `SBJExpandedKeyPathEncoding()` or `SBJYAMLStructuralEncoding(useAnchors: false)` as `configuration.structure.encoding`. Each supports `includeDocumentInInstructions: true` to append a separate snapshot data section; the default is false. Tools remain authoritative. `SBJSemanticReadSnapshot.structuralDescription()` returns the expanded listing as a compatibility convenience independently of instance contents. In the expanded representation each row contains a comma-separated key path, optional trailing container tag and comment aliases. The model selects relevant paths by meaning; Swift validates concrete tool arguments. The artificial root word is not a path component or a factory parameter. Native paths are arrays of strings. `*` is an unspecified array/dictionary member; `@n` is a one-based array ordinal. The complete schema is measured against the selected model’s context budget when metrics are available; it is not silently truncated. See [Adaptive context](AdaptiveContext.md) for the reduced mode and discovery contracts.

Autonomous sessions enable `readValue`, `readKeys`, `readDescription`, `readCollectionState`, `findPaths`, `discoverStructure` and `findMembers`. `mutateValue` and `mutateCollection` are enabled for editable structurally mutable documents with persistence. Changes require explicit review, typed validation and successful host persistence. Guided reasoning uses the same transaction for scalar edits; it does not expose the full collection mutation tool. See [Architecture](Architecture.md) for details.

## Model selection and availability

| Selection | When to use it |
| --- | --- |
| `.noAI` | Deliberately disable the native assistant; returns nil. Available on all builds. |
| `.system` | Apple's on-device system language model. A good starting point without a separately installed model. |
| `.privateCloudCompute` | Apple's cloud-backed model, when available and appropriate for the application's data policy. This is not an on-device-only choice. |
| `.model(instance, availability: ...)` | A host-created Foundation Models `LanguageModel`; the host owns resource loading and can provide a custom availability callback (default `.ready`). |
| `.url(URL)` | Reserved resource-directory selection. The loader is not implemented and the factory throws; use an injected model instead. |
| `backend:` factory overload | A host-supplied `SBJAIBackend`, for a provider that does not use the native model enum. |

The factory without `model:` or `backend:` uses the system model and prepares lazily. The explicit model factory is asynchronous and prepares the chosen model before returning the assistant. Neither factory needs to read the document during construction. On unsupported runtimes, native factories return nil. Native model injection requires OS 27. Builds without native model support expose only `.noAI` in `SBJAIModel`; Intel builds also disable the external-backend factory. `SBJAIModel.enabled` describes the selection, not actual runtime availability.

Use `SBJAIAvailability.state(for:)` and `.isVisible(for:)` for a selected native model. `supportsBackend` checks native SDK/runtime support independently of the selected model's availability. The static `state` and `isVisible` properties refer to the system model. The returned assistant's `availabilityState` also reflects whether the selected backend can supply the requested reasoning capability.

| State | UI behavior |
| --- | --- |
| `.ready` | Chat is available, subject to document and lifecycle state. |
| `.unsupported` | Hide the assistant entry point. |
| `.disabled` | Explain how to enable the provider where applicable. |
| `.preparing` | Show preparation progress state. |
| `.unknown` | Provider readiness is not established; do not submit chat requests. |

Injected native providers can implement `SBJAIModelPreparing` and `SBJAIModelMetrics` for preparation and measurements. Missing provider metrics are not substituted with system-model measurements.

## Application instructions and diagnostics


Ordinary conversation policy is host-owned and belongs in domain instructions. For example, supply “Respond naturally to general conversation” if the application wants social exchanges, or constrain discussion to its domain. A guided `respond` decision does not require a document lookup: it uses an empty path and selectors, an empty replacement value, and response text in `detail` (Apple numbered declaration ID 0). The UI displays that response directly, without a document-evidence annotation. These instructions express policy, not a guarantee that the model will comply. The framework applies key-path output rules only to explicit key-path requests. Built-in instructions contain no illustrative schema examples. Mutation guidance is included only when the document is editable, its root supports mutation, and a persistence callback is supplied (the same policy as mutation tool registration). Public instruction inspection conveniences default to read-only guidance; pass `allowsMutation: true` to inspect editable-session instructions.

`SBJAssistantMessage` separates conversational `text` from optional host-retrieved `evidence`. The built-in `SBJAssistantView` shows evidence in italics on a separate line when `SBJAssistantViewOptions.hasDiagnostics` is true. The default initializer leaves evidence nil, so existing user, diagnostic and error messages remain valid. Custom views can display or hide evidence independently; explicit `exportText` includes it even when hidden.

The assistant diagnostic interface exposes native tool definitions and execution traces, or guided retrieval, projection and provider-call traces. See [Context and diagnostics](AdaptiveContext.md) for interpreting these traces. These are local diagnostics, not additional model instructions. Exports may contain current document values and mutation arguments. Known declared key-path queries are instructed not to invoke tools; unfamiliar concepts may use semantic retrieval; the execution trace verifies actual behavior rather than assuming model compliance.


## External AI providers

Implement `SBJAIBackend`, `SBJAISessionTools`, `SBJAISession` and `SBJAIHistory` on the main actor. Pass the backend through the `backend:` factory overload instead of `model:`. Use the supplied backend's availability or the returned assistant's availability for external providers; the static native model availability APIs do not describe an external backend. Intel distributions remain disabled.

The backend's `makeTools(_:)` receives a session request. Call `try request.portableTools(tokenCount:contextCapacity:)` to obtain the ordered permitted tools. Each `SBJAIProviderTool` provides `descriptor`, `argumentSchema` (JSON Schema data), and `call(arguments:)`. Register those definitions with the chosen provider and forward its JSON arguments to `call`. Unknown metrics should return nil. The external provider must retain errors from tool registration and propagate them during session use, rather than inventing tools. Session history and recovery checkpoints remain provider-owned. Mutation approval, document revision checks and persistence remain coordinator-owned. The test `SBJExternalBackendTests.swift` imports only the public module and shows the complete adapter pattern.

`SBJSemanticReadSnapshot.semanticCatalog` exposes the authoritative declaration catalog. It is separate from the existing flattened model-facing structural encodings.

## Semantic retrieval

All assistant factories accept `configuration.reasoning.semanticMatching` independently of model/backend and structural encoding. The default combines Apple English sentence embeddings and lexical matching on supported Apple silicon platforms. See [Semantic retrieval](SemanticRetrieval.md) for the strategy, index, tool contract, ranking policy and limitations.
