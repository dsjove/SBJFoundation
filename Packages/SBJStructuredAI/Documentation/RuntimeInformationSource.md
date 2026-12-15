# Runtime Information Source

The metatype-only `SBJSchemaActor` owns the canonical SBJStructure catalog. The internal main-actor-isolated `SBJRuntimeSchemaActor<Root>` extends that source with an explicit `SBJAIHost<Root>` instance-access contract. Both accept `SBJSchemaRequest` and produce `SBJSchemaResponse`; the runtime source forwards discovery to the same static catalog. Neither depends on inference, encoding or natural-language processing.

```mermaid
classDiagram
    SBJRuntimeSchemaActor --> SBJSchemaActor : shared catalog and IDs
    SBJRuntimeSchemaActor --> SBJAIHost : on-demand document access
    SBJAIHost --> SBJStructuralDocument : current content and revision
    SBJSchemaActor --> SBJStructuralSemanticCatalog
    SBJStaticSchemaProjection --> SBJSchemaActor : static records only
```

A type-only host cannot answer runtime requests. A live host may be temporarily unavailable. Static discovery never calls the document reader, including when used through the runtime actor. The bridge advertises only supported and available runtime operations; the actor rechecks runtime access and authorization.

## Selection and addressed reads

A runtime exchange captures the host's document identity and revision. The actor uses the existing catalog's generated accessors and `resolve` operation. It does not reflect arbitrary fields, synthesize structural paths from human language, substitute nomenclature for declaration keys, or silently bind a missing collection selector. Collection slots are selected in canonical outer-to-inner order. Dictionary member slots retain their virtual position in canonical paths; key and value declarations stay distinct.

- Exact identity, configured/member title, zero-based array ordinal, typed dictionary key and explicit wildcard selectors are supported. A literal `*` or `0` key is not a wildcard or ordinal. A field predicate compares one explicitly selected relative leaf using typed equality or literal substring containment. Non-wildcard predicates require one match per selected parent.
- Missing or unmatched singular selectors on a concrete collection return a member requirement and available member page. Multiple matches return ambiguity evidence rather than choosing one. Nonunique structural identities are rejected or counted as unaddressable in enumeration.
- Runtime identity paths are not mutable traversal locations. All concrete addresses are checked against the actual catalog, document revision, identity path and positional classification. A reference must additionally have been issued by the current actor. Same-revision revalidation is supported. Changed document revisions or unavailable documents invalidate prior references; cross-revision reuse is intentionally conservative until a continuity contract can establish that a stable key was not reused.
- Reads support values, descriptions, count, optional presence, immediate children and explicitly selected relative properties. Member enumeration returns addressed members, available titles, array ordinals and typed dictionary keys. An immediate child page belongs to one concrete parent. Selected property paths may not contain implicit nested collection selections.
- Evidence distinguishes typed null, optional absence, inactive enum payload, missing runtime target, empty collection and unsupported value. An unresolved branch is not silently omitted from an otherwise complete result. Mixed selections containing missing branches currently return structured failure; narrow the selection to inspect individual states.
- Pagination validates offset and limit, reports known totals and continuations, and does not claim completeness when the structural candidate bound is reached. The actor bounds candidate/reference counts and recursive value projection independently of any model token budget. A bound failure requests narrower structural work; no provider is required to determine it.

A typical request uses a static declaration ID or an exact canonical path, for example:

```swift
let request = SBJSchemaRequest.read(.init(
    selection: .declaration(.path([
        .property("ingredients"), .member, .property("quantity")
    ]), members: [.init(stepIndex: 1, selector: .all)]),
    projection: .value,
    page: .init(offset: 0, limit: 20)
))
```

This is internal Swift DSL notation, not a supported public API or model encoding. Runtime values are only supplied in response to explicit runtime requests, never by initial schema projection. A compound value request explicitly selects that compound's accessible contents; prefer selected properties for focused evidence.

## Typed values and calculations

The structural value adapter preserves booleans, exact signed/unsigned integers, decimals, finite floating-point values, strings, dates, URLs, data, supported measurements, known scalar adapters, optionals, declared enum cases and associated payloads, structural objects and standard containers. Atomic boundaries are respected. Unsupported opaque values are unavailable rather than guessed or serialized through arbitrary Codable or Mirror. Explicit description requests can include an atomic value's declared presentation. Recursive and oversized projections are bounded.

A calculation request identifies one concrete receiver and its exact `SBJMethodIdentifier`, with ordered explicit typed operands. The actor checks the declared calculation effect, result availability, host authorization and argument compatibility before invoking. Scalar, standard container and case-iterable enum operands are converted without interpreting natural language. Explicit object operands can construct non-atomic, default-constructible mutable value types using exact declared writable stored properties and invariant validation. Other custom constructors and associated-value enum payload construction are not supported. Source default expressions are never executed. Integer conversions must be exact and range checked. Floating-point conversions permit ordinary rounding to a finite result; unsupported conversions produce typed argument failures.

The calculation reuses SBJStructure's `invokingIsolated` mechanism on a structured root, using the host's isolation contract. It resolves the exact receiver again, validates the detached result and checks that the calculation did not change document state. The current host revision is checked before returning evidence. No commit, review, mutation or external dispatch occurs. Hosts must correctly classify method effects and supply a genuine detached-copy contract; calculation authorization is independent of editing permissions. Calculation on non-`SBJStructured` root shapes is currently unsupported, although static discovery and runtime reads support standard-container roots.

```mermaid
sequenceDiagram
    participant B as Structured caller
    participant A as Runtime Schema Actor
    participant H as Host
    participant S as SBJStructure
    B->>A: Calculate (address, method identifier, operands)
    A->>H: Read current document and authorize method
    A->>S: Resolve exact receiver and invoke on detached state
    S-->>A: Checked calculation result
    A->>H: Recheck document revision
    A-->>B: Typed calculation evidence or failure
```

## Development playground

The Information Source playground uses the canonical `SBJStructureSampleModel`. Static projection and inspection remain independent of its live instance. After selecting a declaration, choose a runtime request (value, count, presence or members), optionally select all collection members explicitly, and press Request. Results are paginated; selection alone does not fetch values. This debug-only inspector uses the real typed actor and displays diagnostic evidence. It does not encode model instructions, run inference, or expose the internal DSL as a public API. The inspector uses a fixed sample instance and fresh actor per request; it is not a historical reference or document editing playground.

Value and description projections share a cumulative node and byte budget across the requested page. Exceeding that budget fails explicitly; a caller can narrow the projection or page. This is neither encoded size nor a provider token estimate. Selection traversal and pagination remain independently bounded.
