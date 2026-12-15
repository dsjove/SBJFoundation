# Structural communication language

The canonical DSL is the internal typed contract between the communication bridge and the deterministic Information Source (Schema Actor). It is independent of natural-language interpretation, model provider, guided/autonomous strategy and encoding. The LLM conducts multi-step dialogs with both the User and Information Source; a provider adapter will express this language in the provider's supported representation. Static discovery, runtime selection, reads and authorized calculations are implemented independently of inference. A connected bridge, encoder and native provider adapters implement the current typed contract, including capability-gated mutations and commands. The intended simpler model-facing ordered-path contract is described separately below. The public consumer API does not expose the internal DSL.

```mermaid
flowchart LR
    U[User] <-->|Natural language| L[LLM]
    L <-->|Provider representation| B[Communication bridge]
    B <-->|Typed requests and responses| S[Schema Actor]
    S <--> M[SBJStructure model]
```

## Grammar and ownership

| Request family | Requests | Evidence |
| --- | --- | --- |
| Discovery | roots, inspect, children, descendants, partial path match | static declaration records, requested facets, ranked matches |
| Selection | enumerate, resolve, revalidate | runtime member pages, concrete references, required member selection |
| Read | value, description, count, presence, children, selected properties | addressed typed values or explicit runtime status |
| Execution | value transformation, collection transformation, method invocation | calculation, preview, proposal or execution receipt |
| Failure | not a request | ambiguity, unknown target, stale state, bad argument, unsupported operation, validation, denial, resource limit |

`SBJSchemaRequest` and `SBJSchemaResponse` form the common envelope. Each family has its own typed payload. The language is deliberately not Codable or Generable; no representation is prescribed. `SBJSchemaValue` preserves signed and unsigned integers, decimals, floating point, booleans, text, dates, URLs, data, null, arrays, structured objects, non-string dictionary keys, enum payloads and measurement values. No arbitrary model serialization or reflection fallback is implied. Actor value adapters validate supported types, nonfinite values, explicit operands and isolation constraints; unsupported custom operand types are rejected.

## Addressing and selection

`SBJDeclarationPath` is the existing array of `SBJStructuralSemanticStep`. It distinguishes property names, collection member slots, optional layers, dictionary keys and values, and owning enum payload cases. The empty declaration path means the root. A declaration may also be selected by a compact, source-issued `SBJDeclarationID` scoped to its catalog namespace. IDs are not durable across catalog changes. `SBJPartialDeclarationPath` contains explicit incomplete path components: exact declared primary names or canonical keys, never aliases or natural-language expressions. Unknown components are reported in match evidence; matches are candidates, not addresses.

`SBJInstanceAddress` carries a canonical declaration path, concrete identity path, observed document identity/revision and positional classification. These are identity paths, not mutable traversal locations. The actor validates all claims, including revision and positional classification. References issued by the actor carry an additional reference identity. A stale key or reused index must never silently bind to another object. Stable domain identities require demonstrated continuity before cross-revision revalidation.

A declaration selection binds canonical zero-based member step indexes to explicit selectors (identity, title, ordinal, dictionary key, all, or literal field comparisons). A literal identity `*` is not a wildcard; a string `0` is not ordinal zero. A field comparison operates on an explicitly selected relative leaf, not a semantic search over human expressions. Equality and literal substring comparisons are deterministic data predicates; no tokenization, case folding, recursive content heuristics or semantic matching is implied. All omitted/ambiguous bindings remain explicit failures or member requirements; they are not implicitly wildcarded. Multiple concrete instances or historical references may be selected for a read. Execution targets one concrete receiver or collection; the actor must enforce uniqueness again. Ordinals and offsets are zero-based internally regardless of presentation notation.

## Static and runtime information

Discovery reuses `SBJStructuralSemanticDeclaration`, `SBJStructuralSemanticMethod` and their SBJNomenclature metadata. Records have requested facets for structure, nomenclature, constraints, operations and relationships. The full internal static metadata remains authoritative; a future projection/encoding boundary must expose only selected facets and configured nomenclature. Declared operation capabilities are distinct from live authorization; unknown operation metadata is not an empty capability set. Relationships must originate from actual declarations. Recursive or depth-truncated branches must remain discoverable where supported.

The initial schema is always static. Runtime member names, identities, counts, presence, active cases and leaf values require explicit runtime requests. Enumeration supplies exact keys and optional titles, plus addressability and pagination. Duplicate titles are not distinct identities; ambiguous selections must return candidates. Unnamed members receive no invented titles. A page communicates offset, known total if available and complete/next/truncated disposition. Offset/limit, continuation, actual completeness and revisions are validated by the runtime actor. A valid null value, unset optional, inactive enum payload, missing address, empty collection and unavailable value are distinct outcomes. Read evidence also carries its concrete address, state, collection count when applicable and writable status; the actor never makes permission guarantees from declaration metadata alone.

## Execution and feedback

Value and collection transformations express operand-specific cases. Their `kind` maps to the established `SBJValueOperationKind` and `SBJCollectionOperationKind` rather than introducing another operation vocabulary. DSL values are not the Swift `Any` operands accepted by the existing structural engine; conversion and validation belong to the actor. Creation using a declared default is explicit, not inferred from an absent value. Methods use `SBJMethodIdentifier` (overload identity) and ordered explicit arguments. Calculation, preview, proposal and external command are different intents, subject to method effect and authorization. Default source expressions are never executed as text.

A proposal identifies the exact candidate and base revision; review is performed through the existing host-owned review interface, not an LLM request that can authorize itself. Commit must use the approved candidate, never rerun a method merely because the user approved. External dispatch is distinct from acknowledgment, including indeterminate outcomes. Changes and receipts are typed evidence. Failures convey structured context, including expected and observed revisions, candidates, argument positions or validation issues. Any diagnostic text remains opaque to the bridge.

## Representative exchange (Swift notation, not an encoding)

```swift
let characters: SBJDeclarationAddress = .path([.property("characters")])
let page = SBJSchemaPageRequest(offset: 0, limit: 20)
let discover: SBJSchemaRequest = .discovery(.children(characters, page: page))
let strength: SBJDeclarationAddress = .path([
    .property("characters"), .member, .property("strength")
])
let read: SBJSchemaRequest = .read(.init(
    selection: .declaration(strength, members: [.init(stepIndex: 1, selector: .all)]),
    projection: .value,
    page: page
))
```

The Information Source would return declarations for the first request and addressed runtime evidence for the second. The LLM can request member enumeration or further static information, ask the User for clarification, or synthesize a response. Productive discovery is not error recovery. This illustrates the internal executable request contract, not a public consumer API or a wire representation.

## Instructions

The active text-only session uses the instruction composer with no connected structural capabilities. Domain guidance and verbosity are supplied by configuration. DSL grammar, strategy behavior, encoding notation and provider-specific tool definitions will be contributed by their owning components when those capabilities are actually available. See [Instruction contract](InstructionContract.md).

## Static discovery implementation

The discovery request family is implemented by the metatype-only Schema Actor. The separate live actor forwards discovery and implements runtime selection, reads and authorized deterministic calculations. The static actor alone rejects all runtime operations. Discovery records carry authoritative static declarations and requested facet identifiers; future model-facing representations must honor those facets rather than serialize the raw record indiscriminately. See [Static Information Source](StaticInformationSource.md) and [Runtime Information Source](RuntimeInformationSource.md).

Reference-history discovery is an explicit selection operation, exposed as `resolve` with `history: true` and optional `offset`/`limit`; target selectors must be omitted. It returns a page of previously communicated, retained revision-bound references plus an expired count, not historical values or authority to use stale targets. The actor validates issued identity and current revision.

## Ordered-path Schema Actor contract

The internal types in `Communication/Language/Paths/SBJPathExchange.swift` define a separate ordered-path request and response boundary. The static and runtime actors expose `respond(toPath:)`. This boundary implements resolution, description, observation and transformations through shared navigation, weighted resolution and host-owned execution. The communication bridge also exposes typed path dispatch and bounded path response encoding, independently of native tool registration. The metatype-only actor resolves and describes declarations; it rejects read and transformations. The runtime actor resolves, describes and reads one current host snapshot, and stages writes and compound transformations against a detached candidate with independent revision and authorization checks. Native dispatch uses this contract. The existing ID/selector execution path remains only for custom-provider compatibility when no tooling strategy is selected. The measurement-only prototype is retired.

| Operation | `SBJPathRequest` input | `SBJPathResponse` success payload |
| --- | --- | --- |
| Resolve | `keys: [String]` | `SBJResolutionResult`: ranked grouped paths, unmatched occurrences, unrecognized occurrences and completeness |
| Describe | `path: SBJResolvedKeyPath` | `SBJPathDescription`: addressed nomenclature, immediate child keys, completeness |
| Read | `path: SBJResolvedKeyPath` | `SBJPathReadResult`: typed current value or explicit runtime state |
| Write | `path: SBJResolvedKeyPath`, `value: SBJSchemaValue` | `SBJPathWriteResult`: authoritative review/commit/outcome status and optional readback |
| Transform | `[SBJSemanticTransformation]` | `SBJPathTransformationResult`: authoritative outcome for the entire transaction |

An exact path carries ordered typed literal keys and one-based ordinal components; `[]` denotes the connected root. The wrapper distinguishes an exact-path request from approximate keys and grouped resolution evidence, not a proof of current identity or authority. Literal keys (including `*`, numeric-looking strings and punctuation) are not wildcard or positional syntax. Describe, read and write must validate the complete supplied path, without approximate matching, searching, ranking, implicit expansion or substitution. An ambiguous path fails explicitly. Exact traversal validates addressability in the current snapshot, not continuity from a previous snapshot; the live actor therefore retains bounded current-revision evidence (resolved grouped candidates and exact described paths/unique immediate child keys). Exact addresses are accepted on the first observed revision and validated against the snapshot. After a revision change, host loss, explicit synchronization or verified commit, old evidence is discarded; describe, read, write and transform require freshly disclosed paths. Reading an ordered collection discloses its immediate ordinal positions; describing a selected ordinal member discloses its unique immediate child keys without converting the ordinal into a literal string. Root description remains an explicit entry point. Resolve may renew evidence; resolving an unrelated path does not renew the old path. A reused name alone never proves cross-revision continuity.

### Exact structural navigation

`SBJPathNavigation` shares the existing `SBJStructuralSemanticCatalog` and generated runtime accessors. Every concrete key selects exactly one immediate child; it is not a suffix search, alias lookup, case-folded lookup or wildcard. Declaration properties use their resolved primary titles. Collection members use SBJStructure's semantic titles verbatim (including generated array labels when no name is available). A dictionary member denotes its value; its canonical key is the configured semantic member title, or the storage-key description when no title is configured. There is no extra synthetic `Key`/`Value` component or alternative identity selector. Literal empty strings, punctuation and numeric-looking keys are not parsed. Duplicate child names remain visible as repeated occurrences and cannot be traversed by name until uniquely addressable.

Optional wrappers are transparent when descending; the optional itself remains the endpoint if the path stops there. Enum case names introduce an explicit structural level, using canonical case titles. Type-only description can expose every declared case; runtime description exposes the active case only. The case node retains its owning enumeration and is not an independently assignable value. Its immediate children are the corresponding payload keys. Atomic values have no children. Type-only description cannot enumerate runtime collection members and marks the list incomplete rather than inventing names. A live unset optional has no current children; traversal beyond it reports `runtimeState: unset`. An explicitly named inactive case reports `runtimeState: inactive`. Missing exact keys in a complete available list produce `invalidPath`.

Runtime resolve, describe and read use one host snapshot per exchange and constrains each subsequent collection traversal by the selected ancestors' internal identities and locations. It does not evaluate unrelated sibling properties or recursively enumerate descendants. Enumeration is bounded; an incomplete sibling list cannot prove uniqueness, and exact traversal through it fails with `resourceLimit`. Description can return the disclosed prefix with `complete: false`. Completeness refers to enumeration, not uniqueness or intent. Current snapshot addressability is not evidence of cross-revision identity. The runtime actor establishes revision-bound disclosure separately and write authorization is checked again at commit. A terminal leaf can be resolved or described without reading its value; runtime-dependent container, optional and enum navigation may evaluate the selected container to discover current child keys.

### Resolve result

The LLM supplies explicit structural keys, preferably in owner-to-owned order, including runtime names. The Schema Actor may use exact or case-insensitive comparisons for resolution only. It does not translate aliases, correct spelling or interpret natural-language expressions. Missing intermediate keys and reordered input are legal. Candidate generation may expand relevant collections; the LLM selects the intended concrete path or refines the request.

The implemented ranking is coverage first (one path component per matched input occurrence), then normalized structural match quality. The initial weighting policy is 70% coverage, 20% relative order and 10% terminal match; omit the order factor when fewer than two occurrences match and normalize the remaining factors. Order is measured over matched pairs, not required for matching. Terminal match means the path ends at any matched input occurrence, not necessarily the final input key. Path depth, distance between matched components, intervening keys, collection expansion, collection cardinality, case differences and static versus runtime origin must not reduce weight. The matcher evaluates bounded one-to-one correspondences, including repeated keys, and selects the best weighted correspondence using order inversions and terminal alignment. A root title may match as context without becoming part of the relative address. `resolve([])` resolves the root. Candidates normally end at a supplied key; expanded member paths also provide partial hints when an ancestor matched and input keys remain unmatched. Unknown-only input returns no fabricated match. Actor limits are 64 input keys, 10,000 visited nodes, 200,000 correspondence-search steps, 8 ranked candidate groups and 64 member-key edges per group. Truncated search/projection is explicitly incomplete; these work bounds are independent of model-token and transport limits. Candidate `weight` is constrained to a finite number in [0, 1], not a probability of user intent. The result preserves the actor's ranked order rather than independently sorting by weight.

Each candidate contains a grouped `path`, `weight`, `unmatchedKeys`, `resolved` and `complete`. `unmatchedKeys` retains unmatched input occurrences in input order, including duplicates; `unrecognizedKeys` at the result level identifies occurrences not recognized anywhere in the explored search space. An incomplete search cannot establish that a key is globally absent. `resolved` means every disclosed concrete alternative is addressable in the observed state; it does not mean all requested keys matched or that the User intended any candidate. `complete` concerns enumeration, separately from addressability. The result is complete only when the search and all candidate expansions are complete. A complete no-match result has an empty candidate list; a truncated no-match result is incomplete. Execution must still revalidate the selected concrete path.

`SBJResolutionComponent` is a recursive sum type. Its encoded representation uses a scalar for an exact key, a sequence of strings for interchangeable member keys, and a mapping of key to dependent subpath for correlated branches. Each branch consumes its key followed by its subpath; traversal then resumes at the common suffix. Empty/duplicate alternatives, empty branch maps and invalid weights are rejected. Group only paths with compatible weights, unmatched occurrences, validity and expansion status. The actor need not emit a Cartesian product or YAML anchors.

Illustrative evidence (not actual runtime data):

```yaml
candidates:
  - path: [Owners, {A: [Items, [Red, Blue]], B: [Items, Green]}, Weight]
    weight: 0.8
    resolved: true
complete: true
```

This represents `Owners/A/Items/Red/Weight`, `Owners/A/Items/Blue/Weight` and `Owners/B/Items/Green/Weight`, but not `Owners/B/Items/Red/Weight`. The LLM selects one concrete exact path for description, observation or transformation. Grouped approximate resolution remains literal-key based. Grouped evidence is never itself an execution operand. `containsResolvedPath` tests exact membership in the disclosed representation without expanding all combinations and without establishing present host validity. In encoded evidence, empty unmatched/unrecognized lists and a candidate's `complete: true` are omitted; result completeness and candidate `resolved` are explicit. Incomplete expansions are always marked. No search or result bound is imposed by the value types themselves; traversal and transport must enforce independent bounds.

### Describe, read and transformation results

Describe returns the addressed node's `SBJNomenclature` without subordinate nomenclature trees, its immediate child keys and a completeness flag. The actor supplies the actual canonical title (or the shared fallback), and child names appropriate to the addressed declaration or collection. It discloses no current property values or recursively expanded children. Missing metadata is not fabricated. An incomplete child list does not establish absence; targeted resolution is available through `resolve`.

Read returns `value` using the existing `SBJSchemaValue` vocabulary. A nil optional endpoint is typed null, an empty collection is a typed empty value, and traversing an unset or inactive branch returns a typed runtime-state failure. Virtual enum case nodes are description-only; their owning enum or exact payload is the value address. Unsupported values fail explicitly rather than returning a partial result. A null value, unset state, empty value and invalid path are distinct. Write uses the existing typed value vocabulary; host authorization, detached candidates, validation, review and commit remain authoritative. `awaitingReview` is not execution, `committed` is the only successful write status, `rejected` and `invalidated` are non-commit outcomes, and `indeterminate` must never trigger automatic replay. Optional committed readback is omitted when unavailable, not represented as an actual null. Host-owned pending review identity and transaction evidence remain internal; `resolvePathReview` is a host-only approval/rejection entry point and is not a tool. Assignment reuses the existing typed operand conversion, validates the exact occurrence in a detached snapshot, and stages through the same candidate review, invariant and commit machinery as the existing executor. No-op assignments are rejected as no observable change. Automatic commit requires automatic policy at both checks. An invoked but unverified commit is indeterminate and blocks further mutations until explicit host synchronization; no replay is attempted. A verified commit may omit readback if its exact bounded difference is unavailable (for example, the write renamed a member). No model-issued approval or new authorization mechanism is introduced.

Compound transformation requests reuse the `SBJSemanticTransformation` sum type directly: write, remove (clear a collection or optional), removeMember, insert, and move. Insert supports first, last or ordinal; move supports up, down, first, last or final ordinal. Each operation addresses the candidate state resulting from previous operations; they are not independently committed. The semantic package stages the sequence with a shared operand budget, and the structural transaction coordinator owns validation, authorization, review and verified commitment. A batch that fails produces no committed partial changes. The response carries one status (`awaitingReview`, `committed`, `rejected`, `invalidated`, `indeterminate`); it does not assert individual operations succeeded or synthesize readback. The host-only `resolvePathReview` returns the same outcome vocabulary for reviewed batches. A typed semantic failure preserves its failing path when supplied. After revision invalidation, each supplied target path requires refreshed evidence; a batch cannot use an undisclosed new target path simply because an earlier operation might create it. The original first-observation exact-path validation policy remains in effect. The adapter must enforce the model-facing disclosure contract before native execution.

Path evidence encodes literal keys as strings and ordinal components as mappings, for example `["Items", {"ordinal": 1}, "Name"]`. The mapping is an encoding of an exact address, not grouped resolution evidence. The literal string `"[ordinal: 1]"` remains distinct. These response representations do not prescribe a provider's request schema.

All operations can return `SBJPathFailure` with a typed reason and optional exact path. Reasons cover invalid/ambiguous/stale path, unavailable source, explicit runtime state (unset, inactive or missing), unsupported operation, unauthorized access, incompatible value, validation issues, resource limits and unimplemented operation. A runtime-state failure is encoded with `reason: runtimeState` and a separate `state` field. Failure evidence never substitutes a different target. The path response encoder uses the existing structural representation tree and bounded YAML transport, independently of providers. No legacy declaration/reference IDs are serialized by this contract.

See [Instruction contract](InstructionContract.md) for the intended model-facing grammar and [Testing](Testing.md) for the deterministic contract tests.

### Native strategy projections

`SBJAIToolingStrategy` selects specialized (seven tools), consolidated (four tools), or hybrid (five tools). Specialized is the initial native baseline. Consolidated can express mixed atomic batches. Hybrid batches ownership operations only; write remains a single transaction. Never split an atomic request across separate tool calls. Exact argument components are objects containing exactly one `key` or one positive `ordinal`. Remove uses a collection path plus `member` to remove one member, or an optional/collection path without a member to clear the possession. Insert uses first, last or ordinal; move additionally supports up and down. All changes are translated to `SBJSemanticTransformation` and dispatched through the same transaction coordinator. The literal carrier uses `kind` and `value` strings, with the established typed composite JSON operand convention. The shared closed-schema validator rejects unknown fields before decoding.

Search, transfer, copy and invocation are deferred and not registered in the path contract. No search registration probe remains.
