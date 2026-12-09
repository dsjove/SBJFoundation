# Semantic structural discovery

The semantic catalog is model-independent. It projects the existing generated `SBJStructuralTraversal.definition`, `SBJStructuralType`, `SBJNomenclature`, constraint projections and associated-case metadata. It does not require a live value, construct default values, use a language model, or add reflection. Consumers should use this common catalog rather than implement their own recursive declaration walkers. The existing AI-side walker remains unchanged until its consumer migration.

## Declaration addresses

`SBJStructuralSemanticStep` distinguishes properties (source names), collection members, dictionary key/value projections and case-specific enum payloads. Optional wrappers are explicit declarations (`.optional`, `.optionalMember`), but callers may omit optional member steps for transparent traversal. An exact endpoint selects its outer container; an explicit member endpoint selects its wrapped value. Nested collections retain each layer. A dictionary member has two declaration projections, for example `[.property("people"), .member, .dictionaryValue, .property("jacket")]`. Neither a wildcard nor a display name is a live key. Dictionary keys are descriptive and read-only for scalar replacement; rekeying is a separate collection operation.

```swift
let catalog = SBJStructuralSemanticCatalog(type: Document.self)
let path: [SBJStructuralSemanticStep] = [
    .property("people"), .member, .dictionaryValue,
    .property("jacket"), .property("size")
]
let declaration = catalog.declaration(at: path)
```

Each declaration retains declared and unwrapped metatypes, kind, optional depth, atomicity, local property access, effective ancestor writability, storage, visibility, constraints, hints, case names/nomenclature, and local and inherited vocabulary. Constraints remain typed; they are not replaced with prose. Collection member rules are projected using the existing `SBJConstraintProjection`. Nomenclature aliases are application-supplied terminology, not alternate canonical keys. The catalog does not infer synonyms, translate or perform ML. Case-specific payloads are not merged, so consumers may decide how to display equivalent payloads.

`isWritable` describes structural replacement capability, not authorization, current presence, validation, or whether every possible value is legal. Use existing mutation and validation APIs. Root replacement is allowed by the existing mutation API. Collection insertion, deletion, rekeying and enum case selection remain separate operations.

## Branches and ranking

Use `branch:` to restrict traversal to one declaration subtree while preserving ancestor vocabulary and permissions. `maximumDepth` is an absolute declaration-path component limit. Repeated metatypes on the active ancestor chain stop expansion; a cut declaration has `truncated == true`. `branchTruncated` indicates that an ancestor was cut before the requested branch could be reached. An unknown branch returns no declarations. Shared types in sibling branches are expanded independently. Atomic values are reported as leaves, even if they have internal structural metadata.

`ranked(limit:score:)` invokes the consumer's scorer on each catalog declaration, excludes nonfinite scores and sorts descending with declaration-order ties. Consumers can precompute vectors, lexical matches or any other scoring inputs. Scores have no prescribed scale or probability interpretation. Filter by kind/access/branch inside the scoring closure (return `.nan` to exclude).

## Live resolution

```swift
let matches = catalog.resolve(in: document, path: path) { member in
    member.semanticKey == "John"
}
```

The resolver walks only the requested path and uses existing generated accessors, collection identities, title hints and associated-value accessors. To discover members, resolve the member declaration itself (dictionary value projection for dictionaries). Use the returned member's semantic key for discovery and identity for selection; dictionary keys remain available separately. `elementName` is semantic first and the default presentation second. Unannotated dictionary members use their actual dictionary key. An unusable annotated dictionary name falls back to the key. Array and set fallback labels retain the existing naming policy. `@SBJOptional(required: false, elementName: ...)` names the immediate wrapped member; an inner collection can independently have an element-name annotation. `uniqueBy` retains a typed identity key path in addition to the existing textual constraint; legacy string accessors remain for compatibility. Semantic names may repeat. `collectionCount` returns the immediate count without enumerating members. Nested collections expose the declaration path of each member to the predicate. Multiple matches are returned, not silently disambiguated. `limit` bounds emitted results; `truncated` means another match existed. Collection enumeration itself is not paginated and may enumerate all members at a traversed collection. A missing intermediate optional or inactive case yields no occurrences; a terminal optional is returned intact. Unknown paths, root-type mismatch and nonpositive limits return no occurrences. Inspect the catalog to distinguish unknown from absent paths. No implicit creation or enum switching occurs.

Resolved identity and location paths are compatible with existing structural mutation for value projections. A dictionary key projection deliberately has no replacement location. Re-resolve a stable identity against the current snapshot before mutation; positional identities require revision checks. Never apply an old location to a changed collection. The existing collection identity policy uses reflected key representations for dictionary and set tokens; it is not a durable serialization format for arbitrary custom keys. Consumers must handle ambiguity. Validation, transaction approval and authorization remain consumer responsibilities.

## Migration boundary

Phase 1 adds the generic catalog/resolver, updates common collection traversal and annotation metadata, and extends the existing recipe sample and tests only within SBJStructure. Consumers are unchanged. During the AI migration, replace private static discovery with an adapter over this catalog, retaining model-specific encoding, synthetic display-name projections, schema compression and tool semantics in the AI package. Other consumers migrate last. Existing traversal, validation, construction and mutation APIs remain authoritative. Optional-member replacement uses an explicit internal location component `optional:member` when the endpoint is a wrapped value; ordinary descendant locations remain transparent. The old string-based identity APIs are retained for consumer migration; typed identity is used by the updated structural walkers. No consumer package is modified.
