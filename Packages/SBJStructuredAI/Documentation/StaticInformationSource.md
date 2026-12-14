# Static Information Source

The deterministic static actor consumes a metatype and SBJStructure traversal policy. It reuses `SBJStructuralSemanticCatalog`; it neither constructs nor reads an instance. The actor is internal and independent of inference.

```mermaid
flowchart LR
    T[Root metatype] --> C[SBJStructure catalog]
    C --> A[Schema Actor]
    Q[Typed discovery request] --> A
    A --> R[Static declaration evidence]
    R --> P[Static projection]
    D[Disclosure policies] --> P
```

## Discovery

Root discovery lists immediate declarations (or the root itself when it has no children). The empty declaration path denotes the root. Exact paths and catalog-scoped ordinal IDs address declarations; IDs cannot be reused across catalogs. Children are nearest actual declaration descendants, including dictionary keys and values whose canonical paths include a virtual member step. Descendants preserve catalog order. Atomic nodes do not expose children. Traversal policy and finite depth constrain catalog expansion.

Inspection selects structure, nomenclature, constraints, operations or relationships. The actor reports structural containment and declared methods without invoking them. Static value/collection capability metadata that requires a live value is unknown, not guessed. Additional semantic relationship types are reserved until supported by authoritative domain metadata.

Explicit partial key-path components are ranked by exact full-path match, then suffix, then ordered subsequence; ties retain catalog order. Titles and aliases are not address substitutions. No natural-language extraction or semantic matching occurs. Ranking never resolves a target for execution.

Pages carry offset, known total (if available) and continuation. Invalid limits and offsets are rejected. A truncated catalog is not proof of absence. A request below a truncated branch reports a resource limitation rather than substituting a different address.

## Projection

The separate static projector accepts declaration records from the actor and implements discovery, outline, catalog and complete. Outline depth counts actual declaration relationships; root depth is zero. A catalog carries abbreviated topology; complete adds static metadata and method parameter definitions. Nomenclature is independently on demand, essential (titles and aliases), or complete. Omitted supplementary nomenclature is not stored in the projected representation. Omitted information can be inspected using the same catalog IDs. A complete projection fails when the underlying finite catalog is truncated.

Automatic policies are resolved by the bridge and throw an explicit internal error when passed directly to the concrete projector. No encoding or provider communication is performed.

## Instance access

A host can configure no source, a type-only source, or live instance access. The static actor does not distinguish these by inspecting an instance. Runtime tooling and usage instructions must be excluded from type-only sessions. The static actor rejects all runtime request families; the separate live actor implements those supported by an instance-backed host. The bridge connects the static actor to inference without coupling the actor to any provider. See [Runtime Information Source](RuntimeInformationSource.md).

## Development preview

The Information Source preview uses a debug-only package inspection interface and `SBJStructureSampleModel`, the canonical recipe sample supplied by SBJStructure. Select schema breadth and nomenclature to inspect concrete projections; select a visible declaration to request its full static metadata. Static inspection does not use an LLM or sample document. The same playground provides explicit runtime requests against the shared recipe sample separately; selecting a declaration alone does not read a value. The inspection interface is not a supported public API.

Initial disclosure and on-demand inspection reuse the static projection machinery. Consumers of model-facing evidence must use the projected declaration rather than serialize the authoritative raw declaration record. The raw record remains an internal actor result; requested facets and nomenclature policy determine the projected fields.
