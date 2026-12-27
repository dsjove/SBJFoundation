# Public interfaces

`SBJStructure` provides opt-in structural metadata and operations for Swift models. Use it when your application needs typed inspection, traversal, validation integration, structural change detection, or Swift source export. The domain-level concepts themselves—nomenclature, meaningful content, structural equivalence, and general invariants—are provided by **SBJLocalization** and can be used without adopting `@SBJStructure`.

## Getting started

Add the `SBJStructure` library product and import it:

```swift
import SBJStructure

@SBJStructure
struct Note {
    var title: String = ""
    var count: Int = 0
    var summary: String { title }
}
```

The annotation generates one definition for accessible stored and computed properties. Codable and CodingKeys have no role in discovery. The generated machinery supports explicit inspection and validation; it does not intercept property access or automatically enforce invariants on mutation. See [Structural model guide](StructuralModelGuide.md) for details of generated APIs and their usage.

### What this package owns

- **Annotations**: `@SBJStructure` and structural property configuration macros.
- **SBJStructure**: structural metadata, traversal, mutation, construction, structural content traversal, validation adapters, comparison integration, referenced-content inspection, and Swift source export.
- **Codables**: independently useful Codable models, Foundation value helpers, units, colors, fonts, and their presentation metadata. The structure-specific adapters for these types remain alongside them where necessary.
- **Search**: structure-aware search and classification.
- **Samples**: example models that exercise annotations and integration.

### The semantic boundary

Import `SBJLocalization` directly if all you need is to give a value a domain name (`SBJNomenclatureProviding`), decide whether it has meaningful content (`HasContentCheckable`), distinguish structural equivalence from application equality (`SBJStructuralComparable`), or validate a domain invariant (`SBJInvariantCheckable` and `SBJInvariantCheck`). These declarations are not redefined in `SBJStructure`; they are re-exported by SBJStructure.

Structural adapters, such as introspection through generated property metadata and rules attached through macros, remain in `SBJStructure`. `SBJDefaultValueCreatable` also remains here: default construction is a programming convenience, not a domain-meaning protocol.

### Type-level and property-level nomenclature

Both structured models and annotated enums participate in `SBJNomenclatureProviding`. Declare `static var nomenclature` or `static let nomenclature` on the type to supply its shared meaning. The generated conformances use SBJLocalization's default descriptor if the type has none. `SBJNomenclatureResolver` fills a missing semantic type from the readable nominal type name; explicit type meaning takes precedence over that fallback, and explicit property meaning takes precedence over type defaults. Property metadata, enum payloads and method parameters use this shared resolver. `#SBJAutoNomenclature(semanticType: ...)` can override the domain kind while continuing to derive the property title at compile time. Optional and many-valued ownership propagate the owned meaning as defined by SBJLocalization, without using a member title as the collection's title. Semantic type is distinct from the primary name, the actual metatype and storage type. Unannotated scalar types do not acquire invented semantic meaning.

### Macros and products

The public runtime product is `SBJStructure`. `SBJStructureMacroSupport` contains host-side SwiftSyntax generation helpers for macro clients; `SBJStructureMacros` is the Swift compiler macro plugin used by the annotations. These are implementation/tooling concerns, not runtime models for applications to adopt.

The package depends on the current `SBJLocalization` package and the SwiftSyntax toolchain version specified in `Package.swift`. For applications, the macro plugin is loaded during compilation, not at runtime.

### Important behavior

- Structured invariants run only when a client explicitly requests validation.
- The domain-level comparison API can differ from application-defined `Equatable`.
- `SBJContentCheck` supplies structure-aware content inspection on top of `HasContentCheckable`.
- `Codables` utility models do not require a client to adopt `SBJStructured`.
- Validation errors and paths come from `SBJLocalization`; structural validation adds configured property and collection context.

## Ordered traversal

Use the shared `SBJStructuralTraversal` methods rather than writing a recursive consumer-specific traversal. For example, the reachable-type traversal accepts an explicit order and retains the existing ownership-first default:

```swift
let types = SBJStructuralTraversal.reachableTypes(
	from: Note.self,
	options: .definition,
	order: .siblingFirst
)
```

For a bounded traversal over projected nodes or lazy child references, call `SBJStructuralTraversal.traverse(from:order:maximumNodes:visit:)`. The visitor receives one admitted node and returns its immediate child references in canonical source order. A visitor can return an empty complete child enumeration to end that branch, an incomplete enumeration to preserve observed children without claiming absence, or request a stop. Each visitor invocation counts against the node budget; simply scheduling a reference does not read its value. The result distinguishes exhausted work, a reached node limit and an explicit stop, with independent child-enumeration completeness.

The existing descendant projection and reference-aware structural operations preserve their established semantics. The ordered walker is for sources that require independent, bounded discovery; it does not convert an eager descendant list into a lazy source. See the [traversal ownership contract](Architecture.md#traversal-ownership).

## Typed value operations

See [Value operations](ValueOperations.md) for destination-directed construction using standard Swift protocol conformance, executable scalar operations and safety rules. Collection and optional operations remain in the existing collection mutation engine.

### Dictionary insertion and presentation exclusion

`@SBJDictionary` optionally accepts a typed `keyGenerator` closure or function. It receives the existing dictionary and the newly initialized value, and returns a key or `nil`. For example:

```swift
@SBJDictionary(keyGenerator: { (existing: [Int: String], value: String) -> Int? in
    let key = value.count
    return existing.keys.contains(key) ? nil : key
})
var entries: [Int: String] = [:]
```

The generator is metadata, not a validation rule, and never regenerates keys when an existing value changes. `isPresentationExcluded` describes only the explicit field-presentation exclusion. Traversal selection uses `SBJTraversalOptions`.

## Related documentation

- [AnnotationsAndValues](AnnotationsAndValues.md)
- [CollectionAnnotations](CollectionAnnotations.md)
- [Configuration](Configuration.md)
- [StructuralModelGuide](StructuralModelGuide.md)
- [StructureMetadataContracts](StructureMetadataContracts.md)
- [SwiftSourceEncoding](SwiftSourceEncoding.md)
- [Units](Units.md)

## Structural methods

Methods with explicit nomenclature are discovered separately from property values. Their typed signatures and nomenclature support parameterized calculations and domain operations without changing the property schema. See [Structural methods](StructuralMethods.md) for participation, invocation, nested receiver resolution and side-effect boundaries.

Semantic catalogs and human-oriented address resolution are outside this package; typed metadata and access are its responsibility.

## Structural document transactions

For live content requiring revision checks and application authorization, use `SBJStructuralDocument`, `SBJStructuralTransactionHost` and `SBJStructuralTransaction`. Ordinary local typed edits do not require these abstractions. See [Structural transactions](StructuralTransactions.md) for the complete host and review contracts.
