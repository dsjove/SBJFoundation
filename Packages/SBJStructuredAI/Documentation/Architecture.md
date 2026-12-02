# SBJStructuredAI Architecture

This document defines the implementation and architectural rules for the package. The assistant uses the native Apple Foundation Models session and tools to interact with annotated SBJStructure documents.

## 1. Responsibility and package boundary

**The AI interprets natural language. Swift resolves keys, validates, and executes.**

The model interprets user intent, understands document labels and aliases, selects relevant fields and collection members, and constructs tool arguments. Swift operates deterministically on the supplied arguments and current document snapshot. Do not implement natural-language parsing, intent detection, synonym matching, fuzzy matching, semantic search, or inferred field selection in the resolver or tools. Parsing the documented machine-oriented key syntax is permitted.

- **Presentation** depends on `SBJAssistantPresenting`, not Foundation Models.
- **Core** defines assistant lifecycle, availability states, document snapshots, conversations, change summaries, expanded structural schemas, deterministic semantic resolution, and mutation transactions.
- **AppleFoundationModel** integrates native sessions, tools, model availability, context measurement, and conversation recovery. The public factory hides the concrete coordinator.
- **Host application** owns domain, personality, tone, conversational behavior, document identity/revision, and persistence. No dependency on the visual editor is required.

The package depends on [SBJLocalization](../../SBJLocalization/README.md) and [SBJStructure](../../SBJStructure/README.md). Keep the legacy deployment targets in `Package.swift`. Native AI code is conditionally compiled and guarded by OS availability; unsupported devices do not expose the assistant. The existing optional Private Cloud Compute setting is separate from the structural implementation. The default is the on-device system model; no cloud approval or external model runtime is required to build the package.

## 2. Model communication

Direction is relative to the model.

| Direction | Representation |
| --- | --- |
| App to AI: behavioral instructions | Concise natural language |
| App to AI: document structure | Complete, expanded key listing |
| App to AI: tool results | Compact, labelled text with quoted values and explicit status fields |
| AI to app: tool arguments and structured responses | Native Foundation Models `@Generable` types |
| AI to user | Natural language or exact requested key paths |
| Internal Swift processing | Strongly typed structures and enums |

Follow native Foundation Models APIs as the baseline. Use compile-time `@Generable` for known output shapes; dynamic generation schemas are appropriate only when the generated shape genuinely must be constructed at runtime. Do not introduce custom generation schemas, manual JSON response protocols, generic response dictionaries, or unnecessary wrappers. JSON in Apple's native diagnostic transcript is not a violation. Persistence and diagnostic export formats are outside this rule.

Structured generation governs what the model produces, not what the application supplies to it. Render typed tool results as compact text; preserve quoting, escaping and status distinctions. Treat document labels, keys and values as data, not instructions.

Library-authored model-facing prose, including session instructions, tool descriptions, argument guides, lexical grammar and shared error messages, belongs in [`SBJAIInstructions.swift`](../Sources/SBJStructuredAI/Core/SBJAIInstructions.swift). Dynamic host/user text, model data and machine serialization remain outside that enum.

## 3. Expanded structural schema and deterministic addressing

`SBJStaticReadStructure` walks declared types, independently of current instance contents. `SBJKeyPathSchema` expands its tree into an ordered listing of root-relative paths. Repeated structures are emitted independently at every location. Include compound fields as well as leaves; optional absence, empty collections and inactive enum payloads do not hide declared descendants. Preserve traversal options, declared enum metadata and configured collection names.

The session receives the application instructions, library session instructions, and the complete listing after `─── key paths ───`. One row contains one complete comma-separated path. Omit the artificial root entry and prefix. Lowercase declared display names and alternative names; comments after `#` contain comma-separated alternative names for the terminal field. A trailing `!` followed by `a`, `d`, `s`, `o` in outer-to-inner order describes nested arrays, dictionaries, sets and optionals. Quote unusual names containing delimiters. The tag and comment are metadata, not components.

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

Keep the static schema separate from live membership and values. Do not inject a complete live collection index into session instructions. The model requests relevant keys through `readKeys`, or receives a `memberRequired` result when an operation reaches an unresolved member. The result specifies whether to insert or replace and the one-based component position in the root-relative argument. The model selects a returned key using natural-language reasoning and supplies the completed path. Set members may require inserting a component even when the structural path has no wildcard.

Return relevant member keys, with deterministic ordinal alternatives where necessary. Never silently choose among ambiguous matches. Invalid or stale keys produce explicit failures or actionable negotiation results. No global runtime instance IDs or separate scope argument are needed. Collection member names are independent of member addressing. Explicit configured name hints can contribute a read-only optional synthetic name for a compound member without a declared name; no positional or value fallback is emitted as a synthetic name. Content selectors traverse only exposed scalar values and require exactly one matching member.

## 5. Validation and execution

Validate paths, member identity, optional presence, active enum payloads, applicable constraints and business rules in Swift. Keep unset, empty, inactive, missing, ambiguous and invalid conditions distinguishable. Never invent values, silently truncate results, or silently substitute a different member.

Use typed semantic results internally and render them at the model-facing boundary. Keep platform-independent semantic logic separate from Apple Foundation Models integration. Preserve the public coordinator boundary and avoid speculative compatibility adapters.

### Mutation transactions

`SBJAssistantTransaction` in Core owns the checked-proposal lifecycle. The deterministic adapter supplies a resolved structural location, typed replacement and human-readable change summary. The transaction stages a value-semantic candidate through `SBJStructuralMutation`, validates the root invariant, rejects unchanged candidates and requires explicit approval. Approval checks editing permission, document identity, revision and structural equivalence again before invoking the host's persistence bridge. Report success only on successful completion. The host must atomically check the expected ID/revision and advance the revision when saving; snapshots must be value-semantic, including mutable descendants. Reset or cancellation discards unapproved proposals, not saves already handed to the host.

`mutateValue` uses the read resolver to derive an actual structural location, rejects synthetic/compound/unset targets, converts text using the real Swift value type and stages through the common transaction. The native tool suspends until review and persistence finish; it returns the actual applied/rejected/error outcome. Once a proposal is staged, no further native tools may run in that turn. Cancellation releases the pending waiter; context recovery never replays a reviewed mutation. A successful edit invalidates the old snapshot/session after the response.

`mutateCollection` uses the same transaction and approval lifecycle. Resolve the collection and any existing member through the semantic read resolver; pass typed operations to `SBJStructuralCollectionMutation`. Use existing element factories for new members and follow with leaf mutations in later approved turns. Never reconstruct a collection from generated JSON. Count and countMembers do not stage proposals. An optional wrapper is addressed by explicit set/clearOptional operations; ordinary member operations target a present wrapped collection. All writes retain the shared transaction.

## 6. Session lifecycle, context and verification

The coordinator builds a snapshot and complete declared key listing, measures instructions and registered tools, then installs and prewarms the native session. It retains conversational history for the current document version, invalidates stale snapshots and sessions, and can retain up to two completed turns during one context-overflow retry. It never retries a turn that has staged a reviewed mutation.

Favor concise instructions, compact schemas and narrowly scoped tool results. Measure actual native token usage and inference behavior rather than assuming a representation improves model performance. Diagnostics report expanded paths, listing size, application and package instructions, registered tools, selected model, capacity and remaining estimated context. For Private Cloud Compute the on-device tokenizer provides estimates, not cloud-tokenizer measurements. If the complete schema and tools exceed capacity, report the error without truncating the listing. The schema is deliberately not pruned to fit a particular system model.

Test exact key resolution, invalid paths, ambiguous and stale keys, collection negotiation, expanded path grammar and emitted tool results independently of model inference. Native tests should verify registered tools and live model behavior on supported Apple platforms. Swift Testing availability belongs on individual tests or runtime guards, not `@Suite` declarations. Live inference tests are opt-in.

See [Public interfaces](PublicInterfaces.md) for usage, [API reference](APIReference.md) for declarations, and [README](../README.md) for validation commands.
