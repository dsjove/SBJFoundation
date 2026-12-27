# Architecture

Compiler macros generate typed structural descriptors for accessible stored and computed properties. The macro plugin and SwiftSyntax support are compile-time components; the runtime uses descriptor/key-path metadata for traversal, value operations, validation, comparison, construction and source encoding. Domain semantics come from SBJLocalization. Codable value models (Foundation, units, colors, fonts) can be used independently of the macro. Search and traversal provide reusable operations for editor, report and assistant consumers without depending on their presentation layers.

```mermaid
flowchart TD
    Model[Annotated Swift model] --> Macro[Compile-time macros]
    Macro --> Metadata[Typed structural metadata]
    Metadata --> Traversal[Traversal and value operations]
    Metadata --> Validation[Validation and comparison]
    Metadata --> Construction[Construction and source encoding]
```

## Package dependencies

[SBJLocalization](../../SBJLocalization/README.md)

See [Public interfaces](PublicInterfaces.md) for usage.

Final classes share the existing structural definition and runtime interfaces. The compiler enforces isolated conformances where the model declares a global actor. Reference identity is relevant to cycle detection, original-instance mutation and detached-state guarantees, not the schema itself. See [reference models](StructuralModelGuide.md#reference-models).

## Value construction ownership

The actual declared Swift metatype and its public construction protocol determine external operand interpretation. SBJStructure owns the shared construction entry point and typed metadata; callers supply a literal or decoding source, never a registry of Swift types. Construction is independent of access, validation and transactions. See [Value operations](ValueOperations.md#destination-directed-value-construction).

## Collection ownership

Generic ordering and collision-safe replacement are supplied by SBJLocalization. Structural collection operations add typed member resolution, default construction, replacement calculation and structural error reporting; they do not own independent generic collection mutation algorithms.

## Structural methods

Methods with explicit nomenclature are discovered separately from property values. Their typed signatures and nomenclature support parameterized calculations and domain operations without changing the property schema. See [Structural methods](StructuralMethods.md) for participation, invocation, nested receiver resolution and side-effect boundaries.

## Isolated structural operations

Applications can explicitly establish independent document copies with `SBJStructuralIsolation`. Local staged mutations and classified semantic methods validate the detached result and use the shared structural difference projection. See [Structural isolation and resulting changes](StructuralIsolation.md) for the ownership boundary, execution contracts.

## Structural inspection

Structural inspection uses generated declarations, typed collection accessors and explicit value capabilities. Opaque values are leaves. Search uses declared fields or an explicit search/description contract; resource discovery visits structural members only. Collection identity uses the complete key path supplied by `uniqueBy`. Stable identities cannot be resolved by array position.

Semantic catalogs and human-oriented address resolution are outside this package; typed metadata and access are its responsibility.

## Traversal ownership

SBJStructure is the owner of reusable traversal methods, including traversal order, work scheduling, traversal limits, structural child access, collection identity and reference traversal. A consumer selects the traversal appropriate to its use; it must not implement an independent ownership-first or sibling-first walker over a structural or projected graph. This rule applies equally to report generation, editing, semantic resolution and other dynamic consumers.

`SBJStructuralTraversal.traverse` is the shared, synchronous, bounded ordering mechanism. An explicit root and visitor supply the nodes and immediate child references, including whether the child enumeration is complete. This lets a consumer use an existing structural or projected source without eagerly materializing every value. The walker preserves the source's sibling order and controls which work is visited next. A bounded frontier prevents scheduling more pending visits than the remaining work budget.

Ownership-first is depth-first; sibling-first is breadth-first. Traversal order is independent of property inclusion, semantic atomicity, projected values, lexical matching, match ranking, identity and authorization. The generic walker does not deduplicate occurrences or invent reference identities. A source can intentionally stop descending, preserve a shared reference under distinct owners, or report an incomplete child enumeration. The walker distinguishes actual node-budget exhaustion and explicit termination from completing all eligible work. Specialized reference operations retain their existing active-path cycle and identity guarantees.

Semantic navigation supplies contextual keys, transparent ownership wrappers, grouped member evidence and addresses through its existing source; it selects a traversal order and consumes the shared walker rather than supplying its own search scheduling. Semantic matching, coverage-tier selection, weighting and evidence disclosure remain consumer-independent Semantics responsibilities. Neither semantics nor communication should move into the structural walker. See [Public interfaces](PublicInterfaces.md#ordered-traversal) for the shared entry point.

## Structural document transactions

[Structural transactions](StructuralTransactions.md) coordinate revision-bound typed transformations, isolated candidates, validation, candidate-specific approval and verified commit through an application-supplied host. This optional facility does not require human-oriented names, semantic resolution, presentation or persistent document management for ordinary structural edits.
