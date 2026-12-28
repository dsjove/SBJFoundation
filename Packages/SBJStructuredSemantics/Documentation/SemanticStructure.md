# Semantic structural discovery

The semantic catalog is instance-independent. It projects the existing generated `SBJStructuralTraversal.definition`, `SBJStructuralType`, `SBJNomenclature`, constraint projections and associated-case metadata. It does not require a live value, construct default values, or add reflection. Consumers should use this common catalog rather than implement their own recursive declaration walkers.

## Declaration addresses

`SBJStructuralSemanticStep` distinguishes properties (source names), collection members, dictionary key/value projections and case-specific enum payloads. Optional wrappers are explicit declarations (`.optional`, `.optionalMember`), but callers may omit optional member steps for transparent traversal. An exact endpoint selects its outer container; an explicit member endpoint selects its wrapped value. Nested collections retain each layer. A dictionary member has two declaration projections, for example `[.property("pantryByID"), .member, .dictionaryValue, .property("name")]`. Neither a wildcard nor a display name is a live key. Dictionary keys are descriptive and read-only for scalar replacement; rekeying is a separate collection operation.

```swift
import SBJStructure
import SBJStructuredSemantics

let catalog = SBJStructuralSemanticCatalog(type: SBJStructureSampleModel.self)
let path: [SBJStructuralSemanticStep] = [
    .property("pantryByID"), .member, .dictionaryValue,
    .property("name")
]
let declaration = catalog.declaration(at: path)
```

Each declaration retains declared and unwrapped metatypes, kind, optional depth, atomicity, local property access, effective path assignment capability, storage, visibility, constraints, hints, case names/nomenclature, and local and inherited vocabulary. Constraints remain typed; they are not replaced with prose. Collection member rules are projected using the existing `SBJConstraintProjection`. Nomenclature aliases are application-supplied terminology, not alternate canonical keys. The catalog does not infer synonyms or translate terminology. Case-specific payloads are not merged, so consumers may decide how to display equivalent payloads.

`isWritable` describes whether the selected structural occurrence can be assigned, not whether its ancestors can be replaced. The catalog composes Structure's `SBJPropertyAssignment.canAssign(ownerWritable:)` across the path. A reference-writable property remains assignable through an immutable reference or getter-only collection; replacing an immutable link or modifying an immutable pure-value descendant remains forbidden. Dictionary-key projections have no mutation location and remain read-only. `supportsProjectedAssignment` applies the same rule to an overlay's designated write key path instead of its owner slot. These are structural capabilities, not authorization, current presence, validation, or a guarantee that every possible value is legal. Use existing mutation and validation APIs. Root replacement is allowed by the existing mutation API. Collection insertion, deletion, rekeying and enum case selection remain separate operations.

## Branches and ranking

Use `branch:` to restrict traversal to one declaration subtree while preserving ancestor vocabulary and permissions. `maximumDepth` is an absolute declaration-path component limit. Repeated metatypes on the active ancestor chain stop expansion; a cut declaration has `truncated == true`. `branchTruncated` indicates that an ancestor was cut before the requested branch could be reached. An unknown branch returns no declarations. Shared types in sibling branches are expanded independently. Value and child capabilities come from Structure independently of atomicity. The canonical catalog retains discoverable component declarations of atomic values and overlays. Exact paths and bounded resolution can select the same discoverable components. Compact presentation is a consumer choice, not a search restriction. The existing depth, cycle and search-work limits still apply.

`ranked(limit:score:)` invokes the consumer's scorer on each catalog declaration, excludes nonfinite scores and sorts descending with declaration-order ties. Callers can supply explicit scoring criteria. Scores have no prescribed scale or probability interpretation. Filter by kind/access/branch inside the scoring closure (return `.nan` to exclude).

## Live resolution

```swift
let recipe = SBJStructureSampleModel()
let matches = catalog.resolve(in: recipe, path: path) { member in
    member.dictionaryKey as? String == "stock-001"
}
```

The resolver walks only the requested path and uses generated accessors, collection identities, title hints and associated-value accessors. To discover members, resolve the member declaration itself (dictionary value projection for dictionaries). Use the returned member's semantic key for discovery and identity for selection; dictionary keys remain available separately. `elementName` is semantic first and the default presentation second. Unannotated dictionary members use their actual dictionary key. An unusable annotated dictionary name falls back to the key. Array and set labels follow the collection presentation policy. `@SBJOptional(required: false, elementName: ...)` names the immediate wrapped member; an inner collection can independently have an element-name annotation. `uniqueBy` provides a typed identity key path and a textual constraint. Semantic names may repeat. `collectionCount` returns the immediate count without enumerating members. Nested collections expose the declaration path of each member to the predicate. Multiple matches are returned, not silently disambiguated. `limit` bounds emitted results; `truncated` means another match existed. Collection enumeration itself is not paginated and may enumerate all members at a traversed collection. A missing intermediate optional or inactive case yields no occurrences; a terminal optional is returned intact. A zero limit emits no occurrences but reports truncation if a match exists. Unknown paths, root-type mismatch and negative limits return no occurrences without truncation. Inspect the catalog to distinguish unknown from absent paths. No implicit creation or enum switching occurs.

Resolved identity and location paths are compatible with existing structural mutation for value projections. A dictionary key projection deliberately has no replacement location. Re-resolve a stable identity against the current snapshot before mutation; positional identities require revision checks. Never apply an old location to a changed collection. The existing collection identity policy uses reflected key representations for dictionary and set tokens; it is not a durable serialization format for arbitrary custom keys. Consumers must handle ambiguity. Validation, transaction approval and authorization remain consumer responsibilities.

## Traversal and locations

The catalog and resolver share collection traversal and annotation metadata with the structural walkers. Callers can build specialized projections without duplicating traversal. Optional-member replacement uses an explicit internal location component `optional:member` when the endpoint is a wrapped value; ordinary descendant locations remain transparent.

## Structural methods

Methods with explicit nomenclature are discovered separately from property values. Their typed signatures and nomenclature support parameterized calculations and domain operations without changing the property schema. See [Structural methods](StructuralMethods.md) for participation, invocation, nested receiver resolution and side-effect boundaries.

## Primary names and canonical identities

A property, type, case, associated payload or method has a resolved human-facing primary name, using its declared nonempty title or a readable structural fallback. Consumers use this shared metadata rather than generating their own presentation titles. Source names, metatypes, canonical declaration paths, constructor labels and typed accessors remain distinct structural identities. Multiple declarations can have the same primary name; a name is not a unique address. Runtime collection identities remain separate from static nomenclature. No instance is constructed to resolve static names.

Effective atomicity uses SBJStructure's property and collection-element presentation overrides. Optional wrappers preserve explicit presence and member paths while inheriting effective atomicity. The resolver follows the catalog's permitted declaration path rather than reapplying a runtime type-only atomicity guard.
