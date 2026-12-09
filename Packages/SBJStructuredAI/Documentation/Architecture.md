# SBJStructuredAI Architecture

This document defines the implementation and architectural rules for the package. The assistant uses the native Apple Foundation Models session and tools to interact with annotated SBJStructure documents.

## 1. Responsibility and package boundary

**The AI interprets natural language. Swift resolves keys, validates, and executes.**

The model interprets user intent, understands document labels and aliases, selects relevant fields and collection members, and constructs tool arguments. Swift operates deterministically on the supplied arguments and current document snapshot. Do not implement natural-language parsing, intent detection, synonym matching, fuzzy matching, semantic search, or inferred field selection in the resolver or tools. Parsing the documented machine-oriented key syntax is permitted.

- **Presentation** depends on `SBJAssistantPresenting`, not Foundation Models.
- **Core** defines assistant lifecycle, availability states, document snapshots, conversations, change summaries, shared structural trees and interchangeable encodings, deterministic semantic resolution, and mutation transactions.
- **AppleFoundationModel** integrates native sessions, tools, model availability, context measurement, and conversation recovery. The public factory hides the concrete coordinator.
- **Host application** owns domain, personality, tone, conversational behavior, document identity/revision, and persistence. No dependency on the visual editor is required.

The package depends on [SBJLocalization](../../SBJLocalization/README.md) and [SBJStructure](../../SBJStructure/README.md). Keep the legacy deployment targets in `Package.swift`. Native AI code is conditionally compiled and guarded by OS availability; unsupported devices do not expose the assistant. The existing optional Private Cloud Compute setting is separate from the structural implementation. The default is the on-device system model; no cloud approval or external model runtime is required to build the package.

## 2. Model communication

Direction is relative to the model.

| Direction | Representation |
| --- | --- |
| App to AI: behavioral instructions | Concise natural language |
| App to AI: document structure | Complete declared schema in the selected structural encoding |
| App to AI: tool results | Strategy-rendered typed read results; native mutation outcome status |
| AI to app: tool arguments and structured responses | Native Foundation Models `@Generable` types |
| AI to user | Natural language or exact requested key paths |
| Internal Swift processing | Strongly typed structures and enums |

Follow native Foundation Models APIs as the baseline. Use compile-time `@Generable` for known output shapes; dynamic generation schemas are appropriate only when the generated shape genuinely must be constructed at runtime. Do not introduce custom generation schemas, manual JSON response protocols, generic response dictionaries, or unnecessary wrappers. JSON in Apple's native diagnostic transcript is not a violation. Persistence and diagnostic export formats are outside this rule.

Structured generation governs what the model produces, not what the application supplies to it. Render typed tool results as compact text; preserve quoting, escaping and status distinctions. Treat document labels, keys and values as data, not instructions.

The host owns domain instructions. The internal [`SBJAIContext`](../Sources/SBJStructuredAI/AppleFoundationModel/SBJAIContext.swift) holds the selected model, encoding, traversal policy and host callbacks, and constructs session instructions from the selected strategy. [`SBJSessionInstructions`](../Sources/SBJStructuredAI/Core/Conversation/SBJSessionInstructions.swift) supplies common session policy and default composition. Each strategy owns its representation-specific grammar and guidance. Native tool descriptions and argument guides live with their tools; shared native conventions live in [`SBJAINativeToolGuidance`](../Sources/SBJStructuredAI/AppleFoundationModel/SBJAINativeToolGuidance.swift). Semantic errors and metadata text live in [`SBJSemanticMessages`](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticMessages.swift). No common instruction component selects a concrete encoding. Dynamic host/user text and document data remain separate.

### Internal context and construction

Public factories resolve default arguments and build an immutable `SBJAIContext<Root>` on the main actor. The coordinator has a single designated `init(context:)`; the context does not own conversation state, the transaction, or the native session. For each session the context creates a Sendable `SBJAIToolContext` containing the frozen semantic snapshot, current model, selected encoder and session/document validity closure. All six native tools share this context. Mutation tools additionally receive a proposal callback scoped to the same session. The validity closure does not strongly retain the coordinator. Internal designated initializers for these heavy types require explicit dependencies; defaults remain at public APIs and convenience boundaries (including test-only conveniences).

## 3. Structural encoding and deterministic addressing

`SBJStructuralEncoding` is a model-independent, Sendable protocol. Select it independently of `SBJAIModel` through either assistant factory. Its responsibilities are piecemeal schema, key-path, optional read and document guidance; schema and document encoding; value and typed read-result rendering. Full-instruction assembly is owned by the context and common session policy, not a strategy requirement. The public `instructions`, `baseInstructions(domain:allowsMutation:)` and `completeInstructions(domain:snapshot:allowsMutation:)` helpers remain available as convenience methods for inspection. The common snapshot exposes `schemaRoot` and `documentValue`; strategy implementations do not need Foundation Models. The default read-result renderer is reusable with a strategy's own value encoder.

| Strategy | Configuration | Representation |
| --- | --- | --- |
| Expanded key paths | `SBJExpandedKeyPathEncoding()` | Full root-relative path listing |
| YAML without anchors | `SBJYAMLStructuralEncoding(useAnchors: false)` | Nested declared field mapping |
| Compact JSON Schema (default) | `SBJJSONSchemaStructuralEncoding()` | Declared schema with size-saving named references |
| Anchored YAML | `SBJYAMLStructuralEncoding(useAnchors: true)` | Mapping with reusable identical non-leaf bodies |

Each strategy lives in its own directory under `Core/StructuralEncoding`. The shared tree preserves declared structure independently of live contents; the expanded path listing is a projection, not the canonical schema. `structuralDescription()` remains a compatibility convenience for the expanded projection. YAML schema leaves omit explicit null values; live document and tool values retain their existing encoding. YAML uses compound tags before keys and alias comments. Anchors are defined in dependency order and reuse identical emitted child bodies regardless of Swift type identity or the referencing field name, tags or aliases. Child names, order, tags, aliases and descendants must match. Repetition alone currently determines anchor eligibility, not measured token savings. The YAML document is a semantic projection, not a persistence format.

All strategies default to `includeDocumentInInstructions: false`. Opt in to append the current document snapshot as a separate data section; the declared schema still defines paths and tools remain authoritative. Do not confuse a live snapshot with declared schema or instructions.

### JSON Schema grammar

The root is the document schema itself. `properties` preserves declared canonical names and order, `description` lists aliases, and `required` lists nonoptional properties. Leaves are unconstrained (`{}`). Arrays use `items`; dictionaries and searchable sets use `additionalProperties`, with `x-set: true` distinguishing set layers for existing path rules. Inner optional wrappers use `anyOf` with null. Named `$defs`/`$ref` reuse identical non-leaf bodies when they reduce compact UTF-8 size; `useReferences: false` disables reuse. This is a discovery projection, not a persistence or validation contract. The existing semantic resolver and tool envelopes are unchanged.

### Expanded key-path grammar

`SBJStaticReadStructure` walks declared types, independently of current instance contents. The expanded strategy projects its `SBJKeyPathSchema` tree into an ordered listing of root-relative paths. Repeated structures are emitted independently at every location. Include compound fields as well as leaves; optional absence, empty collections and inactive enum payloads do not hide declared descendants. Preserve traversal options, declared enum metadata and configured collection names.

With the expanded strategy, the session receives the application instructions, library session instructions, and the complete listing after `─── key paths ───`. One row contains one complete comma-separated path. Omit the artificial root entry and prefix. Lowercase declared display names and alternative names; comments after `#` contain comma-separated alternative names for the terminal field. A trailing `!` followed by `a`, `d`, `s`, `o` in outer-to-inner order describes nested arrays, dictionaries, sets and optionals. Quote unusual names containing delimiters. The tag and comment are metadata, not components.

When descending through a collection, the expanded listing includes one `*` for each array or dictionary layer. Optional and set layers contribute no structural wildcard. Addressing the collection itself does not add a wildcard. Dictionary selectors directly address their values in model-facing paths; the typed Swift API retains explicit entry key/value fields. Set member selection remains mandatory for concrete instance operations. The model selects complete paths using the meaning of their words, ancestors, synonyms and alternative names; it does not invent fields, rename keys or reconstruct the schema. Return requested structural paths in document order, without metadata.

Native tools accept root-relative `[String]` key components, not a comma-delimited string. Quoted names in the listing denote a single literal key; quotation marks are not part of the tool argument. Concrete member keys come from tools or a supplied one-based `@n` array position. Replace structural wildcards with concrete member keys for instance operations. Never guess an ambiguous member or infer fields from the question in Swift.

## 4. Native tools and collection negotiation

| Tool | Responsibility |
| --- | --- |
| `readValue` | Read current values |
| `readKeys` | List available member keys and names |
| `readDescription` | Inspect declared metadata, type, constraints and choices |
| `readCollectionState` | Read count, optional presence, member count and state |
| `mutateValue` | Propose a validated leaf replacement |
| `mutateCollection` | Count or propose a validated collection operation |

All read tools are registered for a document session. Mutation tools are registered only for editable, structurally mutable roots with a persistence callback. The actual registered tools are reflected in native transcript diagnostics.

Keep the static schema separate from live membership and values. Do not inject a separate complete live collection index into session instructions. The model requests relevant keys through `readKeys`, or receives a `memberRequired` result when an operation reaches an unresolved member. The result specifies whether to insert or replace and the one-based component position in the root-relative argument. The model selects a returned key using natural-language reasoning and supplies the completed path. Set members may require inserting a component even when the structural path has no wildcard.

Return relevant member keys, with deterministic ordinal alternatives where necessary. Never silently choose among ambiguous matches. Invalid or stale keys produce explicit failures or actionable negotiation results. No global runtime instance IDs or separate scope argument are needed. Collection member names are independent of member addressing. Explicit configured name hints can contribute a read-only optional synthetic name for a compound member without a declared name; no positional or value fallback is emitted as a synthetic name. Content selectors traverse only exposed scalar values and require exactly one matching member.

## 5. Validation and execution

Validate paths, member identity, optional presence, active enum payloads, applicable constraints and business rules in Swift. Keep unset, empty, inactive, missing, ambiguous and invalid conditions distinguishable. Never invent values, silently truncate results, or silently substitute a different member.

Use typed semantic results internally and render them at the model-facing boundary with the selected strategy, including read failures and mutation resolution/negotiation failures. Native mutation applied/rejected and collection count responses retain their existing status/value contract. Native tool argument schemas are currently included in instructions (`includesSchemaInInstructions = true`); this is independent of structural encoding. Evaluate changing that setting separately with provider tests. Keep platform-independent semantic logic separate from Apple Foundation Models integration. Preserve the public coordinator boundary and avoid speculative compatibility adapters.

### Mutation transactions

`SBJAssistantTransaction` in Core owns the checked-proposal lifecycle. The deterministic adapter supplies a resolved structural location, typed replacement and human-readable change summary. The transaction stages a value-semantic candidate through `SBJStructuralMutation`, validates the root invariant, rejects unchanged candidates and requires explicit approval. Approval checks editing permission, document identity, revision and structural equivalence again before invoking the host's persistence bridge. Report success only on successful completion. The host must atomically check the expected ID/revision and advance the revision when saving; snapshots must be value-semantic, including mutable descendants. Reset or cancellation discards unapproved proposals, not saves already handed to the host.

`mutateValue` uses the read resolver to derive an actual structural location, rejects synthetic/compound/unset targets, converts text using the real Swift value type and stages through the common transaction. The native tool suspends until review and persistence finish; it returns the actual applied/rejected/error outcome. Once a proposal is staged, no further native tools may run in that turn. Cancellation releases the pending waiter; context recovery never replays a reviewed mutation. A successful edit invalidates the old snapshot/session after the response.

`mutateCollection` uses the same transaction and approval lifecycle. Resolve the collection and any existing member through the semantic read resolver; pass typed operations to `SBJStructuralCollectionMutation`. Use existing element factories for new members and follow with leaf mutations in later approved turns. Never reconstruct a collection from generated JSON. Count and countMembers do not stage proposals. An optional wrapper is addressed by explicit set/clearOptional operations; ordinary member operations target a present wrapped collection. All writes retain the shared transaction.

## 6. Model selection and availability

Model selection and structural encoding are independent. The synchronous factory selects the system model; the asynchronous overload accepts `.noAI`, `.system`, `.privateCloudCompute`, `.model(instance, availability:)` or `.url(URL)` on backend-capable builds. The URL case currently validates the directory and throws `coreAILoaderUnavailable`; CoreAI is not linked. The host may construct and inject a native `LanguageModel` instead. Native code requires FoundationModels, excludes watchOS, tvOS and x86_64, and uses OS 27 runtime availability. Unsupported builds retain the single `.noAI` case with `enabled == false`. Runtime availability is separate from selection.

## 7. Session lifecycle, context and verification

The asynchronous factory resolves and prepares the selected model before constructing the coordinator. The internal context explicitly records whether model preparation has completed; other construction paths prepare once before token preflight. The coordinator builds a snapshot and complete declared schema using the selected strategy, measures instructions and registered tools, then installs and prewarms the native session. The host may request this before activation. The native prewarm call is a hint, not a readiness guarantee. The coordinator retains conversational history for the current document version and invalidates stale snapshots and sessions. One context-overflow retry is allowed only when completed history can be removed: retain up to two completed turns if that reduces history, otherwise restart from instructions only. An initial context overflow with no completed turns is not replayed. A turn that staged a mutation is never replayed. Separate component token counts are estimates rather than a guarantee of runtime headroom.

Favor concise instructions, compact schemas and narrowly scoped tool results. Measure actual native token usage and inference behavior rather than assuming a representation improves model performance. Diagnostics report expanded paths, listing size, application and package instructions, registered tools, selected model, capacity and remaining estimated context. System-model metrics use its native tokenizer; Private Cloud Compute currently exposes context capacity but not token counts through the optional metrics protocol. Custom providers may implement `SBJAIModelPreparing` and `SBJAIModelMetrics`; unknown metrics remain unknown. If the complete schema and tools exceed capacity, report the error without truncating the schema. The schema is deliberately not pruned to fit a particular system model. Recovery retains at most two completed turns and retries once; this cannot guarantee that a small model or a large retained tool result will fit. Compare strategies using identical documents, domain instructions and questions, measuring correctness, token counts where available, elapsed time and actual tool calls.

Test exact key resolution, invalid paths, ambiguous and stale keys, collection negotiation, expanded path grammar, YAML representations and emitted tool results independently of model inference. Native tests should verify registered tools and live model behavior on supported Apple platforms. Swift Testing availability belongs on individual tests or runtime guards, not `@Suite` declarations. Live inference tests are opt-in.

See [Public interfaces](PublicInterfaces.md) for usage, [API reference](APIReference.md) for declarations, and [README](../README.md) for validation commands.


Session instructions permit ordinary domain conversation and apply key-path output rules only to explicit key-path requests. Built-in instructions contain no illustrative schema examples. Mutation guidance is included only when the document is editable, its root supports mutation, and a persistence callback is supplied (the same policy as mutation tool registration). Public instruction inspection conveniences default to read-only guidance; pass `allowsMutation: true` to inspect editable-session instructions.

### Anchor labels and tool execution diagnostics

The static schema tree carries the unwrapped body type name as descriptive metadata. YAML anchor definition keys use the first available representative Swift type name, with deterministic suffixes for collisions; references retain short `sN` identifiers. Normalized structural signatures explicitly omit type names (including descendant type names). Optional and collection wrappers propagate the body's type name. Atomic bodies stop at the existing static traversal boundary and never produce reusable child mappings solely because of their Swift type. Declared key-path queries use the schema without native tools; live values require tools.

Registered tool diagnostics include actual tool descriptions, schema-in-instructions flags, standalone token estimates (not additive), and the provider's native tool definitions when a session is installed. A session-scoped execution journal records entry into each native `call(arguments:)`, arguments, returned text or thrown error, and elapsed time; the coordinator reports it separately for each inference attempt, including failures. A manual stop captures the journal as it stands, since outstanding calls may still unwind. Diagnostics are not model instructions; exported diagnostics may include document values and mutation arguments. No CoreAI dependency is introduced.

The assistant factory accepts `documentName` (for example, `"Character"`) independently of domain instructions. The default is `"document"`. Anchored schema prompts emit `document` before `anchors`; these are model-facing YAML-like prompts with forward references, not standard YAML parser input. YAML key path answers use periods; native tool arguments remain arrays of components.
