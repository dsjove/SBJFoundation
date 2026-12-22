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

## Collection ownership

Generic ordering and collision-safe replacement are supplied by SBJLocalization. Structural collection operations add typed member resolution, default construction, replacement calculation and structural error reporting; they do not own independent generic collection mutation algorithms.

## Structural methods

Methods with explicit nomenclature are discovered separately from property values. Their typed signatures and nomenclature support parameterized calculations and domain operations without changing the property schema. See [Structural methods](StructuralMethods.md) for participation, invocation, nested receiver resolution and side-effect boundaries.

## Isolated structural operations

Applications can explicitly establish independent document copies with `SBJStructuralIsolation`. Local staged mutations and classified semantic methods validate the detached result and use the shared structural difference projection. See [Structural isolation and resulting changes](StructuralIsolation.md) for the ownership boundary, execution contracts.

## Structural inspection

Structural inspection uses generated declarations, typed collection accessors and explicit value capabilities. Opaque values are leaves. Search uses declared fields or an explicit search/description contract; resource discovery visits structural members only. Collection identity uses the complete key path supplied by `uniqueBy`. Stable identities cannot be resolved by array position.

Semantic catalogs and human-oriented address resolution are outside this package; typed metadata and access are its responsibility.

## Structural document transactions

[Structural transactions](StructuralTransactions.md) coordinate revision-bound typed transformations, isolated candidates, validation, candidate-specific approval and verified commit through an application-supplied host. This optional facility does not require human-oriented names, semantic resolution, presentation or persistent document management for ordinary structural edits.
