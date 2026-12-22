# SBJStructure

Annotate Swift structs, enums and final classes at compile time, without wrapping property storage or intercepting access. Generated metadata enables automatic discovery of accessible stored and computed properties and supported instance methods with explicit nomenclature, and allows tools to apply SBJLocalization semantics. Codable is not required. The Codables area supplies the reusable value types Apple should have supplied, including units, colors and fonts.


Beyond field inspection, the model distinguishes meaningful content, stored-state equivalence, discovery and validity. Typed construction and method metadata, atomic values, referenced-content traversal and isolated transaction contracts support consumers without duplicating domain rules.

## Example

```swift
import SBJStructure

@SBJStructure
struct Note {
    var title: String = ""
    var count: Int = 0
    var summary: String { title }
}
```

Content and structural equivalence can be omitted independently for live models; see [independent structural capabilities](Documentation/StructuralModelGuide.md#independent-structural-capabilities).

Final classes use the same structural interfaces as structs, including actor-isolated observation models. See [reference models](Documentation/StructuralModelGuide.md#reference-models) for the identity and isolation contracts.

## When to use it

Use annotated Swift structures when several consumers need typed discovery, traversal, construction or generic operations without duplicating model knowledge. Direct key paths and functions are simpler for a few known screens. The domain owns invariants and the host owns persistence and authorization.

## Integration

Select the appropriate library product from this package or use the [SBJFoundation umbrella](../../README.md) where it supplies the product you need. Library products: `SBJStructure`, `SBJStructureMacroSupport`. The manifest declares Swift tools 6.4. See [Package.swift](Package.swift) for platform minimums and dependencies.

## Documentation

For the consumer-independent semantic discovery layer, see [SBJStructuredSemantics: semantic structure](../SBJStructuredSemantics/Documentation/SemanticStructure.md).

- [DomainProblem.md](Documentation/DomainProblem.md) — Organizational costs, duplicated knowledge, technical debt, package justification and tradeoffs in the shared domain.
- [Architecture.md](Documentation/Architecture.md) — Component responsibilities, ownership, dependencies and interactions.
- [PublicInterfaces.md](Documentation/PublicInterfaces.md) — Supported public API, usage and integration patterns.
- [APIReference.md](Documentation/APIReference.md) — Source-linked declaration reference and signatures.
- [AnnotationsAndValues.md](Documentation/AnnotationsAndValues.md) — Structural data annotations and reusable values.
- [CollectionAnnotations.md](Documentation/CollectionAnnotations.md) — Collection declaration metadata and member behavior.
- [Configuration.md](Documentation/Configuration.md) — Structural configuration and customization.
- [StructuralIsolation.md](Documentation/StructuralIsolation.md) — Isolation of structured values and resulting changes.
- [StructuralMethods.md](Documentation/StructuralMethods.md) — Declared methods, discovery and invocation/navigation contracts.
- [StructuralModelGuide.md](Documentation/StructuralModelGuide.md) — Declaring and using structured models.
- [StructuralTransactions.md](Documentation/StructuralTransactions.md) — Structural document identity, revision, candidate review and commit.
- [StructureMetadataContracts.md](Documentation/StructureMetadataContracts.md) — Metadata declaration and access contracts.
- [SwiftSourceEncoding.md](Documentation/SwiftSourceEncoding.md) — Structural Swift source encoding design and constraints.
- [Units.md](Documentation/Units.md) — Unit-aware values and conversions.
- [ValueOperations.md](Documentation/ValueOperations.md) — Typed value operations and supported behavior.

For contributors: [package agent instructions](AGENTS.md), [shared coding standards](../../Documentation/CodingStandards.md), [umbrella testing strategy](../../Documentation/Testing.md) and [package dependencies](../../Documentation/PackageDependencies.md).
