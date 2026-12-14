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

## Intended ordered-path resolution contract

This section specifies the model-facing design independently of the existing internal DSL and current ID-based adapter. It is not an available wire API yet.

| Operation | Input | Output |
| --- | --- | --- |
| Resolve | Ordered approximate title/key and runtime-name components, owner to owned | Ranked structural candidates, unknown components, actual member alternatives, exact paths when deterministically established, and explicit completeness/ambiguity status |
| Read | Exact resolved path and explicit projection, if needed | Current authoritative typed evidence or explicit failure |
| Write | Exact resolved path and typed operation/value | Authorized candidate/receipt or explicit failure |
| Discover / inspect (candidate capability) | Explicit static structural target or facet | Static relationships, nomenclature, constraints and permitted declaration information |

Resolve is a multi-exchange dialog, not a single selection call. A request may include names absent from the static DataDefinition. The actor may enumerate bounded relevant collections to expose actual names, but not correct a misspelling or infer intent. Preserve possessive ordering in structural ranking. A returned candidate is not an execution address until its full path is unambiguous and established. The model may select or refine a candidate, request further resolution, or ask the User. Strict read/write never perform resolution. Runtime path representation must retain sufficient typed identity and revision information to reject ambiguous, stale and reused addresses; internal identity mechanisms are not automatically model-facing vocabulary.

Independent static discovery may remain valuable for non-addressing questions (e.g. what fields exist, what a field means, or which enum choices are allowed). The resolver must not require a separate discovery protocol for ordinary addressing. Whether to expose a standalone tool is a model/domain/schema evaluation question.
