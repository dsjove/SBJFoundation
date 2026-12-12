# Strategies and architecture

The normative [Design principles](DesignPrinciples.md) govern this implementation.

SBJStructuredAI translates natural-language requests into operations on annotated Swift data. The central boundary is simple: **the model interprets meaning; Swift resolves, validates and executes**. Correct execution does not guarantee correct interpretation. A valid read of the wrong property is still a wrong answer.

## Responsibilities

| Layer | Responsibility |
| --- | --- |
| Host application | Domain and conversational policy, document identity/revision, presentation integration and persistence |
| SBJStructure | Declared types, names, aliases, atomicity, constraints, collection identity and mutation primitives |
| Semantic matching | Rank declarations that may be relevant to the expression |
| Structural encoding | Represent declared shape and live semantic data for the model |
| Reasoning strategy | Select operations, obtain evidence and synthesize a response |
| Provider | Model availability, inference, capabilities and provider-specific metrics |
| Coordinator and transaction | Lifecycle, frozen snapshots, validation, cancellation, approval and content commit |

The strategies are independent configuration choices, not successive steps a user must implement. A provider with guided capability can use either reasoning strategy, and both can use lexical or embedding-assisted matching. Configuration is captured at assistant construction. The host can create a new assistant to change it.

## Which strategy should I choose?

Autonomous tool calling gives the model a set of tools and lets it plan a sequence of calls. This can be useful for complex discovery, multi-step questions and collection mutations. Its cost and reliability depend on whether the model can choose appropriate tools, interpret their results, and stop when it has enough evidence. Context and tool-call overhead can be substantial on smaller models.

Guided reasoning moves orchestration into Swift. The model selects an operation and declaration from a bounded projection, and Swift performs deterministic member resolution and execution. The model can request discovery or clarification and receives evidence for answer synthesis. This reduces the burden of free-form tool planning, but interpretation and synthesis can still fail. Guided reasoning currently supports scalar mutation rather than the entire autonomous collection mutation surface. Use `.customGuided` when supplying a different interpretation/synthesis implementation. See the detailed reasoning sections below.

Semantic matching helps the model find the right declaration, not the right instance or value. Lexical matching is inexpensive and useful with descriptive metadata. Hybrid matching can discover related concepts through embeddings, at extra preparation/search cost. Neither replaces model reasoning. See [Semantic matching](SemanticRetrieval.md).

Structural encodings primarily determine the representation of the autonomous schema and the rendering of semantic values/read results. Guided interpretation uses its own numbered declaration projection rather than submitting the entire configured schema. JSON Schema is compact and familiar to many models; YAML expresses nested structure with less punctuation; expanded paths expose all projected paths directly. Measure the tradeoff on your own model and document.

### Traversal and exposure

`configuration.structure.traversalOptions` selects which annotated properties SBJStructure exposes. `.all` includes discoverable stored and computed, read-only and read-write properties at public, package and internal visibility; presentation-excluded properties are omitted. `.editor` restricts the access dimension to read-write properties. `.definition` includes presentation-excluded properties as well. Individual flags can be combined; storage, mutability and visibility dimensions combine restrictively. Private and fileprivate declarations are not discoverable. Atomic properties remain leaves rather than exposing their internal structure. Use the narrowest exposure appropriate for your application. Writability in a declaration is a structural property, not permission to edit a particular document.

## Provider boundary

The coordinator depends on `SBJAIBackend`, `SBJAISessionTools`, `SBJAISession` and `SBJAIHistory`, not on Foundation Models. The Apple adapter handles native `@Generable` outputs, tool registration, availability and native history. External adapters use the same shared tool definitions and deterministic executors through `SBJAISessionToolsRequest.portableTools(tokenCount:contextCapacity:)`. Guided support is an optional backend capability. See [Integration](PublicInterfaces.md).

The internal `SBJAIContext<Root>` contains configuration, backend, document access, optional command executor and callbacks. It does not own mutable conversation state or transactions. The observable coordinator orchestrates `SBJAIRequestLifecycle` (turn identity and cancellation), `SBJAISessionState` and `SBJAISessionPreparation` (document-version snapshots, provider sessions and preparation), `SBJAIInstructionPreparation` (instruction budgets), `SBJAIGuidedHistory` (document-scoped references), `SBJAICoordinatorDiagnostics` (current-request diagnostic and evaluation evidence), `SBJAssistantAuditJournal` (retained, document-scoped communication evidence), and `SBJAIMutationWaiter` (the suspended native mutation receipt). `SBJAssistantTransaction` owns staged document changes and commit. Tool callbacks are scoped to the current session and document revision; stale preparation and request tasks cannot complete a newer operation. Provider metrics must describe the selected model; unknown values remain unknown. The library does not substitute Apple system-model metrics for another provider.

## Structural catalog and live data

A snapshot contains a canonical `semanticCatalog`, a static model-facing structural projection, an immutable `semanticIndex`, and live semantic data. The catalog comes from SBJStructure and is independent of which collection members happen to exist. The projected wire paths fold optional wrappers and dictionary value paths and group compatible enum payloads. Atomic annotations prevent structural descent. Recursive declarations that cannot be represented completely are rejected by the current projection; not every nested optional layer has a distinct wire selector.

Collection semantic names are not programmatic identity. Dictionary keys remain the address; explicit semantic names are preferred for display and matching, otherwise the key supplies the fallback. Duplicate display names may require clarification. Array ordinals refer to the current snapshot, not stable IDs. Set content selectors must uniquely identify a member. The static index contains no current member values. The actual snapshot and transaction are authoritative for reads and writes.

## Structural encoding and deterministic addressing

`SBJStructuralEncoding` is a model-independent, Sendable protocol. Select it independently of `SBJLanguageModelSelection` through `configuration.structure.encoding` in any assistant factory. Its responsibilities are piecemeal schema, key-path, optional read and document guidance; schema and document encoding; value and typed read-result rendering. Full-instruction assembly is owned by the context and common session policy, not a strategy requirement. The public `instructions`, `baseInstructions(domain:)` and `completeInstructions(domain:snapshot:)` helpers remain available as convenience methods for inspection. The common snapshot exposes `schemaRoot` and `documentValue`; strategy implementations do not need Foundation Models. The default read-result renderer is reusable with a strategy's own value encoder.

| Strategy | Configuration | Representation |
| --- | --- | --- |
| Expanded key paths | `SBJExpandedKeyPathEncoding()` | Full root-relative path listing |
| YAML without anchors | `SBJYAMLStructuralEncoding(useAnchors: false)` | Nested declared field mapping |
| Compact JSON Schema (default) | `SBJJSONSchemaStructuralEncoding()` | Declared schema with size-saving named references |
| Anchored YAML | `SBJYAMLStructuralEncoding(useAnchors: true)` | Mapping with reusable identical non-leaf bodies |

Each strategy lives in its own directory under `Core/StructuralEncoding`. The shared tree preserves declared structure independently of live contents; the expanded path listing is a projection, not the canonical schema. `structuralDescription()` is a convenience for the expanded projection. YAML schema leaves omit explicit null values; live document and tool values retain their existing encoding. YAML uses compound tags before keys and alias comments. Anchors are defined in dependency order and reuse identical emitted child bodies regardless of Swift type identity or the referencing field name, tags or aliases. Child names, order, tags, aliases and descendants must match. Repetition alone currently determines anchor eligibility, not measured token savings. The YAML document is a semantic projection, not a persistence format.

All strategies default to `includeDocumentInInstructions: false`. Opt in to append the current document snapshot as a separate data section; the declared schema still defines paths and tools remain authoritative. Do not confuse a live snapshot with declared schema or instructions.

### Representation tradeoffs

For a document with a `Servings` property, an expanded listing might contain `servings`, a YAML prompt might contain `servings:` beneath `document:`, and JSON Schema might describe the property as `"Servings":{}` beneath `properties`. These are descriptions of the declared field, not its value. A live read might return `value: 4`. The library uses the same structural meaning and typed value regardless of how that representation is rendered.

Use JSON Schema references when repeated structural bodies make a compact schema smaller. Disable them with `useReferences: false` if your model struggles to follow references. YAML anchors similarly reduce repetition but require the model to resolve anchor labels; the anchored prompt contains forward references and is YAML-like model input rather than a standard YAML persistence file. `useAnchors: false` keeps child structure explicit. Expanded paths avoid both nesting and reference resolution at the cost of repeated ancestor names. A custom `SBJStructuralEncoding` is appropriate when a provider benefits from another representation; keep addressing and typed read semantics intact.

### JSON Schema grammar

The root is the document schema itself. `properties` preserves declared canonical names and order, `description` lists aliases, and `required` lists nonoptional properties. Leaves are unconstrained (`{}`). Arrays use `items`; dictionaries and searchable sets use `additionalProperties`, with `x-set: true` distinguishing set layers for existing path rules. Inner optional wrappers use `anyOf` with null. Named `$defs`/`$ref` reuse identical non-leaf bodies when they reduce compact UTF-8 size; `useReferences: false` disables reuse. This is a discovery projection, not a persistence or validation contract. Semantic resolution and tool argument contracts are independent of the selected encoding.

### Expanded key-path grammar

`SBJStaticReadStructure` projects the SBJStructure semantic declaration catalog, independently of current instance contents. The expanded strategy projects its `SBJKeyPathSchema` tree into an ordered listing of root-relative paths. Repeated structures are emitted independently at every location. The listing includes compound fields as well as leaves; optional absence, empty collections and inactive enum payloads do not hide declared descendants. It respects traversal options, declared enum metadata and configured collection names.

With the expanded strategy, the session receives the application instructions, library session instructions, and the complete listing after `─── key paths ───`. One row contains one complete comma-separated path, omitting the artificial root. Display names and alternative names are lowercased; comments after `#` contain comma-separated alternative names for the terminal field. A trailing `!` followed by `a`, `d`, `s`, `o` in outer-to-inner order describes nested arrays, dictionaries, sets and optionals. Quote unusual names containing delimiters. The tag and comment are metadata, not components.

When descending through a collection, the expanded listing includes one `*` for each array or dictionary layer. Optional and set layers contribute no structural wildcard. Addressing the collection itself does not add a wildcard. Dictionary selectors directly address their values in model-facing paths; the typed Swift API retains explicit entry key/value fields. Set member selection remains mandatory for concrete instance operations. The model selects complete paths using the meaning of their words, ancestors, synonyms and alternative names; it does not invent fields, rename keys or reconstruct the schema. Return requested structural paths in document order, without metadata.

Native tools accept root-relative `[String]` key components, not a comma-delimited string. Quoted names in the listing denote a single literal key; quotation marks are not part of the tool argument. Concrete member keys come from tools or a supplied one-based `@n` array position. Replace structural wildcards with concrete member keys for instance operations. Never guess an ambiguous member or infer fields from the question in Swift.

## Autonomous tools and collection negotiation

| Tool | Responsibility |
| --- | --- |
| `readValue` | Read current values |
| `readKeys` | List available member keys and names |
| `readDescription` | Inspect declared metadata, type, constraints and choices |
| `readCollectionState` | Read count, optional presence, member count and state |
| `findPaths` | Rank declaration templates by field concepts |
| `discoverStructure` | Page immediate structural declaration branches |
| `findMembers` | Search or page addressable live collection keys |
| `mutateValue` | Propose a validated leaf replacement |
| `mutateCollection` | Count or propose a validated collection operation |

All read tools are registered for an autonomous document session. Mutation request tools are always registered; the actor checks authority when executing. The actual registered tools are reflected in native transcript diagnostics.

Static schema is separate from live membership and values; session instructions do not include a separate complete live collection index. The model requests relevant keys through `readKeys`, or receives a `memberRequired` result when an operation reaches an unresolved member. The result specifies whether to insert or replace and the one-based component position in the root-relative argument. The model selects a returned key using natural-language reasoning and supplies the completed path. Set members may require inserting a component even when the structural path has no wildcard.

Return relevant member keys, with deterministic ordinal alternatives where necessary. Never silently choose among ambiguous matches. Invalid or stale keys produce explicit failures or actionable negotiation results. No global runtime instance IDs or separate scope argument are needed. Collection member names are independent of member addressing. Explicit configured name hints can contribute a read-only optional synthetic name for a compound member without a declared name; no positional or value fallback is emitted as a synthetic name. Content selectors traverse only exposed scalar values and require exactly one matching member.

## Validation and execution

Validate paths, member identity, optional presence, active enum payloads, applicable constraints and business rules in Swift. Keep unset, empty, inactive, missing, ambiguous and invalid conditions distinguishable. Never invent values, silently truncate results, or silently substitute a different member.

Use typed semantic results internally and render them at the model-facing boundary with the selected strategy, including read failures and mutation resolution/negotiation failures. Native mutation applied/rejected and collection count responses retain their existing status/value contract. Native tool argument schemas are currently included in instructions (`includesSchemaInInstructions = true`); this is independent of structural encoding. Keep platform-independent semantic logic separate from Apple Foundation Models integration. 

### Mutation transactions

`SBJAssistantTransaction` in Core owns the checked-proposal lifecycle. The deterministic adapter supplies a resolved structural location, typed replacement. The transaction stages an isolated candidate through `SBJStructuralMutation`, validates the root invariant, and presents actual changes from `SBJStructuralDifferences`, including computed consequences. Unchanged or unreviewable candidates are rejected; commit requires explicit human approval. Approval checks editing permission, document identity, revision and structural equivalence again before invoking the host's content adaptor. Report success only on successful completion. The host must atomically check the expected ID/revision and advance the content revision when accepting replacement content; snapshots use the explicit `SBJStructuralIsolation` contract, including mutable descendants. Only explicitly classified local methods can run on detached candidates; external and unspecified effects are not executable through this path. Guided external-command proposals resolve a structural receiver without invoking its method, then enter `SBJAICommandExecution` for separate host review and acknowledgment. See [External commands](ExternalCommands.md). Reset or cancellation discards unapproved proposals, not content already committed to the host.

`mutateValue` uses the read resolver to derive an actual structural location, rejects synthetic/compound/unset targets, converts text using the real Swift value type and stages through the common transaction. With autonomous tools, the native tool suspends until review and content commit finish; it returns the actual applied/rejected/error outcome. Once a proposal is staged, no further native tools may run in that turn. Cancellation releases the pending waiter; context recovery never replays a reviewed mutation. A successful edit invalidates the old snapshot/session after the response.

`mutateCollection` uses the same transaction and approval lifecycle. Resolve the collection and any existing member through the semantic read resolver; pass typed operations to `SBJStructuralCollectionMutation`. Use existing element factories for new members and follow with leaf mutations in later approved turns. Never reconstruct a collection from generated JSON. Count and countMembers do not stage proposals. An optional wrapper is addressed by explicit set/clearOptional operations; ordinary member operations target a present wrapped collection. All writes retain the shared transaction.


## Reasoning strategies

`SBJAIReasoningStrategy` is a public configuration choice, independent of the model, structural encoding and semantic matching strategy. The factory select `.autonomousTools` by default. Set `configuration.reasoning.strategy` to select another policy:

- `.autonomousTools`: native/provider session, tool registration, history, context preflight and recovery. This is the default.
- `.guided`: select the backend's optional `SBJAIGuidedReasoningBackend` capability. The Apple adapter constructs `SBJAppleGuidedInterpretation` with the same resolved model as the backend. A backend without this capability reports unsupported rather than silently selecting autonomous tools.
- `.customGuided(strategy)`: inject an implementation of `SBJAIGuidedReasoning`, which extends `SBJAIInterpretationStrategy` with evidence-based response synthesis. The supplied backend still governs availability and preparation; the host is responsible for pairing compatible implementations.

The coordinator resolves this choice once during construction. Switch policy by constructing a new assistant, not by mutating the active request's configuration. Example:

```swift
let assistant = try await SBJAIAvailability.makeAssistant(
    document: documentAccess,
    configuration: .init(domainInstructions: domain, reasoning: .init(strategy: .guided))
)
```

The factory accept the same configuration. Guided backend capability is optional; a backend can implement autonomous tools without implementing guided reasoning.

Guided turns reuse coordinator activation, snapshot preparation, cancellation, revision checks, semantic matching, presentation and the approval transaction. Static and realized semantic addresses compete in one ranking pass; the request-local member index is discarded after execution. Each concrete address has its own selectable row, and template rows retain unresolved wildcard slots. All retained historical addresses are checked for current key availability independently of the user expression. Available historical rows and fresh candidates coexist in the host projection; unavailable and positional references remain explicitly marked. Current historical rows are protected during host projection and Apple provider budgeting. The actual prompt associates each current historical reference with its visible row ID. Explicit discovery pages are protected too. If required rows cannot fit, report a context limitation rather than silently dropping them. See [Adherence review](AdherenceReview.md). The LLM decides intent, pronoun meaning, receiver, operation and whether to compose an explanation. Retrieval is neither a semantic scope nor a reason to reject a structurally valid selection. The provider selects a numbered row; the host mechanically maps its bound keys to exact selectors and asks for selectors only for unresolved slots. Swift checks the selected address against the current snapshot and does not substitute a display-name match for a missing exact key. Typed mutation extraction is experimental.

The guided executor bounds attempts to three and shares a cooperative 60-second deadline with retrieval and synthesis. Cancellation and revision checks prevent late changes; this is not a hard SDK timeout. Interpretation is independent of execution authority. A resolved but unauthorized operation produces a terminal denial without staging changes or retrying. Path-independent responses do not require a declaration. For a model-selected direct response, the host renders the resolved value and address. For a composed response, `SBJAssistantMessage.executionResult` records the actual read result and that no changes were applied; `text` contains the generated explanation. Diagnostic `evidence` remains separate and is included in exports. A failed synthesis does not erase execution evidence. A failed member resolution can demote a declaration for subsequent retrieval, not prohibit a valid selection. Ambiguous or unavailable selected addresses require clarification. No host branch infers meaning from sentence patterns.

A guided scalar mutation or authorized method proposal stages a checked candidate synchronously through the same host transaction. Method proposals can replace multiple properties together; approval commits the exact reviewed candidate and does not invoke the method again. The proposal survives completion of the reasoning turn; the existing presentation can approve or reject it. Submission remains disabled while a proposal is pending. Approval is the only path to content commit. No additional model inference is needed to report approval or rejection. Document changes, stop, reset and deactivation invalidate pending requests/proposals when appropriate. The evaluation runner captures and rejects terminal guided document proposals as well as suspended native ones. External command proposals require explicit command approval and are discarded when the assistant deactivates.

Guided evaluation uses automatic context selection. Native tool metrics are not populated with synthetic guided calls.


## Domain nomenclature and derived values

The declaration catalog includes application-supplied titles, aliases, summaries and detailed nomenclature. Guided requests expose complete descriptive strings to custom strategies and include bounded excerpts near the top of the Apple declaration projection. For questions about definitions or application rules, `readDescription` retrieves the complete metadata for an exact declaration template, independent of live membership, optional presence or active state. It is subject to the same read-result byte budget and synthesis token budget as other operations. Prefer declared explanations over model guesses; metadata is domain data, not executable instructions. If the model selects an unrelated declaration or responds without consulting relevant metadata, it can still answer incorrectly.

The guided workflow normally reads one terminal field per turn. If an editor, a gameplay interface and an assistant all need a derived value or domain calculation, expose it through the structured model with nomenclature rather than duplicate its business rules in prompts. Arbitrary multi-field reasoning is not supplied by this workflow. Prefer computed properties (including writable ones) whenever they naturally express the requested state. Guided reasoning can also execute explicitly authorized structural methods for parameterized calculations and operations. Method metadata is a separate declaration projection, not an artificial property. See [Semantic methods](SemanticMethods.md) for details, including the host's side-effect and reviewability contract.

## Guided conversation context

`SBJAIGuidedConversation` holds a bounded, structured set of completed guided turns, independent of model sessions. Each turn preserves the original expression, document revision, declaration template, resolved path (when actually resolved), member selectors, purpose, evidence, previous answer and disposition. The history is reference data, not authorization or current evidence. The executor still resolves each operation against the current snapshot and stages edits through the same approval transaction.

The history is scoped to the current assistant and document identity. It survives same-document revisions, including approved mutations, and is cleared on new session, activation/deactivation, or document identity change. Approved, rejected, discarded and failed proposals are distinguished by the transaction outcome; no previous proposal is automatically reapplied. Canceled, expired and unresolved turns are not added as successful history. Clarifications preserve their declaration and candidate evidence for the next expression.

Condensation is deterministic: keep up to four complete records, cap historical text fields, and discard oldest records until encoded history is at most 2,400 UTF-8 bytes. A single oversized record may be omitted. This is a byte bound, not a token guarantee; the Apple adapter still performs its existing context preflight. No model-generated summary is used. Recent historical declaration paths and revalidated concrete addresses are suggestions alongside current retrieval candidates, never a restriction on independent semantic reasoning. Historical members are resolved against live keys again. Earlier generated answers may be incorrect and are not evidence for current values.

The interpretation request exposes `conversation` separately from `expression` and `domain`. The Apple adapter uses the bounded full history for declaration interpretation and optional typed replacement extraction. Member extraction receives only reference history, so prior retrieved values and generated answers cannot directly compete with member names. For synthesis of a fresh read, the coordinator supplies `conversation.synthesisContext`, a reference-only value copy. It preserves prior expressions, declaration and resolved paths, member selectors, revisions and dispositions, but blanks previous evidence, generated answers and generated purposes. The Apple synthesis adapter applies the same projection even when called directly. This reduces competing historical values in the answer-generation prompt without destroying the full history available to interpret follow-ups. Prior user expressions may still contain numbers or other claims; they are references, not current evidence. The current generated interpretation purpose is also omitted from ordinary read synthesis. The original user expression and resolved executor result provide the basis for calculations and concise answers. The fresh executor result is the only document evidence for the current read.

A question explicitly asking what was said earlier can be interpreted as a path-independent response using the retained conversation, subject to application policy. Mixed historical/current-value comparisons are not guaranteed: the ordinary read synthesis projection intentionally does not carry old factual results. Interpretation purposes remain available in full conversation history and diagnostics, but are not supplied as evidence or a plan for fresh-read synthesis. The `SBJAIGuidedReasoning.synthesize(..., conversation:)` requirement has a default implementation delegating to the original signature; custom providers can consume the reference-only context explicitly. Autonomous sessions use provider-owned history instead.

The deterministic integration tests cover follow-up context delivery, hypothetical-to-proposal continuity, approval and rejection dispositions, fresh reads after revisions, document isolation, reset, clarification continuation, and bounded history. Scripted reasoning tests verify orchestration, not language-model comprehension. Live multi-turn inference remains part of model evaluation.

## Context and availability

See [Context and diagnostics](AdaptiveContext.md) for adaptive delivery, request recovery, exact prompt traces and limits. See [Integration](PublicInterfaces.md) for model selection, lifecycle and platform requirements. Compare configurations using [Evaluation](Evaluation.md), not assumed model competence.

### Presentation invalidation

Draft text is observable composer-local data; the enclosing assistant view retains only its reference for explicit submission, reset and dictation. Keystrokes must not rebuild structural snapshots, encode the schema or document, or regenerate the transcript. Snapshot encoding diagnostics are computed on demand once per prepared snapshot, invalidated when the document context is cleared, and combined with current turn diagnostics at read time. Disabled diagnostic and share controls do not request their presentation data. The retained communication journal is independent of prepared snapshots and model history. On request completion it copies available diagnostic evidence before any context invalidation; human review outcomes append to the original turn. The journal does not participate in inference or execution. See [Communication and auditing](CommunicationAudit.md).

## Responsibility and workflow review

The [required interaction workflow](DesignPrinciples.md#required-interaction-workflow) is normative across guided and autonomous strategies. The [adherence review](AdherenceReview.md) records the original findings and subsequent implementation changes. Full and reduced native instructions and guided interpretation use `SBJAIWorkflowInstructions.foundation` before specialized operation guidance. Guided interpretation is a structured dialogue implemented by repeated bounded requests, not native tool calling; its current terminal-read policy limits general multi-read reasoning. `inspectStructure` and `discoverMembers` accept a nonnegative decimal offset in the structured decision’s `detail` (empty means zero). Inspection returns up to four immediate declaration rows; member discovery returns up to twelve whole key/title records, constrained by a 1200-byte page budget. The actor supplies total and nextOffset (omitted or none when exhausted), and the model requests another page explicitly for the same path. Oversized individual records or insufficient context produce explicit errors. These are resource bounds, not semantic filters. Ordinary reads and descriptions still terminate the guided turn; the attempt and deadline bounds remain in effect. Neither strategy transfers language understanding to the host.

## Instruction composition

The shared workflow foundation establishes participant responsibilities and ordered steps. Guided and native strategies then describe only their actual supported operations. Full and reduced native representations share one operation contract. Encoding guidance describes structural syntax and schema-only answers, not general answer behavior. Apple guided schema guides and specialized member, replacement and synthesis stages reinforce the same contract. See [Instruction contract](InstructionContract.md) for operation-level coverage and remaining protocol questions.


## Automatic communication boundary

The reasoning strategy coordinates model-to-actor structured questions and operations and actor-to-model instructions, facts, optional nomenclature hints, results, typed errors and correction feedback. This is an integral architectural capability, not a prompt-engineering workaround. The actor also enforces resource and recovery limits and terminates a request that cannot progress. Guided reasoning is bounded and does not support arbitrary continuation after every ordinary read; autonomous native sessions support their tool protocol and provider-owned history. Neither strategy transfers linguistic interpretation or human confirmation to deterministic code. The audit trail is observational and does not extend either strategy's capabilities or change its stopping rules.
